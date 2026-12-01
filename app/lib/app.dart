import 'package:flutter/material.dart';

import 'pantallas/inicio_pantalla.dart';
import 'pantallas/onboarding/onboarding_pantalla.dart';
import 'pantallas/sesion_pantalla.dart';
import 'pantallas/splash_pantalla.dart';
import 'servicios/ajustes.dart';
import 'servicios/cliente_backend.dart';
import 'servicios/cliente_carro.dart';
import 'servicios/sesion.dart';
import 'servicios/wifi_carro.dart';
import 'tema.dart';

typedef FabricaCliente = ClienteCarro Function(String ip);
typedef FabricaBackend = ClienteBackend Function(String url);

/// Flujo: onboarding (primera vez) → sesión (si no hay y no eligió "sin cuenta") → inicio.
class CarritoApp extends StatefulWidget {
  const CarritoApp({
    super.key,
    required this.ajustes,
    required this.repositorioSesion,
    this.sesionInicial,
    this.urlBackend,
    this.mostrarSplash = false,
    this.fabricaCliente,
    this.fabricaBackend,
    this.wifi,
  });

  final Ajustes ajustes;
  final RepositorioSesion repositorioSesion;
  final Sesion? sesionInicial;
  final String? urlBackend;
  final bool mostrarSplash;

  /// Dependencias inyectables para las pruebas.
  final FabricaCliente? fabricaCliente;
  final FabricaBackend? fabricaBackend;
  final WifiCarro? wifi;

  @override
  State<CarritoApp> createState() => _CarritoAppState();
}

class _CarritoAppState extends State<CarritoApp> {
  late final WifiCarro _wifi = widget.wifi ?? WifiCarroAndroid();
  late bool _mostrandoSplash = widget.mostrarSplash;
  late bool _mostrarOnboarding = !widget.ajustes.onboardingHecho;
  late Sesion? _sesion = widget.sesionInicial;
  late bool _pedirSesion = _sesion == null && !widget.ajustes.sinCuenta;
  late ThemeMode _tema = widget.ajustes.tema;

  Future<void> _cambiarTema(ThemeMode modo) async {
    await widget.ajustes.guardarTema(modo);
    setState(() => _tema = modo);
  }

  ClienteCarro _crearCliente(String ip) => widget.fabricaCliente?.call(ip) ?? ClienteCarro(ip: ip);

  ClienteBackend _crearBackend(String url) =>
      widget.fabricaBackend?.call(url) ?? ClienteBackend(urlBase: url);

  Future<void> _repetirOnboarding() async {
    await widget.ajustes.reiniciarOnboarding();
    setState(() => _mostrarOnboarding = true);
  }

  Future<void> _sesionIniciada(Sesion s) async {
    await widget.repositorioSesion.guardar(s);
    setState(() {
      _sesion = s;
      _pedirSesion = false;
    });
  }

  Future<void> _cerrarSesion() async {
    await widget.repositorioSesion.cerrar();
    await widget.ajustes.guardarSinCuenta(false);
    setState(() {
      _sesion = null;
      _pedirSesion = true;
    });
  }

  Widget _pantalla() {
    if (_mostrandoSplash) {
      return SplashPantalla(
        key: const ValueKey('splash'),
        alTerminar: () => setState(() => _mostrandoSplash = false),
      );
    }
    if (_mostrarOnboarding) {
      return OnboardingPantalla(
        ajustes: widget.ajustes,
        crearCliente: _crearCliente,
        wifi: _wifi,
        alTerminar: () => setState(() => _mostrarOnboarding = false),
      );
    }
    if (_pedirSesion) {
      return SesionPantalla(
        ajustes: widget.ajustes,
        urlBackend: widget.urlBackend,
        crearCliente: _crearBackend,
        wifi: _wifi,
        alIniciar: _sesionIniciada,
        alSeguirSinCuenta: () => setState(() => _pedirSesion = false),
      );
    }
    return InicioPantalla(
      ajustes: widget.ajustes,
      urlBackend: widget.urlBackend,
      sesion: _sesion,
      crearCliente: _crearCliente,
      crearBackend: _crearBackend,
      wifi: _wifi,
      temaActual: _tema,
      alCambiarTema: _cambiarTema,
      alIniciarSesion: () => setState(() => _pedirSesion = true),
      alCerrarSesion: _cerrarSesion,
      alRepetirOnboarding: _repetirOnboarding,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ROMEX',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      darkTheme: temaOscuro(),
      themeMode: _tema,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: _pantalla(),
      ),
    );
  }
}
