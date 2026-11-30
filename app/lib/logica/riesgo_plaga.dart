/// Nota obligatoria que siempre debe acompañar cualquier resultado de riesgo.
const notaRiesgoPlaga = 'Estimación de apoyo, no es un diagnóstico.';

enum NivelRiesgo {
  bajo('BAJO'),
  moderado('MODERADO'),
  alto('ALTO'),
  critico('CRÍTICO');

  const NivelRiesgo(this.etiqueta);
  final String etiqueta;
}

class PlagaDetalle {
  const PlagaDetalle({
    required this.nombre,
    required this.categoria,
    required this.probabilidad,
    required this.motivo,
  });

  final String nombre;
  final String categoria;
  final int probabilidad;
  final String motivo;
}

class AnalisisPlaga {
  const AnalisisPlaga({
    required this.nivelRiesgo,
    required this.probabilidadGeneral,
    required this.condicionClimatica,
    required this.plagasProbables,
    required this.recomendaciones,
  });

  final NivelRiesgo nivelRiesgo;
  final int probabilidadGeneral;
  final String condicionClimatica;
  final List<PlagaDetalle> plagasProbables;
  final List<String> recomendaciones;
}

double _clamp(double valor, double min, double max) =>
    valor < min ? min : (valor > max ? max : valor);

int _redondear(double valor) => valor.round();

/// Calcula el riesgo y probabilidad de aparición de plagas a partir de
/// promedios de temperatura (°C) y humedad relativa (%).
///
/// Portado de `proyecto_robot_cultivos/backend_hono/src/pestAnalyzer.ts`.
/// No incluye distancia de proximidad (regla de `Claude.md`).
AnalisisPlaga analizarPlagas({required double temperatura, required double humedad}) {
  final temp = _clamp(temperatura, -10, 60);
  final hum = _clamp(humedad, 0, 100);

  String condicionClimatica;
  int probabilidadGeneral;
  final plagas = <PlagaDetalle>[];
  final recomendaciones = <String>[];

  if (temp >= 25 && hum < 55) {
    condicionClimatica = 'Cálido y seco (≥ 25 °C, HR < 55 %)';
    final factorCalor = _clamp((temp - 24) / 12, 0.2, 1);
    final factorSequedad = _clamp((58 - hum) / 35, 0.2, 1);
    probabilidadGeneral = _redondear(52 + (factorCalor * 0.55 + factorSequedad * 0.45) * 42);

    plagas.addAll([
      PlagaDetalle(
        nombre: 'Araña roja (Tetranychus urticae)',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral + 4, 30, 96)),
        motivo: 'Se reproduce rápidamente con calor intenso y aire seco.',
      ),
      PlagaDetalle(
        nombre: 'Mosca blanca',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 2, 25, 93)),
        motivo: 'El calor acorta su ciclo biológico y aumenta la savia concentrada.',
      ),
      PlagaDetalle(
        nombre: 'Trips y Pulgones',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 7, 20, 90)),
        motivo: 'Atraídos por plantas con estrés hídrico y altas temperaturas.',
      ),
    ]);

    recomendaciones.addAll([
      'Inspeccionar el envés de las hojas en busca de ácaros o huevecillos.',
      'Incrementar humedad relativa mediante riego ligero o nebulización temprana.',
      'Considerar control biológico o jabón potásico preventivo.',
    ]);
  } else if (temp >= 18 && temp <= 25 && hum >= 65) {
    condicionClimatica = 'Templado con alta humedad (18–25 °C, HR ≥ 65 %)';
    final factorHumedad = _clamp((hum - 62) / 32, 0.25, 1);
    probabilidadGeneral = _redondear(55 + factorHumedad * 38);

    plagas.addAll([
      PlagaDetalle(
        nombre: 'Mildiu',
        categoria: 'Hongo / Bacteria',
        probabilidad: _redondear(_clamp(probabilidadGeneral + 3, 35, 95)),
        motivo: 'Humedad alta (≥ 65 %) favorece la germinación de esporas.',
      ),
      PlagaDetalle(
        nombre: 'Cenicilla (Oídio)',
        categoria: 'Hongo / Bacteria',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 3, 30, 92)),
        motivo: 'Prolifera en temperaturas templadas con poca ventilación.',
      ),
      PlagaDetalle(
        nombre: 'Botrytis (Moho gris) y Roya',
        categoria: 'Hongo / Bacteria',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 6, 25, 90)),
        motivo: 'Condensación foliar prolongada debilita el tejido vegetal.',
      ),
    ]);

    recomendaciones.addAll([
      'Mejorar ventilación entre surcos para reducir humedad acumulada.',
      'Evitar riego nocturno o mojar directamente el follaje.',
      'Revisar manchas blanquecinas o polvo grisáceo en tallos y hojas.',
    ]);
  } else if (temp > 25 && hum >= 65) {
    condicionClimatica = 'Cálido y húmedo (> 25 °C, HR ≥ 65 %)';
    final factorMixto = _clamp(((temp - 24) / 10 + (hum - 62) / 30) / 2, 0.3, 1);
    probabilidadGeneral = _redondear(62 + factorMixto * 33);

    plagas.addAll([
      PlagaDetalle(
        nombre: 'Botrytis y Mildiu',
        categoria: 'Hongo / Bacteria',
        probabilidad: _redondear(_clamp(probabilidadGeneral + 2, 40, 96)),
        motivo: 'Combinación cálida y húmeda acelera brotes fúngicos.',
      ),
      PlagaDetalle(
        nombre: 'Mosca blanca y Pulgones',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 8, 30, 90)),
        motivo: 'Temperatura superior a 25 °C acelera reproducción de insectos.',
      ),
    ]);

    recomendaciones.addAll([
      'Activar ventilación de emergencia en el invernadero o zona.',
      'Monitorear de inmediato tanto follaje húmedo como brotes tiernos.',
      'Separar o podar hojas con síntomas tempranos de moho.',
    ]);
  } else if (temp > 25 && hum >= 55 && hum < 65) {
    condicionClimatica = 'Cálido con humedad moderada (> 25 °C, HR 55–64 %)';
    final factorCalor = _clamp((temp - 25) / 11, 0.15, 1);
    probabilidadGeneral = _redondear(38 + factorCalor * 44);

    plagas.addAll([
      PlagaDetalle(
        nombre: 'Mosca blanca y Pulgones',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral + 3, 30, 90)),
        motivo: 'Temperaturas sobre 25 °C aceleran el metabolismo y ciclo reproductivo.',
      ),
      PlagaDetalle(
        nombre: 'Trips',
        categoria: 'Insecto',
        probabilidad: _redondear(_clamp(probabilidadGeneral - 6, 25, 84)),
        motivo: 'El calor sostenido favorece colonización en brotes jóvenes.',
      ),
    ]);

    recomendaciones.addAll([
      'Monitorear brotes nuevos y envés de hojas por presencia temprana de insectos.',
      'Mantener ventilación adecuada para evitar picos térmicos arriba de 30 °C.',
    ]);
  } else if (temp < 18) {
    condicionClimatica = hum >= 65
        ? 'Frío y húmedo (< 18 °C, HR ≥ 65 %)'
        : 'Fresco / Estrés térmico (< 18 °C)';
    final factorFrio = _clamp((18 - temp) / 10, 0.2, 1);
    final extraHumedad = hum >= 65 ? _clamp((hum - 60) / 35, 0.2, 1) : 0.0;
    probabilidadGeneral = hum >= 65
        ? _redondear(34 + factorFrio * 26 + extraHumedad * 32)
        : _redondear(26 + factorFrio * 28);

    if (hum >= 65) {
      plagas.addAll([
        PlagaDetalle(
          nombre: 'Babosas y caracoles',
          categoria: 'Molusco / Raíz',
          probabilidad: _redondear(_clamp(probabilidadGeneral + 4, 30, 90)),
          motivo: 'Buscan refugio en cultivos fríos con alta humedad en suelo.',
        ),
        PlagaDetalle(
          nombre: 'Enfermedades radiculares (pudrición)',
          categoria: 'Hongo / Bacteria',
          probabilidad: _redondear(_clamp(probabilidadGeneral - 4, 25, 86)),
          motivo: 'El frío debilita las defensas naturales y el exceso de agua satura raíces.',
        ),
      ]);
      recomendaciones.addAll([
        'Reducir frecuencia de riego y verificar drenaje del sustrato.',
        'Revisar base de los tallos durante la mañana o tarde por babosas.',
      ]);
    } else {
      plagas.add(
        PlagaDetalle(
          nombre: 'Estrés térmico vegetal',
          categoria: 'Estrés Vegetal',
          probabilidad: _redondear(_clamp(probabilidadGeneral.toDouble(), 20, 65)),
          motivo: 'Aunque frena insectos, el frío debilita las defensas de la planta.',
        ),
      );
      recomendaciones.add(
        'Evitar cambios bruscos de temperatura y proteger plántulas sensibles.',
      );
    }
  } else if (temp >= 18 && temp <= 25 && hum < 45) {
    condicionClimatica = 'Templado y seco (18–25 °C, HR < 45 %)';
    probabilidadGeneral = _redondear(34 + _clamp((45 - hum) / 30, 0, 1) * 24);
    plagas.add(
      PlagaDetalle(
        nombre: 'Trips y Araña roja (preventivo)',
        categoria: 'Insecto',
        probabilidad: probabilidadGeneral,
        motivo: 'Baja humedad relativa puede comenzar a favorecer ácaros si sube el calor.',
      ),
    );
    recomendaciones.add('Verificar humedad del sustrato y mantener vigilancia preventiva.');
  } else {
    condicionClimatica = 'Microclima óptimo de cultivo (18–25 °C, HR 45–64 %)';
    probabilidadGeneral = _redondear(14 + (temp - 21.5).abs() * 1.5);
    plagas.add(
      PlagaDetalle(
        nombre: 'Riesgo mínimo (monitoreo rutinario)',
        categoria: 'Estrés Vegetal',
        probabilidad: probabilidadGeneral,
        motivo: 'Temperatura y humedad dentro de parámetros saludables.',
      ),
    );
    recomendaciones.addAll([
      'Mantener condiciones actuales de ventilación y riego.',
      'Continuar recorridos periódicos con ROMEX.',
    ]);
  }

  final probFinal = probabilidadGeneral.clamp(0, 100);
  final NivelRiesgo nivelRiesgo;
  if (probFinal >= 85) {
    nivelRiesgo = NivelRiesgo.critico;
  } else if (probFinal >= 65) {
    nivelRiesgo = NivelRiesgo.alto;
  } else if (probFinal >= 35) {
    nivelRiesgo = NivelRiesgo.moderado;
  } else {
    nivelRiesgo = NivelRiesgo.bajo;
  }

  return AnalisisPlaga(
    nivelRiesgo: nivelRiesgo,
    probabilidadGeneral: probFinal,
    condicionClimatica: condicionClimatica,
    plagasProbables: List.unmodifiable(plagas),
    recomendaciones: List.unmodifiable(recomendaciones),
  );
}
