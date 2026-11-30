// Pruebas contra Postgres real (docker compose up -d), en la base carrito_humedad_test.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { after, before, beforeEach, describe, test } from 'node:test';
import postgres from 'postgres';
import { crearApp } from './app.js';
import { leerConfig } from './config.js';
import { migrar } from './migrar.js';

const config = leerConfig();
const BASE_PRUEBA = 'carrito_humedad_test';
const urlPrueba = new URL(config.databaseUrl);
urlPrueba.pathname = `/${BASE_PRUEBA}`;

const admin = postgres(config.databaseUrl, { onnotice: () => {}, max: 1 });
const sql = postgres(urlPrueba.toString(), { onnotice: () => {} });
const app = crearApp({ sql, jwtSecreto: config.jwtSecreto });

before(async () => {
  const [existe] = await admin`select 1 from pg_database where datname = ${BASE_PRUEBA}`;
  if (!existe) await admin.unsafe(`create database ${BASE_PRUEBA}`);
  await migrar(sql);
});

beforeEach(async () => {
  await sql`truncate usuarios restart identity cascade`;
});

after(async () => {
  await sql.end();
  await admin.end();
});

async function pedir(metodo: string, ruta: string, cuerpo?: unknown, token?: string) {
  const res = await app.request(ruta, {
    method: metodo,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
  });
  return { status: res.status, json: (await res.json()) as Record<string, any> };
}

async function registrar(email = 'ana@ejemplo.com') {
  const r = await pedir('POST', '/api/auth/registro', { email, nombre: 'Ana', clave: 'secreta123' });
  assert.equal(r.status, 201);
  return r.json.token as string;
}

const lectura = (id: number, extra: Record<string, unknown> = {}) => ({
  id_local: id,
  ts_carro: 1000 * id,
  fecha: '2026-11-29T10:00:00-06:00',
  x: 0,
  y: 90 * id,
  humedad: 55,
  temp: 18,
  ...extra,
});

describe('salud', () => {
  test('responde ok con la base conectada', async () => {
    const r = await pedir('GET', '/api/salud');
    assert.deepEqual(r.json, { ok: true, db: true });
  });
});

describe('cuentas', () => {
  test('registro devuelve token y usuario; el correo se guarda en minúsculas', async () => {
    const r = await pedir('POST', '/api/auth/registro', {
      email: '  Ana@Ejemplo.COM ',
      nombre: 'Ana',
      clave: 'secreta123',
    });
    assert.equal(r.status, 201);
    assert.equal(r.json.usuario.email, 'ana@ejemplo.com');
    assert.ok(r.json.token);
    const [fila] = await sql`select hash_clave from usuarios`;
    assert.notEqual(fila?.hash_clave, 'secreta123');
  });

  test('no permite dos cuentas con el mismo correo', async () => {
    await registrar();
    const r = await pedir('POST', '/api/auth/registro', {
      email: 'ANA@ejemplo.com',
      nombre: 'Otra',
      clave: 'secreta123',
    });
    assert.equal(r.status, 409);
  });

  test('valida los datos del registro', async () => {
    const r1 = await pedir('POST', '/api/auth/registro', { email: 'no-es-correo', nombre: 'A', clave: 'secreta123' });
    assert.equal(r1.status, 400);
    assert.match(r1.json.error, /correo/);
    const r2 = await pedir('POST', '/api/auth/registro', { email: 'a@b.com', nombre: 'A', clave: 'corta' });
    assert.equal(r2.status, 400);
    assert.match(r2.json.error, /8 caracteres/);
  });

  test('login correcto e incorrecto', async () => {
    await registrar();
    const ok = await pedir('POST', '/api/auth/login', { email: 'ana@ejemplo.com', clave: 'secreta123' });
    assert.equal(ok.status, 200);
    assert.ok(ok.json.token);

    const mala = await pedir('POST', '/api/auth/login', { email: 'ana@ejemplo.com', clave: 'otra-clave' });
    const noExiste = await pedir('POST', '/api/auth/login', { email: 'nadie@ejemplo.com', clave: 'x' });
    assert.equal(mala.status, 401);
    assert.equal(noExiste.status, 401);
    assert.equal(mala.json.error, noExiste.json.error); // no revela si el correo existe
  });

  test('/yo exige un token válido', async () => {
    const token = await registrar();
    assert.equal((await pedir('GET', '/api/auth/yo', undefined, token)).json.usuario.nombre, 'Ana');
    assert.equal((await pedir('GET', '/api/auth/yo')).status, 401);
    assert.equal((await pedir('GET', '/api/auth/yo', undefined, 'basura')).status, 401);
  });

  test('JSON mal formado da 400', async () => {
    const res = await app.request('/api/auth/login', { method: 'POST', body: '{no json' });
    assert.equal(res.status, 400);
  });
});

describe('recorridos y lecturas', () => {
  test('crear es idempotente y la lista cuenta las lecturas', async () => {
    const token = await registrar();
    const uuid = randomUUID();
    const datos = { uuid, nombre: 'Parcela norte', inicio: '2026-11-29T10:00:00-06:00' };
    assert.equal((await pedir('POST', '/api/recorridos', datos, token)).status, 201);
    assert.equal((await pedir('POST', '/api/recorridos', datos, token)).status, 200);

    await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(1), lectura(2)], token);
    const lista = await pedir('GET', '/api/recorridos', undefined, token);
    assert.equal(lista.json.recorridos.length, 1);
    assert.equal(lista.json.recorridos[0].lecturas, 2);
  });

  test('subir lecturas ignora las repetidas (reintentos de sincronización)', async () => {
    const token = await registrar();
    const uuid = randomUUID();
    await pedir('POST', '/api/recorridos', { uuid, inicio: '2026-11-29T10:00:00Z' }, token);

    const r1 = await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(1), lectura(2)], token);
    assert.deepEqual(r1.json, { insertadas: 2, duplicadas: 0 });
    const r2 = await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(2), lectura(3)], token);
    assert.deepEqual(r2.json, { insertadas: 1, duplicadas: 1 });

    const l = await pedir('GET', `/api/recorridos/${uuid}/lecturas`, undefined, token);
    assert.deepEqual(l.json.lecturas.map((x: { id_local: number }) => x.id_local), [1, 2, 3]);
    assert.equal(l.json.lecturas[2].y, 270);
  });

  test('acepta humedad nula (DHT11 sin lectura) y rechaza valores fuera de rango', async () => {
    const token = await registrar();
    const uuid = randomUUID();
    await pedir('POST', '/api/recorridos', { uuid, inicio: '2026-11-29T10:00:00Z' }, token);
    const ok = await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(1, { humedad: null, temp: null })], token);
    assert.equal(ok.status, 200);
    const mal = await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(2, { humedad: 140 })], token);
    assert.equal(mal.status, 400);
  });

  test('cada usuario solo ve y modifica lo suyo', async () => {
    const ana = await registrar('ana@ejemplo.com');
    const beto = await registrar('beto@ejemplo.com');
    const uuid = randomUUID();
    await pedir('POST', '/api/recorridos', { uuid, inicio: '2026-11-29T10:00:00Z' }, ana);

    assert.equal((await pedir('GET', '/api/recorridos', undefined, beto)).json.recorridos.length, 0);
    assert.equal((await pedir('GET', `/api/recorridos/${uuid}/lecturas`, undefined, beto)).status, 404);
    assert.equal((await pedir('POST', `/api/recorridos/${uuid}/lecturas`, [lectura(1)], beto)).status, 404);
    // Beto no puede "adueñarse" del uuid de Ana.
    assert.equal(
      (await pedir('POST', '/api/recorridos', { uuid, inicio: '2026-11-29T10:00:00Z' }, beto)).status,
      409,
    );
  });

  test('sin sesión no hay acceso y un uuid inválido da 404', async () => {
    const token = await registrar();
    assert.equal((await pedir('GET', '/api/recorridos')).status, 401);
    assert.equal((await pedir('GET', '/api/recorridos/no-es-uuid/lecturas', undefined, token)).status, 404);
  });
});
