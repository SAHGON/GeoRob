import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logica/mapa_zona.dart';
import '../logica/riesgo_plaga.dart';

enum CapaMapa {
  humedad('Humedad', Icons.water_drop_rounded),
  temperatura('Temp.', Icons.thermostat_rounded),
  riesgo('Plagas', Icons.bug_report_rounded);

  const CapaMapa(this.etiqueta, this.icono);
  final String etiqueta;
  final IconData icono;
}

/// Mapa interactivo de cuadrícula con capas de humedad, temperatura y riesgo de plaga.
class MapaCalorZona extends StatelessWidget {
  const MapaCalorZona({
    super.key,
    required this.mapa,
    required this.capa,
    required this.alCambiarCapa,
    required this.alTocarCelda,
    this.celdaSeleccionada,
    this.posicionCarroCm,
    this.rumboCarro = 0,
  });

  final MapaZona mapa;
  final CapaMapa capa;
  final ValueChanged<CapaMapa> alCambiarCapa;
  final void Function(int col, int fila) alTocarCelda;
  final (int col, int fila)? celdaSeleccionada;
  final (double x, double y)? posicionCarroCm;
  final int rumboCarro;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final zona = mapa.zona;
    final proporcion = (zona.anchoM / zona.largoM).clamp(0.45, 2.4);
    final carroCelda = posicionCarroCm != null
        ? MapaZona.posicionACelda(zona, posicionCarroCm!.$1, posicionCarroCm!.$2)
        : null;
    final mostrarTextoEnCelda = zona.columnas <= 10 && zona.filas <= 8;

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.map_rounded, color: esquema.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mapa de la zona',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${mapa.totalLecturas} lecturas',
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: esquema.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<CapaMapa>(
              showSelectedIcon: false,
              segments: [
                for (final c in CapaMapa.values)
                  ButtonSegment(
                    value: c,
                    icon: Icon(c.icono, size: 16),
                    label: Text(c.etiqueta, overflow: TextOverflow.ellipsis),
                  ),
              ],
              selected: {capa},
              onSelectionChanged: (s) => alCambiarCapa(s.first),
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: AspectRatio(
                  aspectRatio: proporcion,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: esquema.outlineVariant),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          for (var f = 0; f < zona.filas; f++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < zona.columnas; c++)
                                    Expanded(
                                      child: _CeldaWidget(
                                        celda: mapa.celda(c, f),
                                        capa: capa,
                                        seleccionada:
                                            celdaSeleccionada?.$1 == c &&
                                            celdaSeleccionada?.$2 == f,
                                        tieneCarro:
                                            carroCelda?.$1 == c && carroCelda?.$2 == f,
                                        rumboCarro: rumboCarro,
                                        mostrarTexto: mostrarTextoEnCelda,
                                        alTocar: () => alTocarCelda(c, f),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _LeyendaMapa(capa: capa),
            const SizedBox(height: 6),
            Text(
              'Toca una celda para ver su promedio y riesgo de plaga.',
              style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _CeldaWidget extends StatelessWidget {
  const _CeldaWidget({
    required this.celda,
    required this.capa,
    required this.seleccionada,
    required this.tieneCarro,
    required this.rumboCarro,
    required this.mostrarTexto,
    required this.alTocar,
  });

  final CeldaMapa celda;
  final CapaMapa capa;
  final bool seleccionada;
  final bool tieneCarro;
  final int rumboCarro;
  final bool mostrarTexto;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final fondo = _colorCelda(celda, capa, esquema.surfaceContainerHighest);
    final textoColor = celda.tieneDatos
        ? (ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
              ? Colors.white
              : Colors.black87)
        : esquema.onSurfaceVariant;

    return Material(
      color: fondo,
      child: InkWell(
        key: ValueKey('celda-${celda.columna}-${celda.fila}'),
        onTap: alTocar,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: seleccionada
                  ? esquema.onSurface
                  : esquema.surface.withValues(alpha: 0.45),
              width: seleccionada ? 2.4 : 0.7,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (mostrarTexto && celda.tieneDatos && !tieneCarro)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text(
                      _etiquetaCelda(celda, capa),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: textoColor,
                      ),
                    ),
                  ),
                ),
              if (tieneCarro)
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: esquema.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: esquema.primary, width: 2),
                  ),
                  child: Transform.rotate(
                    angle: (rumboCarro - 90) * math.pi / 180,
                    child: Icon(Icons.navigation_rounded, size: 12, color: esquema.primary),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _etiquetaCelda(CeldaMapa c, CapaMapa capa) => switch (capa) {
  CapaMapa.humedad => c.promedioHumedad != null ? '${c.promedioHumedad!.round()}%' : '',
  CapaMapa.temperatura => c.promedioTemp != null ? '${c.promedioTemp!.round()}°' : '',
  CapaMapa.riesgo => c.riesgo != null ? '${c.riesgo!.probabilidadGeneral}%' : '',
};

Color _colorCelda(CeldaMapa c, CapaMapa capa, Color vacia) {
  if (!c.tieneDatos) return vacia;
  return switch (capa) {
    CapaMapa.humedad => _colorHumedad(c.promedioHumedad, vacia),
    CapaMapa.temperatura => _colorTemperatura(c.promedioTemp, vacia),
    CapaMapa.riesgo => _colorRiesgo(c.riesgo?.nivelRiesgo, vacia),
  };
}

/// Escala de humedad: seco (ocre) → equilibrado (verde suave) → húmedo (azul).
Color _colorHumedad(double? h, Color vacia) {
  if (h == null) return vacia;
  final t = (h.clamp(15, 95) - 15) / 80;
  const ocre = Color(0xFFD9822B);
  const medio = Color(0xFF66BB6A);
  const azul = Color(0xFF1976D2);
  if (t < 0.5) return Color.lerp(ocre, medio, t * 2)!;
  return Color.lerp(medio, azul, (t - 0.5) * 2)!;
}

/// Escala de temperatura: frío (azul) → óptimo (verde) → cálido (rojo/naranja).
Color _colorTemperatura(double? temp, Color vacia) {
  if (temp == null) return vacia;
  final t = (temp.clamp(10, 38) - 10) / 28;
  const frio = Color(0xFF1E88E5);
  const optimo = Color(0xFF43A047);
  const calor = Color(0xFFE53935);
  if (t < 0.45) return Color.lerp(frio, optimo, t / 0.45)!;
  return Color.lerp(optimo, calor, (t - 0.45) / 0.55)!;
}

Color _colorRiesgo(NivelRiesgo? nivel, Color vacia) => switch (nivel) {
  NivelRiesgo.bajo => const Color(0xFF43A047),
  NivelRiesgo.moderado => const Color(0xFFFBC02D),
  NivelRiesgo.alto => const Color(0xFFFB8C00),
  NivelRiesgo.critico => const Color(0xFFE53935),
  null => vacia,
};

class _LeyendaMapa extends StatelessWidget {
  const _LeyendaMapa({required this.capa});

  final CapaMapa capa;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (izq, der, colores) = switch (capa) {
      CapaMapa.humedad => (
        'Seco (15 %)',
        'Húmedo (95 %)',
        const [Color(0xFFD9822B), Color(0xFF66BB6A), Color(0xFF1976D2)],
      ),
      CapaMapa.temperatura => (
        'Frío (10 °C)',
        'Cálido (38 °C)',
        const [Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFE53935)],
      ),
      CapaMapa.riesgo => (
        'Bajo',
        'Crítico',
        const [Color(0xFF43A047), Color(0xFFFBC02D), Color(0xFFFB8C00), Color(0xFFE53935)],
      ),
    };
    return Column(
      children: [
        Container(
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(colors: colores),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(izq, style: tema.textTheme.labelSmall, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                der,
                style: tema.textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
