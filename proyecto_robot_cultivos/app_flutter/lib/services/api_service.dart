import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/telemetry_models.dart';

class ApiService {
  String _baseUrl;

  ApiService({String? initialUrl}) : _baseUrl = initialUrl ?? _defaultUrl();

  static String _defaultUrl() {
    if (kIsWeb) {
      final host = Uri.base.host.isNotEmpty ? Uri.base.host : 'localhost';
      return 'http://$host:3000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // 10.0.2.2 apunta al localhost de la PC desde el emulador Android.
      // En teléfono físico, cámbialo en la pestaña Conexión a la IP local de tu PC.
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  String get baseUrl => _baseUrl;

  void setBaseUrl(String url) {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isNotEmpty) {
      _baseUrl = cleaned;
    }
  }

  Future<bool> verificarSalud() async {
    final res = await http
        .get(Uri.parse('$_baseUrl/'))
        .timeout(const Duration(seconds: 4));
    return res.statusCode == 200;
  }

  Future<RegistroTelemetria> obtenerTelemetriaActual() async {
    final res = await http
        .get(Uri.parse('$_baseUrl/api/telemetria/actual'))
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('Error HTTP ${res.statusCode} al obtener telemetría');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return RegistroTelemetria.fromJson(decoded['data'] as Map<String, dynamic>);
  }

  Future<List<RegistroTelemetria>> obtenerHistorial({int limit = 15}) async {
    final res = await http
        .get(Uri.parse('$_baseUrl/api/telemetria/historial?limit=$limit&sin_camara=true'))
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('Error HTTP ${res.statusCode} al obtener historial');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (decoded['data'] as List<dynamic>?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RegistroTelemetria.fromJson)
        .toList();
  }

  Future<List<EscenarioSimulado>> obtenerEscenarios() async {
    final res = await http
        .get(Uri.parse('$_baseUrl/api/simulacion/escenarios'))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw Exception('Error HTTP ${res.statusCode} al obtener escenarios');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (decoded['data'] as List<dynamic>?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(EscenarioSimulado.fromJson)
        .toList();
  }

  Future<RegistroTelemetria> emitirSimulacion({
    String? escenarioId,
    bool variacion = true,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/simulacion/emitir'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            if (escenarioId != null) 'escenarioId': escenarioId,
            'variacion': variacion,
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Error HTTP ${res.statusCode} en simulación');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return RegistroTelemetria.fromJson(decoded['data'] as Map<String, dynamic>);
  }

  Future<bool> toggleAutoSimulacion(bool activo, {int intervaloMs = 4000}) async {
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/simulacion/auto'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'activo': activo, 'intervaloMs': intervaloMs}),
        )
        .timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) {
      throw Exception('No se pudo cambiar auto-simulación');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return decoded['auto_activo'] == true;
  }

  Future<RegistroTelemetria> enviarTelemetriaPost({
    required double humedad,
    required double temperatura,
    required double sensorProximidad,
    required String camaraBase64,
    String zona = 'Prueba Manual',
    String origen = 'simulacion',
  }) async {
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/telemetria'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'humedad': humedad,
            'temperatura': temperatura,
            'sensor_proximidad': sensorProximidad,
            'camara': camaraBase64,
            'zona': zona,
            'origen': origen,
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Error POST telemetría: ${res.body}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return RegistroTelemetria.fromJson(decoded['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> obtenerPaqueteBluetoothSimulado() async {
    final res = await http
        .get(Uri.parse('$_baseUrl/api/bluetooth/paquete-simulado'))
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('Error HTTP ${res.statusCode} obteniendo paquete BLE');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<RegistroTelemetria> ingestaBluetooth({
    required double humedad,
    required double temperatura,
    required double sensorProximidad,
    String? camaraBase64,
    String? zona,
    int? bateria,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/bluetooth/ingesta'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'humedad': humedad,
            'temperatura': temperatura,
            'sensor_proximidad': sensorProximidad,
            if (camaraBase64 != null && camaraBase64.isNotEmpty) 'camara': camaraBase64,
            if (zona != null) 'zona': zona,
            if (bateria != null) 'bateria': bateria,
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Error en ingesta BLE: ${res.body}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return RegistroTelemetria.fromJson(decoded['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> enviarRuta(
    List<PasoMovimiento> pasos, {
    String canal = 'simulacion',
  }) async {
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/comandos/ruta'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'canal': canal,
            'pasos': pasos.map((p) => p.toJson()).toList(),
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Error enviando ruta: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<void> detenerRobot() async {
    await http
        .post(Uri.parse('$_baseUrl/api/comandos/detener'))
        .timeout(const Duration(seconds: 5));
  }
}
