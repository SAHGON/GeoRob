import 'package:flutter/material.dart';

import 'paso_base.dart';

class PasoBienvenida extends StatelessWidget {
  const PasoBienvenida({super.key});

  @override
  Widget build(BuildContext context) {
    return const PasoBase(
      icono: Icons.agriculture_rounded,
      etiqueta: 'ROMEX · AGRICULTURA INTELIGENTE',
      titulo: 'Bienvenido a ROMEX',
      descripcion:
          'Monitorea la humedad de tu cultivo con el carro robot y detecta zonas de riesgo al instante.',
      children: [
        _TarjetaFuncion(
          icono: Icons.route_rounded,
          titulo: 'Recorre la zona automáticamente',
          texto: 'El carro avanza por tramos y esquiva obstáculos en tu parcela.',
        ),
        SizedBox(height: 10),
        _TarjetaFuncion(
          icono: Icons.water_drop_rounded,
          titulo: 'Mide humedad y temperatura',
          texto: 'Se detiene cada tramo y registra cada lectura con su posición.',
        ),
        SizedBox(height: 10),
        _TarjetaFuncion(
          icono: Icons.grid_on_rounded,
          titulo: 'Mapa de humedad en vivo',
          texto: 'Visualiza qué partes del terreno están secas o húmedas en una cuadrícula.',
        ),
        SizedBox(height: 10),
        _TarjetaFuncion(
          icono: Icons.bug_report_rounded,
          titulo: 'Estimación de riesgo de plagas',
          texto: 'Alertas orientativas según la humedad y temperatura de cada zona.',
        ),
      ],
    );
  }
}

class _TarjetaFuncion extends StatelessWidget {
  const _TarjetaFuncion({required this.icono, required this.titulo, required this.texto});

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: esquema.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, size: 22, color: esquema.onPrimaryContainer),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    texto,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: esquema.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
