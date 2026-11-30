import 'package:carrito_humedad/servicios/sesion.dart';

/// Almacén seguro en memoria para las pruebas.
class AlmacenMemoria implements AlmacenSeguro {
  final datos = <String, String>{};

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> escribir(String clave, String valor) async => datos[clave] = valor;

  @override
  Future<void> borrar(String clave) async => datos.remove(clave);
}

RepositorioSesion repoMemoria([AlmacenMemoria? a]) => RepositorioSesion(a ?? AlmacenMemoria());
