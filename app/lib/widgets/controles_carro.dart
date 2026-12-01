import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logica/mapa_zona.dart';
import '../servicios/ajustes.dart';

/// Controles manuales, mini-mapa en vivo de la posición del robot y selector Auto/Manual.
class ControlesCarro extends StatelessWidget {
  const ControlesCarro({
    super.key,
    required this.habilitado,
    required this.modoActual,
    required this.alCambiarModo,
    required this.alEnviarComando,
    this.obstaculoDetectado = false,
    this.distanciaCm,
    this.zona,
    this.posicionCarroCm,
    this.rumboCarro = 0,
    this.trayectoriaCm = const [],
    this.esSimulado = false,
  });

  final bool habilitado;
  final String modoActual;
  final ValueChanged<String> alCambiarModo;
  final ValueChanged<String> alEnviarComando;
  final bool obstaculoDetectado;
  final double? distanciaCm;
  final ConfigZona? zona;
  final (double x, double y)? posicionCarroCm;
  final int rumboCarro;
  final List<(double x, double y)> trayectoriaCm;
  final bool esSimulado;

  void _enviar(String cmd) {
    if (cmd == 'parar') {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    alEnviarComando(cmd);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final esAuto = modoActual == 'auto';
    final alerta = obstaculoDetectado || (distanciaCm != null && distanciaCm! < 25);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (zona != null) ...[
          _MiniMapaCarro(
            zona: zona!,
            posicionCm: posicionCarroCm,
            rumbo: rumboCarro,
            trayectoriaCm: trayectoriaCm,
            activo: habilitado,
            esSimulado: esSimulado,
          ),
          const SizedBox(height: 12),
        ],
        Card(
          color: esquema.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.gamepad_rounded, color: esquema.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Controles del carro',
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (alerta) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: esquema.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: esquema.error.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: esquema.onErrorContainer,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            distanciaCm != null
                                ? '¡Obstáculo cercano (${distanciaCm!.toStringAsFixed(0)} cm)! Detener o esquivar.'
                                : '¡Obstáculo detectado! Detener o esquivar.',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: esquema.onErrorContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (habilitado && modoActual == 'parado' && !alerta) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: esquema.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lock_open_rounded, size: 16, color: esquema.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Carro en espera. Toca Automático o la cruceta para autorizar movimiento.',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: esquema.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'auto',
                      icon: Icon(Icons.auto_mode_rounded, size: 18),
                      label: Text('Automático'),
                    ),
                    ButtonSegment(
                      value: 'manual',
                      icon: Icon(Icons.touch_app_rounded, size: 18),
                      label: Text('Manual'),
                    ),
                  ],
                  selected: {esAuto ? 'auto' : 'manual'},
                  onSelectionChanged: habilitado
                      ? (s) {
                          HapticFeedback.selectionClick();
                          alCambiarModo(s.first);
                        }
                      : null,
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: esquema.surfaceContainerHighest.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: esquema.outlineVariant.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _BotonDireccion(
                          tooltip: 'Adelante',
                          icono: Icons.keyboard_arrow_up_rounded,
                          habilitado: habilitado,
                          alMantener: () => alEnviarComando('adelante'),
                          alSoltar: () => alEnviarComando('parar'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _BotonDireccion(
                              tooltip: 'Izquierda',
                              icono: Icons.keyboard_arrow_left_rounded,
                              habilitado: habilitado,
                              alMantener: () => alEnviarComando('izq'),
                              alSoltar: () => alEnviarComando('parar'),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 60,
                              height: 60,
                              child: FilledButton(
                                onPressed: habilitado ? () => _enviar('parar') : null,
                                style: FilledButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: esquema.error,
                                  foregroundColor: esquema.onError,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: const Tooltip(
                                  message: 'Parar',
                                  child: Icon(Icons.stop_rounded, size: 30),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _BotonDireccion(
                              tooltip: 'Derecha',
                              icono: Icons.keyboard_arrow_right_rounded,
                              habilitado: habilitado,
                              alMantener: () => alEnviarComando('der'),
                              alSoltar: () => alEnviarComando('parar'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _BotonDireccion(
                          tooltip: 'Atrás',
                          icono: Icons.keyboard_arrow_down_rounded,
                          habilitado: habilitado,
                          alMantener: () => alEnviarComando('atras'),
                          alSoltar: () => alEnviarComando('parar'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Mantén presionada una flecha para moverte; suelta para detener.',
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniMapaCarro extends StatelessWidget {
  const _MiniMapaCarro({
    required this.zona,
    required this.posicionCm,
    required this.rumbo,
    required this.trayectoriaCm,
    required this.activo,
    required this.esSimulado,
  });

  final ConfigZona zona;
  final (double x, double y)? posicionCm;
  final int rumbo;
  final List<(double x, double y)> trayectoriaCm;
  final bool activo;
  final bool esSimulado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final anchoCm = zona.anchoM * 100;
    final largoCm = zona.largoM * 100;
    final proporcion = (zona.anchoM / zona.largoM).clamp(0.7, 2.4);

    final posNorm = posicionCm != null && anchoCm > 0 && largoCm > 0
        ? Offset(
            (posicionCm!.$1 / anchoCm).clamp(0.04, 0.96),
            (posicionCm!.$2 / largoCm).clamp(0.06, 0.94),
          )
        : null;
    final celdaActual = posicionCm != null
        ? MapaZona.posicionACelda(zona, posicionCm!.$1, posicionCm!.$2)
        : null;

    final etiquetaOrigen = !activo
        ? 'Sin señal'
        : esSimulado
        ? 'Simulado'
        : 'En vivo';
    final colorOrigen = !activo
        ? esquema.onSurfaceVariant
        : esSimulado
        ? esquema.tertiary
        : const Color(0xFF2E7D32);

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.my_location_rounded, color: esquema.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Posición estimada',
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: colorOrigen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    etiquetaOrigen,
                    style: tema.textTheme.labelSmall?.copyWith(
                      color: colorOrigen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 165),
                child: AspectRatio(
                  aspectRatio: proporcion,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            esquema.primaryContainer.withValues(alpha: 0.35),
                            esquema.surfaceContainerHighest.withValues(alpha: 0.7),
                          ],
                        ),
                        border: Border.all(color: esquema.outlineVariant),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          return Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _PintorRadarControl(
                                    columnas: zona.columnas,
                                    filas: zona.filas,
                                    puntosCm: trayectoriaCm,
                                    anchoCm: anchoCm,
                                    largoCm: largoCm,
                                    saltoMaxCm:
                                        math.max(zona.celdaAnchoCm, zona.celdaLargoCm) * 2.2,
                                    lineaGrid: esquema.outlineVariant.withValues(alpha: 0.55),
                                    lineaRuta: esquema.primary.withValues(alpha: 0.65),
                                  ),
                                ),
                              ),
                              if (posNorm != null)
                                AnimatedPositioned(
                                  duration: const Duration(milliseconds: 380),
                                  curve: Curves.easeOutCubic,
                                  left: posNorm.dx * w - 18,
                                  top: posNorm.dy * h - 18,
                                  child: SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: esquema.primary.withValues(alpha: 0.18),
                                          ),
                                        ),
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: esquema.primary,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: esquema.surface, width: 2),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.25),
                                                blurRadius: 5,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: AnimatedRotation(
                                            turns: rumbo / 360,
                                            duration: const Duration(milliseconds: 280),
                                            curve: Curves.easeOutCubic,
                                            child: Icon(
                                              Icons.navigation_rounded,
                                              size: 13,
                                              color: esquema.onPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              else
                                Center(
                                  child: Text(
                                    'Conecta el carro o activa Demo',
                                    style: tema.textTheme.bodySmall?.copyWith(
                                      color: esquema.onSurfaceVariant,
                                    ),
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
            const SizedBox(height: 8),
            Text(
              posicionCm != null && celdaActual != null
                  ? 'Celda (${celdaActual.$1 + 1}, ${celdaActual.$2 + 1}) · '
                      'X: ${posicionCm!.$1.round()} cm · Y: ${posicionCm!.$2.round()} cm · $rumbo°'
                  : 'Zona ${zona.anchoM.toStringAsFixed(0)} × ${zona.largoM.toStringAsFixed(0)} m (${zona.columnas}×${zona.filas})',
              style: tema.textTheme.bodySmall?.copyWith(
                color: esquema.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PintorRadarControl extends CustomPainter {
  const _PintorRadarControl({
    required this.columnas,
    required this.filas,
    required this.puntosCm,
    required this.anchoCm,
    required this.largoCm,
    required this.saltoMaxCm,
    required this.lineaGrid,
    required this.lineaRuta,
  });

  final int columnas;
  final int filas;
  final List<(double x, double y)> puntosCm;
  final double anchoCm;
  final double largoCm;
  final double saltoMaxCm;
  final Color lineaGrid;
  final Color lineaRuta;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = lineaGrid
      ..strokeWidth = 0.8;

    for (var c = 1; c < columnas; c++) {
      final x = size.width * c / columnas;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var f = 1; f < filas; f++) {
      final y = size.height * f / filas;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (puntosCm.length < 2 || anchoCm <= 0 || largoCm <= 0) return;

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

    const maxRecientes = 20;
    final recientes = limpios.length > maxRecientes
        ? limpios.sublist(limpios.length - maxRecientes)
        : limpios;

    Offset aPantalla((double x, double y) p) => Offset(
      (p.$1 / anchoCm).clamp(0.04, 0.96) * size.width,
      (p.$2 / largoCm).clamp(0.06, 0.94) * size.height,
    );

    final path = Path();
    var iniciado = false;
    for (var i = 0; i < recientes.length; i++) {
      final pt = aPantalla(recientes[i]);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
        iniciado = true;
      } else {
        final prev = recientes[i - 1];
        final cur = recientes[i];
        final d = math.sqrt(math.pow(cur.$1 - prev.$1, 2) + math.pow(cur.$2 - prev.$2, 2));
        if (d > saltoMaxCm) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
    }

    if (iniciado) {
      canvas.drawPath(
        path,
        Paint()
          ..color = lineaRuta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorRadarControl old) =>
      old.columnas != columnas ||
      old.filas != filas ||
      old.puntosCm.length != puntosCm.length ||
      (puntosCm.isNotEmpty &&
          old.puntosCm.isNotEmpty &&
          old.puntosCm.last != puntosCm.last);
}

/// Botón direccional de tipo "mantener presionado": envía el comando al presionar,
/// lo renueva cada 400 ms mientras se mantiene y envía `parar` al soltar.
class _BotonDireccion extends StatefulWidget {
  const _BotonDireccion({
    required this.tooltip,
    required this.icono,
    required this.habilitado,
    required this.alMantener,
    required this.alSoltar,
  });

  final String tooltip;
  final IconData icono;
  final bool habilitado;
  final VoidCallback alMantener;
  final VoidCallback alSoltar;

  @override
  State<_BotonDireccion> createState() => _BotonDireccionState();
}

class _BotonDireccionState extends State<_BotonDireccion> {
  bool _presionado = false;
  Timer? _pulso;

  void _iniciar() {
    if (!widget.habilitado || _presionado) return;
    HapticFeedback.lightImpact();
    setState(() => _presionado = true);
    widget.alMantener();
    _pulso = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted && _presionado && widget.habilitado) {
        widget.alMantener();
      }
    });
  }

  void _detener() {
    if (!_presionado) return;
    _pulso?.cancel();
    _pulso = null;
    if (mounted) setState(() => _presionado = false);
    if (widget.habilitado) widget.alSoltar();
  }

  @override
  void dispose() {
    _pulso?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final fondo = !widget.habilitado
        ? esquema.onSurface.withValues(alpha: 0.12)
        : _presionado
        ? esquema.primary
        : esquema.secondaryContainer;
    final colorIcono = !widget.habilitado
        ? esquema.onSurface.withValues(alpha: 0.38)
        : _presionado
        ? esquema.onPrimary
        : esquema.onSecondaryContainer;

    return Listener(
      onPointerDown: (_) => _iniciar(),
      onPointerUp: (_) => _detener(),
      onPointerCancel: (_) => _detener(),
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedScale(
          scale: _presionado ? 0.93 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: fondo,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(widget.icono, size: 32, color: colorIcono),
          ),
        ),
      ),
    );
  }
}
