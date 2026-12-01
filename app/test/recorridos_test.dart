import 'dart:convert';

import 'package:carrito_humedad/app.dart';
import 'package:carrito_humedad/logica/exportar_csv.dart';
import 'package:carrito_humedad/servicios/ajustes.dart';
import 'package:carrito_humedad/servicios/cliente_backend.dart';
import 'package:carrito_humedad/servicios/cliente_carro.dart';
import 'package:carrito_humedad/servicios/recorridos.dart';
import 'package:carrito_humedad/servicios/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utiles.dart';

void main() {
  group('RepositorioRecorridos', () {
    test('generarUuidV4 produce un UUID v4 válido', () {
      final uuid = generarUuidV4();
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
            .hasMatch(uuid),
        isTrue,
      );
    });

    test('guarda, recarga y sincroniza lecturas idempotentemente', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = RepositorioRecorridos(prefs);

      final r = RecorridoLocal.nuevo(nombre: 'Parcela Norte').copiar(
        lecturas: [
          LecturaGuardada.desdeCarro(
            const LecturaCarro(id: 1, ts: 1000, x: 10, y: 20, humedad: 60, temp: 22),
          ),
          LecturaGuardada.desdeCarro(
            const LecturaCarro(id: 2, ts: 2000, x: 30, y: 20, humedad: 62, temp: 23),
          ),
        ],
      );
      await repo.guardar([r]);

      final cargados = repo.cargar();
      expect(cargados, hasLength(1));
      expect(cargados.first.pendientes, 2);

      final rutas = <String>[];
      final cliente = ClienteBackend(
        urlBase: 'http://pc:3000',
        cliente: MockClient((req) async {
          rutas.add('${req.method} ${req.url.path}');
          if (req.url.path == '/api/recorridos') {
            return http.Response(jsonEncode({'recorrido': <String, Object>{}}), 201);
          }
          if (req.url.path.endsWith('/lecturas')) {
            return http.Response(jsonEncode({'insertadas': 2, 'duplicadas': 0}), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      final (despues, res) = await repo.sincronizar(
        actuales: cargados,
        cliente: cliente,
        token: 'tok-123',
      );
      expect(res.error, isNull);
      expect(res.recorridosSubidos, 1);
      expect(res.lecturasSubidas, 2);
      expect(despues.first.pendientes, 0);
      expect(despues.first.creadoEnServidor, isTrue);
      expect(rutas, ['POST /api/recorridos', 'POST /api/recorridos/${r.uuid}/lecturas']);

      // Al recargar desde disco ya figura sincronizado
      final recargados = repo.cargar();
      expect(recargados.first.pendientes, 0);
      expect(recargados.first.necesitaSincronizar, isFalse);
    });
  });

  testWidgets('pestaña Historial muestra recorridos guardados y sincroniza con el backend', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    SharedPreferences.setMockInitialValues({'onboarding_hecho': true});
    final ajustes = await Ajustes.cargar();
    final sesion = const Sesion(
      token: 'tok-abc',
      usuario: UsuarioBackend(id: 1, email: 'ana@ejemplo.com', nombre: 'Ana'),
    );

    var enviosLecturas = 0;
    ClienteBackend mockBackend(String url) => ClienteBackend(
      urlBase: url,
      cliente: MockClient((req) async {
        if (req.url.path == '/api/recorridos') {
          return http.Response(jsonEncode({'recorrido': <String, Object>{}}), 201);
        }
        if (req.url.path.endsWith('/lecturas')) {
          enviosLecturas++;
          final lista = jsonDecode(req.body) as List;
          return http.Response(jsonEncode({'insertadas': lista.length, 'duplicadas': 0}), 200);
        }
        return http.Response('{}', 404);
      }),
    );

    await t.pumpWidget(
      CarritoApp(
        ajustes: ajustes,
        repositorioSesion: repoMemoria(),
        sesionInicial: sesion,
        urlBackend: 'http://pc:3000',
        fabricaBackend: mockBackend,
      ),
    );
    await t.pumpAndSettle();

    // Activar demo para generar y guardar un recorrido local
    await t.tap(find.byTooltip('Modo demo'));
    await t.pumpAndSettle();

    // Ir a Historial y sincronizar
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Historial')));
    await t.pumpAndSettle();
    expect(find.text('Recorrido demo'), findsOneWidget);
    expect(find.textContaining('pendientes'), findsWidgets);

    await t.tap(find.text('Sincronizar ahora'));
    await t.pumpAndSettle();
    expect(enviosLecturas, greaterThan(0));
    expect(find.textContaining('Sincronizado:'), findsOneWidget);

    // Exportar CSV desde Historial
    await t.tap(find.byTooltip('Exportar CSV').first);
    await t.pumpAndSettle();
    expect(find.text('CSV · Recorrido demo'), findsOneWidget);
    expect(find.text('Copiar CSV'), findsOneWidget);
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
  });

  test('exportarRecorridoACsv genera encabezados y filas con riesgo', () {
    final r = RecorridoLocal.nuevo(nombre: 'Test').copiar(
      lecturas: const [
        LecturaGuardada(
          idLocal: 1,
          tsCarro: 1000,
          fecha: '2026-11-30T00:00:00.000Z',
          x: 25,
          y: 50,
          humedad: 80,
          temp: 22,
        ),
      ],
    );
    final csv = exportarRecorridoACsv(r);
    expect(
      csv,
      contains('id_local,fecha,x_cm,y_cm,humedad_pct,temp_c,nivel_riesgo,probabilidad_plaga'),
    );
    expect(csv, contains('1,2026-11-30T00:00:00.000Z,25.0,50.0,80.0,22.0,ALTO,'));
  });
}
