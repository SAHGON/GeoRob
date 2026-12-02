import 'package:flutter/material.dart';

import '../pantallas/onboarding/paso_zona.dart';
import '../servicios/ajustes.dart';
import '../servicios/wifi_carro.dart';

/// Diálogo para buscar el AP del carro y seleccionarlo con un toque
/// (con opción secundaria de IP manual para simulador/pruebas).
Future<String?> mostrarDialogoBuscarCarro(
  BuildContext context, {
  required String ipActual,
  WifiCarro? wifi,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DialogoBuscarCarro(ipInicial: ipActual, wifi: wifi),
  );
}

class _DialogoBuscarCarro extends StatefulWidget {
  const _DialogoBuscarCarro({required this.ipInicial, this.wifi});

  final String ipInicial;
  final WifiCarro? wifi;

  @override
  State<_DialogoBuscarCarro> createState() => _DialogoBuscarCarroState();
}

class _DialogoBuscarCarroState extends State<_DialogoBuscarCarro> {
  late final _ip = TextEditingController(text: widget.ipInicial);
  bool _buscando = false;
  List<RedWifi> _redes = const [];
  String? _error;
  String? _conectandoA;
  String? _redActual;

  bool get _soportaEscaneo => widget.wifi?.soportado ?? false;

  @override
  void initState() {
    super.initState();
    if (_soportaEscaneo) _buscar();
  }

  @override
  void dispose() {
    _ip.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final w = widget.wifi;
    if (w == null) return;
    setState(() {
      _buscando = true;
      _error = null;
    });
    final res = await w.escanear();
    final actual = await w.redActual();
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _redes = res.redes;
      _error = res.error;
      _redActual = actual;
    });
  }

  Future<void> _conectarDirectoCarro() async {
    if (_redActual == ssidCarro) {
      Navigator.pop(context, Ajustes.ipPorDefecto);
      return;
    }
    final w = widget.wifi;
    if (w == null) return;
    setState(() {
      _conectandoA = ssidCarro;
      _error = null;
    });
    final ok = await w.conectar(ssidCarro, claveCarro);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, Ajustes.ipPorDefecto);
    } else {
      setState(() {
        _conectandoA = null;
        _error = 'No se pudo conectar a "$ssidCarro". Verifica que el carro esté encendido.';
      });
    }
  }

  Future<void> _seleccionarRed(RedWifi red) async {
    if (_redActual == red.ssid && red.esCarro) {
      Navigator.pop(context, Ajustes.ipPorDefecto);
      return;
    }
    final w = widget.wifi;
    if (w == null) return;
    setState(() {
      _conectandoA = red.ssid;
      _error = null;
    });
    final clave = red.esCarro ? claveCarro : '';
    final ok = await w.conectar(red.ssid, clave);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, Ajustes.ipPorDefecto);
    } else {
      setState(() {
        _conectandoA = null;
        _error = 'No se pudo conectar a "${red.ssid}". Verifica que el carro esté encendido.';
      });
    }
  }

  void _guardarManual() {
    final v = _ip.text.trim();
    Navigator.pop(context, v.isEmpty ? Ajustes.ipPorDefecto : v);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final redesCarro = _redes.where((r) => r.esCarro).toList();
    final otrasRedes = _redes.where((r) => !r.esCarro).take(5).toList();
    final visibles = [...redesCarro, ...otrasRedes];

    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Buscar carro (AP)')),
          if (_soportaEscaneo)
            IconButton(
              tooltip: 'Buscar de nuevo',
              onPressed: _buscando ? null : _buscar,
              icon: _buscando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_soportaEscaneo) ...[
                FilledButton.icon(
                  onPressed: _conectandoA == null ? _conectarDirectoCarro : null,
                  icon: _conectandoA == ssidCarro
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    _conectandoA == ssidCarro
                        ? 'Conectando a $ssidCarro…'
                        : 'Conectar directo a $ssidCarro',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.error),
                    ),
                  ),
                if (!_buscando && visibles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No se encontraron redes. Enciende el carro y toca refrescar.',
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                    ),
                  )
                else ...[
                  if (!_buscando && redesCarro.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'No aparece "$ssidCarro". Enciende el carro y busca de nuevo.',
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                    ),
                  for (final red in visibles)
                    Card(
                      color: red.esCarro ? esquema.primaryContainer : esquema.surfaceContainerLow,
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        key: ValueKey('ap-${red.ssid}'),
                        dense: true,
                        leading: Icon(
                          red.esCarro ? Icons.agriculture_rounded : Icons.wifi_rounded,
                          color: red.esCarro ? esquema.primary : null,
                        ),
                        title: Text(
                          red.ssid,
                          style: TextStyle(
                            fontWeight: red.esCarro ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (red.esCarro) 'AP del carro',
                            if (_redActual == red.ssid) 'Conectada',
                          ].join(' · '),
                        ),
                        trailing: _conectandoA == red.ssid
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                        enabled: _conectandoA == null,
                        onTap: () => _seleccionarRed(red),
                      ),
                    ),
                ],
              ] else ...[
                Text(
                  'Conéctate en los ajustes WiFi del teléfono a "$ssidCarro" (clave: $claveCarro).',
                  style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.pop(context, Ajustes.ipPorDefecto),
                  icon: const Icon(Icons.wifi_rounded, size: 18),
                  label: const Text('Usar AP del carro (192.168.4.1)'),
                ),
              ],
              const SizedBox(height: 8),
              Theme(
                data: tema.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'IP manual (simulador)',
                    style: tema.textTheme.labelLarge?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                  children: [
                    TextField(
                      controller: _ip,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Dirección IP o host:puerto',
                        helperText: 'Ej. 192.168.4.1 o 192.168.1.50:8080',
                      ),
                      onSubmitted: (_) => _guardarManual(),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _guardarManual,
                        child: const Text('Guardar'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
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
