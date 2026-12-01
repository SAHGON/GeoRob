import 'package:flutter/material.dart';

import '../../logica/riesgo_plaga.dart';
import '../../servicios/recorridos.dart';

/// Pestaña 4 (Historial): estado de sincronización con el servidor y lista de recorridos guardados.
class PestanaHistorial extends StatelessWidget {
  const PestanaHistorial({
    super.key,
    required this.recorridos,
    required this.recorridoActivoUuid,
    required this.tieneSesion,
    required this.sincronizando,
    required this.mensajeSync,
    required this.errorSync,
    required this.alSincronizar,
    required this.alNuevoRecorrido,
    required this.alVerEnMapa,
    required this.alExportarCsv,
    required this.alEliminarRecorrido,
  });

  final List<RecorridoLocal> recorridos;
  final String? recorridoActivoUuid;
  final bool tieneSesion;
  final bool sincronizando;
  final String? mensajeSync;
  final bool errorSync;
  final VoidCallback alSincronizar;
  final VoidCallback alNuevoRecorrido;
  final ValueChanged<RecorridoLocal> alVerEnMapa;
  final ValueChanged<RecorridoLocal> alExportarCsv;
  final ValueChanged<String> alEliminarRecorrido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final totalPendientes = recorridos.fold<int>(0, (s, r) => s + r.pendientes);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0D2818), Color(0xFF1B5E20)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFA5D6A7).withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.cloud_upload_outlined,
                        color: Color(0xFFA5D6A7),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sincronización',
                            style: tema.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            totalPendientes > 0
                                ? '$totalPendientes ${totalPendientes == 1 ? 'lectura pendiente' : 'lecturas pendientes'} · ${recorridos.length} recorridos'
                                : recorridos.isEmpty
                                ? 'Sin recorridos guardados aún'
                                : 'Todo sincronizado · ${recorridos.length} recorridos',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFFC8E6C9),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: sincronizando ? null : alSincronizar,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFA5D6A7),
                          foregroundColor: const Color(0xFF0D2818),
                          minimumSize: const Size(0, 44),
                        ),
                        icon: sincronizando
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF0D2818),
                                ),
                              )
                            : Icon(
                                tieneSesion ? Icons.sync_rounded : Icons.login_rounded,
                                size: 18,
                              ),
                        label: Text(
                          sincronizando
                              ? 'Sincronizando…'
                              : tieneSesion
                              ? 'Sincronizar ahora'
                              : 'Iniciar sesión para subir',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: alNuevoRecorrido,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Nuevo'),
                    ),
                  ],
                ),
                if (mensajeSync != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: errorSync
                          ? esquema.errorContainer
                          : Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      mensajeSync!,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: errorSync ? esquema.onErrorContainer : Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (recorridos.isEmpty)
            Card(
              color: esquema.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.history_rounded, size: 36, color: esquema.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(
                      'Sin recorridos guardados',
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Conecta el carro o usa el Modo demo para registrar tu primer recorrido.',
                      style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            for (final r in recorridos) ...[
              _TarjetaRecorridoHistorial(
                recorrido: r,
                activo: r.uuid == recorridoActivoUuid,
                alVerEnMapa: () => alVerEnMapa(r),
                alExportarCsv: r.lecturas.isEmpty ? null : () => alExportarCsv(r),
                alEliminar: () => alEliminarRecorrido(r.uuid),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

/// Tarjeta visual de un recorrido en la pestaña Historial con promedio climático,
/// badge de riesgo dominante y estado de sincronización.
class _TarjetaRecorridoHistorial extends StatelessWidget {
  const _TarjetaRecorridoHistorial({
    required this.recorrido,
    required this.activo,
    required this.alVerEnMapa,
    required this.alExportarCsv,
    required this.alEliminar,
  });

  final RecorridoLocal recorrido;
  final bool activo;
  final VoidCallback alVerEnMapa;
  final VoidCallback? alExportarCsv;
  final VoidCallback alEliminar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    double sumaH = 0;
    int nH = 0;
    double sumaT = 0;
    int nT = 0;
    for (final l in recorrido.lecturas) {
      if (l.humedad != null) {
        sumaH += l.humedad!;
        nH++;
      }
      if (l.temp != null) {
        sumaT += l.temp!;
        nT++;
      }
    }
    final promH = nH > 0 ? sumaH / nH : null;
    final promT = nT > 0 ? sumaT / nT : null;
    final analisis = (promH != null && promT != null)
        ? analizarPlagas(temperatura: promT, humedad: promH)
        : null;

    final colorRiesgo = switch (analisis?.nivelRiesgo) {
      NivelRiesgo.bajo => const Color(0xFF2E7D32),
      NivelRiesgo.moderado => const Color(0xFFF57F17),
      NivelRiesgo.alto => const Color(0xFFE65100),
      NivelRiesgo.critico => const Color(0xFFC62828),
      null => esquema.outline,
    };

    return Card(
      color: activo
          ? esquema.primaryContainer.withValues(alpha: 0.32)
          : esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alVerEnMapa,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorRiesgo.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  recorrido.necesitaSincronizar
                      ? Icons.cloud_queue_rounded
                      : Icons.cloud_done_rounded,
                  color: colorRiesgo,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recorrido.nombre,
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (analisis != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colorRiesgo.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              analisis.nivelRiesgo.etiqueta,
                              style: tema.textTheme.labelSmall?.copyWith(
                                color: colorRiesgo,
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        if (promH != null && promT != null)
                          Text(
                            '${promH.round()}% · ${promT.toStringAsFixed(0)}°C',
                            style: tema.textTheme.labelSmall?.copyWith(
                              color: esquema.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        Text(
                          '${recorrido.lecturas.length} lect. · '
                          '${recorrido.necesitaSincronizar ? '${recorrido.pendientes} pendientes' : 'Sincronizado'}',
                          style: tema.textTheme.labelSmall?.copyWith(
                            color: esquema.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Exportar CSV',
                visualDensity: VisualDensity.compact,
                onPressed: alExportarCsv,
                icon: const Icon(Icons.download_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Eliminar recorrido',
                visualDensity: VisualDensity.compact,
                onPressed: alEliminar,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
