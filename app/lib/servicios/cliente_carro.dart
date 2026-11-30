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

  /// Verifica que en esa IP responda el carro y devuelve sus datos.
  Future<InfoCarro> info() async {
    final uri = _uri('/');
    final http.Response res;
    try {
      res = await _cliente.get(uri).timeout(tiempoLimite);
    } on TimeoutException {
      throw const ErrorCarro(
        'El carro no respondió. ¿Está encendido y estás conectado a la red CarritoHumedad?',
      );
    } on SocketException {
      throw const ErrorCarro('No hay conexión con el carro. Conéctate a la red CarritoHumedad.');
    } on http.ClientException {
      throw const ErrorCarro('No hay conexión con el carro. Conéctate a la red CarritoHumedad.');
    }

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

  void cerrar() => _cliente.close();
}
