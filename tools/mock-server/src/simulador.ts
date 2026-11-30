import { randomBytes } from 'node:crypto';

export type ModoCarro = 'auto' | 'manual' | 'parado';
export type ComandoCarro = 'adelante' | 'atras' | 'izq' | 'der' | 'parar';

export interface LecturaSimulada {
  id: number;
  ts: number;
  x: number;
  y: number;
  humedad: number;
  temp: number;
}

export interface EstadoSimulado {
  ts: number;
  boot_id: string;
  modo: ModoCarro;
  pos: { x: number; y: number };
  rumbo: number;
  humedad: number;
  temp: number;
  distancia: number;
  obstaculo: boolean;
}

export interface ConfigCarro {
  vel: number;
  distStop: number;
  tramoMs: number;
}

const MAX_BUFFER = 500;
const ANCHO_CM = 400;
const LARGO_CM = 300;
const PASO_CM = 45;

function clamp(v: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, v));
}

function redondear1(v: number): number {
  return Math.round(v * 10) / 10;
}

/**
 * Simulador en memoria del carro ESP32 según el contrato de Claude.md.
 */
export class SimuladorCarro {
  readonly bootId: string;
  private readonly inicioMs: number;
  private modo: ModoCarro = 'auto';
  private x = 25;
  private y = 25;
  private rumbo = 90; // 0=norte(-y), 90=este(+x), 180=sur(+y), 270=oeste(-x)
  private dirVertical: 1 | -1 = 1; // 1=bajando, -1=subiendo (sin teletransportarse)
  private distancia = 85;
  private obstaculo = false;
  private ultimoId = 0;
  private readonly lecturas: LecturaSimulada[] = [];
  private config: ConfigCarro = { vel: 55, distStop: 18, tramoMs: 3000 };

  constructor(bootId?: string) {
    this.bootId = bootId ?? randomBytes(4).toString('hex');
    this.inicioMs = Date.now();
    this.registrarLectura();
  }

  private tsActual(): number {
    return Date.now() - this.inicioMs;
  }

  /** Microclima sintético: izquierda cálida/seca, centro óptimo, derecha húmeda. */
  private leerSensores(): { humedad: number; temp: number } {
    const nx = clamp(this.x / ANCHO_CM, 0, 1);
    const ny = clamp(this.y / LARGO_CM, 0, 1);
    const ruidoH = ((this.ultimoId % 5) - 2) * 0.8;
    const ruidoT = ((this.ultimoId % 3) - 1) * 0.3;
    const humedad = redondear1(clamp(34 + nx * 50 + ny * 6 + ruidoH, 15, 95));
    const temp = redondear1(clamp(30.5 - nx * 10.5 + (0.5 - ny) * 2.5 + ruidoT, 12, 38));
    return { humedad, temp };
  }

  private registrarLectura(): void {
    this.ultimoId += 1;
    const { humedad, temp } = this.leerSensores();
    this.lecturas.push({
      id: this.ultimoId,
      ts: this.tsActual(),
      x: redondear1(this.x),
      y: redondear1(this.y),
      humedad,
      temp,
    });
    if (this.lecturas.length > MAX_BUFFER) {
      this.lecturas.shift();
    }
  }

  /** Avanza un paso automático (llamado periódicamente en modo auto). */
  avanzarAuto(): void {
    if (this.modo !== 'auto') return;

    const dirX = this.rumbo === 90 ? 1 : this.rumbo === 270 ? -1 : 0;
    const dirY = this.rumbo === 180 ? 1 : this.rumbo === 0 ? -1 : 0;

    let nx = this.x + dirX * PASO_CM;
    let ny = this.y + dirY * PASO_CM;

    // Si llega al borde de la parcela, cambia de fila suavemente e invierte sentido horizontal
    if (nx >= ANCHO_CM - 20 || nx <= 20) {
      nx = clamp(nx, 20, ANCHO_CM - 20);
      ny = this.y + this.dirVertical * PASO_CM;
      if (ny >= LARGO_CM - 20) {
        ny = LARGO_CM - 25;
        this.dirVertical = -1;
      } else if (ny <= 20) {
        ny = 25;
        this.dirVertical = 1;
      }
      this.rumbo = this.rumbo === 90 ? 270 : 90;
      this.distancia = this.config.distStop - 3;
      this.obstaculo = true;
    } else {
      this.distancia = redondear1(45 + ((this.ultimoId * 13) % 70));
      this.obstaculo = this.distancia < this.config.distStop;
    }

    this.x = clamp(nx, 10, ANCHO_CM - 10);
    this.y = clamp(ny, 10, LARGO_CM - 10);
    this.registrarLectura();
  }

  estado(): EstadoSimulado {
    const { humedad, temp } = this.leerSensores();
    return {
      ts: this.tsActual(),
      boot_id: this.bootId,
      modo: this.modo,
      pos: { x: redondear1(this.x), y: redondear1(this.y) },
      rumbo: this.rumbo,
      humedad,
      temp,
      distancia: this.distancia,
      obstaculo: this.obstaculo,
    };
  }

  lecturasDesde(desde: number): LecturaSimulada[] {
    return this.lecturas.filter((l) => l.id > desde);
  }

  aplicarComando(cmd: ComandoCarro): void {
    if (cmd === 'parar') {
      this.modo = 'parado';
      return;
    }
    this.modo = 'manual';
    switch (cmd) {
      case 'adelante':
        this.y = clamp(this.y - PASO_CM, 10, LARGO_CM - 10);
        this.rumbo = 0;
        break;
      case 'atras':
        this.y = clamp(this.y + PASO_CM, 10, LARGO_CM - 10);
        this.rumbo = 180;
        break;
      case 'izq':
        this.x = clamp(this.x - PASO_CM, 10, ANCHO_CM - 10);
        this.rumbo = 270;
        break;
      case 'der':
        this.x = clamp(this.x + PASO_CM, 10, ANCHO_CM - 10);
        this.rumbo = 90;
        break;
    }
    this.distancia = 68;
    this.obstaculo = false;
  }

  cambiarModo(modo: 'auto' | 'manual'): void {
    this.modo = modo;
  }

  actualizarConfig(parcial: Partial<ConfigCarro>): ConfigCarro {
    if (typeof parcial.vel === 'number') {
      this.config.vel = clamp(Math.round(parcial.vel), 20, 100);
    }
    if (typeof parcial.distStop === 'number') {
      this.config.distStop = clamp(Math.round(parcial.distStop), 5, 100);
    }
    if (typeof parcial.tramoMs === 'number') {
      this.config.tramoMs = clamp(Math.round(parcial.tramoMs), 500, 15000);
    }
    return { ...this.config };
  }

  obtenerConfig(): ConfigCarro {
    return { ...this.config };
  }
}
