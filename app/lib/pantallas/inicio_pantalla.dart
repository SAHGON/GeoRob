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
import '../widgets/controles_carro.dart';
import '../widgets/mapa_calor_zona.dart';
import '../widgets/tarjeta_riesgo_plaga.dart';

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

class _InicioPantallaState extends State<InicioPantalla> {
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
    _recorridos = _repoRecorridos.cargar();
    if (_recorridos.isNotEmpty) {
      _recorridoActivoUuid = _recorridos.first.uuid;
      final lecturas = _recorridos.first.lecturas;
      if (lecturas.isNotEmpty) {
        _ultimoIdLectura = lecturas.map((e) => e.idLocal).reduce(math.max);
      }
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
    const pasoLibreCm = 18.0;

    switch (cmd) {
      case 'adelante':
        y = (y - pasoLibreCm).clamp(0, z.largoM * 100 - 1);
        rumbo = 0;
      case 'atras':
        y = (y + pasoLibreCm).clamp(0, z.largoM * 100 - 1);
        rumbo = 180;
      case 'izq':
        x = (x - pasoLibreCm).clamp(0, z.anchoM * 100 - 1);
        rumbo = 270;
      case 'der':
        x = (x + pasoLibreCm).clamp(0, z.anchoM * 100 - 1);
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
            trayectoriaCm: _lecturasActivas.map((l) => (l.x, l.y)).toList(),
            alNuevoRecorrido: _iniciarNuevoRecorrido,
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
          _ResumenRiesgosZona(
            mapa: mapa,
            alElegirCelda: (col, fila) => setState(() {
              _celdaSeleccionada = (col, fila);
              _capa = CapaMapa.riesgo;
              _pestana = 0;
            }),
          ),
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
            obstaculoDetectado: _estado?.obstaculo ?? false,
            distanciaCm: _estado?.distancia,
            zona: widget.ajustes.zona,
            posicionCarroCm: _estado != null ? (_estado!.x, _estado!.y) : null,
            rumboCarro: _estado?.rumbo ?? 0,
            trayectoriaCm: _lecturasActivas.map((l) => (l.x, l.y)).toList(),
            esSimulado: _modoDemo,
            alCambiarModo: _cambiarModo,
            alEnviarComando: _enviarComando,
          ),
        ],
      ),
    );
  }

  Widget _pestanaHistorial() {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final totalPendientes = _recorridos.fold<int>(0, (s, r) => s + r.pendientes);
    final tieneSesion = widget.sesion != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: esquema.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cloud_upload_outlined, color: esquema.primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sincronización con servidor',
                          style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    totalPendientes > 0
                        ? '$totalPendientes ${totalPendientes == 1 ? 'lectura pendiente' : 'lecturas pendientes'} de subir.'
                        : _recorridos.isEmpty
                        ? 'Aún no hay recorridos guardados en este teléfono.'
                        : 'Todas tus lecturas están sincronizadas.',
                    style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _sincronizando ? null : _sincronizarAhora,
                          icon: _sincronizando
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  tieneSesion ? Icons.sync_rounded : Icons.login_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            _sincronizando
                                ? 'Sincronizando…'
                                : tieneSesion
                                ? 'Sincronizar ahora'
                                : 'Iniciar sesión para subir',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _iniciarNuevoRecorrido(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Nuevo'),
                      ),
                    ],
                  ),
                  if (_mensajeSync != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _errorSync
                            ? esquema.errorContainer
                            : esquema.primaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _mensajeSync!,
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: _errorSync
                              ? esquema.onErrorContainer
                              : esquema.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_recorridos.isEmpty)
            Card(
              color: esquema.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.history_rounded, size: 36, color: esquema.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(
                      'Sin recorridos guardados',
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Conecta el carro o usa el Modo demo para registrar tu primer recorrido.',
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            for (final r in _recorridos) ...[
              _TarjetaRecorridoHistorial(
                recorrido: r,
                activo: r.uuid == _recorridoActivoUuid,
                alVerEnMapa: () => setState(() {
                  _recorridoActivoUuid = r.uuid;
                  _celdaSeleccionada = null;
                  _pestana = 0;
                }),
                alExportarCsv: r.lecturas.isEmpty ? null : () => _exportarCsv(r),
                alEliminar: () => _eliminarRecorrido(r.uuid),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Future<void> _editarIp() async {
    final nueva = await mostrarDialogoBuscarCarro(
      context,
      ipActual: widget.ajustes.ipCarro,
      wifi: widget.wifi,
    );
    if (nueva == null || !mounted) return;
    await widget.ajustes.guardarIp(nueva);
    if (_conectado) _detenerConexion();
    if (mounted) setState(() {});
  }

  Future<void> _editarZona() async {
    final nueva = await mostrarDialogoEditarZona(context, widget.ajustes.zona);
    if (nueva == null || !mounted) return;
    await widget.ajustes.guardarZona(nueva);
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
                  trailing: const Icon(Icons.wifi_find_rounded, size: 20),
                  onTap: _editarIp,
                ),
                ListTile(
                  leading: const Icon(Icons.grid_on),
                  title: const Text('Zona'),
                  subtitle: Text(
                    '${_m(z.anchoM)} × ${_m(z.largoM)} m · cuadrícula ${z.columnas}×${z.filas}',
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 20),
                  onTap: _editarZona,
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
          const SizedBox(height: 12),
          TarjetaConfigCarro(
            vel: _vel,
            distStop: _distStop,
            tramoMs: _tramoMs,
            enviando: _enviandoConfig,
            mensaje: _mensajeConfig,
            esError: _errorConfig,
            alCambiarVel: (v) => setState(() => _vel = v),
            alCambiarDistStop: (v) => setState(() => _distStop = v),
            alCambiarTramoMs: (v) => setState(() => _tramoMs = v),
            alEnviar: _aplicarConfigCarro,
          ),
          if (widget.alCambiarTema != null) ...[
            const SizedBox(height: 12),
            Card(
              color: esquema.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_outlined, color: esquema.primary, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Apariencia',
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('Sistema')),
                        ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                        ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro')),
                      ],
                      selected: {widget.temaActual},
                      onSelectionChanged: (s) => widget.alCambiarTema?.call(s.first),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
    final mapa = MapaZona.desdeLecturas(widget.ajustes.zona, _lecturasActivas);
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
          _pestanaHistorial(),
          _pestanaPerfil(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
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

class _ResumenRiesgosZona extends StatefulWidget {
  const _ResumenRiesgosZona({required this.mapa, required this.alElegirCelda});

  final MapaZona mapa;
  final void Function(int col, int fila) alElegirCelda;

  @override
  State<_ResumenRiesgosZona> createState() => _ResumenRiesgosZonaState();
}

class _ResumenRiesgosZonaState extends State<_ResumenRiesgosZona> {
  NivelRiesgo? _filtro;

  @override
  Widget build(BuildContext context) {
    final grupos = <NivelRiesgo, List<CeldaMapa>>{
      NivelRiesgo.bajo: [],
      NivelRiesgo.moderado: [],
      NivelRiesgo.alto: [],
      NivelRiesgo.critico: [],
    };
    for (final fila in widget.mapa.celdas) {
      for (final c in fila) {
        final n = c.riesgo?.nivelRiesgo;
        if (n != null) grupos[n]!.add(c);
      }
    }
    final seleccionadas = _filtro != null ? grupos[_filtro]! : const <CeldaMapa>[];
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
            const SizedBox(height: 10),
            if (grupos.values.any((l) => l.isNotEmpty)) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (grupos[NivelRiesgo.bajo]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.bajo]!.length,
                          child: const ColoredBox(color: Color(0xFF2E7D32)),
                        ),
                      if (grupos[NivelRiesgo.moderado]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.moderado]!.length,
                          child: const ColoredBox(color: Color(0xFFF57F17)),
                        ),
                      if (grupos[NivelRiesgo.alto]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.alto]!.length,
                          child: const ColoredBox(color: Color(0xFFE65100)),
                        ),
                      if (grupos[NivelRiesgo.critico]!.isNotEmpty)
                        Expanded(
                          flex: grupos[NivelRiesgo.critico]!.length,
                          child: const ColoredBox(color: Color(0xFFC62828)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Bajo',
                    cantidad: grupos[NivelRiesgo.bajo]!.length,
                    color: const Color(0xFF2E7D32),
                    seleccionado: _filtro == NivelRiesgo.bajo,
                    alTocar: () => _alternar(NivelRiesgo.bajo),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Moderado',
                    cantidad: grupos[NivelRiesgo.moderado]!.length,
                    color: const Color(0xFFF57F17),
                    seleccionado: _filtro == NivelRiesgo.moderado,
                    alTocar: () => _alternar(NivelRiesgo.moderado),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Alto',
                    cantidad: grupos[NivelRiesgo.alto]!.length,
                    color: const Color(0xFFE65100),
                    seleccionado: _filtro == NivelRiesgo.alto,
                    alTocar: () => _alternar(NivelRiesgo.alto),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContadorRiesgo(
                    etiqueta: 'Crítico',
                    cantidad: grupos[NivelRiesgo.critico]!.length,
                    color: const Color(0xFFC62828),
                    seleccionado: _filtro == NivelRiesgo.critico,
                    alTocar: () => _alternar(NivelRiesgo.critico),
                  ),
                ),
              ],
            ),
            if (seleccionadas.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Toca una celda para verla en el mapa:',
                style: tema.textTheme.labelSmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in seleccionadas.take(12))
                    ActionChip(
                      label: Text(
                        'Celda (${c.columna + 1}, ${c.fila + 1}) · ${c.riesgo!.probabilidadGeneral}%',
                      ),
                      onPressed: () => widget.alElegirCelda(c.columna, c.fila),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _alternar(NivelRiesgo n) {
    setState(() => _filtro = _filtro == n ? null : n);
  }
}

class _ContadorRiesgo extends StatelessWidget {
  const _ContadorRiesgo({
    required this.etiqueta,
    required this.cantidad,
    required this.color,
    required this.seleccionado,
    required this.alTocar,
  });

  final String etiqueta;
  final int cantidad;
  final Color color;
  final bool seleccionado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: color.withValues(alpha: seleccionado ? 0.24 : 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: cantidad > 0 ? alTocar : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: seleccionado ? color : Colors.transparent,
              width: 1.5,
            ),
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
                style: tema.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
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
      ('Cálido y seco', '≥ 25 °C · HR < 55 %', 'Araña roja, mosca blanca, trips', Color(0xFFE65100)),
      ('Templado y húmedo', '18–25 °C · HR ≥ 65 %', 'Mildiu, oídio, botrytis, roya', Color(0xFF1976D2)),
      ('Cálido y húmedo', '> 25 °C · HR ≥ 65 %', 'Riesgo mixto: hongos e insectos', Color(0xFFC62828)),
      ('Frío y húmedo', '< 18 °C · HR ≥ 65 %', 'Babosas, pudrición de raíz', Color(0xFF5E35B1)),
      ('Óptimo', '18–25 °C · HR 45–64 %', 'Riesgo mínimo', Color(0xFF2E7D32)),
    ];
    return Card(
      color: esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Icon(Icons.menu_book_rounded, color: esquema.primary, size: 20),
        visualDensity: VisualDensity.compact,
        title: Text(
          'Referencia climática',
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final (cond, rango, plagas, color) in filas)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              cond,
                              style: tema.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: esquema.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(rango, style: tema.textTheme.labelSmall),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          plagas,
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: esquema.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: conectado ? alDesconectar : alConectar,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: Icon(conectado ? Icons.link_off_rounded : Icons.wifi_rounded, size: 17),
                    label: Text(
                      conectado ? 'Desconectar' : 'Conectar carro',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: alAlternarDemo,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: Icon(modoDemo ? Icons.close_rounded : Icons.science_outlined, size: 17),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: acento.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icono, size: 18, color: acento),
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

/// Tarjeta visual de un recorrido en la pestaña Historial con promedio climático,
/// badge de riesgo dominante y estado de sincronización.
class _TarjetaRecorridoHistorial extends StatelessWidget {
  const _TarjetaRecorridoHistorial({
    required this.recorrido,
    required this.activo,
    required this.alVerEnMapa,
    required this.alExportarCsv,
    required this.alEliminar,
  });

  final RecorridoLocal recorrido;
  final bool activo;
  final VoidCallback alVerEnMapa;
  final VoidCallback? alExportarCsv;
  final VoidCallback alEliminar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    double sumaH = 0;
    int nH = 0;
    double sumaT = 0;
    int nT = 0;
    for (final l in recorrido.lecturas) {
      if (l.humedad != null) {
        sumaH += l.humedad!;
        nH++;
      }
      if (l.temp != null) {
        sumaT += l.temp!;
        nT++;
      }
    }
    final promH = nH > 0 ? sumaH / nH : null;
    final promT = nT > 0 ? sumaT / nT : null;
    final analisis = (promH != null && promT != null)
        ? analizarPlagas(temperatura: promT, humedad: promH)
        : null;

    final colorRiesgo = switch (analisis?.nivelRiesgo) {
      NivelRiesgo.bajo => const Color(0xFF2E7D32),
      NivelRiesgo.moderado => const Color(0xFFF57F17),
      NivelRiesgo.alto => const Color(0xFFE65100),
      NivelRiesgo.critico => const Color(0xFFC62828),
      null => esquema.outline,
    };

    return Card(
      color: activo
          ? esquema.primaryContainer.withValues(alpha: 0.32)
          : esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alVerEnMapa,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorRiesgo.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  recorrido.necesitaSincronizar
                      ? Icons.cloud_queue_rounded
                      : Icons.cloud_done_rounded,
                  color: colorRiesgo,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recorrido.nombre,
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (analisis != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colorRiesgo.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              analisis.nivelRiesgo.etiqueta,
                              style: tema.textTheme.labelSmall?.copyWith(
                                color: colorRiesgo,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        if (promH != null && promT != null)
                          Text(
                            '${promH.round()}% · ${promT.toStringAsFixed(0)}°C',
                            style: tema.textTheme.labelSmall?.copyWith(
                              color: esquema.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        Text(
                          '${recorrido.lecturas.length} lect. · '
                          '${recorrido.necesitaSincronizar ? '${recorrido.pendientes} pendientes' : 'Sincronizado'}',
                          style: tema.textTheme.labelSmall?.copyWith(
                            color: esquema.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Exportar CSV',
                visualDensity: VisualDensity.compact,
                onPressed: alExportarCsv,
                icon: const Icon(Icons.download_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Eliminar recorrido',
                visualDensity: VisualDensity.compact,
                onPressed: alEliminar,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
