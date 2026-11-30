import bcrypt from 'bcryptjs';
import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { Sql } from 'postgres';
import { z } from 'zod';
import {
  firmarToken,
  hashClave,
  requiereSesion,
  verificarClave,
  type Usuario,
  type VarsSesion,
} from '../sesion.js';
import { leerCuerpo } from '../validacion.js';

// Primero se limpia (espacios, mayúsculas) y luego se valida.
const email = z
  .string()
  .trim()
  .toLowerCase()
  .pipe(z.email({ message: 'correo no válido' }).max(200));

const esquemaRegistro = z.object({
  email,
  nombre: z.string().trim().min(1, 'escribe tu nombre').max(100),
  clave: z.string().min(8, 'la contraseña debe tener al menos 8 caracteres').max(200),
});

const esquemaLogin = z.object({
  email,
  clave: z.string().min(1, 'escribe tu contraseña').max(200),
});

// Hash de relleno: si el correo no existe se compara igual, para tardar lo mismo
// y no revelar qué correos tienen cuenta.
const HASH_RELLENO = bcrypt.hashSync('relleno-sin-cuenta', 10);

export function rutasAuth(sql: Sql, secreto: string) {
  const app = new Hono<{ Variables: VarsSesion }>();

  app.post('/registro', async (c) => {
    const d = await leerCuerpo(c, esquemaRegistro);
    const hash = await hashClave(d.clave);
    const [usuario] = await sql<Usuario[]>`
      insert into usuarios (email, nombre, hash_clave)
      values (${d.email}, ${d.nombre}, ${hash})
      on conflict (email) do nothing
      returning id, email, nombre`;
    if (!usuario) throw new HTTPException(409, { message: 'Ya existe una cuenta con ese correo' });
    return c.json({ token: await firmarToken(usuario, secreto), usuario }, 201);
  });

  app.post('/login', async (c) => {
    const d = await leerCuerpo(c, esquemaLogin);
    const [fila] = await sql<(Usuario & { hash_clave: string })[]>`
      select id, email, nombre, hash_clave from usuarios where email = ${d.email}`;
    const ok = await verificarClave(d.clave, fila?.hash_clave ?? HASH_RELLENO);
    if (!fila || !ok) throw new HTTPException(401, { message: 'Correo o contraseña incorrectos' });
    const usuario: Usuario = { id: fila.id, email: fila.email, nombre: fila.nombre };
    return c.json({ token: await firmarToken(usuario, secreto), usuario });
  });

  app.get('/yo', requiereSesion(secreto), async (c) => {
    const [usuario] = await sql<Usuario[]>`
      select id, email, nombre from usuarios where id = ${c.get('usuarioId')}`;
    if (!usuario) throw new HTTPException(401, { message: 'La cuenta ya no existe' });
    return c.json({ usuario });
  });

  return app;
}
