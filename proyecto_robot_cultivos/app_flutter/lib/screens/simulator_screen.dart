import 'package:flutter/material.dart';
import '../services/bluetooth_service.dart';

class SimulatorScreen extends StatefulWidget {
  final RobotStateController controller;

  const SimulatorScreen({super.key, required this.controller});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  double _tempManual = 31.0;
  double _humManual = 34.0;
  double _proxManual = 70.0;
  final TextEditingController _zonaCtrl = TextEditingController(text: 'Zona de Prueba');

  @override
  void dispose() {
    _zonaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final escenarios = widget.controller.escenarios;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: SwitchListTile(
                title: const Text(
                  'Auto-simulación de lecturas en HonoJS',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Rota automáticamente entre los escenarios JSON (cada 4 segundos).',
                ),
                value: widget.controller.autoSimulacionBackend,
                onChanged: (v) => widget.controller.toggleAutoSimulacion(v),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Simulador Manual de POST /api/telemetria',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ajusta valores personalizados para probar cómo responde el detector de plagas.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _zonaCtrl,
                      decoration: InputDecoration(
                        labelText: 'Nombre de la zona',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text('Temperatura: ${_tempManual.toStringAsFixed(1)} °C'),
                    Slider(
                      value: _tempManual,
                      min: 5,
                      max: 45,
                      divisions: 80,
                      label: '${_tempManual.toStringAsFixed(1)} °C',
                      onChanged: (v) => setState(() => _tempManual = v),
                    ),
                    Text('Humedad relativa: ${_humManual.toStringAsFixed(1)} %'),
                    Slider(
                      value: _humManual,
                      min: 10,
                      max: 98,
                      divisions: 88,
                      label: '${_humManual.toStringAsFixed(1)} %',
                      onChanged: (v) => setState(() => _humManual = v),
                    ),
                    Text('Sensor de proximidad: ${_proxManual.toStringAsFixed(0)} cm'),
                    Slider(
                      value: _proxManual,
                      min: 5,
                      max: 200,
                      divisions: 39,
                      label: '${_proxManual.toStringAsFixed(0)} cm',
                      onChanged: (v) => setState(() => _proxManual = v),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await widget.controller.enviarTelemetriaManual(
                            humedad: _humManual,
                            temperatura: _tempManual,
                            proximidad: _proxManual,
                            zona: _zonaCtrl.text.trim().isEmpty
                                ? 'Zona de Prueba'
                                : _zonaCtrl.text.trim(),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Lectura enviada por POST al backend HonoJS'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.send),
                        label: const Text('Enviar POST con estos datos'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Escenarios predefinidos en BD JSON (con cámara Base64)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (escenarios.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Sincroniza con el backend HonoJS para cargar los 8 escenarios.'),
                ),
              )
            else
              ...escenarios.map((esc) {
                final bytes = esc.imageBytes;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(10),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: bytes != null
                          ? Image.memory(bytes, width: 72, height: 54, fit: BoxFit.cover)
                          : Container(
                              width: 72,
                              height: 54,
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.image_not_supported),
                            ),
                    ),
                    title: Text(
                      esc.nombre,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          '${esc.temperatura}°C · ${esc.humedad}% HR · ${esc.sensorProximidad} cm',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                        Text(esc.descripcion, style: const TextStyle(fontSize: 11.5)),
                      ],
                    ),
                    trailing: IconButton.filledTonal(
                      tooltip: 'Emitir escenario',
                      icon: const Icon(Icons.play_arrow),
                      onPressed: () async {
                        await widget.controller.simularEscenario(esc.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Escenario "${esc.nombre}" emitido')),
                          );
                        }
                      },
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
