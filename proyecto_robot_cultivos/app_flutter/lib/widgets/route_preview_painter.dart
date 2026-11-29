import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/telemetry_models.dart';

class RoutePreviewPainter extends CustomPainter {
  final List<PasoMovimiento> pasos;
  final Color lineColor;

  RoutePreviewPainter({
    required this.pasos,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFFF3F7F3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      bgPaint,
    );

    // Cuadrícula métrica visual
    final gridPaint = Paint()
      ..color = Colors.green.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    const stepGrid = 24.0;
    for (double x = stepGrid; x < size.width; x += stepGrid) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = stepGrid; y < size.height; y += stepGrid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Calcular vértices en coordenadas métricas (0° = arriba / adelante)
    final points = <Offset>[Offset.zero];
    double x = 0;
    double y = 0;
    double headingRad = -math.pi / 2; // Arriba en pantalla

    for (final p in pasos) {
      switch (p.direccion) {
        case DireccionMovimiento.adelante:
          break;
        case DireccionMovimiento.atras:
          headingRad += math.pi;
          break;
        case DireccionMovimiento.derecha:
          headingRad += math.pi / 2;
          break;
        case DireccionMovimiento.izquierda:
          headingRad -= math.pi / 2;
          break;
      }
      x += math.cos(headingRad) * p.metros;
      y += math.sin(headingRad) * p.metros;
      points.add(Offset(x, y));
      if (p.direccion == DireccionMovimiento.atras) {
        // Restaurar orientación tras retroceder si fue paso atrás
        headingRad -= math.pi;
      }
    }

    double minX = 0, maxX = 0, minY = 0, maxY = 0;
    for (final pt in points) {
      minX = math.min(minX, pt.dx);
      maxX = math.max(maxX, pt.dx);
      minY = math.min(minY, pt.dy);
      maxY = math.max(maxY, pt.dy);
    }

    final spanX = math.max(1.0, maxX - minX);
    final spanY = math.max(1.0, maxY - minY);
    const padding = 28.0;
    final scale = math.min(
      (size.width - padding * 2) / spanX,
      (size.height - padding * 2) / spanY,
    );

    final centerWorldX = (minX + maxX) / 2;
    final centerWorldY = (minY + maxY) / 2;

    Offset toCanvas(Offset world) {
      return Offset(
        size.width / 2 + (world.dx - centerWorldX) * scale,
        size.height / 2 + (world.dy - centerWorldY) * scale,
      );
    }

    final pathPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    final startPx = toCanvas(points.first);
    path.moveTo(startPx.dx, startPx.dy);
    for (int i = 1; i < points.length; i++) {
      final px = toCanvas(points[i]);
      path.lineTo(px.dx, px.dy);
    }
    canvas.drawPath(path, pathPaint);

    // Etiquetas de distancia en cada segmento
    for (int i = 0; i < pasos.length; i++) {
      final a = toCanvas(points[i]);
      final b = toCanvas(points[i + 1]);
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);

      final tp = TextPainter(
        text: TextSpan(
          text: '${pasos[i].metros.toStringAsFixed(1)}m',
          style: const TextStyle(
            color: Color(0xFF1B5E20),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            backgroundColor: Color(0xDDF3F7F3),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, mid - Offset(tp.width / 2, tp.height / 2));
    }

    // Punto inicial (verde) y final (naranja)
    canvas.drawCircle(startPx, 6, Paint()..color = const Color(0xFF2E7D32));
    if (points.length > 1) {
      final endPx = toCanvas(points.last);
      canvas.drawCircle(endPx, 7, Paint()..color = const Color(0xFFEF6C00));
    }
  }

  @override
  bool shouldRepaint(covariant RoutePreviewPainter oldDelegate) {
    return oldDelegate.pasos != pasos || oldDelegate.lineColor != lineColor;
  }
}
