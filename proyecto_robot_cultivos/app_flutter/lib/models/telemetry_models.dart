import 'dart:convert';
import 'dart:typed_data';

enum DireccionMovimiento {
  adelante('adelante', 'Adelante', 'FWD'),
  atras('atras', 'Atrás', 'BACK'),
  derecha('derecha', 'Derecha', 'RIGHT'),
  izquierda('izquierda', 'Izquierda', 'LEFT');

  final String apiValue;
  final String label;
  final String serialCode;

  const DireccionMovimiento(this.apiValue, this.label, this.serialCode);
}

class PasoMovimiento {
  final DireccionMovimiento direccion;
  final double metros;

  const PasoMovimiento({
    required this.direccion,
    required this.metros,
  });

  Map<String, dynamic> toJson() => {
        'direccion': direccion.apiValue,
        'metros': metros,
      };

  String toSerialFragment() => '${direccion.serialCode}:${metros.toStringAsFixed(2)}';
}

class PlagaDetalle {
  final String nombre;
  final String categoria;
  final int probabilidad;
  final String motivo;

  const PlagaDetalle({
    required this.nombre,
    required this.categoria,
    required this.probabilidad,
    required this.motivo,
  });

  factory PlagaDetalle.fromJson(Map<String, dynamic> json) {
    return PlagaDetalle(
      nombre: json['nombre']?.toString() ?? 'Plaga desconocida',
      categoria: json['categoria']?.toString() ?? 'General',
      probabilidad: (json['probabilidad'] as num?)?.round() ?? 0,
      motivo: json['motivo']?.toString() ?? '',
    );
  }
}

class AnalisisPlaga {
  final String nivelRiesgo;
  final int probabilidadGeneral;
  final String condicionClimatica;
  final bool alertaProximidad;
  final String mensajeProximidad;
  final List<PlagaDetalle> plagasProbables;
  final List<String> recomendaciones;

  const AnalisisPlaga({
    required this.nivelRiesgo,
    required this.probabilidadGeneral,
    required this.condicionClimatica,
    required this.alertaProximidad,
    required this.mensajeProximidad,
    required this.plagasProbables,
    required this.recomendaciones,
  });

  factory AnalisisPlaga.fromJson(Map<String, dynamic> json) {
    final plagasRaw = (json['plagas_probables'] as List<dynamic>?) ?? const [];
    final recsRaw = (json['recomendaciones'] as List<dynamic>?) ?? const [];
    return AnalisisPlaga(
      nivelRiesgo: json['nivel_riesgo']?.toString() ?? 'BAJO',
      probabilidadGeneral: (json['probabilidad_general'] as num?)?.round() ?? 0,
      condicionClimatica: json['condicion_climatica']?.toString() ?? '',
      alertaProximidad: json['alerta_proximidad'] == true,
      mensajeProximidad: json['mensaje_proximidad']?.toString() ?? '',
      plagasProbables: plagasRaw
          .whereType<Map<String, dynamic>>()
          .map(PlagaDetalle.fromJson)
          .toList(),
      recomendaciones: recsRaw.map((e) => e.toString()).toList(),
    );
  }
}

class PosicionRobot {
  final double x;
  final double y;
  final double angulo;

  const PosicionRobot({
    required this.x,
    required this.y,
    required this.angulo,
  });

  factory PosicionRobot.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const PosicionRobot(x: 0, y: 0, angulo: 0);
    }
    return PosicionRobot(
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      angulo: (json['angulo'] as num?)?.toDouble() ?? 0,
    );
  }
}

Uint8List? decodeBase64Image(String raw) {
  if (raw.trim().isEmpty || raw == '[omitted]') return null;
  try {
    final idx = raw.indexOf('base64,');
    final clean = (idx >= 0 ? raw.substring(idx + 7) : raw).replaceAll(RegExp(r'\s+'), '');
    return base64Decode(clean);
  } catch (_) {
    return null;
  }
}

class RegistroTelemetria {
  final String id;
  final String timestamp;
  final String zona;
  final String origen;
  final double humedad;
  final double temperatura;
  final double sensorProximidad;
  final String camaraBase64;
  final int bateria;
  final PosicionRobot posicion;
  final AnalisisPlaga analisis;

  const RegistroTelemetria({
    required this.id,
    required this.timestamp,
    required this.zona,
    required this.origen,
    required this.humedad,
    required this.temperatura,
    required this.sensorProximidad,
    required this.camaraBase64,
    required this.bateria,
    required this.posicion,
    required this.analisis,
  });

  Uint8List? get imageBytes => decodeBase64Image(camaraBase64);

  factory RegistroTelemetria.fromJson(Map<String, dynamic> json) {
    return RegistroTelemetria(
      id: json['id']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      zona: json['zona']?.toString() ?? 'Zona General',
      origen: json['origen']?.toString() ?? 'simulacion',
      humedad: (json['humedad'] as num?)?.toDouble() ?? 0,
      temperatura: (json['temperatura'] as num?)?.toDouble() ?? 0,
      sensorProximidad: (json['sensor_proximidad'] as num?)?.toDouble() ?? 0,
      camaraBase64: json['camara']?.toString() ?? '',
      bateria: (json['bateria'] as num?)?.round() ?? 100,
      posicion: PosicionRobot.fromJson(json['posicion'] as Map<String, dynamic>?),
      analisis: AnalisisPlaga.fromJson(
        (json['analisis'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class EscenarioSimulado {
  final String id;
  final String nombre;
  final String zona;
  final double humedad;
  final double temperatura;
  final double sensorProximidad;
  final int bateria;
  final String descripcion;
  final String camaraBase64;

  const EscenarioSimulado({
    required this.id,
    required this.nombre,
    required this.zona,
    required this.humedad,
    required this.temperatura,
    required this.sensorProximidad,
    required this.bateria,
    required this.descripcion,
    required this.camaraBase64,
  });

  Uint8List? get imageBytes => decodeBase64Image(camaraBase64);

  factory EscenarioSimulado.fromJson(Map<String, dynamic> json) {
    return EscenarioSimulado(
      id: json['id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      zona: json['zona']?.toString() ?? '',
      humedad: (json['humedad'] as num?)?.toDouble() ?? 0,
      temperatura: (json['temperatura'] as num?)?.toDouble() ?? 0,
      sensorProximidad: (json['sensor_proximidad'] as num?)?.toDouble() ?? 0,
      bateria: (json['bateria'] as num?)?.round() ?? 100,
      descripcion: json['descripcion']?.toString() ?? '',
      camaraBase64: json['camara']?.toString() ?? '',
    );
  }
}
