import 'package:flutter/material.dart';

import '../../logica/mapa_zona.dart';
import '../../servicios/cliente_carro.dart';
import '../../widgets/mapa_calor_zona.dart';
import 'telemetria_actual.dart';

/// Pestaña 1 (Mapa): telemetría en vivo, mapa de calor interactivo y resumen de riesgo.
class PestanaMapa extends StatelessWidget {
  const PestanaMapa({
    super.key,
    required this.mapa,
    required this.estado,
    required this.errorCarro,
    required this.capa,
    required this.celdaSeleccionada,
    required this.trayectoriaCm,
    required this.alNuevoRecorrido,
    required this.alCambiarCapa,
    required this.alTocarCelda,
    required this.tarjetaRiesgo,
  });

  final MapaZona mapa;
  final EstadoCarro? estado;
  final String? errorCarro;
  final CapaMapa capa;
  final (int col, int fila)? celdaSeleccionada;
  final List<(double x, double y)> trayectoriaCm;
  final VoidCallback alNuevoRecorrido;
  final ValueChanged<CapaMapa> alCambiarCapa;
  final void Function(int col, int fila) alTocarCelda;
  final Widget tarjetaRiesgo;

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
          MapaCalorZona(
            mapa: mapa,
            capa: capa,
            celdaSeleccionada: celdaSeleccionada,
            posicionCarroCm: estado != null ? (estado!.x, estado!.y) : null,
            rumboCarro: estado?.rumbo ?? 0,
            trayectoriaCm: trayectoriaCm,
            alNuevoRecorrido: alNuevoRecorrido,
            alCambiarCapa: alCambiarCapa,
            alTocarCelda: alTocarCelda,
          ),
          const SizedBox(height: 12),
          tarjetaRiesgo,
        ],
      ),
    );
  }
}
