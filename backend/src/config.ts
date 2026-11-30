export interface Config {
  databaseUrl: string;
  jwtSecreto: string;
  puerto: number;
}

function requerida(env: NodeJS.ProcessEnv, nombre: string): string {
  const valor = env[nombre];
  if (!valor) throw new Error(`Falta la variable ${nombre} en .env`);
  return valor;
}

/** Lee la configuración de las variables de entorno (las mismas de docker-compose). */
export function leerConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const databaseUrl =
    env.DATABASE_URL ??
    `postgres://${encodeURIComponent(requerida(env, 'POSTGRES_USER'))}:` +
      `${encodeURIComponent(requerida(env, 'POSTGRES_PASSWORD'))}@` +
      `${env.POSTGRES_HOST ?? '127.0.0.1'}:${env.POSTGRES_PORT ?? '5433'}/` +
      requerida(env, 'POSTGRES_DB');

  const jwtSecreto = requerida(env, 'JWT_SECRETO');
  if (jwtSecreto.length < 32 || jwtSecreto === 'cambia_este_secreto') {
    throw new Error('JWT_SECRETO debe tener al menos 32 caracteres (openssl rand -hex 32)');
  }

  return { databaseUrl, jwtSecreto, puerto: Number(env.PORT ?? 3000) };
}
