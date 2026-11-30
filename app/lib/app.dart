import 'package:flutter/material.dart';

import 'pantallas/inicio_pantalla.dart';
import 'pantallas/onboarding/onboarding_pantalla.dart';
import 'servicios/ajustes.dart';
import 'servicios/cliente_carro.dart';
import 'servicios/wifi_carro.dart';
import 'tema.dart';

typedef FabricaCliente = ClienteCarro Function(String ip);

class CarritoApp extends StatefulWidget {
  const CarritoApp({super.key, required this.ajustes, this.fabricaCliente, this.wifi});

  final Ajustes ajustes;

  /// Permite inyectar un cliente falso en las pruebas.
  final FabricaCliente? fabricaCliente;

  /// WiFi del teléfono (uno falso en las pruebas).
  final WifiCarro? wifi;

  @override
  State<CarritoApp> createState() => _CarritoAppState();
}

class _CarritoAppState extends State<CarritoApp> {
  late final WifiCarro _wifi = widget.wifi ?? WifiCarroAndroid();
  late bool _mostrarOnboarding = !widget.ajustes.onboardingHecho;

  ClienteCarro _crearCliente(String ip) => widget.fabricaCliente?.call(ip) ?? ClienteCarro(ip: ip);

  Future<void> _repetirOnboarding() async {
    await widget.ajustes.reiniciarOnboarding();
    setState(() => _mostrarOnboarding = true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Carrito Humedad',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      darkTheme: temaOscuro(),
      themeMode: ThemeMode.system,
      home: _mostrarOnboarding
          ? OnboardingPantalla(
              ajustes: widget.ajustes,
              crearCliente: _crearCliente,
              wifi: _wifi,
              alTerminar: () => setState(() => _mostrarOnboarding = false),
            )
          : InicioPantalla(ajustes: widget.ajustes, alRepetirOnboarding: _repetirOnboarding),
    );
  }
}
