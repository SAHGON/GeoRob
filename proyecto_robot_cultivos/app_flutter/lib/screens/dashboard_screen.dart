import 'package:flutter/material.dart';
import '../services/bluetooth_service.dart';
import '../widgets/camera_feed_card.dart';
import '../widgets/pest_risk_card.dart';

class DashboardScreen extends StatelessWidget {
  final RobotStateController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final lectura = controller.ultimaLectura;

        return RefreshIndicator(
          onRefresh: controller.sincronizarTodo,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatusBanner(controller: controller),
              if (controller.ultimoError != null) ...[
                const SizedBox(height: 10),
                MaterialBanner(
                  backgroundColor: Colors.red.shade50,
                  content: Text(
                    controller.ultimoError!,
                    style: TextStyle(color: Colors.red.shade900, fontSize: 12.5),
                  ),
                  actions: [
                    TextButton(
                      onPressed: controller.sincronizarTodo,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              CameraFeedCard(lectura: lectura),
              const SizedBox(height: 12),
              if (lectura != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: _SensorMetricCard(
                        titulo: 'Temperatura',
                        valor: '${lectura.temperatura.toStringAsFixed(1)} °C',
                        subtitulo: 'DHT11 · GPIO 47',
                        icono: Icons.thermostat,
                        color: lectura.temperatura >= 28
                            ? Colors.deepOrange
                            : (lectura.temperatura < 18 ? Colors.blue : Colors.teal),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SensorMetricCard(
                        titulo: 'Humedad',
                        valor: '${lectura.humedad.toStringAsFixed(1)} %',
                        subtitulo: 'Humedad relativa',
                        icono: Icons.water_drop,
                        color: lectura.humedad >= 70 ? Colors.indigo : Colors.cyan.shade700,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SensorMetricCard(
                        titulo: 'Proximidad',
                        valor: '${lectura.sensorProximidad.toStringAsFixed(0)} cm',
                        subtitulo: 'HC-SR04',
                        icono: Icons.sensors,
                        color: lectura.sensorProximidad < 25 ? Colors.red : Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                PestRiskCard(analisis: lectura.analisis),
                const SizedBox(height: 14),
                _RecentHistorySection(controller: controller),
              ] else if (controller.cargando) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.cloud_off, size: 42, color: Colors.grey),
                        const SizedBox(height: 8),
                        const Text(
                          'Sin telemetría cargada todavía',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Inicia el backend HonoJS o ajusta la URL en la pestaña Conexión.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: controller.sincronizarTodo,
                          icon: const Icon(Icons.sync),
                          label: const Text('Conectar ahora'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final RobotStateController controller;

  const _StatusBanner({required this.controller});

  @override
  Widget build(BuildContext context) {
    final bleTxt = controller.bleConectado
        ? (controller.modoSimulado ? 'BLE Simulado' : 'BLE Conectado')
        : 'BLE Desconectado';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Chip(
          avatar: Icon(
            controller.backendEnLinea ? Icons.cloud_done : Icons.cloud_off,
            size: 18,
            color: controller.backendEnLinea ? Colors.green.shade800 : Colors.red.shade700,
          ),
          label: Text(
            controller.backendEnLinea ? 'HonoJS en línea' : 'HonoJS sin conexión',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Chip(
          avatar: Icon(
            controller.bleConectado ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
            size: 18,
            color: controller.bleConectado ? Colors.blue.shade700 : Colors.grey,
          ),
          label: Text(bleTxt, style: const TextStyle(fontSize: 12)),
        ),
        ActionChip(
          avatar: const Icon(Icons.bolt, size: 18),
          label: const Text('Siguiente lectura', style: TextStyle(fontSize: 12)),
          onPressed: () => controller.simularEscenario(null),
        ),
      ],
    );
  }
}

class _SensorMetricCard extends StatelessWidget {
  final String titulo;
  final String valor;
  final String subtitulo;
  final IconData icono;
  final Color color;

  const _SensorMetricCard({
    required this.titulo,
    required this.valor,
    required this.subtitulo,
    required this.icono,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          children: [
            Icon(icono, color: color, size: 26),
            const SizedBox(height: 6),
            Text(
              valor,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 3),
            Text(
              titulo,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            Text(
              subtitulo,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentHistorySection extends StatelessWidget {
  final RobotStateController controller;

  const _RecentHistorySection({required this.controller});

  @override
  Widget build(BuildContext context) {
    if (controller.historial.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Últimas lecturas registradas en BD JSON',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            ...controller.historial.take(5).map(
                  (h) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.green.shade50,
                      child: Text(
                        '${h.analisis.probabilidadGeneral}%',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(h.zona, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      '${h.temperatura}°C · ${h.humedad}% HR · ${h.sensorProximidad} cm (${h.origen})',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: Text(
                      h.analisis.nivelRiesgo,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
