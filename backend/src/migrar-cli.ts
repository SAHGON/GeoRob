import postgres from 'postgres';
import { leerConfig } from './config.js';
import { migrar } from './migrar.js';

const sql = postgres(leerConfig().databaseUrl, { onnotice: () => {} });
try {
  const aplicadas = await migrar(sql);
  console.log(aplicadas.length ? `Aplicadas: ${aplicadas.join(', ')}` : 'La base ya está al día.');
} finally {
  await sql.end();
}
