import 'dart:convert';

import 'package:carrito_humedad/app.dart';
import 'package:carrito_humedad/servicios/ajustes.dart';
import 'package:carrito_humedad/servicios/cliente_carro.dart';
import 'package:carrito_humedad/pantallas/onboarding/paso_zona.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utiles.dart';

ClienteCarro clienteFalso(String ip, {bool responde = true}) => ClienteCarro(
  ip: ip,
  cliente: MockClient(
    (_) async => responde
        ? http.Response(
            jsonEncode({'nombre': 'CarritoHumedad', 'boot_id': 'cafe0001', 'red': 'ap'}),
            200,
          )
        : throw http.ClientException('sin red'),
  ),
);

Future<Ajustes> ajustesConValores(Map<String, Object> valores) async {
  SharedPreferences.setMockInitialValues(valores);
  return Ajustes.cargar();
}

/// Hace scroll hasta el elemento y lo toca (en pantallas chicas puede quedar fuera de vista).
Future<void> tocar(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Pantalla de teléfono típica: 360×800 puntos.
void tamanoTelefono(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<void> tocarSiguiente(WidgetTester t) async {
  await t.tap(find.widgetWithText(FilledButton, 'Siguiente'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('flujo completo: guarda IP y zona y muestra el inicio', (t) async {
    tamanoTelefono(t);
    final ajustes = await ajustesConValores({});
    await t.pumpWidget(
      CarritoApp(ajustes: ajustes, repositorioSesion: repoMemoria(), fabricaCliente: clienteFalso),
    );

    // 1. Bienvenida
    expect(find.text('Bienvenido a ROMEX'), findsOneWidget);
    expect(find.text('ROMEX'), findsOneWidget);
    expect(find.text('Atrás'), findsNothing);
    await tocarSiguiente(t);

    // 2. Conexión: probar con el carro falso
    expect(find.text('Conecta el teléfono al carro'), findsOneWidget);
    await tocar(t, find.text('Probar conexión'));
    expect(find.textContaining('¡Conectado!'), findsOneWidget);
    await tocarSiguiente(t);

    // 3. Aviso: no deja avanzar sin aceptar
    expect(find.text('Sobre el riesgo de plagas'), findsOneWidget);
    final boton = find.widgetWithText(FilledButton, 'Siguiente');
    expect(t.widget<FilledButton>(boton).onPressed, isNull);
    await tocar(t, find.byType(CheckboxListTile));
    expect(t.widget<FilledButton>(boton).onPressed, isNotNull);
    await tocarSiguiente(t);

    // 4. Zona
    expect(find.text('Tamaño de la zona'), findsOneWidget);
    expect(find.text('Cada celda mide 50 × 50 cm'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'Ancho (m)'), '6,5');
    await t.enterText(find.widgetWithText(TextFormField, 'Columnas'), '10');
    await t.pump();
    expect(find.text('Cada celda mide 65 × 50 cm'), findsOneWidget);
    await t.tap(find.text('Empezar'));
    await t.pumpAndSettle();

    // Después del onboarding pide iniciar sesión; los valores ya están guardados.
    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(ajustes.onboardingHecho, isTrue);
    expect(ajustes.ipCarro, '192.168.4.1');
    expect(ajustes.zona.anchoM, 6.5);
    expect(ajustes.zona.columnas, 10);
    expect(ajustes.zona.filas, 6);
  });

  testWidgets('la conexión es opcional y muestra el error si falla', (t) async {
    tamanoTelefono(t);
    final ajustes = await ajustesConValores({});
    await t.pumpWidget(
      CarritoApp(
        ajustes: ajustes,
        repositorioSesion: repoMemoria(),
        fabricaCliente: (ip) => clienteFalso(ip, responde: false),
      ),
    );
    await tocarSiguiente(t);
    await tocar(t, find.text('Probar conexión'));
    expect(find.textContaining('Conéctate a la red CarritoHumedad'), findsOneWidget);
    await tocarSiguiente(t);
    expect(find.text('Sobre el riesgo de plagas'), findsOneWidget);
  });

  testWidgets('no termina con una zona inválida', (t) async {
    tamanoTelefono(t);
    final ajustes = await ajustesConValores({});
    await t.pumpWidget(
      CarritoApp(ajustes: ajustes, repositorioSesion: repoMemoria(), fabricaCliente: clienteFalso),
    );
    await tocarSiguiente(t);
    await tocarSiguiente(t);
    await tocar(t, find.byType(CheckboxListTile));
    await tocarSiguiente(t);

    await t.enterText(find.widgetWithText(TextFormField, 'Filas'), '0');
    await t.tap(find.text('Empezar'));
    await t.pumpAndSettle();
    expect(find.text('Entre 1 y 30'), findsOneWidget);
    expect(ajustes.onboardingHecho, isFalse);
  });

  testWidgets('si ya se hizo, abre directo en el inicio y se puede repetir', (t) async {
    tamanoTelefono(t);
    final ajustes = await ajustesConValores({
      'onboarding_hecho': true,
      'ip_carro': '10.0.0.7',
      'sin_cuenta': true,
    });
    await t.pumpWidget(
      CarritoApp(ajustes: ajustes, repositorioSesion: repoMemoria(), fabricaCliente: clienteFalso),
    );
    await t.pumpAndSettle();
    await tocar(t, find.text('Perfil'));
    expect(find.text('10.0.0.7'), findsOneWidget);

    await tocar(t, find.text('Repetir bienvenida'));
    expect(find.text('Bienvenido a ROMEX'), findsOneWidget);
    expect(ajustes.onboardingHecho, isFalse);
  });

  testWidgets('las plantillas rápidas actualizan los campos de la zona', (t) async {
    tamanoTelefono(t);
    final ajustes = await ajustesConValores({});
    await t.pumpWidget(
      CarritoApp(ajustes: ajustes, repositorioSesion: repoMemoria(), fabricaCliente: clienteFalso),
    );
    await tocarSiguiente(t);
    await tocarSiguiente(t);
    await tocar(t, find.byType(CheckboxListTile));
    await tocarSiguiente(t);

    await tocar(t, find.text('Pequeña · 2×2 m'));
    expect(find.text('16 celdas'), findsOneWidget);
    await t.tap(find.text('Empezar'));
    await t.pumpAndSettle();
    expect(ajustes.zona.anchoM, 2);
    expect(ajustes.zona.largoM, 2);
    expect(ajustes.zona.columnas, 4);
    expect(ajustes.zona.filas, 4);
  });

  group('validación de la zona', () {
    test('metros aceptan coma decimal y respetan límites', () {
      expect(leerMetros('2,5'), 2.5);
      expect(leerMetros('0.4'), isNull);
      expect(leerMetros('101'), isNull);
      expect(leerMetros('abc'), isNull);
    });
    test('celdas entre 1 y 30', () {
      expect(leerCeldas('8'), 8);
      expect(leerCeldas('0'), isNull);
      expect(leerCeldas('31'), isNull);
      expect(leerCeldas('2.5'), isNull);
    });
  });
}
