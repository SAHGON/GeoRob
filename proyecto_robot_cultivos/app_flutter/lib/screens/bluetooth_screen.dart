import 'package:flutter/material.dart';
import '../services/bluetooth_service.dart';

class BluetoothScreen extends StatefulWidget {
  final RobotStateController controller;

  const BluetoothScreen({super.key, required this.controller});

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  late final TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.api.baseUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Servidor Backend HonoJS',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _urlCtrl,
                      decoration: InputDecoration(
                        labelText: 'URL del Backend',
                        hintText: 'http://192.168.1.50:3000',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Emulador Android (10.0.2.2)'),
                          onPressed: () {
                            _urlCtrl.text = 'http://10.0.2.2:3000';
                            ctrl.actualizarUrlBackend(_urlCtrl.text);
                          },
                        ),
                        ActionChip(
                          label: const Text('Localhost'),
                          onPressed: () {
                            _urlCtrl.text = 'http://localhost:3000';
                            ctrl.actualizarUrlBackend(_urlCtrl.text);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => ctrl.actualizarUrlBackend(_urlCtrl.text),
                        icon: const Icon(Icons.sync),
                        label: const Text('Guardar URL y Probar Conexión'),
                      ),
                    ),
                  ],
                ),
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
                      'Conexión Bluetooth (ESP32-S3 usa BLE 5.0)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          label: Text('Simulado (HonoJS)'),
                          icon: Icon(Icons.science_outlined),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text('BLE Real (ESP32-S3)'),
                          icon: Icon(Icons.bluetooth),
                        ),
                      ],
                      selected: {ctrl.modoSimulado},
                      onSelectionChanged: (set) {
                        ctrl.cambiarModoBluetooth(set.first);
                      },
                    ),
                    const SizedBox(height: 12),
                    if (ctrl.modoSimulado) ...[
                      const Text(
                        'En modo simulado, la app recibe paquetes Bluetooth generados por el backend HonoJS y los reenvía vía POST /api/bluetooth/ingesta.',
                        style: TextStyle(fontSize: 12.5, color: Colors.black54),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: ctrl.bleConectado
                                  ? ctrl.desconectarBluetooth
                                  : ctrl.conectarBluetoothSimulado,
                              icon: Icon(
                                ctrl.bleConectado
                                    ? Icons.bluetooth_disabled
                                    : Icons.bluetooth_connected,
                              ),
                              label: Text(
                                ctrl.bleConectado
                                    ? 'Desconectar Simulado'
                                    : 'Conectar BLE Simulado',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: ctrl.recibirPaqueteBluetoothSimulado,
                            icon: const Icon(Icons.download),
                            label: const Text('Leer paquete'),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: ctrl.escaneandoBle ? null : ctrl.escanearBleReal,
                              icon: const Icon(Icons.bluetooth_searching),
                              label: Text(
                                ctrl.escaneandoBle ? 'Escaneando...' : 'Buscar Robot ESP32-S3',
                              ),
                            ),
                          ),
                          if (ctrl.bleConectado) ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: ctrl.desconectarBluetooth,
                              child: const Text('Desconectar'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (ctrl.dispositivosEncontrados.isEmpty)
                        const Text(
                          'Presiona "Buscar Robot ESP32-S3" desde tu teléfono con Bluetooth encendido.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        )
                      else
                        ...ctrl.dispositivosEncontrados.map((res) {
                          final name = res.device.platformName.isNotEmpty
                              ? res.device.platformName
                              : 'Dispositivo sin nombre';
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.memory),
                            title: Text(name),
                            subtitle: Text('${res.device.remoteId.str} · RSSI ${res.rssi} dBm'),
                            trailing: FilledButton.tonal(
                              onPressed: () => ctrl.conectarBleReal(res.device),
                              child: const Text('Conectar'),
                            ),
                          );
                        }),
                    ],
                  ],
                ),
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
                      'Registro de eventos Bluetooth / POST',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 220),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF101812),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: ctrl.logs.length,
                        itemBuilder: (_, idx) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            ctrl.logs[idx],
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              color: Color(0xFFA5D6A7),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
