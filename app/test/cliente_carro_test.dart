import 'dart:async';
import 'dart:convert';

import 'package:carrito_humedad/servicios/cliente_carro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  ClienteCarro clienteCon(MockClientHandler manejador, {String ip = '192.168.4.1'}) => ClienteCarro(
    ip: ip,
    cliente: MockClient(manejador),
    tiempoLimite: const Duration(milliseconds: 100),
  );

  test('info() devuelve los datos cuando responde el carro', () async {
    final c = clienteCon((req) async {
      expect(req.url.toString(), 'http://192.168.4.1/');
      return http.Response(
        jsonEncode({
          'nombre': 'CarritoHumedad',
          'boot_id': 'a1b2c3d4',
          'red': 'ap',
          'ip': '192.168.4.1',
        }),
        200,
      );
    });
    final info = await c.info();
    expect(info.bootId, 'a1b2c3d4');
    expect(info.red, 'ap');
  });

  test('info() rechaza otro dispositivo', () async {
    final c = clienteCon((_) async => http.Response('{"nombre":"Router"}', 200));
    await expectLater(c.info(), throwsA(isA<ErrorCarro>()));
  });

  test('info() rechaza una respuesta que no es JSON', () async {
    final c = clienteCon((_) async => http.Response('<html></html>', 200));
    await expectLater(c.info(), throwsA(isA<ErrorCarro>()));
  });

  test('info() informa errores HTTP', () async {
    final c = clienteCon((_) async => http.Response('{"error":"x"}', 500));
    await expectLater(
      c.info(),
      throwsA(isA<ErrorCarro>().having((e) => e.mensaje, 'mensaje', contains('500'))),
    );
  });

  test('info() convierte el tiempo agotado en un mensaje claro', () async {
    final c = clienteCon((_) => Completer<http.Response>().future);
    await expectLater(
      c.info(),
      throwsA(isA<ErrorCarro>().having((e) => e.mensaje, 'mensaje', contains('no respondió'))),
    );
  });

  test('info() convierte los errores de red en un mensaje claro', () async {
    final c = clienteCon((_) async => throw http.ClientException('sin red'));
    await expectLater(c.info(), throwsA(isA<ErrorCarro>()));
  });

  test('una IP vacía o inválida da error sin hacer la petición', () async {
    var llamadas = 0;
    final c = clienteCon((_) async {
      llamadas++;
      return http.Response('', 200);
    }, ip: '  ');
    await expectLater(c.info(), throwsA(isA<ErrorCarro>()));
    expect(llamadas, 0);
  });
}
