import 'package:flutter/material.dart';

import 'paso_base.dart';

/// Aviso obligatorio simplificado: el riesgo de plaga es una estimación, no un diagnóstico.
class PasoAviso extends StatelessWidget {
  const PasoAviso({super.key, required this.aceptado, required this.alCambiar});

  final bool aceptado;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return PasoBase(
      icono: Icons.health_and_safety_rounded,
      etiqueta: 'IMPORTANTE',
      titulo: 'Sobre el riesgo de plagas',
      descripcion: 'Es una estimación orientativa, no un diagnóstico agronómico.',
      children: [
        Card(
          color: esquema.surfaceContainerLow,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                _FilaResumen(
                  icono: Icons.thermostat_rounded,
                  titulo: 'Basado en clima del aire',
                  texto: 'Usa promedios de humedad y temperatura.',
                ),
                SizedBox(height: 12),
                _FilaResumen(
                  icono: Icons.sensors_rounded,
                  titulo: 'Margen del sensor DHT11',
                  texto: 'Precisión aproximada de ±5 % HR y ±2 °C.',
                ),
                SizedBox(height: 12),
                _FilaResumen(
                  icono: Icons.eco_outlined,
                  titulo: 'Apoyo preventivo',
                  texto: 'Revisa tus plantas o consulta a un especialista.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          color: aceptado
              ? esquema.primaryContainer.withValues(alpha: 0.45)
              : esquema.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: aceptado ? esquema.primary : esquema.outlineVariant,
              width: aceptado ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
            value: aceptado,
            onChanged: (v) => alCambiar(v ?? false),
            title: Text(
              'Entiendo que es una estimación de apoyo',
              style: tema.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
        ),
      ],
    );
  }
}

class _FilaResumen extends StatelessWidget {
  const _FilaResumen({
    required this.icono,
    required this.titulo,
    required this.texto,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: esquema.primaryContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icono, size: 18, color: esquema.onPrimaryContainer),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                texto,
                style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
