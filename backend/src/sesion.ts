import bcrypt from 'bcryptjs';
import type { MiddlewareHandler } from 'hono';
import { HTTPException } from 'hono/http-exception';
import { sign, verify } from 'hono/jwt';

const DURACION_SESION_S = 30 * 24 * 3600; // 30 días

export interface Usuario {
  id: number;
  email: string;
  nombre: string;
}

/** Variables que el middleware deja en el contexto. */
export interface VarsSesion {
  usuarioId: number;
}

export const hashClave = (clave: string) => bcrypt.hash(clave, 10);
export const verificarClave = (clave: string, hash: string) => bcrypt.compare(clave, hash);

export function firmarToken(usuario: Usuario, secreto: string): Promise<string> {
  const ahora = Math.floor(Date.now() / 1000);
  return sign({ sub: String(usuario.id), iat: ahora, exp: ahora + DURACION_SESION_S }, secreto, 'HS256');
}

/** Exige `Authorization: Bearer <token>` válido y guarda el id del usuario. */
export function requiereSesion(secreto: string): MiddlewareHandler<{ Variables: VarsSesion }> {
  return async (c, next) => {
    const cabecera = c.req.header('Authorization') ?? '';
    const [tipo, token] = cabecera.split(' ');
    if (tipo !== 'Bearer' || !token) {
      throw new HTTPException(401, { message: 'Inicia sesión para continuar' });
    }
    try {
      const datos = await verify(token, secreto, 'HS256');
      const id = Number(datos.sub);
      if (!Number.isInteger(id)) throw new Error('sub inválido');
      c.set('usuarioId', id);
    } catch {
      throw new HTTPException(401, { message: 'La sesión no es válida o venció' });
    }
    await next();
  };
}
