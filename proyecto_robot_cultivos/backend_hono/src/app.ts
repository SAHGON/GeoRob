import { Hono } from 'hono';
import { cors } from 'hono/cors';
import {
  actualizarPosicionPorPasos,
  agregarTelemetria,
  cargarEscenarios,
  guardarDb,
  leerDb,
} from './storage.js';
import type {
  ComandoRuta,
  DireccionMovimiento,
  LecturaRobotInput,
  PasoMovimiento,
} from './types.js';

export const app = new Hono();

app.use('*', cors());

const DIR_TO_SERIAL: Record<DireccionMovimiento, string> = {
  adelante: 'FWD',
  atras: 'BACK',
  derecha: 'RIGHT',
  izquierda: 'LEFT',
};

let escenarioActualIdx = 0;
let timerSimulacion: ReturnType<typeof setInterval> | null = null;
let intervaloSimulacionMs = 4000;

function limpiarBase64(raw: string): string {
  const idx = raw.indexOf('base64,');
  return idx >= 0 ? raw.slice(idx + 7).trim() : raw.trim();
}

function validarLecturaSensores(body: Partial<LecturaRobotInput>): string | null {
  const { humedad, temperatura, sensor_proximidad } = body;
  if (
    typeof humedad !== 'number' ||
    !Number.isFinite(humedad) ||
    typeof temperatura !== 'number' ||
    !Number.isFinite(temperatura) ||
    typeof sensor_proximidad !== 'number' ||
    !Number.isFinite(sensor_proximidad)
  ) {
    return 'humedad, temperatura y sensor_proximidad deben ser valores numéricos finitos.';
  }
  if (temperatura < -10 || temperatura > 60) {
    return 'temperatura fuera de rango válido (-10 °C a 60 °C).';
  }
  if (humedad < 0 || humedad > 100) {
    return 'humedad fuera de rango válido (0 % a 100 %).';
  }
  if (sensor_proximidad < 0 || sensor_proximidad > 500) {
    return 'sensor_proximidad fuera de rango válido (0 cm a 500 cm).';
  }
  return null;
}

function emitirDesdeEscenario(escenarioId?: string, variacion = true) {
  const escenarios = cargarEscenarios();
  if (escenarios.length === 0) {
    throw new Error('No hay escenarios cargados en data/simulacion.json');
  }

  let escenario = escenarios[escenarioActualIdx % escenarios.length];
  if (escenarioId) {
    const encontrado = escenarios.find((e) => e.id === escenarioId);
    if (!encontrado) {
      return null;
    }
    escenario = encontrado;
  } else {
    escenarioActualIdx = (escenarioActualIdx + 1) % escenarios.length;
  }

  const deltaTemp = variacion ? (Math.random() - 0.5) * 0.8 : 0;
  const deltaHum = variacion ? (Math.random() - 0.5) * 2.4 : 0;
  const deltaProx = variacion ? (Math.random() - 0.5) * 3.0 : 0;

  return agregarTelemetria({
    humedad: Math.max(0, Math.min(100, escenario.humedad + deltaHum)),
    temperatura: Math.max(-5, Math.min(55, escenario.temperatura + deltaTemp)),
    sensor_proximidad: Math.max(2, escenario.sensor_proximidad + deltaProx),
    camara: escenario.camara,
    zona: escenario.zona,
    bateria: escenario.bateria,
    origen: 'simulacion',
  });
}

app.get('/', (c) => {
  return c.json({
    ok: true,
    servicio: 'Backend Robot Agrícola ESP32-S3 (HonoJS)',
    endpoints: {
      telemetria_actual: 'GET /api/telemetria/actual',
      telemetria_historial: 'GET /api/telemetria/historial?limit=20&sin_camara=false',
      telemetria_post: 'POST /api/telemetria',
      simulacion_escenarios: 'GET /api/simulacion/escenarios',
      simulacion_emitir: 'POST /api/simulacion/emitir',
      simulacion_auto: 'POST /api/simulacion/auto',
      bluetooth_paquete: 'GET /api/bluetooth/paquete-simulado',
      bluetooth_ingesta: 'POST /api/bluetooth/ingesta',
      comandos_ruta: 'POST /api/comandos/ruta',
      comandos_listar: 'GET /api/comandos',
      comandos_detener: 'POST /api/comandos/detener',
    },
  });
});

app.get('/api/telemetria/actual', (c) => {
  const db = leerDb();
  if (db.telemetria.length === 0) {
    const inicial = emitirDesdeEscenario(undefined, false);
    return c.json({ ok: true, data: inicial });
  }
  return c.json({ ok: true, data: db.telemetria[0], posicion: db.ultima_posicion });
});

app.get('/api/telemetria/historial', (c) => {
  const limit = Math.min(50, Math.max(1, Number(c.req.query('limit') ?? 20)));
  const sinCamara = c.req.query('sin_camara') === 'true';
  const db = leerDb();
  const registros = db.telemetria.slice(0, limit).map((item) =>
    sinCamara ? { ...item, camara: '[omitted]' } : item,
  );
  return c.json({ ok: true, total: db.telemetria.length, data: registros });
});

app.post('/api/telemetria', async (c) => {
  try {
    const body = (await c.req.json()) as Partial<LecturaRobotInput>;
    const errorSensores = validarLecturaSensores(body);
    if (errorSensores) {
      return c.json({ ok: false, error: errorSensores }, 400);
    }

    if (typeof body.camara !== 'string' || body.camara.trim().length === 0) {
      return c.json(
        {
          ok: false,
          error: 'El campo camara es requerido y debe contener datos en Base64.',
        },
        400,
      );
    }

    const registro = agregarTelemetria({
      humedad: body.humedad!,
      temperatura: body.temperatura!,
      sensor_proximidad: body.sensor_proximidad!,
      camara: limpiarBase64(body.camara),
      zona: body.zona,
      origen: body.origen ?? 'robot_wifi',
      bateria: body.bateria,
      posicion: body.posicion,
    });

    return c.json({ ok: true, data: registro }, 201);
  } catch (error) {
    return c.json(
      { ok: false, error: error instanceof Error ? error.message : 'JSON inválido' },
      400,
    );
  }
});

app.post('/api/bluetooth/ingesta', async (c) => {
  try {
    const body = (await c.req.json()) as Partial<LecturaRobotInput>;
    const errorSensores = validarLecturaSensores(body);
    if (errorSensores) {
      return c.json({ ok: false, error: errorSensores }, 400);
    }

    // Si el paquete BLE solo trajo sensores sin foto por ancho de banda,
    // conserva la última imagen disponible para no romper el visor.
    const db = leerDb();
    const camaraFallback =
      db.telemetria[0]?.camara ?? cargarEscenarios()[0]?.camara ?? '';
    const camaraFinal =
      typeof body.camara === 'string' && body.camara.trim().length > 0
        ? limpiarBase64(body.camara)
        : camaraFallback;

    const registro = agregarTelemetria({
      humedad: body.humedad!,
      temperatura: body.temperatura!,
      sensor_proximidad: body.sensor_proximidad!,
      camara: camaraFinal,
      zona: body.zona ?? 'Lectura Bluetooth BLE',
      origen: 'robot_bluetooth',
      bateria: body.bateria,
      posicion: body.posicion,
    });

    return c.json({ ok: true, data: registro }, 201);
  } catch (error) {
    return c.json(
      { ok: false, error: error instanceof Error ? error.message : 'Error en ingesta BLE' },
      400,
    );
  }
});

app.get('/api/bluetooth/paquete-simulado', (c) => {
  const escenarios = cargarEscenarios();
  if (escenarios.length === 0) {
    return c.json({ ok: false, error: 'Sin escenarios simulados' }, 404);
  }
  const idx = Number(c.req.query('index') ?? escenarioActualIdx) % escenarios.length;
  const esc = escenarios[Math.max(0, idx)];
  escenarioActualIdx = (idx + 1) % escenarios.length;

  return c.json({
    ok: true,
    protocolo: 'BLE_GATT_SIMULADO',
    device_name: 'AgroBot-ESP32S3',
    payload: {
      humedad: Number((esc.humedad + (Math.random() - 0.5) * 1.4).toFixed(1)),
      temperatura: Number((esc.temperatura + (Math.random() - 0.5) * 0.6).toFixed(1)),
      sensor_proximidad: Number(
        Math.max(3, esc.sensor_proximidad + (Math.random() - 0.5) * 2.0).toFixed(1),
      ),
      zona: esc.zona,
      bateria: esc.bateria,
      camara: esc.camara,
    },
  });
});

app.get('/api/simulacion/escenarios', (c) => {
  const escenarios = cargarEscenarios();
  const incluirCamara = c.req.query('con_camara') !== 'false';
  return c.json({
    ok: true,
    total: escenarios.length,
    data: incluirCamara
      ? escenarios
      : escenarios.map(({ camara: _c, ...rest }) => rest),
  });
});

app.get('/api/simulacion/estado', (c) => {
  const escenarios = cargarEscenarios();
  return c.json({
    ok: true,
    auto_activo: timerSimulacion !== null,
    intervalo_ms: intervaloSimulacionMs,
    indice_actual: escenarioActualIdx,
    total_escenarios: escenarios.length,
  });
});

app.post('/api/simulacion/emitir', async (c) => {
  let body: { escenarioId?: string; variacion?: boolean } = {};
  try {
    body = await c.req.json();
  } catch {
    // Cuerpo vacío es válido: avanza al siguiente escenario
  }

  const registro = emitirDesdeEscenario(body.escenarioId, body.variacion ?? true);
  if (!registro) {
    return c.json({ ok: false, error: 'Escenario no encontrado' }, 404);
  }
  return c.json({ ok: true, data: registro }, 201);
});

app.post('/api/simulacion/auto', async (c) => {
  const body = (await c.req.json().catch(() => ({}))) as {
    activo?: boolean;
    intervaloMs?: number;
  };
  const activar = Boolean(body.activo);
  if (typeof body.intervaloMs === 'number' && body.intervaloMs >= 1000) {
    intervaloSimulacionMs = Math.min(60000, body.intervaloMs);
  }

  if (timerSimulacion) {
    clearInterval(timerSimulacion);
    timerSimulacion = null;
  }

  if (activar) {
    emitirDesdeEscenario(undefined, true);
    timerSimulacion = setInterval(() => {
      try {
        emitirDesdeEscenario(undefined, true);
      } catch {
        // Ignorar errores puntuales de ciclo
      }
    }, intervaloSimulacionMs);
  }

  return c.json({
    ok: true,
    auto_activo: timerSimulacion !== null,
    intervalo_ms: intervaloSimulacionMs,
  });
});

app.get('/api/comandos', (c) => {
  const estado = c.req.query('estado');
  const db = leerDb();
  const comandos = estado
    ? db.comandos.filter((cmd) => cmd.estado === estado)
    : db.comandos;
  return c.json({
    ok: true,
    posicion_actual: db.ultima_posicion,
    data: comandos,
  });
});

app.post('/api/comandos/ruta', async (c) => {
  try {
    const body = (await c.req.json()) as {
      canal?: 'bluetooth' | 'wifi' | 'simulacion';
      pasos?: PasoMovimiento[];
    };

    if (!Array.isArray(body.pasos) || body.pasos.length === 0) {
      return c.json(
        { ok: false, error: 'Debes enviar al menos un paso en el arreglo pasos.' },
        400,
      );
    }

    const pasosLimpios: PasoMovimiento[] = [];
    for (const p of body.pasos) {
      if (!p || !(p.direccion in DIR_TO_SERIAL)) {
        return c.json(
          {
            ok: false,
            error: 'Dirección inválida. Usa: adelante, atras, derecha o izquierda.',
          },
          400,
        );
      }
      const metros = Number(p.metros);
      if (!Number.isFinite(metros) || metros <= 0 || metros > 100) {
        return c.json(
          { ok: false, error: 'Los metros deben ser un número entre 0.1 y 100.' },
          400,
        );
      }
      pasosLimpios.push({ direccion: p.direccion, metros: Number(metros.toFixed(2)) });
    }

    const comandoSerial = pasosLimpios
      .map((p) => `${DIR_TO_SERIAL[p.direccion]}:${p.metros.toFixed(2)}`)
      .join(';');
    const distanciaTotal = Number(
      pasosLimpios.reduce((acc, p) => acc + p.metros, 0).toFixed(2),
    );

    const canal = body.canal ?? 'simulacion';
    const comando: ComandoRuta = {
      id: `cmd-${Date.now()}`,
      timestamp: new Date().toISOString(),
      canal,
      estado: canal === 'wifi' ? 'pendiente' : 'completado',
      pasos: pasosLimpios,
      distancia_total_m: distanciaTotal,
      comando_serial: comandoSerial,
    };

    actualizarPosicionPorPasos(comando);
    const db = leerDb();

    return c.json(
      {
        ok: true,
        data: comando,
        posicion_actual: db.ultima_posicion,
      },
      201,
    );
  } catch (error) {
    return c.json(
      { ok: false, error: error instanceof Error ? error.message : 'JSON inválido' },
      400,
    );
  }
});

app.patch('/api/comandos/:id/estado', async (c) => {
  const id = c.req.param('id');
  const body = (await c.req.json().catch(() => ({}))) as {
    estado?: ComandoRuta['estado'];
  };
  const permitidos: ComandoRuta['estado'][] = [
    'pendiente',
    'en_ejecucion',
    'completado',
    'detenido',
  ];
  if (!body.estado || !permitidos.includes(body.estado)) {
    return c.json({ ok: false, error: 'Estado inválido' }, 400);
  }

  const db = leerDb();
  const target = db.comandos.find((cmd) => cmd.id === id);
  if (!target) {
    return c.json({ ok: false, error: 'Comando no encontrado' }, 404);
  }

  target.estado = body.estado;
  guardarDb(db);
  return c.json({ ok: true, data: target });
});

app.post('/api/comandos/detener', (c) => {
  const db = leerDb();
  for (const cmd of db.comandos) {
    if (cmd.estado === 'pendiente' || cmd.estado === 'en_ejecucion') {
      cmd.estado = 'detenido';
    }
  }
  const stopCmd: ComandoRuta = {
    id: `stop-${Date.now()}`,
    timestamp: new Date().toISOString(),
    canal: 'wifi',
    estado: 'pendiente',
    pasos: [],
    distancia_total_m: 0,
    comando_serial: 'STOP',
  };
  db.comandos.unshift(stopCmd);
  guardarDb(db);
  return c.json({ ok: true, data: stopCmd });
});
