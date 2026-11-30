import '../servicios/ajustes.dart';
import '../servicios/cliente_carro.dart';
import 'riesgo_plaga.dart';

/// Estadísticas agregadas de una celda de la cuadrícula.
class CeldaMapa {
  const CeldaMapa({
    required this.columna,
    required this.fila,
    required this.cantidadLecturas,
    this.promedioHumedad,
    this.promedioTemp,
    this.riesgo,
  });

  final int columna;
  final int fila;
  final int cantidadLecturas;
  final double? promedioHumedad;
  final double? promedioTemp;
  final AnalisisPlaga? riesgo;

  bool get tieneDatos => cantidadLecturas > 0;

  /// Según Claude.md: con menos de 3 lecturas el promedio aún es poco fiable.
  bool get pocasLecturas => cantidadLecturas > 0 && cantidadLecturas < 3;
}

/// Mapa de cuadrícula calculado a partir de las lecturas del recorrido y [ConfigZona].
class MapaZona {
  MapaZona._({
    required this.zona,
    required this.celdas,
    required this.totalLecturas,
    this.promedioHumedadGlobal,
    this.promedioTempGlobal,
    this.riesgoGlobal,
  });

  factory MapaZona.desdeLecturas(ConfigZona zona, List<LecturaCarro> lecturas) {
    final buckets = List.generate(
      zona.filas,
      (_) => List.generate(zona.columnas, (_) => <LecturaCarro>[]),
    );

    double sumaH = 0;
    int cuentaH = 0;
    double sumaT = 0;
    int cuentaT = 0;

    for (final l in lecturas) {
      final (col, fila) = posicionACelda(zona, l.x, l.y);
      buckets[fila][col].add(l);
      if (l.humedad != null) {
        sumaH += l.humedad!;
        cuentaH++;
      }
      if (l.temp != null) {
        sumaT += l.temp!;
        cuentaT++;
      }
    }

    final celdas = List.generate(zona.filas, (f) {
      return List.generate(zona.columnas, (c) {
        final lista = buckets[f][c];
        if (lista.isEmpty) {
          return CeldaMapa(columna: c, fila: f, cantidadLecturas: 0);
        }
        double sH = 0;
        int nH = 0;
        double sT = 0;
        int nT = 0;
        for (final l in lista) {
          if (l.humedad != null) {
            sH += l.humedad!;
            nH++;
          }
          if (l.temp != null) {
            sT += l.temp!;
            nT++;
          }
        }
        final promH = nH > 0 ? sH / nH : null;
        final promT = nT > 0 ? sT / nT : null;
        final riesgo = (promH != null && promT != null)
            ? analizarPlagas(temperatura: promT, humedad: promH)
            : null;
        return CeldaMapa(
          columna: c,
          fila: f,
          cantidadLecturas: lista.length,
          promedioHumedad: promH,
          promedioTemp: promT,
          riesgo: riesgo,
        );
      });
    });

    final promHGlobal = cuentaH > 0 ? sumaH / cuentaH : null;
    final promTGlobal = cuentaT > 0 ? sumaT / cuentaT : null;
    final riesgoGlobal = (promHGlobal != null && promTGlobal != null)
        ? analizarPlagas(temperatura: promTGlobal, humedad: promHGlobal)
        : null;

    return MapaZona._(
      zona: zona,
      celdas: celdas,
      totalLecturas: lecturas.length,
      promedioHumedadGlobal: promHGlobal,
      promedioTempGlobal: promTGlobal,
      riesgoGlobal: riesgoGlobal,
    );
  }

  final ConfigZona zona;
  final List<List<CeldaMapa>> celdas;
  final int totalLecturas;
  final double? promedioHumedadGlobal;
  final double? promedioTempGlobal;
  final AnalisisPlaga? riesgoGlobal;

  bool get pocasLecturasGlobales => totalLecturas > 0 && totalLecturas < 3;

  CeldaMapa celda(int col, int fila) => celdas[fila][col];

  /// Convierte posición en cm (x, y) a coordenadas de celda (columna, fila).
  static (int col, int fila) posicionACelda(ConfigZona zona, double xCm, double yCm) {
    final col = (xCm / zona.celdaAnchoCm).floor().clamp(0, zona.columnas - 1);
    final fila = (yCm / zona.celdaLargoCm).floor().clamp(0, zona.filas - 1);
    return (col, fila);
  }
}
