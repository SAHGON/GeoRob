import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Portada visual de alto impacto para ROMEX: mínimo texto, máxima claridad.
class PasoBienvenida extends StatelessWidget {
  const PasoBienvenida({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final esOscuro = tema.brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeroVisualRomex(esOscuro: esOscuro),
              const SizedBox(height: 24),
              Text(
                'Bienvenido a ROMEX',
                style: tema.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.1,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Tu cultivo, mapeado en tiempo real.',
                style: tema.textTheme.titleMedium?.copyWith(
                  color: esquema.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              const Row(
                children: [
                  Expanded(
                    child: _PilarCorto(
                      icono: Icons.grid_on_rounded,
                      etiqueta: 'Mapa vivo',
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _PilarCorto(
                      icono: Icons.water_drop_rounded,
                      etiqueta: 'Humedad',
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _PilarCorto(
                      icono: Icons.shield_outlined,
                      etiqueta: 'Alertas',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ilustración geométrica del mapa de calor y radar agrícola de ROMEX.
class _HeroVisualRomex extends StatelessWidget {
  const _HeroVisualRomex({required this.esOscuro});

  final bool esOscuro;

  @override
  Widget build(BuildContext context) {
    final gradInicio = esOscuro ? const Color(0xFF0E2918) : const Color(0xFF143D22);
    final gradFin = esOscuro ? const Color(0xFF1B5E20) : const Color(0xFF2E7D32);

    return Container(
      height: 270,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gradInicio, gradFin],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B5E20).withValues(alpha: esOscuro ? 0.35 : 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _PintorHeroMapa()),
          ),
          // Etiqueta superior izquierda
          Positioned(
            top: 16,
            left: 16,
            child: _ChipFlotante(
              icono: Icons.water_drop_rounded,
              texto: '62 % HR',
              colorIcono: const Color(0xFF81D4FA),
            ),
          ),
          // Etiqueta superior derecha
          Positioned(
            top: 16,
            right: 16,
            child: _ChipFlotante(
              icono: Icons.thermostat_rounded,
              texto: '22 °C',
              colorIcono: const Color(0xFFFFCC80),
            ),
          ),
          // Emblema central
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.38),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.agriculture_rounded,
                    size: 32,
                    color: Color(0xFF1B5E20),
                  ),
                ),
              ),
            ),
          ),
          // Etiqueta inferior centrada
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Center(
              child: _ChipFlotante(
                icono: Icons.verified_rounded,
                texto: 'Microclima óptimo',
                colorIcono: const Color(0xFFA5D6A7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipFlotante extends StatelessWidget {
  const _ChipFlotante({
    required this.icono,
    required this.texto,
    required this.colorIcono,
  });

  final IconData icono;
  final String texto;
  final Color colorIcono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: colorIcono),
          const SizedBox(width: 5),
          Text(
            texto,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _PintorHeroMapa extends CustomPainter {
  const _PintorHeroMapa();

  @override
  void paint(Canvas canvas, Size size) {
    // Cuadrícula sutil de parcela
    const cols = 6;
    const filas = 4;
    final celdaW = size.width / cols;
    final celdaH = size.height / filas;

    // Celdas de calor translúcidas para dar sensación de mapa vivo
    const manchas = [
      (0, 1, Color(0xFFFFB74D), 0.16),
      (1, 2, Color(0xFFFFB74D), 0.12),
      (2, 1, Color(0xFF81C784), 0.18),
      (3, 2, Color(0xFF81C784), 0.20),
      (4, 1, Color(0xFF4FC3F7), 0.18),
      (5, 2, Color(0xFF29B6F6), 0.22),
      (4, 2, Color(0xFF4FC3F7), 0.14),
    ];
    for (final (c, f, color, alpha) in manchas) {
      final rect = Rect.fromLTWH(c * celdaW + 3, f * celdaH + 3, celdaW - 6, celdaH - 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    final linea = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var i = 1; i < cols; i++) {
      final x = i * celdaW;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linea);
    }
    for (var j = 1; j < filas; j++) {
      final y = j * celdaH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linea);
    }

    // Ondas concéntricas de radar alrededor del centro
    final centro = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.44;
    for (final factor in [0.55, 0.80, 1.0]) {
      canvas.drawCircle(
        centro,
        maxR * factor,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PilarCorto extends StatelessWidget {
  const _PilarCorto({required this.icono, required this.etiqueta});

  final IconData icono;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: esquema.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, size: 20, color: esquema.onPrimaryContainer),
            ),
            const SizedBox(height: 8),
            Text(
              etiqueta,
              style: tema.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
