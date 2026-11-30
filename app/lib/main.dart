import 'package:flutter/material.dart';

import 'app.dart';
import 'servicios/ajustes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ajustes = await Ajustes.cargar();
  runApp(CarritoApp(ajustes: ajustes));
}
