import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logica/riesgo_plaga.dart';

/// Tarjeta compacta de riesgo de plagas: medidor circular, plagas probables
/// y recomendaciones desplegables.
class TarjetaRiesgoPlaga extends StatelessWidget {
  const TarjetaRiesgoPlaga({
    super.key,
    required this.titulo,
    required this.cantidadLecturas,
    required this.pocasLecturas,
    this.promedioHumedad,
    this.promedioTemp,
    this.analisis,
    this.alVerTodo,
  });

  final String titulo;
  final int cantidadLecturas;
  final bool pocasLecturas;
  final double? promedioHumedad;
  final double? promedioTemp;
  final AnalisisPlaga? analisis;
  final VoidCallback? alVerTodo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final a = analisis;
    final colorNivel = a != null ? _colorNivel(a.nivelRiesgo) : esquema.primary;

    return Card(
      color: esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: a != null
                  ? colorNivel.withValues(alpha: 0.10)
                  : esquema.surfaceContainerHighest.withValues(alpha: 0.4),
              border: Border(
                bottom: BorderSide(color: esquema.outlineVariant.withValues(alpha: 0.5)),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.bug_report_rounded, color: colorNivel, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Riesgo de plagas',
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '$titulo · $cantidadLecturas ${cantidadLecturas == 1 ? 'lectura' : 'lecturas'}',
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (alVerTodo != null)
                  TextButton(onPressed: alVerTodo, child: const Text('Ver todo')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (a == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Sin lecturas todavía. Conecta el carro o activa el modo demo.',
                      style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  )
                else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _MedidorCircularRiesgo(
                        porcentaje: a.probabilidadGeneral,
                        color: colorNivel,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _BadgeNivel(nivel: a.nivelRiesgo),
                                if (pocasLecturas)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: esquema.tertiaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Pocas lecturas',
                                      style: tema.textTheme.labelSmall?.copyWith(
                                        color: esquema.onTertiaryContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              a.condicionClimatica,
                              style: tema.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (promedioHumedad != null)
                                  _MiniChip(
                                    icono: Icons.water_drop_rounded,
                                    colorIcono: const Color(0xFF1976D2),
                                    texto: 'HR ${promedioHumedad!.toStringAsFixed(0)} %',
                                  ),
                                if (promedioTemp != null)
                                  _MiniChip(
                                    icono: Icons.thermostat_rounded,
                                    colorIcono: const Color(0xFFE65100),
                                    texto: '${promedioTemp!.toStringAsFixed(1)} °C',
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Plagas probables',
                    style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  for (final p in a.plagasProbables)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            _iconoCategoria(p.categoria),
                            size: 16,
                            color: colorNivel,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.nombre,
                              style: tema.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: colorNivel.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${p.probabilidad}%',
                              style: tema.textTheme.labelSmall?.copyWith(
                                color: colorNivel,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (a.recomendaciones.isNotEmpty) ...[
                    const Divider(height: 16),
                    Theme(
                      data: tema.copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        leading: Icon(
                          Icons.tips_and_updates_outlined,
                          size: 18,
                          color: esquema.primary,
                        ),
                        title: Text(
                          'Recomendaciones (${a.recomendaciones.length})',
                          style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        childrenPadding: const EdgeInsets.only(bottom: 4),
                        children: [
                          for (final r in a.recomendaciones)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.check_rounded, size: 15, color: esquema.primary),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text(r, style: tema.textTheme.bodySmall)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 6),
                Text(
                  notaRiesgoPlaga,
                  style: tema.textTheme.labelSmall?.copyWith(
                    color: esquema.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconoCategoria(String cat) {
  final c = cat.toLowerCase();
  if (c.contains('hongo') || c.contains('bacteria')) return Icons.grain_rounded;
  if (c.contains('insecto')) return Icons.pest_control_rounded;
  if (c.contains('molusco') || c.contains('raíz')) return Icons.grass_rounded;
  return Icons.spa_outlined;
}

class _MedidorCircularRiesgo extends StatelessWidget {
  const _MedidorCircularRiesgo({required this.porcentaje, required this.color});

  final int porcentaje;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return SizedBox(
      width: 76,
      height: 76,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: porcentaje / 100),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (context, valor, _) => CustomPaint(
          painter: _PintorArcoRiesgo(
            progreso: valor,
            colorActivo: color,
            colorFondo: esquema.surfaceContainerHighest,
          ),
          child: Center(
            child: Text(
              '$porcentaje%',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorArcoRiesgo extends CustomPainter {
  const _PintorArcoRiesgo({
    required this.progreso,
    required this.colorActivo,
    required this.colorFondo,
  });

  final double progreso;
  final Color colorActivo;
  final Color colorFondo;

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 7.5;
    final centro = Offset(size.width / 2, size.height / 2);
    final radio = (math.min(size.width, size.height) - grosor) / 2;
    final rect = Rect.fromCircle(center: centro, radius: radio);

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = colorFondo
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progreso.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = colorActivo
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PintorArcoRiesgo old) =>
      old.progreso != progreso || old.colorActivo != colorActivo;
}

Color _colorNivel(NivelRiesgo n) => switch (n) {
  NivelRiesgo.bajo => const Color(0xFF2E7D32),
  NivelRiesgo.moderado => const Color(0xFFF57F17),
  NivelRiesgo.alto => const Color(0xFFE65100),
  NivelRiesgo.critico => const Color(0xFFC62828),
};

class _BadgeNivel extends StatelessWidget {
  const _BadgeNivel({required this.nivel});

  final NivelRiesgo nivel;

  @override
  Widget build(BuildContext context) {
    final c = _colorNivel(nivel);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Text(
        nivel.etiqueta,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: c,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icono, required this.colorIcono, required this.texto});

  final IconData icono;
  final Color colorIcono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: esquema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 13, color: colorIcono),
          const SizedBox(width: 4),
          Text(texto, style: tema.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
