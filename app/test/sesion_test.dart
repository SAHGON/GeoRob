import 'dart:convert';

import 'package:carrito_humedad/app.dart';
import 'package:carrito_humedad/servicios/ajustes.dart';
import 'package:carrito_humedad/servicios/cliente_backend.dart';
import 'package:carrito_humedad/servicios/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utiles.dart';

const usuarioJson = {'id': 1, 'email': 'ana@ejemplo.com', 'nombre': 'Ana'};

/// Servidor falso: acepta ana@ejemplo.com / secreta123 y cualquier registro.
http.Response responder(http.Request req) {
  final cuerpo = jsonDecode(req.body) as Map<String, dynamic>;
  if (req.url.path == '/api/auth/login') {
    if (cuerpo['email'] == 'ana@ejemplo.com' && cuerpo['clave'] == 'secreta123') {
      return http.Response(jsonEncode({'token': 'tok-123', 'usuario': usuarioJson}), 200);
    }
    return http.Response(jsonEncode({'error': 'Correo o contraseña incorrectos'}), 401);
  }
  if (req.url.path == '/api/auth/registro') {
    return http.Response(
      jsonEncode({
        'token': 'tok-nuevo',
        'usuario': {'id': 2, 'email': cuerpo['email'], 'nombre': cuerpo['nombre']},
      }),
      201,
    );
  }
  return http.Response('{"error":"Ruta no encontrada"}', 404);
}

final peticiones = <Uri>[];

ClienteBackend backendFalso(String url) => ClienteBackend(
  urlBase: url,
  cliente: MockClient((req) async {
    peticiones.add(req.url);
    return responder(req);
  }),
);

Future<(Ajustes, AlmacenMemoria)> abrir(
  WidgetTester t, {
  Map<String, Object> prefs = const {'onboarding_hecho': true},
  Sesion? sesion,
  AlmacenMemoria? almacen,
  String? urlBackend = 'http://pc:3000',
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  peticiones.clear();
  SharedPreferences.setMockInitialValues(prefs);
  final ajustes = await Ajustes.cargar();
  final a = almacen ?? AlmacenMemoria();
  await t.pumpWidget(
    CarritoApp(
      ajustes: ajustes,
      repositorioSesion: RepositorioSesion(a),
      sesionInicial: sesion,
      urlBackend: urlBackend,
      fabricaBackend: backendFalso,
    ),
  );
  await t.pumpAndSettle();
  return (ajustes, a);
}

Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

Future<void> tocar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('inicia sesión directo con urlBackend sin pedir servidor, guarda el token y muestra el usuario', (
    t,
  ) async {
    final (_, almacen) = await abrir(t, urlBackend: ' 192.168.1.79:3000/ ');
    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(campo('Servidor'), findsNothing);

    await t.enterText(campo('Correo'), 'ana@ejemplo.com');
    await t.enterText(campo('Contraseña'), 'secreta123');
    await tocar(t, find.widgetWithText(FilledButton, 'Entrar'));

    expect(peticiones.single.toString(), 'http://192.168.1.79:3000/api/auth/login');
    await tocar(t, find.text('Perfil'));
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(almacen.datos['sesion_token'], 'tok-123');
  });

  testWidgets('muestra error si BACKEND_URL no está configurado', (t) async {
    await abrir(t, urlBackend: null);
    await t.enterText(campo('Correo'), 'ana@ejemplo.com');
    await t.enterText(campo('Contraseña'), 'secreta123');
    await tocar(t, find.widgetWithText(FilledButton, 'Entrar'));
    expect(find.text('No se configuró BACKEND_URL en el archivo .env.'), findsOneWidget);
    expect(peticiones, isEmpty);
  });

  testWidgets('muestra el error del servidor si la contraseña es incorrecta', (t) async {
    await abrir(t);
    await t.enterText(campo('Correo'), 'ana@ejemplo.com');
    await t.enterText(campo('Contraseña'), 'mala');
    await tocar(t, find.widgetWithText(FilledButton, 'Entrar'));
    expect(find.text('Correo o contraseña incorrectos'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsNothing);
  });

  testWidgets('crear cuenta pide nombre y contraseña de 8 caracteres', (t) async {
    await abrir(t);
    await tocar(t, find.text('Crear cuenta').first);
    expect(campo('Nombre'), findsOneWidget);

    await t.enterText(campo('Correo'), 'beto@ejemplo.com');
    await t.enterText(campo('Contraseña'), 'corta');
    await tocar(t, find.widgetWithText(FilledButton, 'Crear cuenta'));
    expect(find.text('Escribe tu nombre'), findsOneWidget);
    expect(find.text('Mínimo 8 caracteres'), findsWidgets);
    expect(peticiones, isEmpty);

    await t.enterText(campo('Nombre'), 'Beto');
    await t.enterText(campo('Contraseña'), 'secreta123');
    await tocar(t, find.widgetWithText(FilledButton, 'Crear cuenta'));
    expect(peticiones.single.path, '/api/auth/registro');
    await tocar(t, find.text('Perfil'));
    expect(find.text('Beto'), findsOneWidget);
  });

  testWidgets('continuar sin cuenta no vuelve a preguntar al abrir', (t) async {
    final (ajustes, _) = await abrir(t);
    await tocar(t, find.text('Continuar sin cuenta'));
    await tocar(t, find.text('Perfil'));
    expect(find.text('Sin cuenta'), findsOneWidget);
    expect(ajustes.sinCuenta, isTrue);

    await abrir(t, prefs: {'onboarding_hecho': true, 'sin_cuenta': true});
    await tocar(t, find.text('Perfil'));
    expect(find.text('Sin cuenta'), findsOneWidget);
  });

  testWidgets('con sesión guardada abre en el inicio y cerrar sesión la borra', (t) async {
    final almacen = AlmacenMemoria();
    final s = Sesion(token: 'tok-123', usuario: UsuarioBackend.fromJson(usuarioJson));
    await RepositorioSesion(almacen).guardar(s);

    await abrir(t, sesion: s, almacen: almacen);
    await tocar(t, find.text('Perfil'));
    expect(find.text('ana@ejemplo.com'), findsOneWidget);
    await tocar(t, find.text('Cerrar sesión'));
    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(almacen.datos, isEmpty);
  });

  group('servicios', () {
    test('normalizarUrlServidor', () {
      expect(normalizarUrlServidor('192.168.1.79:3000'), 'http://192.168.1.79:3000');
      expect(normalizarUrlServidor('https://api.ejemplo.com/'), 'https://api.ejemplo.com');
      expect(normalizarUrlServidor('   '), isNull);
    });

    test('una sesión dañada se descarta', () async {
      final a = AlmacenMemoria()
        ..datos['sesion_token'] = 'x'
        ..datos['sesion_usuario'] = '{no json';
      expect(await RepositorioSesion(a).cargar(), isNull);
      expect(a.datos, isEmpty);
    });

    test('sin conexión da un mensaje claro', () async {
      final c = ClienteBackend(
        urlBase: 'http://pc:3000',
        cliente: MockClient((_) async => throw http.ClientException('sin red')),
      );
      await expectLater(
        c.iniciarSesion(email: 'a@b.com', clave: 'x'),
        throwsA(isA<ErrorBackend>().having((e) => e.status, 'status', isNull)),
      );
    });
  });
}
