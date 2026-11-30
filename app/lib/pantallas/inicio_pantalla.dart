import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logica/mapa_zona.dart';
import '../logica/riesgo_plaga.dart';
import '../servicios/ajustes.dart';
import '../servicios/cliente_carro.dart';
import '../servicios/sesion.dart';
import '../servicios/wifi_carro.dart';
import '../widgets/controles_carro.dart';
import '../widgets/mapa_calor_zona.dart';
import '../widgets/tarjeta_riesgo_plaga.dart';

/// Pantalla principal de ROMEX con navegación inferior por pestañas:
/// Mapa, Plagas, Control y Perfil.
class InicioPantalla extends StatefulWidget {
  const InicioPantalla({
    super.key,
    required this.ajustes,
    this.urlBackend,
    required this.sesion,
    this.crearCliente,
    this.wifi,
    required this.alIniciarSesion,
    required this.alCerrarSesion,
    required this.alRepetirOnboarding,
  });

  final Ajustes ajustes;
  final String? urlBackend;
  final Sesion? sesion;
  final ClienteCarro Function(String ip)? crearCliente;
  final WifiCarro? wifi;
  final VoidCallback alIniciarSesion;
  final VoidCallback alCerrarSesion;
  final VoidCallback alRepetirOnboarding;

  @override
  State<InicioPantalla> createState() => _InicioPantallaState();
}

class _InicioPantallaState extends State<InicioPantalla> {
  int _pestana = 0;

  ClienteCarro? _cliente;
  Timer? _sondeo;
  bool _consultando = false;

  bool _conectado = false;
  bool _modoDemo = false;
  String? _errorCarro;

  EstadoCarro? _estado;
  String? _bootIdActual;
  int _ultimoIdLectura = 0;
  final List<LecturaCarro> _lecturas = [];

  CapaMapa _capa = CapaMapa.humedad;
  (int col, int fila)? _celdaSeleccionada;

  @override
  void dispose() {
    _detenerConexion(notificar: false);
    super.dispose();
  }

  ClienteCarro _nuevoCliente() =>
      widget.crearCliente?.call(widget.ajustes.ipCarro) ??
      ClienteCarro(ip: widget.ajustes.ipCarro);

  Future<void> _conectarCarro() async {
    _detenerConexion(notificar: false);
    setState(() {
      _modoDemo = false;
      _errorCarro = null;
      _lecturas.clear();
      _ultimoIdLectura = 0;
      _bootIdActual = null;
      _celdaSeleccionada = null;
    });
    await widget.wifi?.usarRedDelCarro(true);
    _cliente = _nuevoCliente();
    await _actualizarDesdeCarro();
    if (!mounted) return;
    if (_conectado) {
      _sondeo = Timer.periodic(
        const Duration(milliseconds: 1000),
        (_) => _actualizarDesdeCarro(),
      );
    }
  }

  Future<void> _actualizarDesdeCarro() async {
    if (_consultando || _cliente == null) return;
    _consultando = true;
    try {
      final est = await _cliente!.estado();
      if (_bootIdActual != null && est.bootId.isNotEmpty && est.bootId != _bootIdActual) {
        _lecturas.clear();
        _ultimoIdLectura = 0;
      }
      _bootIdActual = est.bootId;
      final nuevas = await _cliente!.lecturas(desde: _ultimoIdLectura);
      if (!mounted) return;
      setState(() {
        _conectado = true;
        _errorCarro = null;
        _estado = est;
        if (nuevas.isNotEmpty) {
          _lecturas.addAll(nuevas);
          _ultimoIdLectura = nuevas.map((e) => e.id).reduce(math.max);
        }
      });
    } on ErrorCarro catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarro = e.mensaje;
        if (!_conectado) _detenerConexion(notificar: false);
      });
    } finally {
      _consultando = false;
    }
  }

  void _detenerConexion({bool notificar = true}) {
    _sondeo?.cancel();
    _sondeo = null;
    _cliente?.cerrar();
    _cliente = null;
    widget.wifi?.usarRedDelCarro(false);
    if (notificar && mounted) {
      setState(() {
        _conectado = false;
        _modoDemo = false;
        _errorCarro = null;
      });
    }
  }

  void _activarDemo() {
    _detenerConexion(notificar: false);
    final z = widget.ajustes.zona;
    final lecturasDemo = _generarLecturasDemo(z);
    final ultima = lecturasDemo.last;
    setState(() {
      _modoDemo = true;
      _conectado = false;
      _errorCarro = null;
      _lecturas
        ..clear()
        ..addAll(lecturasDemo);
      _ultimoIdLectura = ultima.id;
      _celdaSeleccionada = null;
      _estado = EstadoCarro(
        ts: ultima.ts,
        bootId: 'demo-romex',
        modo: 'manual',
        x: ultima.x,
        y: ultima.y,
        rumbo: 0,
        humedad: ultima.humedad,
        temp: ultima.temp,
        distancia: 64.0,
        obstaculo: false,
      );
    });
  }

  Future<void> _cambiarModo(String modo) async {
    if (_modoDemo && _estado != null) {
      setState(() {
        _estado = EstadoCarro(
          ts: _estado!.ts + 1,
          bootId: _estado!.bootId,
          modo: modo,
          x: _estado!.x,
          y: _estado!.y,
          rumbo: _estado!.rumbo,
          humedad: _estado!.humedad,
          temp: _estado!.temp,
          distancia: _estado!.distancia,
          obstaculo: _estado!.obstaculo,
        );
      });
      return;
    }
    if (_cliente == null) return;
    try {
      await _cliente!.cambiarModo(modo);
      await _actualizarDesdeCarro();
    } on ErrorCarro catch (e) {
      if (mounted) setState(() => _errorCarro = e.mensaje);
    }
  }

  Future<void> _enviarComando(String cmd) async {
    if (_modoDemo && _estado != null) {
      _moverDemo(cmd);
      return;
    }
    if (_cliente == null) return;
    try {
      await _cliente!.enviarComando(cmd);
      await _actualizarDesdeCarro();
    } on ErrorCarro catch (e) {
      if (mounted) setState(() => _errorCarro = e.mensaje);
    }
  }

  void _moverDemo(String cmd) {
    final z = widget.ajustes.zona;
    final e = _estado!;
    var x = e.x;
    var y = e.y;
    var rumbo = e.rumbo;
    final pasoX = z.celdaAnchoCm;
    final pasoY = z.celdaLargoCm;

    switch (cmd) {
      case 'adelante':
        y = (y - pasoY).clamp(0, z.largoM * 100 - 1);
        rumbo = 0;
      case 'atras':
        y = (y + pasoY).clamp(0, z.largoM * 100 - 1);
        rumbo = 180;
      case 'izq':
        x = (x - pasoX).clamp(0, z.anchoM * 100 - 1);
        rumbo = 270;
      case 'der':
        x = (x + pasoX).clamp(0, z.anchoM * 100 - 1);
        rumbo = 90;
      case 'parar':
        break;
    }

    final (h, t) = _microclimaDemo(z, x, y);
    final nuevoId = _ultimoIdLectura + 1;
    final nueva = LecturaCarro(id: nuevoId, ts: e.ts + 1000, x: x, y: y, humedad: h, temp: t);
    setState(() {
      _ultimoIdLectura = nuevoId;
      if (cmd != 'parar') _lecturas.add(nueva);
      _estado = EstadoCarro(
        ts: nueva.ts,
        bootId: e.bootId,
        modo: cmd == 'parar' ? 'parado' : 'manual',
        x: x,
        y: y,
        rumbo: rumbo,
        humedad: h,
        temp: t,
        distancia: 58.0,
        obstaculo: false,
      );
    });
  }

  Widget _tarjetaRiesgoActual(MapaZona mapa) {
    final celdaSel = _celdaSeleccionada != null
        ? mapa.celda(_celdaSeleccionada!.$1, _celdaSeleccionada!.$2)
        : null;
    if (celdaSel != null) {
      return TarjetaRiesgoPlaga(
        titulo: 'Celda (${celdaSel.columna + 1}, ${celdaSel.fila + 1})',
        cantidadLecturas: celdaSel.cantidadLecturas,
        pocasLecturas: celdaSel.pocasLecturas,
        promedioHumedad: celdaSel.promedioHumedad,
        promedioTemp: celdaSel.promedioTemp,
        analisis: celdaSel.riesgo,
        alVerTodo: () => setState(() => _celdaSeleccionada = null),
      );
    }
    return TarjetaRiesgoPlaga(
      titulo: 'Todo el recorrido',
      cantidadLecturas: mapa.totalLecturas,
      pocasLecturas: mapa.pocasLecturasGlobales,
      promedioHumedad: mapa.promedioHumedadGlobal,
      promedioTemp: mapa.promedioTempGlobal,
      analisis: mapa.riesgoGlobal,
    );
  }

  Widget _pestanaMapa(MapaZona mapa) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarraConexion(
            conectado: _conectado,
            modoDemo: _modoDemo,
            error: _errorCarro,
            alConectar: _conectarCarro,
            alDesconectar: _detenerConexion,
            alAlternarDemo: _modoDemo ? _detenerConexion : _activarDemo,
          ),
          const SizedBox(height: 12),
          _TelemetriaActual(estado: _estado),
          const SizedBox(height: 12),
          MapaCalorZona(
            mapa: mapa,
            capa: _capa,
            celdaSeleccionada: _celdaSeleccionada,
            posicionCarroCm: _estado != null ? (_estado!.x, _estado!.y) : null,
            rumboCarro: _estado?.rumbo ?? 0,
            alCambiarCapa: (c) => setState(() => _capa = c),
            alTocarCelda: (col, fila) => setState(() {
              if (_celdaSeleccionada == (col, fila)) {
                _celdaSeleccionada = null;
              } else {
                _celdaSeleccionada = (col, fila);
              }
            }),
          ),
          const SizedBox(height: 12),
          _tarjetaRiesgoActual(mapa),
        ],
      ),
    );
  }

  Widget _pestanaPlagas(MapaZona mapa) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ResumenRiesgosZona(mapa: mapa),
          const SizedBox(height: 12),
          _tarjetaRiesgoActual(mapa),
          const SizedBox(height: 12),
          const _GuiaReglasPlagas(),
        ],
      ),
    );
  }

  Widget _pestanaControl() {
    final activo = _conectado || _modoDemo;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarraConexion(
            conectado: _conectado,
            modoDemo: _modoDemo,
            error: _errorCarro,
            alConectar: _conectarCarro,
            alDesconectar: _detenerConexion,
            alAlternarDemo: _modoDemo ? _detenerConexion : _activarDemo,
          ),
          const SizedBox(height: 12),
          _TelemetriaActual(estado: _estado),
          const SizedBox(height: 12),
          ControlesCarro(
            habilitado: activo,
            modoActual: _estado?.modo ?? 'parado',
            alCambiarModo: _cambiarModo,
            alEnviarComando: _enviarComando,
          ),
          if (_estado != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: ListTile(
                leading: const Icon(Icons.my_location_rounded),
                title: const Text('Posición estimada'),
                subtitle: Text(
                  'X: ${_estado!.x.round()} cm · Y: ${_estado!.y.round()} cm · Rumbo: ${_estado!.rumbo}°',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pestanaPerfil() {
    final z = widget.ajustes.zona;
    final s = widget.sesion;
    final esquema = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: esquema.surfaceContainerLow,
            child: s != null
                ? _FilaCuenta(
                    avatar: CircleAvatar(child: Text(_inicial(s.usuario.nombre))),
                    titulo: s.usuario.nombre,
                    subtitulo: s.usuario.email,
                    accion: 'Cerrar sesión',
                    alTocar: widget.alCerrarSesion,
                  )
                : _FilaCuenta(
                    avatar: const CircleAvatar(child: Icon(Icons.person_off_outlined)),
                    titulo: 'Sin cuenta',
                    subtitulo: 'Los datos quedan solo en el teléfono',
                    accion: 'Iniciar sesión',
                    alTocar: widget.alIniciarSesion,
                  ),
          ),
          const SizedBox(height: 12),
          Card(
            color: esquema.surfaceContainerLow,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.wifi),
                  title: const Text('Carro'),
                  subtitle: Text(widget.ajustes.ipCarro),
                ),
                ListTile(
                  leading: const Icon(Icons.grid_on),
                  title: const Text('Zona'),
                  subtitle: Text(
                    '${_m(z.anchoM)} × ${_m(z.largoM)} m · cuadrícula ${z.columnas}×${z.filas}',
                  ),
                ),
                if (widget.urlBackend != null)
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Servidor'),
                    subtitle: Text(widget.urlBackend!),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: widget.alRepetirOnboarding,
            icon: const Icon(Icons.replay),
            label: const Text('Repetir bienvenida'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mapa = MapaZona.desdeLecturas(widget.ajustes.zona, _lecturas);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.eco_rounded, color: Theme.of(context).colorScheme.primary, size: 22),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'ROMEX',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _PillEstado(conectado: _conectado, modoDemo: _modoDemo),
          ),
        ],
      ),
      body: IndexedStack(
        index: _pestana,
        children: [
          _pestanaMapa(mapa),
          _pestanaPlagas(mapa),
          _pestanaControl(),
          _pestanaPerfil(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Mapa',
          ),
          NavigationDestination(
            icon: Icon(Icons.bug_report_outlined),
            selectedIcon: Icon(Icons.bug_report_rounded),
            label: 'Plagas',
          ),
          NavigationDestination(
            icon: Icon(Icons.gamepad_outlined),
            selectedIcon: Icon(Icons.gamepad_rounded),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

class _ResumenRiesgosZona extends StatelessWidget {
  const _ResumenRiesgosZona({required this.mapa});

  final MapaZona mapa;

  @override
  Widget build(BuildContext context) {
    var bajo = 0;
    var moderado = 0;
    var alto = 0;
    var critico = 0;
    for (final fila in mapa.celdas) {
      for (final c in fila) {
        switch (c.riesgo?.nivelRiesgo) {
          case NivelRiesgo.bajo:
            bajo++;
          case NivelRiesgo.moderado:
            moderado++;
          case NivelRiesgo.alto:
            alto++;
          case NivelRiesgo.critico:
            critico++;
          case null:
            break;
        }
      }
    }
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Distribución de celdas por riesgo',
              style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _ContadorRiesgo('Bajo', bajo, const Color(0xFF2E7D32))),
                const SizedBox(width: 8),
                Expanded(child: _ContadorRiesgo('Moderado', moderado, const Color(0xFFF57F17))),
                const SizedBox(width: 8),
                Expanded(child: _ContadorRiesgo('Alto', alto, const Color(0xFFE65100))),
                const SizedBox(width: 8),
                Expanded(child: _ContadorRiesgo('Crítico', critico, const Color(0xFFC62828))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ContadorRiesgo extends StatelessWidget {
  const _ContadorRiesgo(this.etiqueta, this.cantidad, this.color);

  final String etiqueta;
  final int cantidad;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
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
            style: tema.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ],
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
      ('Cálido y seco', '≥ 25 °C · HR < 55 %', 'Araña roja, mosca blanca, trips'),
      ('Templado y húmedo', '18–25 °C · HR ≥ 65 %', 'Mildiu, oídio, botrytis, roya'),
      ('Cálido y húmedo', '> 25 °C · HR ≥ 65 %', 'Riesgo mixto: hongos e insectos'),
      ('Frío y húmedo', '< 18 °C · HR ≥ 65 %', 'Babosas, pudrición de raíz'),
      ('Óptimo', '18–25 °C · HR 45–64 %', 'Riesgo mínimo'),
    ];
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Referencia climática',
              style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final (cond, rango, plagas) in filas)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$cond ($rango)',
                      style: tema.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      plagas,
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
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

class _PillEstado extends StatelessWidget {
  const _PillEstado({required this.conectado, required this.modoDemo});

  final bool conectado;
  final bool modoDemo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final (texto, color) = conectado
        ? ('En vivo', const Color(0xFF2E7D32))
        : modoDemo
        ? ('Demo', esquema.tertiary)
        : ('Sin conexión', esquema.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            texto,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraConexion extends StatelessWidget {
  const _BarraConexion({
    required this.conectado,
    required this.modoDemo,
    required this.error,
    required this.alConectar,
    required this.alDesconectar,
    required this.alAlternarDemo,
  });

  final bool conectado;
  final bool modoDemo;
  final String? error;
  final VoidCallback alConectar;
  final VoidCallback alDesconectar;
  final VoidCallback alAlternarDemo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Card(
      color: esquema.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: conectado ? alDesconectar : alConectar,
                    icon: Icon(conectado ? Icons.link_off_rounded : Icons.wifi_rounded, size: 18),
                    label: Text(
                      conectado ? 'Desconectar' : 'Conectar carro',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: alAlternarDemo,
                  icon: Icon(modoDemo ? Icons.close_rounded : Icons.science_outlined, size: 18),
                  label: Text(modoDemo ? 'Salir demo' : 'Modo demo'),
                ),
              ],
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Container(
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
            ],
          ],
        ),
      ),
    );
  }
}

class _TelemetriaActual extends StatelessWidget {
  const _TelemetriaActual({required this.estado});

  final EstadoCarro? estado;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final esquema = Theme.of(context).colorScheme;
    final alertaDist = (e?.obstaculo ?? false) || (e?.distancia != null && e!.distancia! < 25);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _TarjetaMetrica(
                icono: Icons.water_drop_rounded,
                etiqueta: 'Humedad',
                valor: e?.humedad != null ? '${e!.humedad!.round()} %' : '--',
                acento: const Color(0xFF1976D2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TarjetaMetrica(
                icono: Icons.thermostat_rounded,
                etiqueta: 'Temperatura',
                valor: e?.temp != null ? '${e!.temp!.toStringAsFixed(1)} °C' : '--',
                acento: const Color(0xFFE65100),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _TarjetaMetrica(
                icono: Icons.sensors_rounded,
                etiqueta: 'Distancia',
                valor: e?.distancia != null ? '${e!.distancia!.round()} cm' : '--',
                acento: alertaDist ? esquema.error : esquema.primary,
                alerta: alertaDist,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TarjetaMetrica(
                icono: Icons.directions_car_rounded,
                etiqueta: 'Modo',
                valor: switch (e?.modo) {
                  'auto' => 'Automático',
                  'manual' => 'Manual',
                  'parado' => 'Parado',
                  _ => 'En espera',
                },
                acento: esquema.primary,
              ),
            ),
          ],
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
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: acento.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icono, size: 20, color: acento),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    etiqueta,
                    style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    valor,
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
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

/// Genera lecturas simuladas con gradientes realistas de humedad y temperatura
/// para que el usuario pueda explorar el mapa y el análisis de plagas sin el carro encendido.
List<LecturaCarro> _generarLecturasDemo(ConfigZona z) {
  final lista = <LecturaCarro>[];
  var id = 1;
  final filasRecorridas = math.max(1, (z.filas * 0.75).ceil());
  for (var f = 0; f < filasRecorridas; f++) {
    for (var c = 0; c < z.columnas; c++) {
      final colReal = f.isEven ? c : z.columnas - 1 - c;
      final x = (colReal + 0.5) * z.celdaAnchoCm;
      final y = (f + 0.5) * z.celdaLargoCm;
      final (hBase, tBase) = _microclimaDemo(z, x, y);
      final repeticiones = f == filasRecorridas - 1 ? 2 : 3;
      for (var r = 0; r < repeticiones; r++) {
        lista.add(
          LecturaCarro(
            id: id,
            ts: id * 3000,
            x: x,
            y: y,
            humedad: (hBase + (r - 1) * 1.5).clamp(15, 95),
            temp: (tBase + (r - 1) * 0.4).clamp(10, 40),
          ),
        );
        id++;
      }
    }
  }
  return lista;
}

(double humedad, double temp) _microclimaDemo(ConfigZona z, double xCm, double yCm) {
  final nx = (xCm / (z.anchoM * 100)).clamp(0.0, 1.0);
  final ny = (yCm / (z.largoM * 100)).clamp(0.0, 1.0);
  final humedad = 32.0 + nx * 52.0 + ny * 6.0;
  final temp = 31.0 - nx * 11.0 + (0.5 - ny) * 3.0;
  return (humedad.clamp(15, 95), temp.clamp(12, 38));
}

/// Avatar + nombre + botón. Con Row/Expanded el texto siempre tiene espacio
/// (como `trailing` de ListTile el botón se comía casi todo el ancho).
class _FilaCuenta extends StatelessWidget {
  const _FilaCuenta({
    required this.avatar,
    required this.titulo,
    required this.subtitulo,
    required this.accion,
    required this.alTocar,
  });

  final Widget avatar;
  final String titulo;
  final String subtitulo;
  final String accion;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: tema.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                Text(
                  subtitulo,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(onPressed: alTocar, child: Text(accion)),
        ],
      ),
    );
  }
}

String _inicial(String nombre) => nombre.trim().isEmpty ? '?' : nombre.trim()[0].toUpperCase();

String _m(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
