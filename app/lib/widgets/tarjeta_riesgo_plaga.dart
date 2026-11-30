import 'package:flutter/material.dart';

import '../logica/riesgo_plaga.dart';

/// Tarjeta de riesgo de plagas para una celda o para todo el recorrido.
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

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bug_report_rounded, color: esquema.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Riesgo de plagas',
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '$titulo · $cantidadLecturas ${cantidadLecturas == 1 ? 'lectura' : 'lecturas'}',
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (alVerTodo != null)
                  TextButton(onPressed: alVerTodo, child: const Text('Ver todo')),
              ],
            ),
            const SizedBox(height: 12),
            if (a == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Sin lecturas todavía. Conecta el carro o activa el modo demo para generar el mapa.',
                  style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _BadgeNivel(nivel: a.nivelRiesgo),
                  if (promedioHumedad != null)
                    _MiniChip(
                      icono: Icons.water_drop_outlined,
                      texto: 'HR ${promedioHumedad!.toStringAsFixed(0)} %',
                    ),
                  if (promedioTemp != null)
                    _MiniChip(
                      icono: Icons.thermostat_outlined,
                      texto: '${promedioTemp!.toStringAsFixed(1)} °C',
                    ),
                  if (pocasLecturas)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      a.condicionClimatica,
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${a.probabilidadGeneral} %',
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: _colorNivel(a.nivelRiesgo),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: a.probabilidadGeneral / 100,
                  minHeight: 8,
                  color: _colorNivel(a.nivelRiesgo),
                  backgroundColor: esquema.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Plagas probables',
                style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (final p in a.plagasProbables)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: _colorNivel(a.nivelRiesgo).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${p.probabilidad}%',
                          style: tema.textTheme.labelMedium?.copyWith(
                            color: _colorNivel(a.nivelRiesgo),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.nombre,
                              style: tema.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              p.motivo,
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: esquema.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (a.recomendaciones.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Recomendaciones',
                  style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final r in a.recomendaciones)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline, size: 16, color: esquema.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(r, style: tema.textTheme.bodySmall)),
                      ],
                    ),
                  ),
              ],
            ],
            const SizedBox(height: 10),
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
  const _MiniChip({required this.icono, required this.texto});

  final IconData icono;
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
          Icon(icono, size: 14, color: esquema.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(texto, style: tema.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
