import http, { type IncomingMessage, type ServerResponse } from 'node:http';
import { type ComandoCarro, SimuladorCarro } from './simulador.ts';

const COMANDOS_VALIDOS = new Set<string>(['adelante', 'atras', 'izq', 'der', 'parar']);
const MODOS_VALIDOS = new Set<string>(['auto', 'manual']);

function responderJson(res: ServerResponse, status: number, cuerpo: unknown): void {
  const payload = JSON.stringify(cuerpo);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
  });
  res.end(payload);
}

async function leerJson(req: IncomingMessage): Promise<Record<string, unknown> | null> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) {
    chunks.push(typeof chunk === 'string' ? Buffer.from(chunk) : chunk);
  }
  const texto = Buffer.concat(chunks).toString('utf-8').trim();
  if (!texto) return {};
  try {
    const parsed: unknown = JSON.parse(texto);
    if (parsed !== null && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed as Record<string, unknown>;
    }
  } catch {
    // JSON inválido
  }
  return null;
}

export function crearServidorSimulado(simulador: SimuladorCarro): http.Server {
  return http.createServer(async (req, res) => {
    const metodo = req.method ?? 'GET';
    if (metodo === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
      res.end();
      return;
    }

    const host = req.headers.host ?? 'localhost';
    const url = new URL(req.url ?? '/', `http://${host}`);
    const ruta = url.pathname;

    if (metodo === 'GET' && ruta === '/') {
      responderJson(res, 200, {
        nombre: 'CarritoHumedad',
        boot_id: simulador.bootId,
        red: 'hotspot',
        ip: host,
      });
      return;
    }

    if (metodo === 'GET' && ruta === '/state') {
      responderJson(res, 200, simulador.estado());
      return;
    }

    if (metodo === 'GET' && ruta === '/readings') {
      const desdeRaw = url.searchParams.get('desde') ?? '0';
      const desde = Number.parseInt(desdeRaw, 10);
      if (Number.isNaN(desde) || desde < 0) {
        responderJson(res, 400, { error: 'Parámetro "desde" no válido' });
        return;
      }
      responderJson(res, 200, simulador.lecturasDesde(desde));
      return;
    }

    if (metodo === 'POST' && ruta === '/cmd') {
      const cuerpo = await leerJson(req);
      const cmd = cuerpo?.cmd;
      if (typeof cmd !== 'string' || !COMANDOS_VALIDOS.has(cmd)) {
        responderJson(res, 400, { error: 'Comando no válido' });
        return;
      }
      simulador.aplicarComando(cmd as ComandoCarro);
      responderJson(res, 200, { ok: true, estado: simulador.estado() });
      return;
    }

    if (metodo === 'POST' && ruta === '/mode') {
      const cuerpo = await leerJson(req);
      const modo = cuerpo?.modo;
      if (typeof modo !== 'string' || !MODOS_VALIDOS.has(modo)) {
        responderJson(res, 400, { error: 'Modo no válido (usa "auto" o "manual")' });
        return;
      }
      simulador.cambiarModo(modo as 'auto' | 'manual');
      responderJson(res, 200, { ok: true, modo });
      return;
    }

    if (metodo === 'POST' && ruta === '/config') {
      const cuerpo = await leerJson(req);
      if (!cuerpo) {
        responderJson(res, 400, { error: 'JSON no válido' });
        return;
      }
      const config = simulador.actualizarConfig({
        vel: typeof cuerpo.vel === 'number' ? cuerpo.vel : undefined,
        distStop: typeof cuerpo.distStop === 'number' ? cuerpo.distStop : undefined,
        tramoMs: typeof cuerpo.tramoMs === 'number' ? cuerpo.tramoMs : undefined,
      });
      responderJson(res, 200, { ok: true, config });
      return;
    }

    responderJson(res, 404, { error: 'Ruta no encontrada' });
  });
}
