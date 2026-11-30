import 'dart:convert';

import 'package:carrito_humedad/app.dart';
import 'package:carrito_humedad/servicios/ajustes.dart';
import 'package:carrito_humedad/servicios/cliente_carro.dart';
import 'package:carrito_humedad/servicios/wifi_carro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utiles.dart';

class WifiFalso implements WifiCarro {
  WifiFalso({this.redes = const [], this.error, this.conectaOk = true});

  final List<RedWifi> redes;
  final String? error;
  final bool conectaOk;
  final conexiones = <(String, String)>[];
  String? actual;

  @override
  bool get soportado => true;

  @override
  Future<ResultadoEscaneo> escanear() async =>
      error != null ? ResultadoEscaneo.error(error) : ResultadoEscaneo.ok(ordenarRedes(redes));

  @override
  Future<bool> conectar(String ssid, String clave) async {
    conexiones.add((ssid, clave));
    if (conectaOk) actual = ssid;
    return conectaOk;
  }

  @override
  Future<String?> redActual() async => actual;

  bool usandoRedCarro = false;

  @override
  Future<void> usarRedDelCarro(bool usar) async => usandoRedCarro = usar;
}

RedWifi red(String ssid, int dbm, {int mhz = 2437, bool segura = true}) =>
    RedWifi(ssid: ssid, nivelDbm: dbm, frecuenciaMhz: mhz, segura: segura);

ClienteCarro clienteOk(String ip) => ClienteCarro(
  ip: ip,
  cliente: MockClient(
    (_) async => http.Response(
      jsonEncode({'nombre': 'CarritoHumedad', 'boot_id': 'beef0002', 'red': 'ap'}),
      200,
    ),
  ),
);

Future<void> abrirPasoConexion(WidgetTester t, WifiFalso wifi) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final ajustes = await Ajustes.cargar();
  await t.pumpWidget(
    CarritoApp(
      ajustes: ajustes,
      repositorioSesion: repoMemoria(),
      fabricaCliente: clienteOk,
      wifi: wifi,
    ),
  );
  await t.tap(find.widgetWithText(FilledButton, 'Siguiente'));
  await t.pumpAndSettle();
}

void main() {
  group('ordenarRedes', () {
    test('pone el carro primero y luego ordena por señal', () {
      final r = ordenarRedes([red('Vecino', -40), red(ssidCarro, -80), red('Casa', -60)]);
      expect(r.map((e) => e.ssid), [ssidCarro, 'Vecino', 'Casa']);
    });

    test('quita nombres vacíos y deja la señal más fuerte de cada red', () {
      final r = ordenarRedes([red('', -30), red('Casa', -70), red('Casa', -50)]);
      expect(r, hasLength(1));
      expect(r.single.nivelDbm, -50);
    });

    test('detecta 5 GHz y calcula barras', () {
      expect(red('x', -50, mhz: 5180).es5Ghz, isTrue);
      expect(red('x', -50).es5Ghz, isFalse);
      expect(red('x', -50).barras, 4);
      expect(red('x', -95).barras, 0);
    });
  });

  testWidgets('muestra la lista y al tocar el carro se conecta y prueba', (t) async {
    final wifi = WifiFalso(redes: [red('Martinez', -37), red(ssidCarro, -45, segura: true)]);
    await abrirPasoConexion(t, wifi);

    expect(find.text('Redes cercanas'), findsOneWidget);
    expect(find.text('Martinez'), findsOneWidget);
    expect(find.text('Carro · 2.4 GHz'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('red-$ssidCarro')));
    await t.pumpAndSettle();

    // Usa la clave del carro sin preguntar y prueba la conexión sola.
    expect(wifi.conexiones, [(ssidCarro, claveCarro)]);
    expect(find.text('Carro · 2.4 GHz · Conectada'), findsOneWidget);
    expect(find.textContaining('¡Conectado! Carro beef0002'), findsOneWidget);
  });

  testWidgets('una red con clave la pide antes de conectar', (t) async {
    final wifi = WifiFalso(redes: [red('Martinez', -37)]);
    await abrirPasoConexion(t, wifi);
    expect(find.textContaining('No aparece "$ssidCarro"'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('red-Martinez')));
    await t.pumpAndSettle();
    expect(find.text('Clave de "Martinez"'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'secreta123');
    await t.tap(find.text('Conectar'));
    await t.pumpAndSettle();
    expect(wifi.conexiones, [('Martinez', 'secreta123')]);
  });

  testWidgets('avisa si no pudo conectarse', (t) async {
    final wifi = WifiFalso(redes: [red(ssidCarro, -45)], conectaOk: false);
    await abrirPasoConexion(t, wifi);
    await t.tap(find.byKey(const ValueKey('red-$ssidCarro')));
    await t.pumpAndSettle();
    expect(find.textContaining('No se pudo conectar a "$ssidCarro"'), findsOneWidget);
  });

  testWidgets('muestra el motivo si no se puede buscar redes', (t) async {
    final wifi = WifiFalso(error: 'Activa la ubicación del teléfono.');
    await abrirPasoConexion(t, wifi);
    expect(find.text('Activa la ubicación del teléfono.'), findsOneWidget);
  });
}
