import assert from 'node:assert/strict';
import type { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { crearServidorSimulado } from './servidor.ts';
import { SimuladorCarro } from './simulador.ts';

describe('ROMEX mock-server (contrato ESP32)', () => {
  const simulador = new SimuladorCarro('test0001');
  const servidor = crearServidorSimulado(simulador);
  let urlBase = '';

  before(async () => {
    await new Promise<void>((resolve) => {
      servidor.listen(0, '127.0.0.1', () => {
        const { port } = servidor.address() as AddressInfo;
        urlBase = `http://127.0.0.1:${port}`;
        resolve();
      });
    });
  });

  after(async () => {
    await new Promise<void>((resolve) => servidor.close(() => resolve()));
  });

  it('GET / responde con nombre CarritoHumedad, boot_id y CORS', async () => {
    const res = await fetch(`${urlBase}/`);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('access-control-allow-origin'), '*');
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.nombre, 'CarritoHumedad');
    assert.equal(json.boot_id, 'test0001');
  });

  it('GET /state y GET /readings?desde= cumplen el contrato', async () => {
    simulador.avanzarAuto();
    const resEst = await fetch(`${urlBase}/state`);
    assert.equal(resEst.status, 200);
    const est = (await resEst.json()) as Record<string, unknown>;
    assert.equal(est.boot_id, 'test0001');
    assert.equal(est.modo, 'auto');

    const resLect = await fetch(`${urlBase}/readings?desde=0`);
    assert.equal(resLect.status, 200);
    const lecturas = (await resLect.json()) as Array<{ id: number }>;
    assert.ok(lecturas.length >= 2);

    const resIncremental = await fetch(`${urlBase}/readings?desde=${lecturas[0]!.id}`);
    const nuevas = (await resIncremental.json()) as Array<{ id: number }>;
    assert.equal(nuevas.length, lecturas.length - 1);
  });

  it('POST /cmd pasa a manual y mueve la posición', async () => {
    const res = await fetch(`${urlBase}/cmd`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ cmd: 'der' }),
    });
    assert.equal(res.status, 200);
    const est = simulador.estado();
    assert.equal(est.modo, 'manual');
    assert.equal(est.rumbo, 90);
  });

  it('POST /mode y POST /config actualizan modo y parámetros', async () => {
    const resModo = await fetch(`${urlBase}/mode`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ modo: 'auto' }),
    });
    assert.equal(resModo.status, 200);
    assert.equal(simulador.estado().modo, 'auto');

    const resCfg = await fetch(`${urlBase}/config`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ vel: 70, distStop: 22, tramoMs: 2500 }),
    });
    assert.equal(resCfg.status, 200);
    assert.deepEqual(simulador.obtenerConfig(), { vel: 70, distStop: 22, tramoMs: 2500 });
  });

  it('rechaza comandos inválidos y rutas inexistentes con JSON de error', async () => {
    const resBad = await fetch(`${urlBase}/cmd`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ cmd: 'volar' }),
    });
    assert.equal(resBad.status, 400);
    const err = (await resBad.json()) as Record<string, unknown>;
    assert.equal(typeof err.error, 'string');

    const res404 = await fetch(`${urlBase}/no-existe`);
    assert.equal(res404.status, 404);
  });
});
