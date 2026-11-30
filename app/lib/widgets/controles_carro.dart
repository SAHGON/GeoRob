import 'package:flutter/material.dart';

/// Controles manuales y selector de modo Auto/Manual del carro.
class ControlesCarro extends StatelessWidget {
  const ControlesCarro({
    super.key,
    required this.habilitado,
    required this.modoActual,
    required this.alCambiarModo,
    required this.alEnviarComando,
  });

  final bool habilitado;
  final String modoActual;
  final ValueChanged<String> alCambiarModo;
  final ValueChanged<String> alEnviarComando;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final esAuto = modoActual == 'auto';

    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.gamepad_rounded, color: esquema.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Controles del carro',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'auto',
                  icon: Icon(Icons.auto_mode_rounded, size: 18),
                  label: Text('Automático'),
                ),
                ButtonSegment(
                  value: 'manual',
                  icon: Icon(Icons.touch_app_rounded, size: 18),
                  label: Text('Manual'),
                ),
              ],
              selected: {esAuto ? 'auto' : 'manual'},
              onSelectionChanged: habilitado ? (s) => alCambiarModo(s.first) : null,
            ),
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  _BotonDireccion(
                    tooltip: 'Adelante',
                    icono: Icons.keyboard_arrow_up_rounded,
                    onPressed: habilitado ? () => alEnviarComando('adelante') : null,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BotonDireccion(
                        tooltip: 'Izquierda',
                        icono: Icons.keyboard_arrow_left_rounded,
                        onPressed: habilitado ? () => alEnviarComando('izq') : null,
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: FilledButton(
                          onPressed: habilitado ? () => alEnviarComando('parar') : null,
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: esquema.error,
                            foregroundColor: esquema.onError,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Tooltip(
                            message: 'Parar',
                            child: Icon(Icons.stop_rounded, size: 28),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BotonDireccion(
                        tooltip: 'Derecha',
                        icono: Icons.keyboard_arrow_right_rounded,
                        onPressed: habilitado ? () => alEnviarComando('der') : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _BotonDireccion(
                    tooltip: 'Atrás',
                    icono: Icons.keyboard_arrow_down_rounded,
                    onPressed: habilitado ? () => alEnviarComando('atras') : null,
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

class _BotonDireccion extends StatelessWidget {
  const _BotonDireccion({
    required this.tooltip,
    required this.icono,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icono;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: FilledButton.tonal(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Tooltip(message: tooltip, child: Icon(icono, size: 30)),
      ),
    );
  }
}
