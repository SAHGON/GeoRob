import { serve } from '@hono/node-server';
import postgres from 'postgres';
import { crearApp } from './app.js';
import { leerConfig } from './config.js';
import { migrar } from './migrar.js';

const config = leerConfig();
const sql = postgres(config.databaseUrl, { onnotice: () => {} });

const aplicadas = await migrar(sql);
if (aplicadas.length) console.log(`Migraciones aplicadas: ${aplicadas.join(', ')}`);

const app = crearApp({ sql, jwtSecreto: config.jwtSecreto });

// 0.0.0.0 para que el teléfono llegue por la red local (http://<IP de la PC>:3000).
const servidor = serve({ fetch: app.fetch, port: config.puerto, hostname: '0.0.0.0' }, (info) => {
  console.log(`Backend Carrito Humedad en http://0.0.0.0:${info.port}`);
});

async function cerrar() {
  servidor.close();
  await sql.end({ timeout: 5 });
  process.exit(0);
}
process.on('SIGINT', cerrar);
process.on('SIGTERM', cerrar);
