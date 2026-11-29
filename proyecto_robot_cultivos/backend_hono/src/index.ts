import { app } from './app.js';

const PORT = Number(process.env.PORT ?? 3000);

// Permite correr tanto con Bun (`bun run src/index.ts`) como con Node.js (`npm run dev`)
const isBun = typeof (globalThis as { Bun?: unknown }).Bun !== 'undefined';

if (!isBun) {
  const { serve } = await import('@hono/node-server');
  serve(
    {
      fetch: app.fetch,
      port: PORT,
      hostname: '0.0.0.0',
    },
    (info) => {
      console.log(
        `[HonoJS] Backend Robot Agrícola escuchando en http://0.0.0.0:${info.port}`,
      );
    },
  );
}

export default {
  port: PORT,
  hostname: '0.0.0.0',
  fetch: app.fetch,
};
