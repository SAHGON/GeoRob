import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { analizarPlagas } from './pestAnalyzer.js';
import type {
  BaseDatosJson,
  ComandoRuta,
  EscenarioSimulado,
  LecturaRobotInput,
  RegistroTelemetria,
} from './types.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const DATA_DIR = resolve(__dirname, '../data');
const DB_PATH = resolve(DATA_DIR, 'db.json');
const SIM_PATH = resolve(DATA_DIR, 'simulacion.json');

const MAX_TELEMETRIA = 50;
const MAX_COMANDOS = 40;

function asegurarDirectorio(): void {
  if (!existsSync(DATA_DIR)) {
    mkdirSync(DATA_DIR, { recursive: true });
  }
}

export function cargarEscenarios(): EscenarioSimulado[] {
  asegurarDirectorio();
  if (!existsSync(SIM_PATH)) {
    return [];
  }
  const raw = readFileSync(SIM_PATH, 'utf-8');
  const parsed = JSON.parse(raw) as { escenarios?: EscenarioSimulado[] };
  return parsed.escenarios ?? [];
}

function crearRegistroDesdeInput(input: LecturaRobotInput): RegistroTelemetria {
  const posicion = input.posicion ?? { x: 0, y: 0, angulo: 0 };
  return {
    id: `tel-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
    timestamp: new Date().toISOString(),
    zona: input.zona?.trim() || 'Zona General',
    origen: input.origen ?? 'robot_wifi',
    humedad: Number(input.humedad.toFixed(1)),
    temperatura: Number(input.temperatura.toFixed(1)),
    sensor_proximidad: Number(input.sensor_proximidad.toFixed(1)),
    camara: input.camara,
    bateria: input.bateria ?? 90,
    posicion,
    analisis: analizarPlagas(input.temperatura, input.humedad, input.sensor_proximidad),
  };
}

export function leerDb(): BaseDatosJson {
  asegurarDirectorio();
  if (!existsSync(DB_PATH)) {
    const escenarios = cargarEscenarios();
    const inicial: RegistroTelemetria[] = [];
    if (escenarios.length > 0) {
      const e = escenarios[0];
      inicial.push(
        crearRegistroDesdeInput({
          humedad: e.humedad,
          temperatura: e.temperatura,
          sensor_proximidad: e.sensor_proximidad,
          camara: e.camara,
          zona: e.zona,
          bateria: e.bateria,
          origen: 'simulacion',
        }),
      );
    }
    const dbInicial: BaseDatosJson = {
      telemetria: inicial,
      comandos: [],
      ultima_posicion: { x: 0, y: 0, angulo: 0 },
    };
    guardarDb(dbInicial);
    return dbInicial;
  }

  const raw = readFileSync(DB_PATH, 'utf-8');
  return JSON.parse(raw) as BaseDatosJson;
}

export function guardarDb(db: BaseDatosJson): void {
  asegurarDirectorio();
  writeFileSync(DB_PATH, JSON.stringify(db, null, 2), 'utf-8');
}

export function agregarTelemetria(input: LecturaRobotInput): RegistroTelemetria {
  const db = leerDb();
  const registro = crearRegistroDesdeInput({
    ...input,
    posicion: input.posicion ?? db.ultima_posicion,
  });

  db.telemetria.unshift(registro);
  if (db.telemetria.length > MAX_TELEMETRIA) {
    db.telemetria = db.telemetria.slice(0, MAX_TELEMETRIA);
  }
  db.ultima_posicion = registro.posicion;
  guardarDb(db);
  return registro;
}

export function actualizarPosicionPorPasos(comando: ComandoRuta): void {
  const db = leerDb();
  let { x, y, angulo } = db.ultima_posicion;

  for (const paso of comando.pasos) {
    switch (paso.direccion) {
      case 'adelante':
        x += Math.cos((angulo * Math.PI) / 180) * paso.metros;
        y += Math.sin((angulo * Math.PI) / 180) * paso.metros;
        break;
      case 'atras':
        x -= Math.cos((angulo * Math.PI) / 180) * paso.metros;
        y -= Math.sin((angulo * Math.PI) / 180) * paso.metros;
        break;
      case 'derecha':
        angulo = (angulo - 90 + 360) % 360;
        x += Math.cos((angulo * Math.PI) / 180) * paso.metros;
        y += Math.sin((angulo * Math.PI) / 180) * paso.metros;
        break;
      case 'izquierda':
        angulo = (angulo + 90) % 360;
        x += Math.cos((angulo * Math.PI) / 180) * paso.metros;
        y += Math.sin((angulo * Math.PI) / 180) * paso.metros;
        break;
    }
  }

  db.ultima_posicion = {
    x: Number(x.toFixed(2)),
    y: Number(y.toFixed(2)),
    angulo,
  };
  db.comandos.unshift(comando);
  if (db.comandos.length > MAX_COMANDOS) {
    db.comandos = db.comandos.slice(0, MAX_COMANDOS);
  }
  guardarDb(db);
}
