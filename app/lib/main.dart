import 'package:flutter/material.dart';

import 'app.dart';
import 'servicios/ajustes.dart';
import 'servicios/sesion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ajustes = await Ajustes.cargar();
  final repositorio = RepositorioSesion(AlmacenSeguroDispositivo());
  final sesion = await repositorio.cargar();
  runApp(CarritoApp(ajustes: ajustes, repositorioSesion: repositorio, sesionInicial: sesion));
}
