import 'package:flutter/material.dart';

import '../../logica/mapa_zona.dart';
import '../../logica/riesgo_plaga.dart';

/// Pestaña 2 (Plagas): distribución de celdas por riesgo, tarjeta de análisis
/// y referencia climática de plagas.
class PestanaPlagas extends StatelessWidget {
  const PestanaPlagas({
    super.key,
    required this.mapa,
    required this.tarjetaRiesgo,
    required this.alElegirCelda,
  });

  final MapaZona mapa;
  final Widget tarjetaRiesgo;
  final void Function(int col, int fila) alElegirCelda;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ResumenRiesgosZona(mapa: mapa, alElegirCelda: alElegirCelda),
          const SizedBox(height: 12),
          tarjetaRiesgo,
          const SizedBox(height: 12),
          const _GuiaReglasPlagas(),
        ],
      ),
    );
  }
}

class _ResumenRiesgosZona extends StatefulWidget {
  const _ResumenRiesgosZona({required this.mapa, required this.alElegirCelda});

  final MapaZona mapa;
  final void Function(int col, int fila) alElegirCelda;

  @override
  State<_ResumenRiesgosZona> createState() => _ResumenRiesgosZonaState();
}

class _ResumenRiesgosZonaState extends State<_ResumenRiesgosZona> {
  NivelRiesgo? _filtro;

  @override
  Widget build(BuildContext context) {
    final grupos = <NivelRiesgo, List<CeldaMapa>>{
      NivelRiesgo.bajo: [],
      NivelRiesgo.moderado: [],
      NivelRiesgo.alto: [],
      NivelRiesgo.critico: [],
    };
    for (final fila in widget.mapa.celdas) {
      for (final c in fila) {
        final n = c.riesgo?.nivelRiesgo;
        if (n != null) grupos[n]!.add(c);
      }
    }
    final seleccionadas = _filtro != null ? grupos[_filtro]! : const <CeldaMapa>[];
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: esquema.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.analytics_outlined, size: 17, color: esquema.onPrimaryContainer),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Distribución de celdas por riesgo',
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (grupos.values.any((l) => l.isNotEmpty)) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (grupos[NivelRiesgo.bajo]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.bajo]!.length,
                          child: const ColoredBox(color: Color(0xFF2E7D32)),
                        ),
                      if (grupos[NivelRiesgo.moderado]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.moderado]!.length,
                          child: const ColoredBox(color: Color(0xFFF57F17)),
                        ),
                      if (grupos[NivelRiesgo.alto]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.alto]!.length,
                          child: const ColoredBox(color: Color(0xFFE65100)),
                        ),
                      if (grupos[NivelRiesgo.critico]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.critico]!.length,
                          child: const ColoredBox(color: Color(0xFFC62828)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Bajo',
                    cantidad: grupos[NivelRiesgo.bajo]!.length,
                    color: const Color(0xFF2E7D32),
                    seleccionado: _filtro == NivelRiesgo.bajo,
                    alTocar: () => _alternar(NivelRiesgo.bajo),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Moderado',
                    cantidad: grupos[NivelRiesgo.moderado]!.length,
                    color: const Color(0xFFF57F17),
                    seleccionado: _filtro == NivelRiesgo.moderado,
                    alTocar: () => _alternar(NivelRiesgo.moderado),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Alto',
                    cantidad: grupos[NivelRiesgo.alto]!.length,
                    color: const Color(0xFFE65100),
                    seleccionado: _filtro == NivelRiesgo.alto,
                    alTocar: () => _alternar(NivelRiesgo.alto),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Crítico',
                    cantidad: grupos[NivelRiesgo.critico]!.length,
                    color: const Color(0xFFC62828),
                    seleccionado: _filtro == NivelRiesgo.critico,
                    alTocar: () => _alternar(NivelRiesgo.critico),
                  ),
                ),
              ],
            ),
            if (seleccionadas.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Toca una celda para verla en el mapa:',
                style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in seleccionadas.take(12))
                    ActionChip(
                      label: Text(
                        'Celda (${c.columna + 1}, ${c.fila + 1}) · ${c.riesgo!.probabilidadGeneral}%',
                      ),
                      onPressed: () => widget.alElegirCelda(c.columna, c.fila),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _alternar(NivelRiesgo n) {
    setState(() => _filtro = _filtro == n ? null : n);
  }
}

class _ContadorRiesgo extends StatelessWidget {
  const _ContadorRiesgo({
    required this.etiqueta,
    required this.cantidad,
    required this.color,
    required this.seleccionado,
    required this.alTocar,
  });

  final String etiqueta;
  final int cantidad;
  final Color color;
  final bool seleccionado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: color.withValues(alpha: seleccionado ? 0.24 : 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: cantidad > 0 ? alTocar : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: seleccionado ? color : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$cantidad',
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                etiqueta,
                style: tema.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuiaReglasPlagas extends StatelessWidget {
  const _GuiaReglasPlagas();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    const filas = [
      ('Cálido y seco', '≥ 25 °C · HR < 55 %', 'Araña roja, mosca blanca, trips', Color(0xFFE65100)),
      ('Templado y húmedo', '18–25 °C · HR ≥ 65 %', 'Mildiu, oídio, botrytis, roya', Color(0xFF1976D2)),
      ('Cálido y húmedo', '> 25 °C · HR ≥ 65 %', 'Riesgo mixto: hongos e insectos', Color(0xFFC62828)),
      ('Frío y húmedo', '< 18 °C · HR ≥ 65 %', 'Babosas, pudrición de raíz', Color(0xFF5E35B1)),
      ('Óptimo', '18–25 °C · HR 45–64 %', 'Riesgo mínimo', Color(0xFF2E7D32)),
    ];
    return Card(
      color: esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Icon(Icons.menu_book_rounded, color: esquema.primary, size: 20),
        visualDensity: VisualDensity.compact,
        title: Text(
          'Referencia climática',
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final (cond, rango, plagas, color) in filas)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              cond,
                              style: tema.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: esquema.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(rango, style: tema.textTheme.labelSmall),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          plagas,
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
        ],
      ),
    );
  }
}
