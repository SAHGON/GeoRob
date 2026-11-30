import 'package:flutter/material.dart';

import '../pantallas/onboarding/paso_zona.dart';
import '../servicios/ajustes.dart';

/// Diálogo para editar la IP del carro.
Future<String?> mostrarDialogoEditarIp(BuildContext context, String ipActual) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DialogoEditarIp(ipInicial: ipActual),
  );
}

class _DialogoEditarIp extends StatefulWidget {
  const _DialogoEditarIp({required this.ipInicial});
  final String ipInicial;

  @override
  State<_DialogoEditarIp> createState() => _DialogoEditarIpState();
}

class _DialogoEditarIpState extends State<_DialogoEditarIp> {
  late final _ip = TextEditingController(text: widget.ipInicial);

  @override
  void dispose() {
    _ip.dispose();
    super.dispose();
  }

  void _guardar() {
    final v = _ip.text.trim();
    Navigator.pop(context, v.isEmpty ? Ajustes.ipPorDefecto : v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('IP del carro'),
      content: TextField(
        controller: _ip,
        autofocus: true,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: const InputDecoration(
          labelText: 'Dirección IP o host:puerto',
          helperText: 'Ej. 192.168.4.1 o 192.168.1.50:8080',
        ),
        onSubmitted: (_) => _guardar(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

/// Diálogo para editar el tamaño de la parcela y su cuadrícula.
Future<ConfigZona?> mostrarDialogoEditarZona(BuildContext context, ConfigZona zonaActual) {
  return showDialog<ConfigZona>(
    context: context,
    builder: (_) => _DialogoEditarZona(zonaInicial: zonaActual),
  );
}

class _DialogoEditarZona extends StatefulWidget {
  const _DialogoEditarZona({required this.zonaInicial});
  final ConfigZona zonaInicial;

  @override
  State<_DialogoEditarZona> createState() => _DialogoEditarZonaState();
}

class _DialogoEditarZonaState extends State<_DialogoEditarZona> {
  final _form = GlobalKey<FormState>();
  late final _c = ControladoresZona(widget.zonaInicial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _guardar() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final z = _c.zona;
    if (z != null) Navigator.pop(context, z);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar zona'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _c.ancho,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Ancho (m)'),
                      validator: (t) => leerMetros(t ?? '') == null ? '0.5–100' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _c.largo,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Largo (m)'),
                      validator: (t) => leerMetros(t ?? '') == null ? '0.5–100' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _c.columnas,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Columnas'),
                      validator: (t) => leerCeldas(t ?? '') == null ? '1–30' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _c.filas,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Filas'),
                      validator: (t) => leerCeldas(t ?? '') == null ? '1–30' : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

/// Tarjeta con sliders para calibrar y enviar `POST /config` al ESP32.
class TarjetaConfigCarro extends StatelessWidget {
  const TarjetaConfigCarro({
    super.key,
    required this.vel,
    required this.distStop,
    required this.tramoMs,
    required this.enviando,
    required this.alCambiarVel,
    required this.alCambiarDistStop,
    required this.alCambiarTramoMs,
    required this.alEnviar,
    this.mensaje,
    this.esError = false,
  });

  final int vel;
  final int distStop;
  final int tramoMs;
  final bool enviando;
  final ValueChanged<int> alCambiarVel;
  final ValueChanged<int> alCambiarDistStop;
  final ValueChanged<int> alCambiarTramoMs;
  final VoidCallback alEnviar;
  final String? mensaje;
  final bool esError;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded, color: esquema.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Parámetros del carro',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SliderFila(
              etiqueta: 'Velocidad (PWM)',
              valorTexto: '$vel %',
              valor: vel.toDouble(),
              min: 30,
              max: 100,
              divisiones: 14,
              alCambiar: (v) => alCambiarVel(v.round()),
            ),
            _SliderFila(
              etiqueta: 'Distancia de parada',
              valorTexto: '$distStop cm',
              valor: distStop.toDouble(),
              min: 10,
              max: 60,
              divisiones: 25,
              alCambiar: (v) => alCambiarDistStop(v.round()),
            ),
            _SliderFila(
              etiqueta: 'Duración de tramo',
              valorTexto: '${(tramoMs / 1000).toStringAsFixed(1)} s',
              valor: tramoMs.toDouble(),
              min: 1000,
              max: 8000,
              divisiones: 14,
              alCambiar: (v) => alCambiarTramoMs(v.round()),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: enviando ? null : alEnviar,
              icon: enviando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(enviando ? 'Enviando…' : 'Aplicar al carro'),
            ),
            if (mensaje != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: esError
                      ? esquema.errorContainer
                      : esquema.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  mensaje!,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: esError ? esquema.onErrorContainer : esquema.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SliderFila extends StatelessWidget {
  const _SliderFila({
    required this.etiqueta,
    required this.valorTexto,
    required this.valor,
    required this.min,
    required this.max,
    required this.divisiones,
    required this.alCambiar,
  });

  final String etiqueta;
  final String valorTexto;
  final double valor;
  final double min;
  final double max;
  final int divisiones;
  final ValueChanged<double> alCambiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                etiqueta,
                style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              valorTexto,
              style: tema.textTheme.labelLarge?.copyWith(
                color: tema.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: valor.clamp(min, max),
          min: min,
          max: max,
          divisions: divisiones,
          onChanged: alCambiar,
        ),
      ],
    );
  }
}
