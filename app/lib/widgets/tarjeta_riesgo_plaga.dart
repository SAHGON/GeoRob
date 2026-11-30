import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logica/riesgo_plaga.dart';

/// Tarjeta visual de riesgo de plagas con medidor circular, desglose por plaga
/// y recomendaciones accionables.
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
          // Cabecera tintada según el nivel de riesgo
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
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
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colorNivel.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.bug_report_rounded, color: colorNivel, size: 22),
                ),
                const SizedBox(width: 12),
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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (a == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        Icon(
                          Icons.eco_outlined,
                          size: 36,
                          color: esquema.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sin lecturas todavía. Conecta el carro o activa el modo demo para analizar tu parcela.',
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: esquema.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Resumen principal con medidor circular + condición climática + métricas
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _MedidorCircularRiesgo(
                        porcentaje: a.probabilidadGeneral,
                        color: colorNivel,
                      ),
                      const SizedBox(width: 16),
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
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                            const SizedBox(height: 8),
                            Text(
                              a.condicionClimatica,
                              style: tema.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 8),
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
                  const SizedBox(height: 18),
                  Text(
                    'Plagas probables',
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  for (final p in a.plagasProbables) ...[
                    _TarjetaPlagaItem(plaga: p, colorAcento: colorNivel),
                    const SizedBox(height: 8),
                  ],
                  if (a.recomendaciones.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: esquema.primaryContainer.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: esquema.primary.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.tips_and_updates_rounded, size: 18, color: esquema.primary),
                              const SizedBox(width: 6),
                              Text(
                                'Recomendaciones',
                                style: tema.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: esquema.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final r in a.recomendaciones)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 15,
                                      color: esquema.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r,
                                      style: tema.textTheme.bodySmall?.copyWith(height: 1.35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 14, color: esquema.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        notaRiesgoPlaga,
                        style: tema.textTheme.labelSmall?.copyWith(
                          color: esquema.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      width: 86,
      height: 86,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: porcentaje / 100),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, valor, _) => CustomPaint(
          painter: _PintorArcoRiesgo(
            progreso: valor,
            colorActivo: color,
            colorFondo: esquema.surfaceContainerHighest,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$porcentaje%',
                  style: tema.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: color,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'riesgo',
                  style: tema.textTheme.labelSmall?.copyWith(
                    color: esquema.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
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
    const grosor = 8.5;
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

class _TarjetaPlagaItem extends StatelessWidget {
  const _TarjetaPlagaItem({required this.plaga, required this.colorAcento});

  final PlagaDetalle plaga;
  final Color colorAcento;

  IconData _iconoCategoria(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('hongo') || c.contains('bacteria')) return Icons.grain_rounded;
    if (c.contains('insecto')) return Icons.pest_control_rounded;
    if (c.contains('molusco') || c.contains('raíz')) return Icons.grass_rounded;
    return Icons.spa_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: esquema.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: esquema.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colorAcento.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_iconoCategoria(plaga.categoria), size: 18, color: colorAcento),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plaga.nombre,
                      style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      plaga.categoria,
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: esquema.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${plaga.probabilidad}%',
                style: tema.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorAcento,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: plaga.probabilidad / 100,
              minHeight: 5,
              color: colorAcento,
              backgroundColor: esquema.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            plaga.motivo,
            style: tema.textTheme.bodySmall?.copyWith(
              color: esquema.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: esquema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: colorIcono),
          const SizedBox(width: 4),
          Text(texto, style: tema.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
