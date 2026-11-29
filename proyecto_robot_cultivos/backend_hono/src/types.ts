export type OrigenLectura = 'robot_wifi' | 'robot_bluetooth' | 'simulacion';

export type DireccionMovimiento = 'adelante' | 'atras' | 'derecha' | 'izquierda';

export type NivelRiesgo = 'BAJO' | 'MODERADO' | 'ALTO' | 'CRÍTICO';

export interface PosicionRobot {
  x: number;
  y: number;
  angulo: number;
}

export interface LecturaRobotInput {
  humedad: number;
  temperatura: number;
  sensor_proximidad: number;
  camara: string;
  zona?: string;
  origen?: OrigenLectura;
  bateria?: number;
  posicion?: PosicionRobot;
}

export interface PlagaDetalle {
  nombre: string;
  categoria: 'Insecto' | 'Hongo / Bacteria' | 'Molusco / Raíz' | 'Estrés Vegetal';
  probabilidad: number;
  motivo: string;
}

export interface AnalisisPlaga {
  nivel_riesgo: NivelRiesgo;
  probabilidad_general: number;
  condicion_climatica: string;
  alerta_proximidad: boolean;
  mensaje_proximidad: string;
  plagas_probables: PlagaDetalle[];
  recomendaciones: string[];
}

export interface RegistroTelemetria {
  id: string;
  timestamp: string;
  zona: string;
  origen: OrigenLectura;
  humedad: number;
  temperatura: number;
  sensor_proximidad: number;
  camara: string;
  bateria: number;
  posicion: PosicionRobot;
  analisis: AnalisisPlaga;
}

export interface EscenarioSimulado {
  id: string;
  nombre: string;
  zona: string;
  humedad: number;
  temperatura: number;
  sensor_proximidad: number;
  bateria: number;
  descripcion: string;
  camara: string;
}

export interface PasoMovimiento {
  direccion: DireccionMovimiento;
  metros: number;
}

export interface ComandoRuta {
  id: string;
  timestamp: string;
  canal: 'bluetooth' | 'wifi' | 'simulacion';
  estado: 'pendiente' | 'en_ejecucion' | 'completado' | 'detenido';
  pasos: PasoMovimiento[];
  distancia_total_m: number;
  comando_serial: string;
}

export interface BaseDatosJson {
  telemetria: RegistroTelemetria[];
  comandos: ComandoRuta[];
  ultima_posicion: PosicionRobot;
}
