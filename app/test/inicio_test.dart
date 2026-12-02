import 'dart:convert';

import 'package:carrito_humedad/app.dart';
import 'package:carrito_humedad/logica/mapa_zona.dart';
import 'package:carrito_humedad/logica/riesgo_plaga.dart';
import 'package:carrito_humedad/servicios/ajustes.dart';
import 'package:carrito_humedad/servicios/cliente_carro.dart';
import 'package:carrito_humedad/servicios/wifi_carro.dart';
import 'package:carrito_humedad/widgets/mapa_calor_zona.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utiles.dart';

Future<void> abrirHome(
  WidgetTester t, {
  ClienteCarro Function(String ip)? fabricaCliente,
  WifiCarro? wifi,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({'onboarding_hecho': true, 'sin_cuenta': true});
  final ajustes = await Ajustes.cargar();
  await t.pumpWidget(
    CarritoApp(
      ajustes: ajustes,
      repositorioSesion: repoMemoria(),
      fabricaCliente: fabricaCliente,
      wifi: wifi,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tocar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('analizarPlagas (reglas de Claude.md / README.md)', () {
    test('cálido y seco detecta araña roja y mosca blanca', () {
      final r = analizarPlagas(temperatura: 32, humedad: 35);
      expect(r.nivelRiesgo, anyOf(NivelRiesgo.alto, NivelRiesgo.critico));
      expect(r.plagasProbables.first.nombre, contains('Araña roja'));
    });

    test('templado con alta humedad detecta mildiu y oídio', () {
      final r = analizarPlagas(temperatura: 22, humedad: 80);
      expect(r.nivelRiesgo, anyOf(NivelRiesgo.alto, NivelRiesgo.critico));
      expect(r.plagasProbables.first.nombre, contains('Mildiu'));
    });

    test('cálido y húmedo detecta riesgo mixto', () {
      final r = analizarPlagas(temperatura: 30, humedad: 80);
      expect(r.nivelRiesgo, anyOf(NivelRiesgo.alto, NivelRiesgo.critico));
      expect(r.plagasProbables.any((p) => p.nombre.contains('Botrytis')), isTrue);
    });

    test('frío y húmedo detecta babosas y pudrición', () {
      final r = analizarPlagas(temperatura: 12, humedad: 80);
      expect(r.plagasProbables.any((p) => p.nombre.contains('Babosas')), isTrue);
    });

    test('rango óptimo devuelve riesgo bajo', () {
      final r = analizarPlagas(temperatura: 21.5, humedad: 55);
      expect(r.nivelRiesgo, NivelRiesgo.bajo);
      expect(r.probabilidadGeneral, lessThan(35));
    });
  });

  group('MapaZona', () {
    test('agrupa lecturas por celda, promedia y marca pocas lecturas (< 3)', () {
      const z = ConfigZona(anchoM: 4, largoM: 3, columnas: 4, filas: 3);
      final mapa = MapaZona.desdeLecturas(z, const [
        LecturaCarro(id: 1, ts: 1, x: 10, y: 10, humedad: 40, temp: 28),
        LecturaCarro(id: 2, ts: 2, x: 20, y: 20, humedad: 50, temp: 30),
        LecturaCarro(id: 3, ts: 3, x: 350, y: 250, humedad: 80, temp: 22),
        LecturaCarro(id: 4, ts: 4, x: 360, y: 260, humedad: 82, temp: 22),
        LecturaCarro(id: 5, ts: 5, x: 370, y: 270, humedad: 78, temp: 22),
      ]);

      final c0 = mapa.celda(0, 0);
      expect(c0.cantidadLecturas, 2);
      expect(c0.pocasLecturas, isTrue);
      expect(c0.promedioHumedad, 45);
      expect(c0.promedioTemp, 29);

      final cFin = mapa.celda(3, 2);
      expect(cFin.cantidadLecturas, 3);
      expect(cFin.pocasLecturas, isFalse);
      expect(cFin.promedioHumedad, 80);
      expect(cFin.riesgo?.plagasProbables.first.nombre, contains('Mildiu'));
    });
  });

  testWidgets('modo demo llena el mapa, permite cambiar capas e inspeccionar celdas', (t) async {
    await abrirHome(t);
    expect(find.text('Mapa de la zona'), findsOneWidget);
    expect(find.text(notaRiesgoPlaga), findsOneWidget);

    await tocar(t, find.byTooltip('Modo demo'));
    expect(find.text('Demo'), findsOneWidget);
    expect(find.textContaining('Plagas probables'), findsOneWidget);

    // Cambiar de capa a Temperatura y luego a Plagas (usando la capa del mapa)
    await tocar(t, find.descendant(of: find.byType(MapaCalorZona), matching: find.text('Temp.')));
    await tocar(t, find.descendant(of: find.byType(MapaCalorZona), matching: find.text('Plagas')));

    // Tocar la primera celda para ver su detalle
    await tocar(t, find.byKey(const ValueKey('celda-0-0')));
    expect(find.textContaining('Celda (1, 1)'), findsOneWidget);
    await tocar(t, find.text('Ver todo'));
    expect(find.textContaining('Todo el recorrido'), findsOneWidget);

    // Navegar por las pestañas inferiores
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Plagas')));
    expect(find.text('Distribución de celdas por riesgo'), findsOneWidget);
    expect(find.text('Referencia climática'), findsOneWidget);

    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    expect(find.text('Controles del carro'), findsOneWidget);
    expect(find.text('Posición estimada'), findsOneWidget);

    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Perfil')));
    expect(find.text('Repetir bienvenida'), findsOneWidget);
  });

  testWidgets('conecta con el carro simulado, lee estado/lecturas y envía comandos', (t) async {
    final comandos = <String>[];
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/state') {
          return http.Response(
            jsonEncode({
              'ts': 1000,
              'boot_id': 'b1',
              'modo': 'manual',
              'pos': {'x': 120, 'y': 40},
              'rumbo': 90,
              'humedad': 78,
              'temp': 22,
              'distancia': 65,
              'obstaculo': false,
            }),
            200,
          );
        }
        if (req.url.path == '/readings') {
          final desde = int.tryParse(req.url.queryParameters['desde'] ?? '0') ?? 0;
          if (desde > 0) return http.Response('[]', 200);
          return http.Response(
            jsonEncode([
              {'id': 1, 'ts': 100, 'x': 20, 'y': 20, 'humedad': 78, 'temp': 22},
              {'id': 2, 'ts': 200, 'x': 25, 'y': 25, 'humedad': 80, 'temp': 22},
              {'id': 3, 'ts': 300, 'x': 30, 'y': 25, 'humedad': 82, 'temp': 22},
            ]),
            200,
          );
        }
        if (req.url.path == '/cmd') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          comandos.add(body['cmd'] as String);
          return http.Response('{"ok":true}', 200);
        }
        if (req.url.path == '/mode') {
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock);
    await tocar(t, find.byTooltip('Conectar carro'));
    expect(find.text('En vivo'), findsOneWidget);
    expect(find.text('78 %'), findsOneWidget);
    expect(find.text('22.0 °C'), findsWidgets);
    expect(find.text('3 lecturas'), findsOneWidget);

    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    await tocar(t, find.byTooltip('Adelante'));
    expect(comandos, contains('adelante'));

    // Desconectar para limpiar el timer periódico
    await tocar(t, find.byTooltip('Desconectar'));
    expect(find.text('Sin conexión'), findsOneWidget);
  });

  testWidgets('Perfil permite editar IP, zona y enviar POST /config al carro', (t) async {
    Map<String, dynamic>? configEnviada;
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/config') {
          configEnviada = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock);
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Perfil')));

    // Editar IP del carro (abriendo la sección opcional de IP manual)
    await tocar(t, find.text('Carro'));
    await tocar(t, find.text('IP manual (simulador)'));
    await t.enterText(find.byType(TextField), '192.168.4.99');
    await tocar(t, find.text('Guardar'));
    expect(find.text('192.168.4.99'), findsOneWidget);

    // Editar Zona
    await tocar(t, find.text('Zona'));
    await t.enterText(find.widgetWithText(TextFormField, 'Ancho (m)'), '5');
    await t.enterText(find.widgetWithText(TextFormField, 'Columnas'), '10');
    await tocar(t, find.text('Guardar'));
    expect(find.textContaining('5 × 3 m · cuadrícula 10×6'), findsOneWidget);

    // Enviar configuración del carro
    await tocar(t, find.text('Aplicar al carro'));
    expect(configEnviada, {'vel': 55, 'distStop': 18, 'tramoMs': 3000});
    expect(find.text('Parámetros aplicados al carro.'), findsOneWidget);
  });

  testWidgets('Plagas permite filtrar celdas por riesgo y saltar al mapa', (t) async {
    await abrirHome(t);
    await tocar(t, find.byTooltip('Modo demo'));
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Plagas')));

    // Tocar el contador de riesgo Alto y luego el primer chip de celda
    await tocar(t, find.text('Alto'));
    expect(find.text('Toca una celda para verla en el mapa:'), findsOneWidget);
    await tocar(t, find.byType(ActionChip).first);

    // Regresa automáticamente al Mapa con la celda seleccionada
    expect(find.text('Mapa de la zona'), findsOneWidget);
    expect(find.text('Ver todo'), findsOneWidget);
  });

  testWidgets('Control muestra alerta destacada cuando hay obstáculo cercano', (t) async {
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/state') {
          return http.Response(
            jsonEncode({
              'ts': 1000,
              'boot_id': 'b-obs',
              'modo': 'parado',
              'pos': {'x': 10, 'y': 10},
              'rumbo': 0,
              'humedad': 55,
              'temp': 22,
              'distancia': 14,
              'obstaculo': true,
            }),
            200,
          );
        }
        if (req.url.path == '/readings') return http.Response('[]', 200);
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock);
    await tocar(t, find.byTooltip('Conectar carro'));
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    expect(find.textContaining('¡Obstáculo cercano (14 cm)!'), findsOneWidget);

    await tocar(t, find.byTooltip('Desconectar'));
  });

  testWidgets('Perfil permite buscar y seleccionar el AP del carro', (t) async {
    final wifi = _WifiMockPerfil();
    await abrirHome(t, wifi: wifi);
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Perfil')));

    await tocar(t, find.text('Carro'));
    expect(find.text('Buscar carro (AP)'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('ap-$ssidCarro')));

    expect(wifi.conectadoA, (ssidCarro, claveCarro));
    expect(find.text('192.168.4.1'), findsOneWidget);
  });

  testWidgets('si el teléfono ya está en el AP del carro, conecta solo y habilita Control', (
    t,
  ) async {
    final comandos = <String>[];
    final wifi = _WifiMockPerfil(redConectada: ssidCarro);
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/state') {
          return http.Response(
            jsonEncode({
              'ts': 1000,
              'boot_id': 'b-auto',
              'modo': 'parado',
              'pos': {'x': 0, 'y': 0},
              'rumbo': 0,
              'humedad': 60,
              'temp': 24,
              'distancia': 80,
              'obstaculo': false,
            }),
            200,
          );
        }
        if (req.url.path == '/readings') return http.Response('[]', 200);
        if (req.url.path == '/cmd') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          comandos.add(body['cmd'] as String);
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock, wifi: wifi);
    expect(find.text('En vivo'), findsOneWidget);

    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    await tocar(t, find.byTooltip('Adelante'));
    expect(comandos, contains('adelante'));

    await tocar(t, find.byTooltip('Desconectar'));
    expect(find.text('Sin conexión'), findsOneWidget);
  });

  testWidgets('activar Automático envía los cuadrantes de la zona al carro antes de /mode', (
    t,
  ) async {
    final secuencia = <String>[];
    Map<String, dynamic>? zonaEnviada;
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/state') {
          return http.Response(
            jsonEncode({
              'ts': 1000,
              'boot_id': 'b-grid',
              'modo': 'parado',
              'pos': {'x': 25, 'y': 25},
              'rumbo': 0,
              'humedad': 60,
              'temp': 24,
              'distancia': 80,
              'obstaculo': false,
            }),
            200,
          );
        }
        if (req.url.path == '/readings') return http.Response('[]', 200);
        if (req.url.path == '/config') {
          secuencia.add('config');
          zonaEnviada = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"ok":true}', 200);
        }
        if (req.url.path == '/mode') {
          secuencia.add('mode');
          return http.Response('{"ok":true,"modo":"auto"}', 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock);
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    await tocar(t, find.text('Automático'));

    expect(zonaEnviada, {'anchoM': 4.0, 'largoM': 3.0, 'columnas': 8, 'filas': 6});
    expect(secuencia, containsAllInOrder(['config', 'mode']));

    await tocar(t, find.byTooltip('Desconectar'));
  });

  testWidgets('Control permite trazar ruta tipo patrón y enviarla con POST /route', (t) async {
    Map<String, dynamic>? rutaEnviada;
    ClienteCarro mock(String ip) => ClienteCarro(
      ip: ip,
      cliente: MockClient((req) async {
        if (req.url.path == '/state') {
          return http.Response(
            jsonEncode({
              'ts': 1000,
              'boot_id': 'b-pat',
              'modo': 'parado',
              'pos': {'x': 25, 'y': 25},
              'rumbo': 0,
              'humedad': 58,
              'temp': 23,
              'distancia': 80,
              'obstaculo': false,
            }),
            200,
          );
        }
        if (req.url.path == '/readings') return http.Response('[]', 200);
        if (req.url.path == '/config') return http.Response('{"ok":true}', 200);
        if (req.url.path == '/route') {
          rutaEnviada = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"ok":true,"modo":"auto","pasos":48}', 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await abrirHome(t, fabricaCliente: mock);
    await tocar(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Control')));
    expect(find.text('Ruta por patrón'), findsOneWidget);

    // Llenar patrón con Zigzag e iniciar ruta
    await tocar(t, find.text('Zigzag'));
    expect(find.text('48 pasos'), findsOneWidget);
    await tocar(t, find.text('Iniciar ruta'));

    expect(rutaEnviada, isNotNull);
    expect(rutaEnviada!['columnas'], 8);
    expect(rutaEnviada!['filas'], 6);
    final pasos = rutaEnviada!['ruta'] as List<dynamic>;
    expect(pasos.first, [0, 0]);
    expect(pasos[1], [0, 1]);

    await tocar(t, find.byTooltip('Desconectar'));
  });
}

class _WifiMockPerfil implements WifiCarro {
  _WifiMockPerfil({this.redConectada});

  final String? redConectada;
  (String, String)? conectadoA;

  @override
  bool get soportado => true;

  @override
  Future<ResultadoEscaneo> escanear() async => ResultadoEscaneo.ok(const [
    RedWifi(ssid: ssidCarro, nivelDbm: -45, frecuenciaMhz: 2437, segura: true),
  ]);

  @override
  Future<bool> conectar(String ssid, String clave) async {
    conectadoA = (ssid, clave);
    return true;
  }

  @override
  Future<String?> redActual() async => redConectada;

  @override
  Future<void> usarRedDelCarro(bool usar) async {}
}
