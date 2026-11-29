import type { AnalisisPlaga, NivelRiesgo, PlagaDetalle } from './types.js';

function clamp(valor: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, valor));
}

function redondear(valor: number): number {
  return Math.round(valor);
}

/**
 * Calcula el riesgo y probabilidad de aparición de plagas a partir de
 * temperatura (°C), humedad relativa (%) y distancia de proximidad (cm).
 */
export function analizarPlagas(
  temperatura: number,
  humedad: number,
  sensorProximidad: number,
): AnalisisPlaga {
  const temp = clamp(temperatura, -10, 60);
  const hum = clamp(humedad, 0, 100);
  const dist = clamp(sensorProximidad, 0, 500);

  const alertaProximidad = dist < 25;
  let mensajeProximidad = 'Camino despejado para navegación.';
  if (dist < 25) {
    mensajeProximidad = `¡Obstáculo muy cercano (${dist.toFixed(1)} cm)! Detener avance o esquivar.`;
  } else if (dist <= 50) {
    mensajeProximidad = `Precaución: objeto o follaje cercano (${dist.toFixed(1)} cm).`;
  }

  let condicionClimatica = 'Óptimo';
  let probabilidadGeneral = 15;
  const plagas: PlagaDetalle[] = [];
  const recomendaciones: string[] = [];

  if (temp >= 25 && hum < 55) {
    // Cálido y seco: acelera metabolismo de insectos chupadores y causa estrés hídrico
    condicionClimatica = 'Cálido y seco (25 °C - 35 °C+)';
    const factorCalor = clamp((temp - 24) / 12, 0.2, 1);
    const factorSequedad = clamp((58 - hum) / 35, 0.2, 1);
    probabilidadGeneral = redondear(52 + (factorCalor * 0.55 + factorSequedad * 0.45) * 42);

    plagas.push(
      {
        nombre: 'Araña roja (Tetranychus urticae)',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral + 4, 30, 96)),
        motivo: 'Se reproduce rápidamente con calor intenso y aire seco.',
      },
      {
        nombre: 'Mosca blanca',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral - 2, 25, 93)),
        motivo: 'El calor acorta su ciclo biológico y aumenta la savia concentrada.',
      },
      {
        nombre: 'Trips y Pulgones',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral - 7, 20, 90)),
        motivo: 'Atraídos por plantas con estrés hídrico y altas temperaturas.',
      },
    );

    recomendaciones.push(
      'Inspeccionar el envés de las hojas en busca de ácaros o huevecillos.',
      'Incrementar humedad relativa mediante riego ligero o nebulización temprana.',
      'Considerar control biológico o jabón potásico preventivo.',
    );
  } else if (temp >= 18 && temp <= 25 && hum >= 65) {
    // Templado con alta humedad: germinación de esporas de hongos y bacterias
    condicionClimatica = 'Templado con alta humedad (18 °C - 25 °C)';
    const factorHumedad = clamp((hum - 62) / 32, 0.25, 1);
    probabilidadGeneral = redondear(55 + factorHumedad * 38);

    plagas.push(
      {
        nombre: 'Mildiu',
        categoria: 'Hongo / Bacteria',
        probabilidad: redondear(clamp(probabilidadGeneral + 3, 35, 95)),
        motivo: 'Humedad alta (> 65 %) favorece la germinación de esporas.',
      },
      {
        nombre: 'Cenicilla (Oídio)',
        categoria: 'Hongo / Bacteria',
        probabilidad: redondear(clamp(probabilidadGeneral - 3, 30, 92)),
        motivo: 'Prolifera en temperaturas templadas con poca ventilación.',
      },
      {
        nombre: 'Botrytis (Moho gris) y Roya',
        categoria: 'Hongo / Bacteria',
        probabilidad: redondear(clamp(probabilidadGeneral - 6, 25, 90)),
        motivo: 'Condensación foliar prolongada debilita el tejido vegetal.',
      },
    );

    recomendaciones.push(
      'Mejorar ventilación entre surcos para reducir humedad acumulada.',
      'Evitar riego nocturno o mojar directamente el follaje.',
      'Revisar manchas blanquecinas o polvo grisáceo en tallos y hojas.',
    );
  } else if (temp > 25 && hum >= 65) {
    // Cálido y muy húmedo: escenario crítico mixto (hongos + insectos)
    condicionClimatica = 'Cálido y húmedo (> 25 °C y >= 65 % HR)';
    const factorMixto = clamp(((temp - 24) / 10 + (hum - 62) / 30) / 2, 0.3, 1);
    probabilidadGeneral = redondear(62 + factorMixto * 33);

    plagas.push(
      {
        nombre: 'Botrytis y Mildiu',
        categoria: 'Hongo / Bacteria',
        probabilidad: redondear(clamp(probabilidadGeneral + 2, 40, 96)),
        motivo: 'Combinación cálida y húmeda acelera brotes fúngicos.',
      },
      {
        nombre: 'Mosca blanca y Pulgones',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral - 8, 30, 90)),
        motivo: 'Temperatura superior a 25 °C acelera reproducción de insectos.',
      },
    );

    recomendaciones.push(
      'Activar ventilación de emergencia en el invernadero o zona.',
      'Monitorear de inmediato tanto follaje húmedo como brotes tiernos.',
      'Separar o podar hojas con síntomas tempranos de moho.',
    );
  } else if (temp > 25 && hum >= 55 && hum < 65) {
    // Cálido con humedad moderada: el calor acelera el ciclo de insectos chupadores
    condicionClimatica = 'Cálido con humedad moderada (> 25 °C y 55–64 % HR)';
    const factorCalor = clamp((temp - 25) / 11, 0.15, 1);
    probabilidadGeneral = redondear(38 + factorCalor * 44);

    plagas.push(
      {
        nombre: 'Mosca blanca y Pulgones',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral + 3, 30, 90)),
        motivo: 'Temperaturas sobre 25 °C aceleran el metabolismo y ciclo reproductivo.',
      },
      {
        nombre: 'Trips',
        categoria: 'Insecto',
        probabilidad: redondear(clamp(probabilidadGeneral - 6, 25, 84)),
        motivo: 'El calor sostenido favorece colonización en brotes jóvenes.',
      },
    );

    recomendaciones.push(
      'Monitorear brotes nuevos y envés de hojas por presencia temprana de insectos.',
      'Mantener ventilación adecuada para evitar picos térmicos arriba de 30 °C.',
    );
  } else if (temp < 18) {
    // Frío o cambios bruscos
    condicionClimatica =
      hum >= 65 ? 'Frío y húmedo (< 18 °C y alta humedad)' : 'Fresco / Estrés térmico (< 18 °C)';
    const factorFrio = clamp((18 - temp) / 10, 0.2, 1);
    const extraHumedad = hum >= 65 ? clamp((hum - 60) / 35, 0.2, 1) : 0;
    probabilidadGeneral =
      hum >= 65
        ? redondear(34 + factorFrio * 26 + extraHumedad * 32)
        : redondear(26 + factorFrio * 28);

    if (hum >= 65) {
      plagas.push(
        {
          nombre: 'Babosas y caracoles',
          categoria: 'Molusco / Raíz',
          probabilidad: redondear(clamp(probabilidadGeneral + 4, 30, 90)),
          motivo: 'Buscan refugio en cultivos fríos con alta humedad en suelo.',
        },
        {
          nombre: 'Enfermedades radiculares (pudrición)',
          categoria: 'Hongo / Bacteria',
          probabilidad: redondear(clamp(probabilidadGeneral - 4, 25, 86)),
          motivo: 'El frío debilita las defensas naturales y el exceso de agua satura raíces.',
        },
      );
      recomendaciones.push(
        'Reducir frecuencia de riego y verificar drenaje del sustrato.',
        'Revisar base de los tallos durante la mañana o tarde por babosas.',
      );
    } else {
      plagas.push({
        nombre: 'Estrés térmico vegetal',
        categoria: 'Estrés Vegetal',
        probabilidad: redondear(clamp(probabilidadGeneral, 20, 65)),
        motivo: 'Aunque frena insectos, el frío debilita las defensas de la planta.',
      });
      recomendaciones.push(
        'Evitar cambios bruscos de temperatura y proteger plántulas sensibles.',
      );
    }
  } else if (temp >= 18 && temp <= 25 && hum < 45) {
    // Templado pero seco
    condicionClimatica = 'Templado y seco (humedad < 45 %)';
    probabilidadGeneral = redondear(34 + clamp((45 - hum) / 30, 0, 1) * 24);
    plagas.push({
      nombre: 'Trips y Araña roja (inicio preventivo)',
      categoria: 'Insecto',
      probabilidad: probabilidadGeneral,
      motivo: 'Baja humedad relativa puede comenzar a favorecer ácaros si sube el calor.',
    });
    recomendaciones.push(
      'Verificar humedad del sustrato y mantener vigilancia preventiva.',
    );
  } else {
    // Rango ideal: 18..25 °C y 45..64 %
    condicionClimatica = 'Microclima óptimo de cultivo';
    probabilidadGeneral = redondear(14 + Math.abs(temp - 21.5) * 1.5);
    plagas.push({
      nombre: 'Riesgo mínimo (monitoreo rutinario)',
      categoria: 'Estrés Vegetal',
      probabilidad: probabilidadGeneral,
      motivo: 'Temperatura y humedad dentro de parámetros saludables.',
    });
    recomendaciones.push(
      'Mantener condiciones actuales de ventilación y riego.',
      'Continuar recorridos periódicos con el robot.',
    );
  }

  let nivelRiesgo: NivelRiesgo = 'BAJO';
  if (probabilidadGeneral >= 85) {
    nivelRiesgo = 'CRÍTICO';
  } else if (probabilidadGeneral >= 65) {
    nivelRiesgo = 'ALTO';
  } else if (probabilidadGeneral >= 35) {
    nivelRiesgo = 'MODERADO';
  }

  return {
    nivel_riesgo: nivelRiesgo,
    probabilidad_general: clamp(probabilidadGeneral, 0, 100),
    condicion_climatica: condicionClimatica,
    alerta_proximidad: alertaProximidad,
    mensaje_proximidad: mensajeProximidad,
    plagas_probables: plagas,
    recomendaciones,
  };
}
