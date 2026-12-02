import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logica/exportar_csv.dart';
import '../logica/mapa_zona.dart';
import '../logica/riesgo_plaga.dart';
import '../servicios/ajustes.dart';
import '../servicios/cliente_backend.dart';
import '../servicios/cliente_carro.dart';
import '../servicios/recorridos.dart';
import '../servicios/sesion.dart';
import '../servicios/wifi_carro.dart';
import '../widgets/ajustes_perfil.dart';
import '../widgets/mapa_calor_zona.dart';
import '../widgets/tarjeta_riesgo_plaga.dart';
import 'inicio/pestana_control.dart';
import 'inicio/pestana_historial.dart';
import 'inicio/pestana_mapa.dart';
import 'inicio/pestana_perfil.dart';
import 'inicio/pestana_plagas.dart';

/// Pantalla principal de ROMEX con navegación inferior por pestañas:
/// Mapa, Plagas, Control, Historial y Perfil.
class InicioPantalla extends StatefulWidget {
  const InicioPantalla({
    super.key,
    required this.ajustes,
    this.urlBackend,
    required this.sesion,
    this.crearCliente,
    this.crearBackend,
    this.wifi,
    this.temaActual = ThemeMode.system,
    this.alCambiarTema,
    required this.alIniciarSesion,
    required this.alCerrarSesion,
    required this.alRepetirOnboarding,
  });

  final Ajustes ajustes;
  final String? urlBackend;
  final Sesion? sesion;
  final ClienteCarro Function(String ip)? crearCliente;
  final ClienteBackend Function(String url)? crearBackend;
  final WifiCarro? wifi;
  final ThemeMode temaActual;
  final ValueChanged<ThemeMode>? alCambiarTema;
  final VoidCallback alIniciarSesion;
  final VoidCallback alCerrarSesion;
  final VoidCallback alRepetirOnboarding;

  @override
  State<InicioPantalla> createState() => _InicioPantallaState();
}

class _InicioPantallaState extends State<InicioPantalla> with WidgetsBindingObserver {
  int _pestana = 0;

  late final RepositorioRecorridos _repoRecorridos = widget.ajustes.crearRepositorioRecorridos();
  List<RecorridoLocal> _recorridos = [];
  String? _recorridoActivoUuid;
  bool _sincronizando = false;
  String? _mensajeSync;
  bool _errorSync = false;

  ClienteCarro? _cliente;
  Timer? _sondeo;
  bool _consultando = false;
  bool _conectando = false;
  bool _desconectadoManual = false;

  bool _conectado = false;
  bool _modoDemo = false;
  String? _errorCarro;

  EstadoCarro? _estado;
  String? _bootIdActual;
  int _ultimoIdLectura = 0;

  CapaMapa _capa = CapaMapa.humedad;
  (int col, int fila)? _celdaSeleccionada;

  late int _vel = widget.ajustes.velCarro;
  late int _distStop = widget.ajustes.distStopCarro;
  late int _tramoMs = widget.ajustes.tramoMsCarro;
  bool _enviandoConfig = false;
  String? _mensajeConfig;
  bool _errorConfig = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recorridos = _repoRecorridos.cargar();
    if (_recorridos.isNotEmpty) {
      _recorridoActivoUuid = _recorridos.first.uuid;
      final lecturas = _recorridos.first.lecturas;
      if (lecturas.isNotEmpty) {
        _ultimoIdLectura = lecturas.map((e) => e.idLocal).reduce(math.max);
      }
    }
    _verificarWifiYConectar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _desconectadoManual = false;
      _verificarWifiYConectar();
    }
  }

  /// Si el teléfono ya está conectado al AP del carro (`CarritoHumedad`),
  /// enlaza automáticamente sin obligar a pulsar "Conectar carro".
  Future<void> _verificarWifiYConectar() async {
    if (_conectado || _conectando || _modoDemo || _desconectadoManual) return;
    final red = await widget.wifi?.redActual();
    if (!mounted || _conectado || _conectando || _modoDemo || _desconectadoManual) return;
    if (red == ssidCarro) {
      await _conectarCarro(silencioso: true);
    }
  }

  RecorridoLocal? get _recorridoActivo {
    if (_recorridoActivoUuid == null) return null;
    for (final r in _recorridos) {
      if (r.uuid == _recorridoActivoUuid) return r;
    }
    return null;
  }

  List<LecturaCarro> get _lecturasActivas =>
      (_recorridoActivo?.lecturas ?? const []).map((l) => l.aLecturaCarro()).toList();

  void _iniciarNuevoRecorrido({String? nombre}) {
    final nuevo = RecorridoLocal.nuevo(nombre: nombre);
    setState(() {
      _recorridos = [nuevo, ..._recorridos];
      _recorridoActivoUuid = nuevo.uuid;
      _ultimoIdLectura = 0;
      _celdaSeleccionada = null;
    });
    _repoRecorridos.guardar(_recorridos);
  }

  void _agregarLecturasAlActivo(List<LecturaCarro> nuevas, {String? nombreSiNuevo}) {
    if (nuevas.isEmpty) return;
    if (_recorridoActivo == null) {
      final nuevo = RecorridoLocal.nuevo(nombre: nombreSiNuevo);
      _recorridos = [nuevo, ..._recorridos];
      _recorridoActivoUuid = nuevo.uuid;
    }
    final idx = _recorridos.indexWhere((r) => r.uuid == _recorridoActivoUuid);
    if (idx < 0) return;
    final actual = _recorridos[idx];
    final existentes = actual.lecturas.map((e) => e.idLocal).toSet();
    final agregadas = [
      for (final l in nuevas)
        if (!existentes.contains(l.id)) LecturaGuardada.desdeCarro(l),
    ];
    if (agregadas.isEmpty) return;
    final actualizado = actual.copiar(lecturas: [...actual.lecturas, ...agregadas]);
    _recorridos = List<RecorridoLocal>.from(_recorridos)..[idx] = actualizado;
    _ultimoIdLectura = actualizado.lecturas.map((e) => e.idLocal).reduce(math.max);
    _repoRecorridos.guardar(_recorridos);
  }

  Future<void> _sincronizarAhora() async {
    final sesion = widget.sesion;
    final url = normalizarUrlServidor(widget.urlBackend ?? '');
    if (sesion == null) {
      widget.alIniciarSesion();
      return;
    }
    if (url == null) {
      setState(() {
        _errorSync = true;
        _mensajeSync = 'Configura BACKEND_URL en app/.env para sincronizar.';
      });
      return;
    }
    // Antes de hablar con el backend soltamos la red del carro (regla de Claude.md).
    if (_conectado) _detenerConexion();
    await widget.wifi?.usarRedDelCarro(false);

    setState(() {
      _sincronizando = true;
      _mensajeSync = null;
      _errorSync = false;
    });

    final backend = widget.crearBackend?.call(url) ?? ClienteBackend(urlBase: url);
    try {
      final (actualizados, res) = await _repoRecorridos.sincronizar(
        actuales: _recorridos,
        cliente: backend,
        token: sesion.token,
      );
      if (!mounted) return;
      setState(() {
        _recorridos = actualizados;
        if (res.error != null) {
          _errorSync = true;
          _mensajeSync = res.error;
        } else if (res.recorridosSubidos == 0 && res.lecturasSubidas == 0) {
          _errorSync = false;
          _mensajeSync = 'Todos tus recorridos ya estaban sincronizados.';
        } else {
          _errorSync = false;
          _mensajeSync =
              'Sincronizado: ${res.lecturasSubidas} lecturas subidas al servidor.';
        }
      });
    } finally {
      backend.cerrar();
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  void _eliminarRecorrido(String uuid) {
    setState(() {
      _recorridos = _recorridos.where((r) => r.uuid != uuid).toList();
      if (_recorridoActivoUuid == uuid) {
        _recorridoActivoUuid = _recorridos.isNotEmpty ? _recorridos.first.uuid : null;
        _celdaSeleccionada = null;
      }
    });
    _repoRecorridos.guardar(_recorridos);
  }

  Future<void> _exportarCsv(RecorridoLocal recorrido) async {
    final csv = exportarRecorridoACsv(recorrido);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('CSV · ${recorrido.nombre}'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('CSV copiado al portapapeles')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar CSV'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detenerConexion(notificar: false);
    super.dispose();
  }

  ClienteCarro _nuevoCliente() =>
      widget.crearCliente?.call(widget.ajustes.ipCarro) ??
      ClienteCarro(ip: widget.ajustes.ipCarro);

  Future<void> _conectarCarro({bool silencioso = false}) async {
    if (_conectando) return;
    _conectando = true;
    _desconectadoManual = false;
    try {
      _detenerConexion(notificar: false);
      if (mounted) {
        setState(() {
          _modoDemo = false;
          _errorCarro = null;
          _ultimoIdLectura = 0;
          _bootIdActual = null;
          _celdaSeleccionada = null;
        });
      }
      await widget.wifi?.usarRedDelCarro(true);
      _cliente = _nuevoCliente();
      await _actualizarDesdeCarro(silencioso: silencioso);
      if (!mounted) return;
      if (_conectado) {
        unawaited(_sincronizarZonaConCarro(_cliente!));
        _sondeo = Timer.periodic(
          const Duration(milliseconds: 1000),
          (_) => _actualizarDesdeCarro(),
        );
      }
    } finally {
      _conectando = false;
    }
  }

  Future<void> _actualizarDesdeCarro({bool silencioso = false}) async {
    if (_consultando || _cliente == null) return;
    _consultando = true;
    try {
      final est = await _cliente!.estado();
      final cambioBoot =
          _bootIdActual != null && est.bootId.isNotEmpty && est.bootId != _bootIdActual;
      if (cambioBoot) {
        _iniciarNuevoRecorrido();
      }
      _bootIdActual = est.bootId;
      final nuevas = await _cliente!.lecturas(desde: _ultimoIdLectura);
      if (!mounted) return;
      setState(() {
        _conectado = true;
        _errorCarro = null;
        _estado = est;
        if (nuevas.isNotEmpty) {
          _agregarLecturasAlActivo(nuevas);
        }
      });
    } on ErrorCarro catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silencioso) _errorCarro = e.mensaje;
        if (!_conectado) _detenerConexion(notificar: false);
      });
    } finally {
      _consultando = false;
    }
  }

  void _detenerConexion({bool notificar = true, bool manual = false}) {
    if (manual) _desconectadoManual = true;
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
    final demo = RecorridoLocal.nuevo(nombre: 'Recorrido demo');
    setState(() {
      _modoDemo = true;
      _conectado = false;
      _errorCarro = null;
      _recorridos = [demo, ..._recorridos];
      _recorridoActivoUuid = demo.uuid;
      _agregarLecturasAlActivo(lecturasDemo);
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

  /// Envía la cuadrícula actual al ESP32 para que el modo automático recorra por cuadrantes.
  Future<void> _sincronizarZonaConCarro(ClienteCarro c) async {
    final z = widget.ajustes.zona;
    try {
      await c.configurar(
        anchoM: z.anchoM,
        largoM: z.largoM,
        columnas: z.columnas,
        filas: z.filas,
      );
    } on ErrorCarro {
      // Si el firmware/simulador no implementa zona en /config, no bloqueamos el resto.
    }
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
    if (_cliente == null) {
      await _conectarCarro();
      if (_cliente == null) return;
    }
    try {
      if (modo == 'auto') {
        await _sincronizarZonaConCarro(_cliente!);
      }
      await _cliente!.cambiarModo(modo);
      await _actualizarDesdeCarro();
    } on ErrorCarro catch (e) {
      if (mounted) setState(() => _errorCarro = e.mensaje);
    }
  }

  Future<void> _iniciarRutaPatron(List<(int col, int fila)> ruta) async {
    if (ruta.length < 2) return;
    final z = widget.ajustes.zona;
    if (_modoDemo) {
      final nuevas = <LecturaCarro>[];
      var id = _ultimoIdLectura + 1;
      var ts = (_estado?.ts ?? 0) + 1000;
      for (final (col, fila) in ruta) {
        final x = (col + 0.5) * z.celdaAnchoCm;
        final y = (fila + 0.5) * z.celdaLargoCm;
        final (h, t) = _microclimaDemo(z, x, y);
        nuevas.add(LecturaCarro(id: id++, ts: ts, x: x, y: y, humedad: h, temp: t));
        ts += 1500;
      }
      final ultima = nuevas.last;
      setState(() {
        _agregarLecturasAlActivo(nuevas);
        _estado = EstadoCarro(
          ts: ultima.ts,
          bootId: _estado?.bootId ?? 'demo-romex',
          modo: 'manual',
          x: ultima.x,
          y: ultima.y,
          rumbo: _estado?.rumbo ?? 0,
          humedad: ultima.humedad,
          temp: ultima.temp,
          distancia: 64.0,
          obstaculo: false,
        );
      });
      return;
    }
    if (_cliente == null) {
      await _conectarCarro();
      if (_cliente == null) return;
    }
    try {
      await _cliente!.enviarRuta(
        anchoM: z.anchoM,
        largoM: z.largoM,
        columnas: z.columnas,
        filas: z.filas,
        ruta: ruta,
      );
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
    if (_cliente == null) {
      await _conectarCarro();
      if (_cliente == null) return;
    }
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
    const pasoLibreCm = 18.0;

    switch (cmd) {
      case 'adelante':
        y -= pasoLibreCm;
        rumbo = 0;
      case 'atras':
        y += pasoLibreCm;
        rumbo = 180;
      case 'izq':
        x -= pasoLibreCm;
        rumbo = 270;
      case 'der':
        x += pasoLibreCm;
        rumbo = 90;
      case 'parar':
        break;
    }

    final (h, t) = _microclimaDemo(z, x, y);
    final nuevoId = _ultimoIdLectura + 1;
    final nueva = LecturaCarro(id: nuevoId, ts: e.ts + 1000, x: x, y: y, humedad: h, temp: t);
    setState(() {
      if (cmd != 'parar') _agregarLecturasAlActivo([nueva]);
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

  Future<void> _editarIp() async {
    final nueva = await mostrarDialogoBuscarCarro(
      context,
      ipActual: widget.ajustes.ipCarro,
      wifi: widget.wifi,
    );
    if (!mounted) return;
    if (nueva == null) {
      _desconectadoManual = false;
      await _verificarWifiYConectar();
      return;
    }
    await widget.ajustes.guardarIp(nueva);
    if (!mounted) return;
    await _conectarCarro();
    if (mounted) setState(() {});
  }

  Future<void> _editarZona() async {
    final nueva = await mostrarDialogoEditarZona(context, widget.ajustes.zona);
    if (nueva == null || !mounted) return;
    await widget.ajustes.guardarZona(nueva);
    if (_conectado && _cliente != null) {
      unawaited(_sincronizarZonaConCarro(_cliente!));
    }
    if (mounted) setState(() => _celdaSeleccionada = null);
  }

  Future<void> _aplicarConfigCarro() async {
    await widget.ajustes.guardarConfigCarro(
      vel: _vel,
      distStop: _distStop,
      tramoMs: _tramoMs,
    );
    if (_modoDemo) {
      setState(() {
        _errorConfig = false;
        _mensajeConfig = 'Parámetros guardados (modo demo).';
      });
      return;
    }
    setState(() {
      _enviandoConfig = true;
      _mensajeConfig = null;
      _errorConfig = false;
    });
    final temporal = _cliente == null;
    final c = _cliente ?? _nuevoCliente();
    try {
      await c.configurar(vel: _vel, distStop: _distStop, tramoMs: _tramoMs);
      if (!mounted) return;
      setState(() {
        _errorConfig = false;
        _mensajeConfig = 'Parámetros aplicados al carro.';
      });
    } on ErrorCarro catch (e) {
      if (!mounted) return;
      setState(() {
        _errorConfig = true;
        _mensajeConfig = 'Guardado en el teléfono, pero no se pudo enviar al carro: ${e.mensaje}';
      });
    } finally {
      if (temporal) c.cerrar();
      if (mounted) setState(() => _enviandoConfig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lecturasActivas = _lecturasActivas;
    final mapa = MapaZona.desdeLecturas(widget.ajustes.zona, lecturasActivas);
    final trayectoriaCm = lecturasActivas.map((l) => (l.x, l.y)).toList();
    final tarjetaRiesgo = _tarjetaRiesgoActual(mapa);
    final totalPendientes = _recorridos.fold<int>(0, (s, r) => s + r.pendientes);
    var alertasPlaga = 0;
    for (final fila in mapa.celdas) {
      for (final c in fila) {
        final n = c.riesgo?.nivelRiesgo;
        if (n == NivelRiesgo.alto || n == NivelRiesgo.critico) alertasPlaga++;
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0D2818), Color(0xFF1B5E20)],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFFA5D6A7).withValues(alpha: 0.35),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.eco_rounded, color: Color(0xFFA5D6A7), size: 16),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'ROMEX',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          _PillEstado(conectado: _conectado, modoDemo: _modoDemo),
          const SizedBox(width: 6),
          _BotonAccionBarra(
            tooltip: _conectado ? 'Desconectar' : 'Conectar carro',
            icono: _conectado ? Icons.link_off_rounded : Icons.wifi_rounded,
            activo: _conectado,
            onPressed: _conectado ? () => _detenerConexion(manual: true) : _conectarCarro,
          ),
          const SizedBox(width: 6),
          _BotonAccionBarra(
            tooltip: _modoDemo ? 'Salir demo' : 'Modo demo',
            icono: _modoDemo ? Icons.close_rounded : Icons.science_outlined,
            activo: _modoDemo,
            onPressed: _modoDemo ? _detenerConexion : _activarDemo,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: IndexedStack(
        index: _pestana,
        children: [
          PestanaMapa(
            mapa: mapa,
            estado: _estado,
            errorCarro: _errorCarro,
            capa: _capa,
            celdaSeleccionada: _celdaSeleccionada,
            trayectoriaCm: trayectoriaCm,
            alNuevoRecorrido: _iniciarNuevoRecorrido,
            alCambiarCapa: (c) => setState(() => _capa = c),
            alTocarCelda: (col, fila) => setState(() {
              if (_celdaSeleccionada == (col, fila)) {
                _celdaSeleccionada = null;
              } else {
                _celdaSeleccionada = (col, fila);
              }
            }),
            tarjetaRiesgo: tarjetaRiesgo,
          ),
          PestanaPlagas(
            mapa: mapa,
            tarjetaRiesgo: tarjetaRiesgo,
            alElegirCelda: (col, fila) => setState(() {
              _celdaSeleccionada = (col, fila);
              _capa = CapaMapa.riesgo;
              _pestana = 0;
            }),
          ),
          PestanaControl(
            activo: _conectado || _modoDemo,
            esSimulado: _modoDemo,
            zona: widget.ajustes.zona,
            estado: _estado,
            errorCarro: _errorCarro,
            trayectoriaCm: trayectoriaCm,
            alCambiarModo: _cambiarModo,
            alEnviarComando: _enviarComando,
            alIniciarRuta: _iniciarRutaPatron,
          ),
          PestanaHistorial(
            recorridos: _recorridos,
            recorridoActivoUuid: _recorridoActivoUuid,
            tieneSesion: widget.sesion != null,
            sincronizando: _sincronizando,
            mensajeSync: _mensajeSync,
            errorSync: _errorSync,
            alSincronizar: _sincronizarAhora,
            alNuevoRecorrido: () => _iniciarNuevoRecorrido(),
            alVerEnMapa: (r) => setState(() {
              _recorridoActivoUuid = r.uuid;
              _celdaSeleccionada = null;
              _pestana = 0;
            }),
            alExportarCsv: _exportarCsv,
            alEliminarRecorrido: _eliminarRecorrido,
          ),
          PestanaPerfil(
            ajustes: widget.ajustes,
            sesion: widget.sesion,
            urlBackend: widget.urlBackend,
            vel: _vel,
            distStop: _distStop,
            tramoMs: _tramoMs,
            enviandoConfig: _enviandoConfig,
            mensajeConfig: _mensajeConfig,
            errorConfig: _errorConfig,
            temaActual: widget.temaActual,
            alIniciarSesion: widget.alIniciarSesion,
            alCerrarSesion: widget.alCerrarSesion,
            alEditarIp: _editarIp,
            alEditarZona: _editarZona,
            alCambiarVel: (v) => setState(() => _vel = v),
            alCambiarDistStop: (v) => setState(() => _distStop = v),
            alCambiarTramoMs: (v) => setState(() => _tramoMs = v),
            alAplicarConfigCarro: _aplicarConfigCarro,
            alCambiarTema: widget.alCambiarTema,
            alRepetirOnboarding: widget.alRepetirOnboarding,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) {
          setState(() => _pestana = i);
          if (i == 0 || i == 2) {
            _verificarWifiYConectar();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Mapa',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: alertasPlaga > 0,
              label: Text('$alertasPlaga'),
              child: const Icon(Icons.bug_report_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: alertasPlaga > 0,
              label: Text('$alertasPlaga'),
              child: const Icon(Icons.bug_report_rounded),
            ),
            label: 'Plagas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.gamepad_outlined),
            selectedIcon: Icon(Icons.gamepad_rounded),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: totalPendientes > 0,
              label: Text(totalPendientes > 99 ? '99+' : '$totalPendientes'),
              child: const Icon(Icons.history_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: totalPendientes > 0,
              label: Text(totalPendientes > 99 ? '99+' : '$totalPendientes'),
              child: const Icon(Icons.history_rounded),
            ),
            label: 'Historial',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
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

class _BotonAccionBarra extends StatelessWidget {
  const _BotonAccionBarra({
    required this.tooltip,
    required this.icono,
    required this.activo,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icono;
  final bool activo;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: activo
            ? esquema.primaryContainer
            : esquema.surfaceContainerHighest.withValues(alpha: 0.7),
        shape: CircleBorder(
          side: BorderSide(
            color: activo ? esquema.primary.withValues(alpha: 0.5) : esquema.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icono,
              size: 18,
              color: activo ? esquema.onPrimaryContainer : esquema.onSurfaceVariant,
            ),
          ),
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
