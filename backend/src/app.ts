import { Hono } from 'hono';
import { bodyLimit } from 'hono/body-limit';
import { cors } from 'hono/cors';
import { HTTPException } from 'hono/http-exception';
import type { Sql } from 'postgres';
import { rutasAuth } from './rutas/auth.js';
import { rutasRecorridos } from './rutas/recorridos.js';

export interface Dependencias {
  sql: Sql;
  jwtSecreto: string;
}

export function crearApp({ sql, jwtSecreto }: Dependencias) {
  const app = new Hono();

  app.use('*', cors());
  app.use('/api/*', bodyLimit({ maxSize: 1024 * 1024 })); // 1 MB alcanza para 1000 lecturas

  app.get('/api/salud', async (c) => {
    try {
      await sql`select 1`;
      return c.json({ ok: true, db: true });
    } catch {
      return c.json({ ok: false, db: false }, 503);
    }
  });

  app.route('/api/auth', rutasAuth(sql, jwtSecreto));
  app.route('/api/recorridos', rutasRecorridos(sql, jwtSecreto));

  app.notFound((c) => c.json({ error: 'Ruta no encontrada' }, 404));

  app.onError((err, c) => {
    if (err instanceof HTTPException) {
      return c.json({ error: err.message || 'Solicitud no válida' }, err.status);
    }
    console.error(err);
    return c.json({ error: 'Error interno del servidor' }, 500);
  });

  return app;
}
