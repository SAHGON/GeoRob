import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_robot_app/main.dart';
import 'package:agro_robot_app/models/telemetry_models.dart';

void main() {
  testWidgets('AgroRobotApp renderiza barra superior y 4 pestañas principales', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AgroRobotApp());
    await tester.pump();

    expect(find.text('AgroBot · Detector de Plagas'), findsOneWidget);
    expect(find.text('Cultivo'), findsOneWidget);
    expect(find.text('Mover'), findsOneWidget);
    expect(find.text('Simulador'), findsOneWidget);
    expect(find.text('Conexión'), findsOneWidget);

    // Navegar a la pestaña de control por metros
    await tester.tap(find.text('Mover'));
    await tester.pump();
    expect(find.text('Planificador de Ruta por Metros'), findsOneWidget);

    // Desmontar para cancelar el timer de sincronización al finalizar el test
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('PasoMovimiento genera trama serial esperada', () {
    const pasos = [
      PasoMovimiento(direccion: DireccionMovimiento.adelante, metros: 5),
      PasoMovimiento(direccion: DireccionMovimiento.derecha, metros: 2),
    ];
    final trama = pasos.map((p) => p.toSerialFragment()).join(';');
    expect(trama, 'FWD:5.00;RIGHT:2.00');
  });
}
