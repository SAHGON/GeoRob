import 'package:flutter/material.dart';

import '../../servicios/cliente_carro.dart';

/// Banner compacto de error de comunicación con el carro.
class BannerErrorCarro extends StatelessWidget {
  const BannerErrorCarro({super.key, required this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    if (error == null) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: esquema.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: esquema.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error!,
                style: tema.textTheme.bodySmall?.copyWith(color: esquema.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila compacta de 4 tarjetas de telemetría en vivo (Humedad, Temp., Distancia, Modo).
class TelemetriaActual extends StatelessWidget {
  const TelemetriaActual({super.key, required this.estado});

  final EstadoCarro? estado;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final esquema = Theme.of(context).colorScheme;
    final alertaDist = (e?.obstaculo ?? false) || (e?.distancia != null && e!.distancia! < 25);

    return Row(
      children: [
        Expanded(
          child: _TarjetaMetrica(
            icono: Icons.water_drop_rounded,
            etiqueta: 'Humedad',
            valor: e?.humedad != null ? '${e!.humedad!.round()} %' : '--',
            acento: const Color(0xFF29B6F6),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TarjetaMetrica(
            icono: Icons.thermostat_rounded,
            etiqueta: 'Temp.',
            valor: e?.temp != null ? '${e!.temp!.toStringAsFixed(1)} °C' : '--',
            acento: const Color(0xFFFFB74D),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TarjetaMetrica(
            icono: Icons.sensors_rounded,
            etiqueta: 'Distancia',
            valor: e?.distancia != null ? '${e!.distancia!.round()} cm' : '--',
            acento: alertaDist ? esquema.error : const Color(0xFF81C784),
            alerta: alertaDist,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _TarjetaMetrica(
            icono: Icons.bolt_rounded,
            etiqueta: 'Modo',
            valor: switch (e?.modo) {
              'auto' => 'Auto',
              'manual' => 'Manual',
              'parado' => 'Parado',
              _ => 'Espera',
            },
            acento: const Color(0xFF66BB6A),
          ),
        ),
      ],
    );
  }
}

class _TarjetaMetrica extends StatelessWidget {
  const _TarjetaMetrica({
    required this.icono,
    required this.etiqueta,
    required this.valor,
    required this.acento,
    this.alerta = false,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;
  final Color acento;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: alerta ? esquema.errorContainer : esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: acento.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icono, size: 18, color: acento),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valor,
                style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              etiqueta,
              style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
