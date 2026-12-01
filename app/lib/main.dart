import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'servicios/ajustes.dart';
import 'servicios/cliente_backend.dart';
import 'servicios/sesion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  final urlBackend = normalizarUrlServidor(dotenv.env['BACKEND_URL'] ?? '');
  final ajustes = await Ajustes.cargar();
  final repositorio = RepositorioSesion(AlmacenSeguroDispositivo());
  final sesion = await repositorio.cargar();
  runApp(
    CarritoApp(
      ajustes: ajustes,
      repositorioSesion: repositorio,
      sesionInicial: sesion,
      urlBackend: urlBackend,
      mostrarSplash: true,
    ),
  );
}
