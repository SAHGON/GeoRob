import 'package:flutter/material.dart';
import '../models/telemetry_models.dart';
import '../services/bluetooth_service.dart';
import '../widgets/route_preview_painter.dart';

class ControlScreen extends StatefulWidget {
  final RobotStateController controller;

  const ControlScreen({super.key, required this.controller});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  final List<PasoMovimiento> _pasos = [
    const PasoMovimiento(direccion: DireccionMovimiento.adelante, metros: 5.0),
    const PasoMovimiento(direccion: DireccionMovimiento.derecha, metros: 2.0),
  ];

  DireccionMovimiento _dirSeleccionada = DireccionMovimiento.adelante;
  final TextEditingController _metrosCtrl = TextEditingController(text: '2.0');
  final TextEditingController _textoRutaCtrl = TextEditingController(
    text: 'mover 5m adelante y 2m a la derecha',
  );
  bool _enviando = false;

  @override
  void dispose() {
    _metrosCtrl.dispose();
    _textoRutaCtrl.dispose();
    super.dispose();
  }

  void _agregarPaso() {
    final val = double.tryParse(_metrosCtrl.text.replaceAll(',', '.'));
    if (val == null || val <= 0 || val > 100) {
      _mostrarSnack('Ingresa una distancia válida en metros (0.1 - 100).');
      return;
    }
    setState(() {
      _pasos.add(PasoMovimiento(direccion: _dirSeleccionada, metros: val));
    });
  }

  void _interpretarTextoLibre() {
    final texto = _textoRutaCtrl.text.toLowerCase();
    // Soporta tanto "5m adelante" como "adelante 5m" / "5 metros a la derecha"
    final regex = RegExp(
      r'(?:(\d+(?:[.,]\d+)?)\s*(?:m|metros?)?\s*(?:hacia\s+|a\s+la\s+)?(adelante|atras|atrás|derecha|izquierda))|(?:(adelante|atras|atrás|derecha|izquierda)\s*(?:de\s+)?(\d+(?:[.,]\d+)?)\s*(?:m|metros?)?)',
    );
    final matches = regex.allMatches(texto).toList();
    if (matches.isEmpty) {
      _mostrarSnack(
        'No se detectaron pasos. Ejemplo: "5m adelante y 2m derecha" o "adelante 5m, derecha 2m"',
      );
      return;
    }

    final nuevos = <PasoMovimiento>[];
    for (final m in matches) {
      final numStr = m.group(1) ?? m.group(4);
      final dirStr = m.group(2) ?? m.group(3);
      if (numStr == null || dirStr == null) continue;
      final metros = double.tryParse(numStr.replaceAll(',', '.')) ?? 0;
      if (metros < 0.1 || metros > 100) continue;
      final dir = switch (dirStr) {
        'adelante' => DireccionMovimiento.adelante,
        'atras' || 'atrás' => DireccionMovimiento.atras,
        'derecha' => DireccionMovimiento.derecha,
        'izquierda' => DireccionMovimiento.izquierda,
        _ => DireccionMovimiento.adelante,
      };
      nuevos.add(PasoMovimiento(direccion: dir, metros: metros));
    }

    if (nuevos.isEmpty) {
      _mostrarSnack('Las distancias deben estar entre 0.1 y 100 metros.');
      return;
    }

    setState(() {
      _pasos
        ..clear()
        ..addAll(nuevos);
    });
    _mostrarSnack('Ruta interpretada: ${nuevos.length} pasos listos.');
  }

  Future<void> _ejecutarRuta() async {
    if (_pasos.isEmpty) {
      _mostrarSnack('Agrega al menos un movimiento.');
      return;
    }
    setState(() => _enviando = true);
    try {
      final serial = await widget.controller.enviarRutaMovimiento(_pasos);
      _mostrarSnack('Comando enviado al robot: $serial');
    } catch (e) {
      _mostrarSnack('Error al enviar ruta: $e');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _pasoRapido(DireccionMovimiento dir, double metros) async {
    try {
      final serial = await widget.controller.enviarRutaMovimiento([
        PasoMovimiento(direccion: dir, metros: metros),
      ]);
      _mostrarSnack('Paso enviado: $serial');
    } catch (e) {
      _mostrarSnack('Error: $e');
    }
  }

  void _mostrarSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final totalMetros = _pasos.fold<double>(0, (acc, p) => acc + p.metros);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final distProx = widget.controller.ultimaLectura?.sensorProximidad;
        final alertaObstaculo = distProx != null && distProx < 25;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (alertaObstaculo)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.red),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Obstáculo detectado a ${distProx.toStringAsFixed(1)} cm. Precaución antes de avanzar.',
                        style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Planificador de Ruta por Metros',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Define la trayectoria del robot (ej. 5 m adelante y 2 m a la derecha).',
                      style: TextStyle(fontSize: 12.5, color: Colors.black54),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 170,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: RoutePreviewPainter(
                          pasos: _pasos,
                          lineColor: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pasos: ${_pasos.length} · Total: ${totalMetros.toStringAsFixed(1)} m',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        TextButton.icon(
                          onPressed: _pasos.isEmpty
                              ? null
                              : () => setState(() => _pasos.clear()),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Limpiar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _textoRutaCtrl,
                      decoration: InputDecoration(
                        labelText: 'Instrucción rápida en texto',
                        hintText: 'Ej: mover 5m adelante y 2m a la derecha',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        suffixIcon: IconButton(
                          tooltip: 'Convertir a pasos',
                          onPressed: _interpretarTextoLibre,
                          icon: const Icon(Icons.auto_fix_high),
                        ),
                      ),
                      onSubmitted: (_) => _interpretarTextoLibre(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<DireccionMovimiento>(
                            initialValue: _dirSeleccionada,
                            decoration: InputDecoration(
                              labelText: 'Dirección',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              isDense: true,
                            ),
                            items: DireccionMovimiento.values
                                .map(
                                  (d) => DropdownMenuItem(
                                    value: d,
                                    child: Text(d.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _dirSeleccionada = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _metrosCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Metros',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _agregarPaso,
                          child: const Text('+ Paso'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('5m adelante + 2m derecha'),
                          onPressed: () {
                            setState(() {
                              _pasos
                                ..clear()
                                ..addAll([
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.adelante,
                                    metros: 5.0,
                                  ),
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.derecha,
                                    metros: 2.0,
                                  ),
                                ]);
                            });
                          },
                        ),
                        ActionChip(
                          label: const Text('Cuadrado 2m'),
                          onPressed: () {
                            setState(() {
                              _pasos
                                ..clear()
                                ..addAll([
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.adelante,
                                    metros: 2.0,
                                  ),
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.derecha,
                                    metros: 2.0,
                                  ),
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.derecha,
                                    metros: 2.0,
                                  ),
                                  const PasoMovimiento(
                                    direccion: DireccionMovimiento.derecha,
                                    metros: 2.0,
                                  ),
                                ]);
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ..._pasos.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final p = entry.value;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 13,
                          child: Text('${idx + 1}', style: const TextStyle(fontSize: 11)),
                        ),
                        title: Text(
                          '${p.direccion.label} · ${p.metros.toStringAsFixed(1)} m',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('Trama: ${p.toSerialFragment()}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() => _pasos.removeAt(idx)),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _enviando ? null : _ejecutarRuta,
                            icon: const Icon(Icons.play_arrow),
                            label: Text(_enviando ? 'Enviando...' : 'EJECUTAR RUTA'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: widget.controller.paroEmergencia,
                          icon: const Icon(Icons.stop_circle_outlined),
                          label: const Text('STOP'),
                        ),
                      ],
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
                  children: [
                    const Text(
                      'Control Manual Rápido (1 metro por toque)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    IconButton.filled(
                      onPressed: () => _pasoRapido(DireccionMovimiento.adelante, 1.0),
                      icon: const Icon(Icons.arrow_upward),
                      tooltip: 'Adelante 1m',
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          onPressed: () => _pasoRapido(DireccionMovimiento.izquierda, 1.0),
                          icon: const Icon(Icons.turn_left),
                          tooltip: 'Izquierda 1m',
                        ),
                        const SizedBox(width: 16),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(16),
                          ),
                          onPressed: widget.controller.paroEmergencia,
                          child: const Icon(Icons.stop, color: Colors.white),
                        ),
                        const SizedBox(width: 16),
                        IconButton.filledTonal(
                          onPressed: () => _pasoRapido(DireccionMovimiento.derecha, 1.0),
                          icon: const Icon(Icons.turn_right),
                          tooltip: 'Derecha 1m',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    IconButton.filled(
                      onPressed: () => _pasoRapido(DireccionMovimiento.atras, 1.0),
                      icon: const Icon(Icons.arrow_downward),
                      tooltip: 'Atrás 1m',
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
