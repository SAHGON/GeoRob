import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/telemetry_models.dart';
import 'api_service.dart';

/// UUIDs GATT compatibles con el firmware Freenove ESP32-S3 incluido en firmware_esp32s3/
class BleUuids {
  static const String service = '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
  static const String telemetryChar = 'beb5483e-36e1-4688-b7f5-ea07361b26a8';
  static const String commandChar = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
}

class RobotStateController extends ChangeNotifier {
  final ApiService api = ApiService();

  RegistroTelemetria? ultimaLectura;
  List<RegistroTelemetria> historial = [];
  List<EscenarioSimulado> escenarios = [];

  bool cargando = false;
  bool backendEnLinea = false;
  bool autoSimulacionBackend = false;

  // Estado Bluetooth (Real BLE o Simulado conectado al Backend HonoJS)
  bool modoSimulado = true;
  bool bleConectado = false;
  bool escaneandoBle = false;
  String? nombreDispositivo;
  String? ultimoError;
  final List<String> logs = [];

  // Objetos BLE reales
  BluetoothDevice? _dispositivoBle;
  BluetoothCharacteristic? _charComando;
  StreamSubscription<List<int>>? _notifSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  List<ScanResult> dispositivosEncontrados = [];

  Timer? _pollingTimer;

  RobotStateController() {
    _agregarLog('Sistema iniciado en modo Bluetooth Simulado + Backend HonoJS');
  }

  void _agregarLog(String mensaje) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    logs.insert(0, '[$hh:$mm:$ss] $mensaje');
    if (logs.length > 60) {
      logs.removeLast();
    }
    notifyListeners();
  }

  Future<void> inicializar() async {
    await sincronizarTodo();
    _iniciarPollingSuave();
  }

  void _iniciarPollingSuave() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (modoSimulado && bleConectado) {
        await recibirPaqueteBluetoothSimulado(silencioso: true);
      } else if (backendEnLinea || autoSimulacionBackend) {
        await refrescarActual(silencioso: true);
      }
    });
  }

  Future<void> actualizarUrlBackend(String nuevaUrl) async {
    api.setBaseUrl(nuevaUrl);
    _agregarLog('URL del backend cambiada a: ${api.baseUrl}');
    await sincronizarTodo();
  }

  Future<void> sincronizarTodo() async {
    cargando = true;
    ultimoError = null;
    notifyListeners();

    try {
      backendEnLinea = await api.verificarSalud();
      if (backendEnLinea) {
        ultimaLectura = await api.obtenerTelemetriaActual();
        historial = await api.obtenerHistorial(limit: 15);
        escenarios = await api.obtenerEscenarios();
      }
    } catch (e) {
      backendEnLinea = false;
      ultimoError = 'No se pudo conectar al backend HonoJS (${api.baseUrl}): $e';
      _agregarLog('Error de red: $e');
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<void> refrescarActual({bool silencioso = false}) async {
    try {
      final actual = await api.obtenerTelemetriaActual();
      final hist = await api.obtenerHistorial(limit: 15);
      final cambio = actual.id != ultimaLectura?.id || hist.length != historial.length;
      ultimaLectura = actual;
      historial = hist;
      backendEnLinea = true;
      ultimoError = null;
      if (cambio || !silencioso) {
        notifyListeners();
      }
    } catch (e) {
      if (!silencioso) {
        ultimoError = '$e';
        notifyListeners();
      }
    }
  }

  Future<void> simularEscenario(String? escenarioId) async {
    try {
      cargando = true;
      notifyListeners();
      ultimaLectura = await api.emitirSimulacion(escenarioId: escenarioId);
      historial = await api.obtenerHistorial(limit: 15);
      backendEnLinea = true;
      ultimoError = null;
      _agregarLog(
        'Simulación POST -> ${ultimaLectura!.zona} (${ultimaLectura!.temperatura}°C, ${ultimaLectura!.humedad}% HR)',
      );
    } catch (e) {
      ultimoError = 'Error al simular POST: $e';
      _agregarLog(ultimoError!);
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<void> enviarTelemetriaManual({
    required double humedad,
    required double temperatura,
    required double proximidad,
    required String zona,
  }) async {
    final camBase64 = ultimaLectura?.camaraBase64.isNotEmpty == true
        ? ultimaLectura!.camaraBase64
        : (escenarios.isNotEmpty ? escenarios.first.camaraBase64 : '');
    if (camBase64.isEmpty) {
      ultimoError = 'Sin imagen Base64 disponible aún; sincroniza escenarios primero.';
      notifyListeners();
      return;
    }

    try {
      cargando = true;
      notifyListeners();
      ultimaLectura = await api.enviarTelemetriaPost(
        humedad: humedad,
        temperatura: temperatura,
        sensorProximidad: proximidad,
        camaraBase64: camBase64,
        zona: zona,
      );
      historial = await api.obtenerHistorial(limit: 15);
      _agregarLog('POST manual enviado ($temperatura°C, $humedad%, ${proximidad}cm)');
    } catch (e) {
      ultimoError = '$e';
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<void> toggleAutoSimulacion(bool activo) async {
    try {
      autoSimulacionBackend = await api.toggleAutoSimulacion(activo);
      _agregarLog(
        autoSimulacionBackend
            ? 'Auto-simulación activada en HonoJS (cada 4s)'
            : 'Auto-simulación detenida',
      );
      if (autoSimulacionBackend) {
        await refrescarActual();
      }
      notifyListeners();
    } catch (e) {
      ultimoError = '$e';
      notifyListeners();
    }
  }

  void cambiarModoBluetooth(bool simulado) {
    if (modoSimulado == simulado) return;
    desconectarBluetooth();
    modoSimulado = simulado;
    _agregarLog(
      simulado
          ? 'Cambiado a modo Bluetooth Simulado (puente con Backend HonoJS)'
          : 'Cambiado a modo BLE Real (Freenove ESP32-S3)',
    );
    notifyListeners();
  }

  Future<void> conectarBluetoothSimulado() async {
    modoSimulado = true;
    bleConectado = true;
    nombreDispositivo = 'AgroBot-ESP32S3 (BLE Simulado)';
    _agregarLog('Conectado a $nombreDispositivo');
    await recibirPaqueteBluetoothSimulado();
    notifyListeners();
  }

  Future<void> recibirPaqueteBluetoothSimulado({bool silencioso = false}) async {
    try {
      final pkg = await api.obtenerPaqueteBluetoothSimulado();
      final payload = pkg['payload'] as Map<String, dynamic>;
      final reg = await api.ingestaBluetooth(
        humedad: (payload['humedad'] as num).toDouble(),
        temperatura: (payload['temperatura'] as num).toDouble(),
        sensorProximidad: (payload['sensor_proximidad'] as num).toDouble(),
        camaraBase64: payload['camara']?.toString(),
        zona: payload['zona']?.toString(),
        bateria: (payload['bateria'] as num?)?.round(),
      );
      ultimaLectura = reg;
      historial = await api.obtenerHistorial(limit: 15);
      backendEnLinea = true;
      ultimoError = null;
      if (!silencioso) {
        _agregarLog(
          'BLE RX -> T:${reg.temperatura}°C H:${reg.humedad}% P:${reg.sensorProximidad}cm (guardado vía POST en HonoJS)',
        );
      }
      notifyListeners();
    } catch (e) {
      if (!silencioso) {
        ultimoError = 'Error en paquete BLE simulado: $e';
        _agregarLog(ultimoError!);
        notifyListeners();
      }
    }
  }

  Future<bool> _pedirPermisosBle() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final concedido = statuses.values.any((s) => s.isGranted) ||
        (statuses[Permission.bluetoothConnect]?.isGranted ?? false);
    if (!concedido) {
      ultimoError = 'Permisos de Bluetooth denegados en Android.';
      _agregarLog(ultimoError!);
      notifyListeners();
    }
    return concedido;
  }

  Future<void> escanearBleReal() async {
    ultimoError = null;
    dispositivosEncontrados = [];
    notifyListeners();

    if (!await _pedirPermisosBle()) return;

    try {
      escaneandoBle = true;
      _agregarLog('Escaneando dispositivos BLE cercanos...');
      notifyListeners();

      await _scanSub?.cancel();
      _scanSub = FlutterBluePlus.scanResults.listen((results) {
        dispositivosEncontrados = results;
        notifyListeners();
      });

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 6));
      await Future.delayed(const Duration(seconds: 6));
    } catch (e) {
      ultimoError = 'BLE no disponible en este dispositivo/plataforma: $e';
      _agregarLog(ultimoError!);
    } finally {
      escaneandoBle = false;
      notifyListeners();
    }
  }

  Future<void> conectarBleReal(BluetoothDevice device) async {
    try {
      ultimoError = null;
      _agregarLog('Conectando vía BLE a ${device.platformName}...');
      notifyListeners();

      await FlutterBluePlus.stopScan();
      await device.connect(timeout: const Duration(seconds: 10));
      _dispositivoBle = device;
      bleConectado = true;
      modoSimulado = false;
      nombreDispositivo =
          device.platformName.isNotEmpty ? device.platformName : device.remoteId.str;

      final services = await device.discoverServices();
      for (final service in services) {
        if (service.uuid.toString().toLowerCase() == BleUuids.service) {
          for (final c in service.characteristics) {
            final uuid = c.uuid.toString().toLowerCase();
            if (uuid == BleUuids.telemetryChar) {
              await c.setNotifyValue(true);
              await _notifSub?.cancel();
              _notifSub = c.onValueReceived.listen(_procesarNotificacionBle);
            } else if (uuid == BleUuids.commandChar) {
              _charComando = c;
            }
          }
        }
      }

      _agregarLog('BLE conectado con $nombreDispositivo');
      notifyListeners();
    } catch (e) {
      bleConectado = false;
      ultimoError = 'Error conectando BLE: $e';
      _agregarLog(ultimoError!);
      notifyListeners();
    }
  }

  Future<void> _procesarNotificacionBle(List<int> bytes) async {
    try {
      final text = utf8.decode(bytes);
      _agregarLog('BLE RX raw: $text');
      final map = jsonDecode(text) as Map<String, dynamic>;
      final reg = await api.ingestaBluetooth(
        humedad: (map['humedad'] as num).toDouble(),
        temperatura: (map['temperatura'] as num).toDouble(),
        sensorProximidad: (map['sensor_proximidad'] as num).toDouble(),
        camaraBase64: map['camara']?.toString(),
        zona: map['zona']?.toString() ?? 'ESP32-S3 BLE',
        bateria: (map['bateria'] as num?)?.round(),
      );
      ultimaLectura = reg;
      historial = await api.obtenerHistorial(limit: 15);
      notifyListeners();
    } catch (e) {
      _agregarLog('Paquete BLE no JSON o error de ingesta: $e');
    }
  }

  Future<void> desconectarBluetooth() async {
    await _notifSub?.cancel();
    _notifSub = null;
    _charComando = null;
    if (_dispositivoBle != null) {
      try {
        await _dispositivoBle!.disconnect();
      } catch (_) {}
      _dispositivoBle = null;
    }
    if (bleConectado) {
      _agregarLog('Bluetooth desconectado ($nombreDispositivo)');
    }
    bleConectado = false;
    nombreDispositivo = null;
    notifyListeners();
  }

  Future<String> enviarRutaMovimiento(List<PasoMovimiento> pasos) async {
    if (pasos.isEmpty) {
      throw Exception('Agrega al menos un paso de movimiento');
    }
    final serial = pasos.map((p) => p.toSerialFragment()).join(';');
    String canal = 'simulacion';

    if (bleConectado && !modoSimulado && _charComando != null) {
      await _charComando!.write(utf8.encode(serial), withoutResponse: false);
      canal = 'bluetooth';
      _agregarLog('BLE TX -> $serial');
    } else if (bleConectado && modoSimulado) {
      canal = 'bluetooth';
      _agregarLog('BLE Simulado TX -> $serial');
    } else {
      canal = 'wifi';
      _agregarLog('Backend Wi-Fi TX -> $serial');
    }

    if (backendEnLinea) {
      await api.enviarRuta(pasos, canal: canal);
    }
    return serial;
  }

  Future<void> paroEmergencia() async {
    if (bleConectado && !modoSimulado && _charComando != null) {
      await _charComando!.write(utf8.encode('STOP'), withoutResponse: false);
    }
    _agregarLog('¡PARO DE EMERGENCIA ENVIADO (STOP)!');
    if (backendEnLinea) {
      await api.detenerRobot();
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _scanSub?.cancel();
    _notifSub?.cancel();
    super.dispose();
  }
}
