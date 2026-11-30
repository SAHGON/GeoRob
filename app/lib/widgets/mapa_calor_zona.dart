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
/// Incluye transiciones suaves de color, zoom/paneo fluido, trayectoria sin cruces
/// y marcador animado del robot en su posición exacta.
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
    this.trayectoriaCm = const [],
    this.alNuevoRecorrido,
  });

  final MapaZona mapa;
  final CapaMapa capa;
  final ValueChanged<CapaMapa> alCambiarCapa;
  final void Function(int col, int fila) alTocarCelda;
  final (int col, int fila)? celdaSeleccionada;
  final (double x, double y)? posicionCarroCm;
  final int rumboCarro;
  final List<(double x, double y)> trayectoriaCm;
  final VoidCallback? alNuevoRecorrido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final zona = mapa.zona;
    final proporcion = (zona.anchoM / zona.largoM).clamp(0.45, 2.4);
    final mostrarTextoEnCelda = zona.columnas <= 10 && zona.filas <= 8;
    final anchoCm = zona.anchoM * 100;
    final largoCm = zona.largoM * 100;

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
                if (alNuevoRecorrido != null)
                  IconButton(
                    tooltip: 'Nuevo recorrido',
                    visualDensity: VisualDensity.compact,
                    onPressed: alNuevoRecorrido,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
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
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: esquema.outlineVariant),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 3.0,
                        boundaryMargin: const EdgeInsets.all(12),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final w = constraints.maxWidth;
                            final h = constraints.maxHeight;
                            final posNorm = posicionCarroCm != null && anchoCm > 0 && largoCm > 0
                                ? Offset(
                                    (posicionCarroCm!.$1 / anchoCm).clamp(0.03, 0.97),
                                    (posicionCarroCm!.$2 / largoCm).clamp(0.04, 0.96),
                                  )
                                : null;

                            return Stack(
                              children: [
                                Column(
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
                                                  mostrarTexto: mostrarTextoEnCelda,
                                                  alTocar: () => alTocarCelda(c, f),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                if (trayectoriaCm.length >= 2)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        painter: _PintorTrayectoria(
                                          puntosCm: trayectoriaCm,
                                          anchoCm: anchoCm,
                                          largoCm: largoCm,
                                          saltoMaxCm:
                                              math.max(zona.celdaAnchoCm, zona.celdaLargoCm) * 2.2,
                                          color: Colors.white.withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (posNorm != null)
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 420),
                                    curve: Curves.easeOutCubic,
                                    left: posNorm.dx * w - 13,
                                    top: posNorm.dy * h - 13,
                                    child: IgnorePointer(
                                      child: _MarcadorCarro(rumbo: rumboCarro),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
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
              '${zona.anchoM == zona.anchoM.roundToDouble() ? zona.anchoM.toStringAsFixed(0) : zona.anchoM.toStringAsFixed(1)} × '
              '${zona.largoM == zona.largoM.roundToDouble() ? zona.largoM.toStringAsFixed(0) : zona.largoM.toStringAsFixed(1)} m · '
              'Pellizca para hacer zoom o toca una celda.',
              style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MarcadorCarro extends StatelessWidget {
  const _MarcadorCarro({required this.rumbo});

  final int rumbo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: esquema.surface,
        shape: BoxShape.circle,
        border: Border.all(color: esquema.primary, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: AnimatedRotation(
        turns: rumbo / 360,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: Icon(Icons.navigation_rounded, size: 15, color: esquema.primary),
      ),
    );
  }
}

class _CeldaWidget extends StatelessWidget {
  const _CeldaWidget({
    required this.celda,
    required this.capa,
    required this.seleccionada,
    required this.mostrarTexto,
    required this.alTocar,
  });

  final CeldaMapa celda;
  final CapaMapa capa;
  final bool seleccionada;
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

    return InkWell(
      key: ValueKey('celda-${celda.columna}-${celda.fila}'),
      onTap: alTocar,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: fondo,
          border: Border.all(
            color: seleccionada
                ? esquema.onSurface
                : esquema.surface.withValues(alpha: 0.4),
            width: seleccionada ? 2.4 : 0.6,
          ),
        ),
        child: Center(
          child: mostrarTexto && celda.tieneDatos
              ? FittedBox(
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
                )
              : null,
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

/// Dibuja la trayectoria reciente del carro de forma suave (curva cuadrática),
/// evitando puntos duplicados consecutivos y rompiendo saltos bruscos para que
/// nunca se crucen líneas diagonales a través del mapa.
class _PintorTrayectoria extends CustomPainter {
  const _PintorTrayectoria({
    required this.puntosCm,
    required this.anchoCm,
    required this.largoCm,
    required this.saltoMaxCm,
    required this.color,
  });

  final List<(double x, double y)> puntosCm;
  final double anchoCm;
  final double largoCm;
  final double saltoMaxCm;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (puntosCm.length < 2 || anchoCm <= 0 || largoCm <= 0) return;

    // 1. Filtrar puntos consecutivos prácticamente idénticos y limitar al tramo reciente
    // para que la trayectoria nunca se vuelva una maraña de líneas superpuestas.
    final limpios = <(double x, double y)>[];
    for (final p in puntosCm) {
      if (limpios.isEmpty) {
        limpios.add(p);
      } else {
        final prev = limpios.last;
        final dx = p.$1 - prev.$1;
        final dy = p.$2 - prev.$2;
        if (math.sqrt(dx * dx + dy * dy) >= 2.0) limpios.add(p);
      }
    }
    if (limpios.length < 2) return;

    const maxPuntosVisibles = 36;
    final recientes = limpios.length > maxPuntosVisibles
        ? limpios.sublist(limpios.length - maxPuntosVisibles)
        : limpios;

    // 2. Dividir en segmentos continuos (rompe si hay un salto grande o reinicio)
    final segmentos = <List<(double x, double y)>>[];
    var actual = <(double x, double y)>[recientes.first];
    for (var i = 1; i < recientes.length; i++) {
      final prev = recientes[i - 1];
      final cur = recientes[i];
      final dx = cur.$1 - prev.$1;
      final dy = cur.$2 - prev.$2;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist > saltoMaxCm) {
        if (actual.length >= 2) segmentos.add(actual);
        actual = [cur];
      } else {
        actual.add(cur);
      }
    }
    if (actual.length >= 2) segmentos.add(actual);

    Offset aPantalla((double x, double y) p) => Offset(
      (p.$1 / anchoCm).clamp(0.03, 0.97) * size.width,
      (p.$2 / largoCm).clamp(0.04, 0.96) * size.height,
    );

    final sombra = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final trazo = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final seg in segmentos) {
      final pts = seg.map(aPantalla).toList();
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      if (pts.length == 2) {
        path.lineTo(pts[1].dx, pts[1].dy);
      } else {
        for (var i = 1; i < pts.length - 1; i++) {
          final medio = Offset(
            (pts[i].dx + pts[i + 1].dx) / 2,
            (pts[i].dy + pts[i + 1].dy) / 2,
          );
          path.quadraticBezierTo(pts[i].dx, pts[i].dy, medio.dx, medio.dy);
        }
        path.lineTo(pts.last.dx, pts.last.dy);
      }
      canvas.drawPath(path, sombra);
      canvas.drawPath(path, trazo);
    }

    // Punto de inicio del último segmento continuo
    if (segmentos.isNotEmpty) {
      final inicio = aPantalla(segmentos.last.first);
      canvas.drawCircle(inicio, 3.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_PintorTrayectoria old) =>
      old.puntosCm.length != puntosCm.length ||
      (puntosCm.isNotEmpty &&
          old.puntosCm.isNotEmpty &&
          old.puntosCm.last != puntosCm.last) ||
      old.anchoCm != anchoCm ||
      old.largoCm != largoCm;
}
