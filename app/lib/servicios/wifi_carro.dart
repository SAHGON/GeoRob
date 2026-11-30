import 'dart:io';

import 'package:wifi_iot/wifi_iot.dart';
import 'package:wifi_scan/wifi_scan.dart';

/// Nombre y clave de la red que crea el carro (modo AP del firmware).
const ssidCarro = 'CarritoHumedad';
const claveCarro = 'carrito123';

/// Una red WiFi visible.
class RedWifi {
  const RedWifi({
    required this.ssid,
    required this.nivelDbm,
    required this.frecuenciaMhz,
    required this.segura,
  });

  final String ssid;
  final int nivelDbm;
  final int frecuenciaMhz;
  final bool segura;

  bool get esCarro => ssid == ssidCarro;
  bool get es5Ghz => frecuenciaMhz >= 4900;

  /// 0 a 4 rayitas de señal.
  int get barras {
    if (nivelDbm >= -55) return 4;
    if (nivelDbm >= -67) return 3;
    if (nivelDbm >= -78) return 2;
    if (nivelDbm >= -88) return 1;
    return 0;
  }
}

/// Resultado de buscar redes: la lista o el motivo por el que no se pudo.
class ResultadoEscaneo {
  const ResultadoEscaneo.ok(this.redes) : error = null;
  const ResultadoEscaneo.error(this.error) : redes = const [];

  final List<RedWifi> redes;
  final String? error;
}

/// Acceso al WiFi del teléfono. Es abstracto para poder usar uno falso en las pruebas.
abstract class WifiCarro {
  /// false en iOS: el sistema no permite listar redes.
  bool get soportado;

  /// Busca redes cercanas (pide permiso de ubicación si hace falta).
  Future<ResultadoEscaneo> escanear();

  /// Se conecta a la red y hace que el tráfico de la app pase por ella.
  Future<bool> conectar(String ssid, String clave);

  /// Nombre de la red a la que está conectado el teléfono, si se sabe.
  Future<String?> redActual();

  /// true: el tráfico de la app va por la red del carro (sin internet).
  /// false: va por la red normal (para el backend). No se pueden usar ambas a la vez.
  Future<void> usarRedDelCarro(bool usar);
}

/// Ordena: primero el carro, luego por señal; quita nombres vacíos y repetidos.
List<RedWifi> ordenarRedes(Iterable<RedWifi> redes) {
  final mejores = <String, RedWifi>{};
  for (final r in redes) {
    if (r.ssid.trim().isEmpty) continue;
    final previa = mejores[r.ssid];
    if (previa == null || r.nivelDbm > previa.nivelDbm) mejores[r.ssid] = r;
  }
  return mejores.values.toList()..sort((a, b) {
    if (a.esCarro != b.esCarro) return a.esCarro ? -1 : 1;
    return b.nivelDbm.compareTo(a.nivelDbm);
  });
}

/// Implementación real con `wifi_scan` (listar) y `wifi_iot` (conectar).
class WifiCarroAndroid implements WifiCarro {
  @override
  bool get soportado => Platform.isAndroid;

  @override
  Future<ResultadoEscaneo> escanear() async {
    if (!soportado) {
      return const ResultadoEscaneo.error('Este teléfono no permite listar redes desde la app.');
    }
    final scan = WiFiScan.instance;
    final puedeLeer = await scan.canGetScannedResults(askPermissions: true);
    final problema = _motivo(puedeLeer);
    if (problema != null) return ResultadoEscaneo.error(problema);

    // Android limita los escaneos (4 cada 2 min); si lo rechaza, usamos el último resultado.
    if (await scan.canStartScan(askPermissions: false) == CanStartScan.yes) {
      await scan.startScan();
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    final puntos = await scan.getScannedResults();
    return ResultadoEscaneo.ok(
      ordenarRedes(
        puntos.map(
          (p) => RedWifi(
            ssid: p.ssid,
            nivelDbm: p.level,
            frecuenciaMhz: p.frequency,
            segura: p.capabilities.contains('WPA') || p.capabilities.contains('WEP'),
          ),
        ),
      ),
    );
  }

  String? _motivo(CanGetScannedResults c) => switch (c) {
    CanGetScannedResults.yes => null,
    CanGetScannedResults.noLocationServiceDisabled =>
      'Activa la ubicación del teléfono: Android la exige para buscar redes WiFi.',
    CanGetScannedResults.noLocationPermissionDenied ||
    CanGetScannedResults.noLocationPermissionRequired ||
    CanGetScannedResults.noLocationPermissionUpgradeAccuracy =>
      'Se necesita el permiso de ubicación (precisa) para buscar redes. '
          'No se usa tu ubicación.',
    CanGetScannedResults.notSupported => 'Este teléfono no permite listar redes desde la app.',
  };

  @override
  Future<bool> conectar(String ssid, String clave) async {
    final ok = await WiFiForIoTPlugin.connect(
      ssid,
      password: clave.isEmpty ? null : clave,
      security: clave.isEmpty ? NetworkSecurity.NONE : NetworkSecurity.WPA,
      joinOnce: true,
      withInternet: false,
      timeoutInSeconds: 30,
    );
    // La red del carro no tiene internet: sin esto Android mandaría el tráfico por datos móviles.
    if (ok) await usarRedDelCarro(true);
    return ok;
  }

  @override
  Future<void> usarRedDelCarro(bool usar) async {
    if (soportado) await WiFiForIoTPlugin.forceWifiUsage(usar);
  }

  @override
  Future<String?> redActual() async {
    if (!soportado) return null;
    final ssid = await WiFiForIoTPlugin.getSSID();
    if (ssid == null || ssid == '<unknown ssid>') return null;
    return ssid.replaceAll('"', '');
  }
}
