import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'cliente_backend.dart';
import 'cliente_carro.dart';

/// Genera un UUID v4 válido (RFC 4122) sin dependencias externas.
String generarUuidV4([Random? rng]) {
  final r = rng ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20, 32)}';
}

/// Lectura individual almacenada localmente con bandera de sincronización.
class LecturaGuardada {
  const LecturaGuardada({
    required this.idLocal,
    required this.tsCarro,
    required this.fecha,
    required this.x,
    required this.y,
    this.humedad,
    this.temp,
    this.sincronizada = false,
  });

  factory LecturaGuardada.desdeCarro(LecturaCarro l, {DateTime? ahora}) => LecturaGuardada(
    idLocal: l.id,
    tsCarro: l.ts,
    fecha: (ahora ?? DateTime.now()).toUtc().toIso8601String(),
    x: l.x,
    y: l.y,
    humedad: l.humedad,
    temp: l.temp,
  );

  factory LecturaGuardada.fromJson(Map<String, dynamic> j) => LecturaGuardada(
    idLocal: (j['id_local'] as num).toInt(),
    tsCarro: (j['ts_carro'] as num).toInt(),
    fecha: j['fecha'] as String,
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    humedad: (j['humedad'] as num?)?.toDouble(),
    temp: (j['temp'] as num?)?.toDouble(),
    sincronizada: j['sincronizada'] as bool? ?? false,
  );

  final int idLocal;
  final int tsCarro;
  final String fecha;
  final double x;
  final double y;
  final double? humedad;
  final double? temp;
  final bool sincronizada;

  LecturaGuardada copiar({bool? sincronizada}) => LecturaGuardada(
    idLocal: idLocal,
    tsCarro: tsCarro,
    fecha: fecha,
    x: x,
    y: y,
    humedad: humedad,
    temp: temp,
    sincronizada: sincronizada ?? this.sincronizada,
  );

  LecturaCarro aLecturaCarro() => LecturaCarro(
    id: idLocal,
    ts: tsCarro,
    x: x,
    y: y,
    humedad: humedad,
    temp: temp,
  );

  Map<String, dynamic> toJsonLocal() => {
    'id_local': idLocal,
    'ts_carro': tsCarro,
    'fecha': fecha,
    'x': x,
    'y': y,
    'humedad': humedad,
    'temp': temp,
    'sincronizada': sincronizada,
  };

  /// Formato exacto que espera `POST /api/recorridos/:uuid/lecturas`.
  Map<String, dynamic> toJsonBackend() => {
    'id_local': idLocal,
    'ts_carro': tsCarro,
    'fecha': fecha,
    'x': x,
    'y': y,
    'humedad': humedad,
    'temp': temp,
  };
}

/// Recorrido guardado en el teléfono con sus lecturas y estado de sincronización.
class RecorridoLocal {
  const RecorridoLocal({
    required this.uuid,
    required this.nombre,
    required this.inicio,
    this.creadoEnServidor = false,
    this.lecturas = const [],
  });

  factory RecorridoLocal.nuevo({String? nombre, DateTime? ahora}) {
    final t = (ahora ?? DateTime.now()).toUtc();
    final etiqueta =
        nombre ??
        'Recorrido ${t.toLocal().day.toString().padLeft(2, '0')}/${t.toLocal().month.toString().padLeft(2, '0')} '
            '${t.toLocal().hour.toString().padLeft(2, '0')}:${t.toLocal().minute.toString().padLeft(2, '0')}';
    return RecorridoLocal(uuid: generarUuidV4(), nombre: etiqueta, inicio: t.toIso8601String());
  }

  factory RecorridoLocal.fromJson(Map<String, dynamic> j) => RecorridoLocal(
    uuid: j['uuid'] as String,
    nombre: j['nombre'] as String? ?? 'Recorrido',
    inicio: j['inicio'] as String,
    creadoEnServidor: j['creado_en_servidor'] as bool? ?? false,
    lecturas: ((j['lecturas'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(LecturaGuardada.fromJson)
        .toList(),
  );

  final String uuid;
  final String nombre;
  final String inicio;
  final bool creadoEnServidor;
  final List<LecturaGuardada> lecturas;

  int get pendientes => lecturas.where((l) => !l.sincronizada).length;
  int get subidas => lecturas.length - pendientes;
  bool get necesitaSincronizar => !creadoEnServidor || pendientes > 0;

  RecorridoLocal copiar({
    String? nombre,
    bool? creadoEnServidor,
    List<LecturaGuardada>? lecturas,
  }) => RecorridoLocal(
    uuid: uuid,
    nombre: nombre ?? this.nombre,
    inicio: inicio,
    creadoEnServidor: creadoEnServidor ?? this.creadoEnServidor,
    lecturas: lecturas ?? this.lecturas,
  );

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'nombre': nombre,
    'inicio': inicio,
    'creado_en_servidor': creadoEnServidor,
    'lecturas': lecturas.map((l) => l.toJsonLocal()).toList(),
  };
}

class ResultadoSincronizacion {
  const ResultadoSincronizacion({
    required this.recorridosSubidos,
    required this.lecturasSubidas,
    this.error,
  });

  final int recorridosSubidos;
  final int lecturasSubidas;
  final String? error;
}

/// Persiste recorridos y lecturas en el teléfono y los sincroniza por lotes al backend.
class RepositorioRecorridos {
  RepositorioRecorridos(this._prefs);

  static const _kRecorridos = 'recorridos_locales_v1';
  static const _tamanoLote = 500;

  final SharedPreferences _prefs;

  List<RecorridoLocal> cargar() {
    final raw = _prefs.getString(_kRecorridos);
    if (raw == null || raw.isEmpty) return [];
    try {
      final lista = jsonDecode(raw);
      if (lista is List) {
        return lista
            .whereType<Map<String, dynamic>>()
            .map(RecorridoLocal.fromJson)
            .toList();
      }
    } on FormatException {
      // si el JSON se dañó, empezamos limpio
    }
    return [];
  }

  Future<void> guardar(List<RecorridoLocal> recorridos) async {
    final json = jsonEncode(recorridos.map((r) => r.toJson()).toList());
    await _prefs.setString(_kRecorridos, json);
  }

  /// Sube todos los recorridos y lecturas pendientes de forma idempotente.
  /// Nunca marca una lectura como sincronizada hasta que el backend confirma.
  Future<(List<RecorridoLocal>, ResultadoSincronizacion)> sincronizar({
    required List<RecorridoLocal> actuales,
    required ClienteBackend cliente,
    required String token,
  }) async {
    final copia = List<RecorridoLocal>.from(actuales);
    var recorridosSubidos = 0;
    var lecturasSubidas = 0;
    String? primerError;

    for (var i = 0; i < copia.length; i++) {
      var r = copia[i];
      if (!r.necesitaSincronizar) continue;
      try {
        if (!r.creadoEnServidor) {
          await cliente.crearRecorrido(
            token: token,
            uuid: r.uuid,
            nombre: r.nombre,
            inicio: r.inicio,
          );
          r = r.copiar(creadoEnServidor: true);
          copia[i] = r;
          recorridosSubidos++;
          await guardar(copia);
        }

        final indicesPendientes = <int>[];
        for (var j = 0; j < r.lecturas.length; j++) {
          if (!r.lecturas[j].sincronizada) indicesPendientes.add(j);
        }

        for (var inicio = 0; inicio < indicesPendientes.length; inicio += _tamanoLote) {
          final fin = (inicio + _tamanoLote).clamp(0, indicesPendientes.length);
          final chunkIdx = indicesPendientes.sublist(inicio, fin);
          final payload = [for (final idx in chunkIdx) r.lecturas[idx].toJsonBackend()];
          await cliente.subirLecturas(token: token, uuid: r.uuid, lecturas: payload);

          final nuevasLecturas = List<LecturaGuardada>.from(r.lecturas);
          for (final idx in chunkIdx) {
            nuevasLecturas[idx] = nuevasLecturas[idx].copiar(sincronizada: true);
          }
          r = r.copiar(lecturas: nuevasLecturas);
          copia[i] = r;
          lecturasSubidas += chunkIdx.length;
          await guardar(copia);
        }
      } on ErrorBackend catch (e) {
        primerError ??= e.mensaje;
        break;
      }
    }

    return (
      copia,
      ResultadoSincronizacion(
        recorridosSubidos: recorridosSubidos,
        lecturasSubidas: lecturasSubidas,
        error: primerError,
      ),
    );
  }
}
