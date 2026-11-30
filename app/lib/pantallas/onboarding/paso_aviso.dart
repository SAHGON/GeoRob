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
    return PasoBase(
      icono: Icons.bug_report,
      titulo: 'Sobre el riesgo de plagas',
      children: [
        Card(
          color: tema.colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Es una estimación de apoyo, no un diagnóstico.',
                  style: tema.textTheme.titleMedium?.copyWith(
                    color: tema.colorScheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '• Se calcula solo con humedad y temperatura del aire, usando reglas '
                  'generales (por ejemplo, calor seco favorece la araña roja y humedad alta '
                  'favorece hongos).\n'
                  '• Los porcentajes son orientativos y no salen de un estudio de tu cultivo.\n'
                  '• El sensor DHT11 tiene un margen de error de ±5 % de humedad y ±2 °C.\n'
                  '• Ante cualquier sospecha, revisa las plantas o consulta a un especialista.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          value: aceptado,
          onChanged: (v) => alCambiar(v ?? false),
          title: const Text('Entiendo que es una estimación de apoyo'),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
      ],
    );
  }
}
