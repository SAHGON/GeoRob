import { crearServidorSimulado } from './servidor.ts';
import { SimuladorCarro } from './simulador.ts';

const puerto = Number.parseInt(process.env.MOCK_PORT ?? '8080', 10);
const simulador = new SimuladorCarro();
const servidor = crearServidorSimulado(simulador);

let temporizador: NodeJS.Timeout | undefined;

function programarAuto(): void {
  if (temporizador) clearTimeout(temporizador);
  temporizador = setTimeout(() => {
    simulador.avanzarAuto();
    programarAuto();
  }, simulador.obtenerConfig().tramoMs);
}

servidor.listen(puerto, '0.0.0.0', () => {
  console.log(
    `[ROMEX mock-server] Escuchando en http://0.0.0.0:${puerto} (boot_id=${simulador.bootId})`,
  );
  programarAuto();
});

process.on('SIGINT', () => {
  if (temporizador) clearTimeout(temporizador);
  servidor.close(() => process.exit(0));
});
