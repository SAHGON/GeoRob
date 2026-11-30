import 'package:flutter/material.dart';

import '../../servicios/cliente_carro.dart';
import '../../servicios/wifi_carro.dart';
import 'paso_base.dart';

enum _Prueba { inicial, probando, conectado, error }

/// Lista las redes cercanas para conectarse al carro y prueba la conexión.
/// Es opcional: se puede continuar sin conectarse.
class PasoConexion extends StatefulWidget {
  const PasoConexion({
    super.key,
    required this.controladorIp,
    required this.crearCliente,
    required this.wifi,
  });

  final TextEditingController controladorIp;
  final ClienteCarro Function(String ip) crearCliente;
  final WifiCarro wifi;

  @override
  State<PasoConexion> createState() => _PasoConexionState();
}

class _PasoConexionState extends State<PasoConexion> {
  // Lista de redes
  bool _buscando = false;
  List<RedWifi> _redes = const [];
  String? _errorEscaneo;
  String? _conectandoA;
  String? _redActual;
  String? _errorConexionWifi;

  // Prueba contra el carro
  _Prueba _prueba = _Prueba.inicial;
  String _mensaje = '';

  @override
  void initState() {
    super.initState();
    if (widget.wifi.soportado) _buscar();
  }

  Future<void> _buscar() async {
    setState(() {
      _buscando = true;
      _errorEscaneo = null;
    });
    final resultado = await widget.wifi.escanear();
    final actual = await widget.wifi.redActual();
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _redes = resultado.redes;
      _errorEscaneo = resultado.error;
      _redActual = actual;
    });
  }

  Future<void> _elegir(RedWifi red) async {
    String clave = '';
    if (red.esCarro) {
      clave = claveCarro;
    } else if (red.segura) {
      final escrita = await _pedirClave(red.ssid);
      if (escrita == null) return; // canceló
      clave = escrita;
    }
    setState(() {
      _conectandoA = red.ssid;
      _errorConexionWifi = null;
    });
    final ok = await widget.wifi.conectar(red.ssid, clave);
    if (!mounted) return;
    setState(() {
      _conectandoA = null;
      if (ok) {
        _redActual = red.ssid;
      } else {
        _errorConexionWifi =
            'No se pudo conectar a "${red.ssid}". Revisa la clave o acércate a la red.';
      }
    });
    if (ok) {
      if (red.esCarro) widget.controladorIp.text = '192.168.4.1';
      await _probar();
    }
  }

  Future<String?> _pedirClave(String ssid) => showDialog<String>(
    context: context,
    builder: (_) => _DialogoClave(ssid: ssid),
  );

  Future<void> _probar() async {
    FocusScope.of(context).unfocus();
    setState(() => _prueba = _Prueba.probando);
    final cliente = widget.crearCliente(widget.controladorIp.text);
    try {
      final info = await cliente.info();
      if (!mounted) return;
      setState(() {
        _prueba = _Prueba.conectado;
        _mensaje =
            '¡Conectado! Carro ${info.bootId} '
            '(${info.red == 'ap' ? 'red propia' : 'hotspot'}).';
      });
    } on ErrorCarro catch (e) {
      if (!mounted) return;
      setState(() {
        _prueba = _Prueba.error;
        _mensaje = e.mensaje;
      });
    } finally {
      cliente.cerrar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PasoBase(
      icono: Icons.wifi_rounded,
      etiqueta: 'CONEXIÓN OPCIONAL',
      titulo: 'Conecta el teléfono al carro',
      descripcion: widget.wifi.soportado
          ? 'Enciende el carro y elige la red "$ssidCarro". Puedes hacerlo ahora o después.'
          : 'El carro crea su propia red WiFi. Puedes conectarte ahora o después.',
      children: [
        if (widget.wifi.soportado) _listaRedes(context) else const _InstruccionesManuales(),
        const SizedBox(height: 16),
        _pruebaConexion(context),
        if (widget.wifi.soportado) ...[
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            child: const ExpansionTile(
              title: Text('Conectar manualmente'),
              leading: Icon(Icons.help_outline_rounded),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [_InstruccionesManuales()],
            ),
          ),
        ],
      ],
    );
  }

  Widget _listaRedes(BuildContext context) {
    final tema = Theme.of(context);
    final carroVisible = _redes.any((r) => r.esCarro);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text('Redes cercanas', style: tema.textTheme.titleMedium),
            trailing: _buscando
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: 'Buscar de nuevo',
                    onPressed: _buscar,
                    icon: const Icon(Icons.refresh),
                  ),
          ),
          const Divider(height: 1),
          if (_errorEscaneo != null)
            _Aviso(icono: Icons.location_off, texto: _errorEscaneo!, color: tema.colorScheme.error)
          else if (!_buscando && _redes.isEmpty)
            const _Aviso(icono: Icons.wifi_off, texto: 'No se encontraron redes.')
          else ...[
            if (!_buscando && !carroVisible)
              const _Aviso(
                icono: Icons.info_outline,
                texto:
                    'No aparece "$ssidCarro": enciende el carro, espera unos segundos '
                    'y busca de nuevo.',
              ),
            for (final red in _redes) _filaRed(context, red),
          ],
          if (_errorConexionWifi != null)
            _Aviso(
              icono: Icons.error_outline,
              texto: _errorConexionWifi!,
              color: tema.colorScheme.error,
            ),
        ],
      ),
    );
  }

  Widget _filaRed(BuildContext context, RedWifi red) {
    final esquema = Theme.of(context).colorScheme;
    final conectada = _redActual == red.ssid;
    final conectando = _conectandoA == red.ssid;
    final detalles = [
      if (red.esCarro) 'Carro',
      red.es5Ghz ? '5 GHz' : '2.4 GHz',
      if (conectada) 'Conectada',
    ].join(' · ');
    return ListTile(
      key: ValueKey('red-${red.ssid}'),
      tileColor: red.esCarro ? esquema.primaryContainer : null,
      leading: Icon(_iconoSenal(red.barras)),
      title: Text(red.ssid),
      subtitle: Text(detalles),
      trailing: conectando
          ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : conectada
          ? Icon(Icons.check_circle, color: esquema.primary)
          : red.segura
          ? const Icon(Icons.lock_outline, size: 18)
          : null,
      enabled: _conectandoA == null,
      onTap: conectada ? null : () => _elegir(red),
    );
  }

  Widget _pruebaConexion(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Probar comunicación',
              style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.controladorIp,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Dirección del carro',
                helperText: 'Ej. 192.168.4.1 o IP:8080',
                prefixIcon: Icon(Icons.router_rounded),
              ),
              onSubmitted: (_) => _probar(),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: _prueba == _Prueba.probando ? null : _probar,
              icon: _prueba == _Prueba.probando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_check_rounded),
              label: Text(_prueba == _Prueba.probando ? 'Probando…' : 'Probar conexión'),
            ),
            if (_prueba == _Prueba.conectado || _prueba == _Prueba.error) ...[
              const SizedBox(height: 14),
              Card(
                color: _prueba == _Prueba.conectado
                    ? esquema.primaryContainer
                    : esquema.errorContainer,
                child: ListTile(
                  leading: Icon(
                    _prueba == _Prueba.conectado ? Icons.check_circle : Icons.error_outline,
                  ),
                  title: Text(_mensaje),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

IconData _iconoSenal(int barras) => switch (barras) {
  4 => Icons.wifi,
  3 => Icons.wifi,
  2 => Icons.wifi_2_bar,
  1 => Icons.wifi_1_bar,
  _ => Icons.signal_wifi_0_bar,
};

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icono, color: color),
      title: Text(texto, style: TextStyle(color: color)),
    );
  }
}

class _InstruccionesManuales extends StatelessWidget {
  const _InstruccionesManuales();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _Instruccion(numero: 1, texto: 'Enciende el carro y espera unos segundos.'),
        _Instruccion(
          numero: 2,
          texto:
              'En los ajustes WiFi del teléfono, conéctate a la red "$ssidCarro" '
              '(clave: $claveCarro).',
        ),
        _Instruccion(
          numero: 3,
          texto:
              'Si el teléfono avisa "sin internet", elige mantener la conexión. '
              'Tus datos móviles seguirán funcionando.',
        ),
      ],
    );
  }
}

class _Instruccion extends StatelessWidget {
  const _Instruccion({required this.numero, required this.texto});

  final int numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(radius: 14, child: Text('$numero')),
      title: Text(texto),
    );
  }
}

/// Pide la clave de una red. Es dueño de su controlador para liberarlo
/// solo cuando el diálogo ya se cerró por completo.
class _DialogoClave extends StatefulWidget {
  const _DialogoClave({required this.ssid});

  final String ssid;

  @override
  State<_DialogoClave> createState() => _DialogoClaveState();
}

class _DialogoClaveState extends State<_DialogoClave> {
  final _clave = TextEditingController();

  @override
  void dispose() {
    _clave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Clave de "${widget.ssid}"'),
      content: TextField(
        controller: _clave,
        autofocus: true,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Clave'),
        onSubmitted: (t) => Navigator.pop(context, t),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _clave.text),
          child: const Text('Conectar'),
        ),
      ],
    );
  }
}
