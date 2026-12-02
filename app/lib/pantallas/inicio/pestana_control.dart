import 'package:flutter/material.dart';

import '../../servicios/ajustes.dart';
import '../../servicios/cliente_carro.dart';
import '../../widgets/controles_carro.dart';
import '../../widgets/patron_ruta_zona.dart';
import 'telemetria_actual.dart';

/// Pestaña 3 (Control): telemetría, mini-mapa radar en vivo, cruceta de manejo
/// y selector de ruta por patrón sobre los cuadrantes.
class PestanaControl extends StatelessWidget {
  const PestanaControl({
    super.key,
    required this.activo,
    required this.esSimulado,
    required this.zona,
    required this.estado,
    required this.errorCarro,
    required this.trayectoriaCm,
    required this.alCambiarModo,
    required this.alEnviarComando,
    required this.alIniciarRuta,
  });

  final bool activo;
  final bool esSimulado;
  final ConfigZona zona;
  final EstadoCarro? estado;
  final String? errorCarro;
  final List<(double x, double y)> trayectoriaCm;
  final ValueChanged<String> alCambiarModo;
  final ValueChanged<String> alEnviarComando;
  final ValueChanged<List<(int col, int fila)>> alIniciarRuta;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BannerErrorCarro(error: errorCarro),
          TelemetriaActual(estado: estado),
          const SizedBox(height: 12),
          ControlesCarro(
            habilitado: activo,
            modoActual: estado?.modo ?? 'parado',
            obstaculoDetectado: estado?.obstaculo ?? false,
            distanciaCm: estado?.distancia,
            zona: zona,
            posicionCarroCm: estado != null ? (estado!.x, estado!.y) : null,
            rumboCarro: estado?.rumbo ?? 0,
            trayectoriaCm: trayectoriaCm,
            esSimulado: esSimulado,
            alCambiarModo: alCambiarModo,
            alEnviarComando: alEnviarComando,
          ),
          const SizedBox(height: 12),
          PatronRutaZona(
            zona: zona,
            ejecutando: estado?.modo == 'auto',
            alIniciarRuta: alIniciarRuta,
            alDetener: () => alEnviarComando('parar'),
          ),
        ],
      ),
    );
  }
}
