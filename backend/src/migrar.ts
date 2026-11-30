import { readdir, readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import type { Sql } from 'postgres';

export const carpetaMigraciones = fileURLToPath(new URL('../migraciones/', import.meta.url));

/**
 * Aplica, en orden, los archivos .sql de migraciones/ que aún no se aplicaron.
 * Cada archivo corre en su propia transacción. Devuelve los nombres aplicados.
 */
export async function migrar(sql: Sql, carpeta = carpetaMigraciones): Promise<string[]> {
  await sql`
    create table if not exists migraciones (
      nombre      text primary key,
      aplicada_en timestamptz not null default now()
    )`;
  const hechas = new Set(
    (await sql<{ nombre: string }[]>`select nombre from migraciones`).map((m) => m.nombre),
  );
  const archivos = (await readdir(carpeta)).filter((a) => a.endsWith('.sql')).sort();

  const aplicadas: string[] = [];
  for (const archivo of archivos) {
    if (hechas.has(archivo)) continue;
    const contenido = await readFile(new URL(archivo, `file://${carpeta}`), 'utf8');
    await sql.begin(async (tx) => {
      await tx.unsafe(contenido);
      await tx`insert into migraciones (nombre) values (${archivo})`;
    });
    aplicadas.push(archivo);
  }
  return aplicadas;
}
