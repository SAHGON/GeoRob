import '../servicios/recorridos.dart';
import 'riesgo_plaga.dart';

/// Exporta las lecturas de un [RecorridoLocal] a texto CSV listo para Excel/Python.
String exportarRecorridoACsv(RecorridoLocal recorrido) {
  final buf = StringBuffer()
    ..writeln('id_local,fecha,x_cm,y_cm,humedad_pct,temp_c,nivel_riesgo,probabilidad_plaga');

  for (final l in recorrido.lecturas) {
    final analisis = (l.humedad != null && l.temp != null)
        ? analizarPlagas(temperatura: l.temp!, humedad: l.humedad!)
        : null;
    final h = l.humedad != null ? l.humedad!.toStringAsFixed(1) : '';
    final t = l.temp != null ? l.temp!.toStringAsFixed(1) : '';
    final nivel = analisis?.nivelRiesgo.etiqueta ?? '';
    final prob = analisis != null ? '${analisis.probabilidadGeneral}' : '';

    buf.writeln(
      '${l.idLocal},${l.fecha},${l.x.toStringAsFixed(1)},${l.y.toStringAsFixed(1)},$h,$t,$nivel,$prob',
    );
  }
  return buf.toString();
}
