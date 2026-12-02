import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servicios/ajustes.dart';

/// Selector interactivo tipo "patrón de contraseña" sobre los cuadrantes de la zona.
/// El usuario arrastra el dedo o toca cuadrantes adyacentes para trazar la ruta y luego
/// pulsa "Iniciar ruta" para que el carro la recorra paso a paso.
class PatronRutaZona extends StatefulWidget {
  const PatronRutaZona({
    super.key,
    required this.zona,
    required this.ejecutando,
    required this.alIniciarRuta,
    required this.alDetener,
  });

  final ConfigZona zona;
  final bool ejecutando;
  final ValueChanged<List<(int col, int fila)>> alIniciarRuta;
  final VoidCallback alDetener;

  @override
  State<PatronRutaZona> createState() => _PatronRutaZonaState();
}

class _PatronRutaZonaState extends State<PatronRutaZona> {
  final List<(int col, int fila)> _ruta = [];
  Offset? _dedoActual;

  @override
  void didUpdateWidget(covariant PatronRutaZona oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zona.columnas != widget.zona.columnas ||
        oldWidget.zona.filas != widget.zona.filas) {
      _ruta.clear();
    }
  }

  (int col, int fila)? _celdaEn(Offset local, Size size) {
    if (local.dx < 0 || local.dy < 0 || local.dx >= size.width || local.dy >= size.height) {
      return null;
    }
    final col = (local.dx / size.width * widget.zona.columnas)
        .floor()
        .clamp(0, widget.zona.columnas - 1);
    final fila = (local.dy / size.height * widget.zona.filas)
        .floor()
        .clamp(0, widget.zona.filas - 1);
    return (col, fila);
  }

  void _procesarToque(Offset local, Size size, {required bool esArrastre}) {
    final celda = _celdaEn(local, size);
    setState(() => _dedoActual = esArrastre ? local : null);
    if (celda == null) return;

    if (_ruta.isEmpty) {
      HapticFeedback.selectionClick();
      setState(() => _ruta.add(celda));
      return;
    }

    final ultima = _ruta.last;
    if (celda == ultima) return;

    // Retroceder 1 paso si el dedo vuelve al cuadrante anterior
    if (_ruta.length >= 2 && _ruta[_ruta.length - 2] == celda) {
      HapticFeedback.selectionClick();
      setState(() => _ruta.removeLast());
      return;
    }

    // Avanzar ortogonalmente paso a paso hacia el cuadrante tocado
    var (c, f) = ultima;
    final (destC, destF) = celda;
    var agregado = false;
    while (c != destC || f != destF) {
      final dc = destC - c;
      final df = destF - f;
      if (dc.abs() >= df.abs()) {
        c += dc > 0 ? 1 : -1;
      } else {
        f += df > 0 ? 1 : -1;
      }
      final siguiente = (c, f);
      if (_ruta.contains(siguiente)) break;
      _ruta.add(siguiente);
      agregado = true;
    }
    if (agregado) {
      HapticFeedback.selectionClick();
      setState(() {});
    }
  }

  void _llenarZigzag() {
    HapticFeedback.selectionClick();
    final z = widget.zona;
    final lista = <(int, int)>[];
    for (var c = 0; c < z.columnas; c++) {
      final baja = c.isEven;
      for (var i = 0; i < z.filas; i++) {
        final f = baja ? i : (z.filas - 1 - i);
        lista.add((c, f));
      }
    }
    setState(() {
      _ruta
        ..clear()
        ..addAll(lista);
    });
  }

  void _limpiar() {
    HapticFeedback.selectionClick();
    setState(() {
      _ruta.clear();
      _dedoActual = null;
    });
  }

  String _resumenRuta() {
    if (_ruta.isEmpty) {
      return 'Arrastra el dedo o toca cuadrantes para trazar el patrón.';
    }
    final pasos = _ruta.take(6).map((p) => '(${p.$1 + 1},${p.$2 + 1})').join(' → ');
    final extra = _ruta.length > 6 ? ' … (+${_ruta.length - 6})' : '';
    return '${_ruta.length} cuadrantes: $pasos$extra';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final z = widget.zona;
    final proporcion = (z.anchoM / z.largoM).clamp(0.85, 1.9);

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.gesture_rounded, color: esquema.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ruta por patrón',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_ruta.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2E7D32).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_ruta.length} pasos',
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: const Color(0xFF2E7D32),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _resumenRuta(),
              style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: AspectRatio(
                  aspectRatio: proporcion,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(constraints.maxWidth, constraints.maxHeight);
                        return GestureDetector(
                          key: const ValueKey('tablero-patron-ruta'),
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) => _procesarToque(d.localPosition, size, esArrastre: false),
                          onPanStart: (d) => _procesarToque(d.localPosition, size, esArrastre: true),
                          onPanUpdate: (d) => _procesarToque(d.localPosition, size, esArrastre: true),
                          onPanEnd: (_) => setState(() => _dedoActual = null),
                          onPanCancel: () => setState(() => _dedoActual = null),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF0D2818), Color(0xFF143D22)],
                              ),
                              border: Border.all(
                                color: const Color(0xFFA5D6A7).withValues(alpha: 0.4),
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: CustomPaint(
                              size: size,
                              painter: _PintorPatronRuta(
                                columnas: z.columnas,
                                filas: z.filas,
                                ruta: _ruta,
                                dedoActual: _dedoActual,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _ruta.isEmpty ? null : _limpiar,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('Limpiar', overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _llenarZigzag,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.grid_on_rounded, size: 17),
                    label: const Text('Zigzag', overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            widget.ejecutando
                ? FilledButton.icon(
                    onPressed: widget.alDetener,
                    style: FilledButton.styleFrom(
                      backgroundColor: esquema.error,
                      foregroundColor: esquema.onError,
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Detener'),
                  )
                : FilledButton.icon(
                    onPressed: _ruta.length >= 2
                        ? () {
                            HapticFeedback.mediumImpact();
                            widget.alIniciarRuta(List.unmodifiable(_ruta));
                          }
                        : null,
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text('Iniciar ruta'),
                  ),
          ],
        ),
      ),
    );
  }
}

class _PintorPatronRuta extends CustomPainter {
  _PintorPatronRuta({
    required this.columnas,
    required this.filas,
    required this.ruta,
    required this.dedoActual,
  });

  final int columnas;
  final int filas;
  final List<(int col, int fila)> ruta;
  final Offset? dedoActual;

  Offset _centro(int col, int fila, Size size) {
    final cw = size.width / columnas;
    final ch = size.height / filas;
    return Offset((col + 0.5) * cw, (fila + 0.5) * ch);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / columnas;
    final ch = size.height / filas;

    // 1. Rejilla de cuadrantes
    final pGrid = Paint()
      ..color = const Color(0xFFA5D6A7).withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var c = 1; c < columnas; c++) {
      final x = c * cw;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), pGrid);
    }
    for (var f = 1; f < filas; f++) {
      final y = f * ch;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pGrid);
    }

    // 2. Puntos base tipo patrón de desbloqueo en cada cuadrante
    final pPuntoBase = Paint()..color = const Color(0xFFA5D6A7).withValues(alpha: 0.32);
    final radioBase = (cw < ch ? cw : ch).clamp(16.0, 48.0) * 0.14;
    for (var f = 0; f < filas; f++) {
      for (var c = 0; c < columnas; c++) {
        canvas.drawCircle(_centro(c, f, size), radioBase, pPuntoBase);
      }
    }

    if (ruta.isEmpty) return;

    // 3. Línea brillante conectando el patrón
    final pLinea = Paint()
      ..color = const Color(0xFF81C784)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    final primero = _centro(ruta.first.$1, ruta.first.$2, size);
    path.moveTo(primero.dx, primero.dy);
    for (var i = 1; i < ruta.length; i++) {
      final pt = _centro(ruta[i].$1, ruta[i].$2, size);
      path.lineTo(pt.dx, pt.dy);
    }
    if (dedoActual != null) {
      final pArrastre = Paint()
        ..color = const Color(0xFFA5D6A7).withValues(alpha: 0.5)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      final ultimo = _centro(ruta.last.$1, ruta.last.$2, size);
      canvas.drawLine(ultimo, dedoActual!, pArrastre);
    }
    canvas.drawPath(path, pLinea);

    // 4. Nodos numerados del patrón
    final radioNodo = ((cw < ch ? cw : ch) * 0.30).clamp(8.0, 14.0);
    final pHalo = Paint()..color = const Color(0xFFA5D6A7).withValues(alpha: 0.28);
    final pInicio = Paint()..color = const Color(0xFFA5D6A7);
    final pPaso = Paint()..color = const Color(0xFF2E7D32);
    final pBorde = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < ruta.length; i++) {
      final pt = _centro(ruta[i].$1, ruta[i].$2, size);
      final esInicio = i == 0;
      final esFin = i == ruta.length - 1;
      if (esInicio || esFin) {
        canvas.drawCircle(pt, radioNodo + 4, pHalo);
      }
      canvas.drawCircle(pt, radioNodo, esInicio ? pInicio : pPaso);
      canvas.drawCircle(pt, radioNodo, pBorde);

      if (radioNodo >= 9.0) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${i + 1}',
            style: TextStyle(
              color: esInicio ? const Color(0xFF0D2818) : Colors.white,
              fontSize: radioNodo * 0.95,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pt - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorPatronRuta oldDelegate) => true;
}
