import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class UsuarioBackend {
  const UsuarioBackend({required this.id, required this.email, required this.nombre});

  factory UsuarioBackend.fromJson(Map<String, dynamic> j) => UsuarioBackend(
    id: (j['id'] as num).toInt(),
    email: j['email'] as String,
    nombre: j['nombre'] as String,
  );

  final int id;
  final String email;
  final String nombre;

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'nombre': nombre};
}

/// Token + usuario que devuelven registro e inicio de sesión.
class RespuestaSesion {
  const RespuestaSesion({required this.token, required this.usuario});
  final String token;
  final UsuarioBackend usuario;
}

/// Error con mensaje para mostrar. [status] es null si no hubo respuesta del servidor.
class ErrorBackend implements Exception {
  const ErrorBackend(this.mensaje, {this.status});
  final String mensaje;
  final int? status;

  @override
  String toString() => mensaje;
}

/// Normaliza lo que escribe el usuario: agrega http:// y quita la barra final.
String? normalizarUrlServidor(String texto) {
  var t = texto.trim();
  if (t.isEmpty) return null;
  if (!t.startsWith('http://') && !t.startsWith('https://')) t = 'http://$t';
  t = t.replaceAll(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(t);
  return uri != null && uri.host.isNotEmpty ? t : null;
}

/// Cliente del backend Hono (contrato en Claude.md, sección Backend).
class ClienteBackend {
  ClienteBackend({
    required this.urlBase,
    http.Client? cliente,
    this.tiempoLimite = const Duration(seconds: 8),
  }) : _cliente = cliente ?? http.Client();

  final String urlBase;
  final http.Client _cliente;
  final Duration tiempoLimite;

  Future<RespuestaSesion> registrar({
    required String email,
    required String nombre,
    required String clave,
  }) => _sesion('/api/auth/registro', {'email': email, 'nombre': nombre, 'clave': clave});

  Future<RespuestaSesion> iniciarSesion({required String email, required String clave}) =>
      _sesion('/api/auth/login', {'email': email, 'clave': clave});

  /// Crea o confirma un recorrido en el servidor (idempotente por [uuid]).
  Future<void> crearRecorrido({
    required String token,
    required String uuid,
    String? nombre,
    required String inicio,
  }) async {
    await _post(
      '/api/recorridos',
      {'uuid': uuid, 'nombre': nombre, 'inicio': inicio},
      token: token,
    );
  }

  /// Sube un lote de lecturas (máximo 1000). El backend ignora duplicados por `id_local`.
  Future<({int insertadas, int duplicadas})> subirLecturas({
    required String token,
    required String uuid,
    required List<Map<String, dynamic>> lecturas,
  }) async {
    final j = await _post('/api/recorridos/$uuid/lecturas', lecturas, token: token);
    return (
      insertadas: (j['insertadas'] as num?)?.toInt() ?? 0,
      duplicadas: (j['duplicadas'] as num?)?.toInt() ?? 0,
    );
  }

  Future<RespuestaSesion> _sesion(String ruta, Map<String, String> cuerpo) async {
    final j = await _post(ruta, cuerpo);
    return RespuestaSesion(
      token: j['token'] as String,
      usuario: UsuarioBackend.fromJson(j['usuario'] as Map<String, dynamic>),
    );
  }

  Future<Map<String, dynamic>> _post(String ruta, Object cuerpo, {String? token}) async {
    final uri = Uri.tryParse('$urlBase$ruta');
    if (uri == null || uri.host.isEmpty) {
      throw const ErrorBackend('La dirección del servidor no es válida.');
    }
    final http.Response res;
    try {
      res = await _cliente
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(cuerpo),
          )
          .timeout(tiempoLimite);
    } on TimeoutException {
      throw const ErrorBackend(
        'El servidor no respondió. Revisa la dirección y que estés en la misma red WiFi que la PC.',
      );
    } on SocketException {
      throw const ErrorBackend(
        'No se pudo conectar con el servidor. ¿Está encendido y en la misma red WiFi?',
      );
    } on http.ClientException {
      throw const ErrorBackend(
        'No se pudo conectar con el servidor. ¿Está encendido y en la misma red WiFi?',
      );
    }

    Map<String, dynamic>? json;
    try {
      final d = jsonDecode(res.body);
      if (d is Map<String, dynamic>) json = d;
    } on FormatException {
      // se maneja abajo
    }
    if (res.statusCode >= 200 && res.statusCode < 300 && json != null) return json;
    final mensaje = json?['error'];
    throw ErrorBackend(
      mensaje is String ? mensaje : 'El servidor respondió con un error (HTTP ${res.statusCode}).',
      status: res.statusCode,
    );
  }

  void cerrar() => _cliente.close();
}
