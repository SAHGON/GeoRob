import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recorridos.dart';

/// Tamaño de la parcela y de la cuadrícula del mapa.
class ConfigZona {
  const ConfigZona({
    required this.anchoM,
    required this.largoM,
    required this.columnas,
    required this.filas,
  });

  static const porDefecto = ConfigZona(anchoM: 4, largoM: 3, columnas: 8, filas: 6);

  final double anchoM;
  final double largoM;
  final int columnas;
  final int filas;

  /// Tamaño de cada celda en centímetros (el carro reporta su posición en cm).
  double get celdaAnchoCm => anchoM * 100 / columnas;
  double get celdaLargoCm => largoM * 100 / filas;

  bool get esValida => anchoM > 0 && largoM > 0 && columnas > 0 && filas > 0;
}

/// Preferencias guardadas en el teléfono.
class Ajustes {
  Ajustes(this._prefs);

  static Future<Ajustes> cargar() async => Ajustes(await SharedPreferences.getInstance());

  /// IP del carro en su propia red WiFi (modo AP).
  static const ipPorDefecto = '192.168.4.1';

  static const _kOnboarding = 'onboarding_hecho';
  static const _kIp = 'ip_carro';
  static const _kAncho = 'zona_ancho_m';
  static const _kLargo = 'zona_largo_m';
  static const _kColumnas = 'zona_columnas';
  static const _kFilas = 'zona_filas';
  static const _kSinCuenta = 'sin_cuenta';
  static const _kVel = 'carro_vel';
  static const _kDistStop = 'carro_dist_stop';
  static const _kTramoMs = 'carro_tramo_ms';
  static const _kTema = 'tema_app';

  static const velPorDefecto = 55;
  static const distStopPorDefecto = 18;
  static const tramoMsPorDefecto = 3000;

  final SharedPreferences _prefs;

  bool get onboardingHecho => _prefs.getBool(_kOnboarding) ?? false;

  String get ipCarro => _prefs.getString(_kIp) ?? ipPorDefecto;

  ConfigZona get zona {
    const d = ConfigZona.porDefecto;
    return ConfigZona(
      anchoM: _prefs.getDouble(_kAncho) ?? d.anchoM,
      largoM: _prefs.getDouble(_kLargo) ?? d.largoM,
      columnas: _prefs.getInt(_kColumnas) ?? d.columnas,
      filas: _prefs.getInt(_kFilas) ?? d.filas,
    );
  }

  Future<void> guardarIp(String ip) => _prefs.setString(_kIp, ip.trim());

  /// El usuario eligió usar la app sin cuenta (no se le vuelve a pedir al abrir).
  bool get sinCuenta => _prefs.getBool(_kSinCuenta) ?? false;
  Future<void> guardarSinCuenta(bool v) => _prefs.setBool(_kSinCuenta, v);

  int get velCarro => _prefs.getInt(_kVel) ?? velPorDefecto;
  int get distStopCarro => _prefs.getInt(_kDistStop) ?? distStopPorDefecto;
  int get tramoMsCarro => _prefs.getInt(_kTramoMs) ?? tramoMsPorDefecto;

  Future<void> guardarConfigCarro({
    required int vel,
    required int distStop,
    required int tramoMs,
  }) async {
    await _prefs.setInt(_kVel, vel);
    await _prefs.setInt(_kDistStop, distStop);
    await _prefs.setInt(_kTramoMs, tramoMs);
  }

  Future<void> guardarZona(ConfigZona z) async {
    await _prefs.setDouble(_kAncho, z.anchoM);
    await _prefs.setDouble(_kLargo, z.largoM);
    await _prefs.setInt(_kColumnas, z.columnas);
    await _prefs.setInt(_kFilas, z.filas);
  }

  Future<void> completarOnboarding() => _prefs.setBool(_kOnboarding, true);

  Future<void> reiniciarOnboarding() => _prefs.setBool(_kOnboarding, false);

  ThemeMode get tema => switch (_prefs.getString(_kTema)) {
    'claro' => ThemeMode.light,
    'oscuro' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> guardarTema(ThemeMode modo) => _prefs.setString(
    _kTema,
    switch (modo) {
      ThemeMode.light => 'claro',
      ThemeMode.dark => 'oscuro',
      ThemeMode.system => 'sistema',
    },
  );

  RepositorioRecorridos crearRepositorioRecorridos() => RepositorioRecorridos(_prefs);
}
