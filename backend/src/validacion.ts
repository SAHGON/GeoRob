import type { Context } from 'hono';
import { HTTPException } from 'hono/http-exception';
import type { z } from 'zod';

/** Lee el cuerpo JSON y lo valida; si falla responde 400 con el primer error. */
export async function leerCuerpo<T extends z.ZodType>(c: Context, esquema: T): Promise<z.infer<T>> {
  let datos: unknown;
  try {
    datos = await c.req.json();
  } catch {
    throw new HTTPException(400, { message: 'El cuerpo debe ser JSON válido' });
  }
  const r = esquema.safeParse(datos);
  if (!r.success) {
    const problema = r.error.issues[0];
    const campo = problema?.path.length ? `${problema.path.join('.')}: ` : '';
    throw new HTTPException(400, { message: `${campo}${problema?.message ?? 'datos inválidos'}` });
  }
  return r.data;
}
