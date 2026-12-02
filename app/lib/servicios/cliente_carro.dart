import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Respuesta de `GET /` del firmware.
class InfoCarro {
  const InfoCarro({
    required this.nombre,
    required this.bootId,
    required this.red,
    required this.ip,
  });

  factory InfoCarro.fromJson(Map<String, dynamic> json) => InfoCarro(
    nombre: json['nombre'] as String? ?? '',
    bootId: json['boot_id'] as String? ?? '',
    red: json['red'] as String? ?? '',
    ip: json['ip'] as String? ?? '',
  );

  final String nombre;
  final String bootId;

  /// `ap` (red propia del carro) o `hotspot`.
  final String red;
  final String ip;
}

/// Respuesta de `GET /state` del firmware.
class EstadoCarro {
  const EstadoCarro({
    required this.ts,
    required this.bootId,
    required this.modo,
    required this.x,
    required this.y,
    required this.rumbo,
    this.humedad,
    this.temp,
    this.distancia,
    required this.obstaculo,
  });

  factory EstadoCarro.fromJson(Map<String, dynamic> j) {
    final pos = j['pos'] as Map<String, dynamic>? ?? const {};
    return EstadoCarro(
      ts: (j['ts'] as num?)?.toInt() ?? 0,
      bootId: j['boot_id'] as String? ?? '',
      modo: j['modo'] as String? ?? 'parado',
      x: (pos['x'] as num?)?.toDouble() ?? 0,
      y: (pos['y'] as num?)?.toDouble() ?? 0,
      rumbo: (j['rumbo'] as num?)?.toInt() ?? 0,
      humedad: (j['humedad'] as num?)?.toDouble(),
      temp: (j['temp'] as num?)?.toDouble(),
      distancia: (j['distancia'] as num?)?.toDouble(),
      obstaculo: j['obstaculo'] as bool? ?? false,
    );
  }

  final int ts;
  final String bootId;

  /// `auto`, `manual` o `parado`.
  final String modo;
  final double x;
  final double y;
  final int rumbo;
  final double? humedad;
  final double? temp;
  final double? distancia;
  final bool obstaculo;
}

/// Una lectura devuelta por `GET /readings?desde=<id>`.
class LecturaCarro {
  const LecturaCarro({
    required this.id,
    required this.ts,
    required this.x,
    required this.y,
    this.humedad,
    this.temp,
  });

  factory LecturaCarro.fromJson(Map<String, dynamic> j) => LecturaCarro(
    id: (j['id'] as num).toInt(),
    ts: (j['ts'] as num?)?.toInt() ?? 0,
    x: (j['x'] as num?)?.toDouble() ?? 0,
    y: (j['y'] as num?)?.toDouble() ?? 0,
    humedad: (j['humedad'] as num?)?.toDouble(),
    temp: (j['temp'] as num?)?.toDouble(),
  );

  final int id;
  final int ts;
  final double x;
  final double y;
  final double? humedad;
  final double? temp;
}

/// Error con un mensaje listo para mostrar al usuario.
class ErrorCarro implements Exception {
  const ErrorCarro(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Cliente HTTP del carro (contrato en Claude.md).
class ClienteCarro {
  ClienteCarro({
    required String ip,
    http.Client? cliente,
    this.tiempoLimite = const Duration(seconds: 3),
  }) : _ip = ip.trim(),
       _cliente = cliente ?? http.Client();

  final String _ip;
  final http.Client _cliente;
  final Duration tiempoLimite;

  Uri _uri(String ruta) {
    final uri = Uri.tryParse('http://$_ip$ruta');
    if (_ip.isEmpty || uri == null || uri.host.isEmpty) {
      throw const ErrorCarro('La dirección del carro no es válida.');
    }
    return uri;
  }

  Future<http.Response> _ejecutar(Future<http.Response> Function() peticion) async {
    try {
      return await peticion().timeout(tiempoLimite);
    } on TimeoutException {
      throw const ErrorCarro(
        'El carro no respondió. ¿Está encendido y estás conectado a la red CarritoHumedad?',
      );
    } on SocketException {
      throw const ErrorCarro('No hay conexión con el carro. Conéctate a la red CarritoHumedad.');
    } on http.ClientException {
      throw const ErrorCarro('No hay conexión con el carro. Conéctate a la red CarritoHumedad.');
    }
  }

  /// Verifica que en esa IP responda el carro y devuelve sus datos.
  Future<InfoCarro> info() async {
    final uri = _uri('/');
    final res = await _ejecutar(() => _cliente.get(uri));

    if (res.statusCode != 200) {
      throw ErrorCarro('El carro respondió con un error (HTTP ${res.statusCode}).');
    }
    try {
      final datos = jsonDecode(res.body);
      if (datos is Map<String, dynamic> && datos['nombre'] == 'CarritoHumedad') {
        return InfoCarro.fromJson(datos);
      }
    } on FormatException {
      // cae al error de abajo
    }
    throw const ErrorCarro('En esa dirección responde otro dispositivo, no el carro.');
  }

  /// Obtiene el estado en vivo del carro (`GET /state`).
  Future<EstadoCarro> estado() async {
    final uri = _uri('/state');
    final res = await _ejecutar(() => _cliente.get(uri));
    if (res.statusCode != 200) {
      throw ErrorCarro('Error al leer estado del carro (HTTP ${res.statusCode}).');
    }
    try {
      final datos = jsonDecode(res.body);
      if (datos is Map<String, dynamic>) return EstadoCarro.fromJson(datos);
    } on FormatException {
      // cae al error de abajo
    }
    throw const ErrorCarro('Respuesta inválida del carro en /state.');
  }

  /// Obtiene las lecturas nuevas desde [desde] (`GET /readings?desde=<id>`).
  Future<List<LecturaCarro>> lecturas({int desde = 0}) async {
    final uri = _uri('/readings?desde=$desde');
    final res = await _ejecutar(() => _cliente.get(uri));
    if (res.statusCode != 200) {
      throw ErrorCarro('Error al leer lecturas del carro (HTTP ${res.statusCode}).');
    }
    try {
      final datos = jsonDecode(res.body);
      if (datos is List) {
        return datos
            .whereType<Map<String, dynamic>>()
            .map(LecturaCarro.fromJson)
            .toList();
      }
    } on FormatException {
      // cae al error de abajo
    }
    throw const ErrorCarro('Respuesta inválida del carro en /readings.');
  }

  /// Envía una orden manual: `adelante`, `atras`, `izq`, `der`, `parar`.
  Future<void> enviarComando(String cmd) => _post('/cmd', {'cmd': cmd});

  /// Cambia el modo del carro: `auto` o `manual`.
  Future<void> cambiarModo(String modo) => _post('/mode', {'modo': modo});

  /// Envía una ruta personalizada de cuadrantes (`POST /route`) e inicia el recorrido.
  Future<void> enviarRuta({
    required double anchoM,
    required double largoM,
    required int columnas,
    required int filas,
    required List<(int col, int fila)> ruta,
  }) => _post('/route', {
    'anchoM': anchoM,
    'largoM': largoM,
    'columnas': columnas,
    'filas': filas,
    'ruta': [
      for (final (c, f) in ruta) [c, f],
    ],
  });

  /// Actualiza parámetros del carro (velocidad, parada, tramo y/o cuadrícula de la zona).
  Future<void> configurar({
    int? vel,
    int? distStop,
    int? tramoMs,
    double? anchoM,
    double? largoM,
    int? columnas,
    int? filas,
  }) {
    final cuerpo = <String, Object>{
      'vel': ?vel,
      'distStop': ?distStop,
      'tramoMs': ?tramoMs,
      'anchoM': ?anchoM,
      'largoM': ?largoM,
      'columnas': ?columnas,
      'filas': ?filas,
    };
    return _post('/config', cuerpo);
  }

  Future<void> _post(String ruta, Map<String, Object> cuerpo) async {
    final uri = _uri(ruta);
    final res = await _ejecutar(
      () => _cliente.post(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(cuerpo),
      ),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ErrorCarro('El carro rechazó la orden (HTTP ${res.statusCode}).');
    }
  }

  void cerrar() => _cliente.close();
}
