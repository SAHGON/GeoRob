import { Hono } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { Sql } from 'postgres';
import { z } from 'zod';
import { requiereSesion, type VarsSesion } from '../sesion.js';
import { leerCuerpo } from '../validacion.js';

const MAX_LECTURAS_POR_LOTE = 1000;

const fecha = z.iso.datetime({ offset: true, message: 'fecha ISO 8601 no válida' });

const esquemaRecorrido = z.object({
  uuid: z.uuid({ message: 'uuid no válido' }),
  nombre: z.string().trim().max(100).nullish(),
  inicio: fecha,
});

const esquemaLectura = z.object({
  id_local: z.number().int().positive(),
  ts_carro: z.number().int().nonnegative(),
  fecha,
  x: z.number().finite(),
  y: z.number().finite(),
  humedad: z.number().min(0).max(100).nullable(),
  temp: z.number().min(-40).max(80).nullable(),
});

const esquemaLote = z
  .array(esquemaLectura)
  .min(1, 'manda al menos una lectura')
  .max(MAX_LECTURAS_POR_LOTE, `máximo ${MAX_LECTURAS_POR_LOTE} lecturas por envío`);

const esUuid = (v: string) => z.uuid().safeParse(v).success;

export function rutasRecorridos(sql: Sql, secreto: string) {
  const app = new Hono<{ Variables: VarsSesion }>();
  app.use('*', requiereSesion(secreto));

  /** Verifica que el recorrido exista y sea del usuario; si no, 404. */
  async function exigirPropio(uuid: string, usuarioId: number) {
    if (!esUuid(uuid)) throw new HTTPException(404, { message: 'Recorrido no encontrado' });
    const [r] = await sql`
      select 1 from recorridos where uuid = ${uuid} and usuario_id = ${usuarioId}`;
    if (!r) throw new HTTPException(404, { message: 'Recorrido no encontrado' });
  }

  // Crear (idempotente: reintentar con el mismo uuid no duplica).
  app.post('/', async (c) => {
    const d = await leerCuerpo(c, esquemaRecorrido);
    const usuarioId = c.get('usuarioId');
    const [creado] = await sql`
      insert into recorridos (uuid, usuario_id, nombre, inicio)
      values (${d.uuid}, ${usuarioId}, ${d.nombre ?? null}, ${d.inicio})
      on conflict (uuid) do nothing
      returning uuid, nombre, inicio`;
    if (creado) return c.json({ recorrido: creado }, 201);

    const [existente] = await sql<{ usuario_id: number }[]>`
      select usuario_id from recorridos where uuid = ${d.uuid}`;
    if (existente?.usuario_id !== usuarioId) {
      throw new HTTPException(409, { message: 'Ese uuid ya está en uso' });
    }
    const [r] = await sql`select uuid, nombre, inicio from recorridos where uuid = ${d.uuid}`;
    return c.json({ recorrido: r }, 200);
  });

  app.get('/', async (c) => {
    const recorridos = await sql`
      select r.uuid, r.nombre, r.inicio, count(l.id)::int as lecturas
      from recorridos r
      left join lecturas l on l.recorrido_uuid = r.uuid
      where r.usuario_id = ${c.get('usuarioId')}
      group by r.uuid
      order by r.inicio desc`;
    return c.json({ recorridos });
  });

  // Subir un lote de lecturas; las repetidas (mismo id_local) se ignoran.
  app.post('/:uuid/lecturas', async (c) => {
    const uuid = c.req.param('uuid');
    await exigirPropio(uuid, c.get('usuarioId'));
    const lote = await leerCuerpo(c, esquemaLote);
    const filas = lote.map((l) => ({ ...l, recorrido_uuid: uuid }));
    const insertadas = await sql`
      insert into lecturas ${sql(filas, 'recorrido_uuid', 'id_local', 'ts_carro', 'fecha', 'x', 'y', 'humedad', 'temp')}
      on conflict (recorrido_uuid, id_local) do nothing
      returning id`;
    return c.json({ insertadas: insertadas.length, duplicadas: lote.length - insertadas.length });
  });

  app.get('/:uuid/lecturas', async (c) => {
    const uuid = c.req.param('uuid');
    await exigirPropio(uuid, c.get('usuarioId'));
    const lecturas = await sql`
      select id_local, ts_carro::float8 as ts_carro, fecha, x, y, humedad, temp
      from lecturas where recorrido_uuid = ${uuid}
      order by id_local`;
    return c.json({ lecturas });
  });

  return app;
}
