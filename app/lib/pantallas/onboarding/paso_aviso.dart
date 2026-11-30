import 'package:flutter/material.dart';

import 'paso_base.dart';

/// Aviso obligatorio: el riesgo de plaga es una estimación, no un diagnóstico.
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
      descripcion: 'Antes de continuar, ten en cuenta cómo ROMEX calcula estas alertas.',
      children: [
        Card(
          color: esquema.tertiaryContainer.withValues(alpha: 0.55),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: esquema.tertiary.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_rounded, color: esquema.onTertiaryContainer, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Es una estimación de apoyo, no un diagnóstico.',
                        style: tema.textTheme.titleSmall?.copyWith(
                          color: esquema.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _PuntoAviso(
                  icono: Icons.thermostat_rounded,
                  texto:
                      'Se calcula solo con humedad y temperatura del aire usando reglas '
                      'generales (calor seco favorece araña roja; humedad alta favorece hongos).',
                  color: esquema.onTertiaryContainer,
                ),
                const SizedBox(height: 10),
                _PuntoAviso(
                  icono: Icons.analytics_outlined,
                  texto: 'Los porcentajes son orientativos y no provienen de un estudio de tu cultivo.',
                  color: esquema.onTertiaryContainer,
                ),
                const SizedBox(height: 10),
                _PuntoAviso(
                  icono: Icons.sensors_rounded,
                  texto: 'El sensor DHT11 tiene un margen de error de ±5 % de humedad y ±2 °C.',
                  color: esquema.onTertiaryContainer,
                ),
                const SizedBox(height: 10),
                _PuntoAviso(
                  icono: Icons.eco_outlined,
                  texto: 'Ante cualquier sospecha, revisa las plantas o consulta a un especialista.',
                  color: esquema.onTertiaryContainer,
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

class _PuntoAviso extends StatelessWidget {
  const _PuntoAviso({required this.icono, required this.texto, required this.color});

  final IconData icono;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icono, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color, height: 1.35),
          ),
        ),
      ],
    );
  }
}
