import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'cliente_backend.dart';

/// Sesión iniciada en el backend.
class Sesion {
  const Sesion({required this.token, required this.usuario});
  final String token;
  final UsuarioBackend usuario;
}

/// Almacén clave-valor cifrado. Abstracto para usar uno en memoria en las pruebas.
abstract class AlmacenSeguro {
  Future<String?> leer(String clave);
  Future<void> escribir(String clave, String valor);
  Future<void> borrar(String clave);
}

/// Implementación real: Keystore en Android, Keychain en iOS.
class AlmacenSeguroDispositivo implements AlmacenSeguro {
  static const _almacen = FlutterSecureStorage();

  @override
  Future<String?> leer(String clave) => _almacen.read(key: clave);

  @override
  Future<void> escribir(String clave, String valor) => _almacen.write(key: clave, value: valor);

  @override
  Future<void> borrar(String clave) => _almacen.delete(key: clave);
}

/// Guarda y recupera la sesión en el almacén cifrado.
class RepositorioSesion {
  RepositorioSesion(this._almacen);

  static const _kToken = 'sesion_token';
  static const _kUsuario = 'sesion_usuario';

  final AlmacenSeguro _almacen;

  Future<Sesion?> cargar() async {
    try {
      final token = await _almacen.leer(_kToken);
      final usuario = await _almacen.leer(_kUsuario);
      if (token == null || usuario == null) return null;
      return Sesion(
        token: token,
        usuario: UsuarioBackend.fromJson(jsonDecode(usuario) as Map<String, dynamic>),
      );
    } catch (_) {
      // Datos dañados (p. ej. tras restaurar un respaldo): se pide iniciar sesión de nuevo.
      await cerrar();
      return null;
    }
  }

  Future<void> guardar(Sesion s) async {
    await _almacen.escribir(_kToken, s.token);
    await _almacen.escribir(_kUsuario, jsonEncode(s.usuario.toJson()));
  }

  Future<void> cerrar() async {
    await _almacen.borrar(_kToken);
    await _almacen.borrar(_kUsuario);
  }
}
