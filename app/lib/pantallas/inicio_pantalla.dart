import 'package:flutter/material.dart';

import '../servicios/ajustes.dart';

/// Pantalla provisional hasta que existan el mapa, la lectura y los controles.
class InicioPantalla extends StatelessWidget {
  const InicioPantalla({super.key, required this.ajustes, required this.alRepetirOnboarding});

  final Ajustes ajustes;
  final VoidCallback alRepetirOnboarding;

  @override
  Widget build(BuildContext context) {
    final z = ajustes.zona;
    return Scaffold(
      appBar: AppBar(title: const Text('Carrito Humedad')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.wifi),
                  title: const Text('Carro'),
                  subtitle: Text(ajustes.ipCarro),
                ),
                ListTile(
                  leading: const Icon(Icons.grid_on),
                  title: const Text('Zona'),
                  subtitle: Text(
                    '${_m(z.anchoM)} × ${_m(z.largoM)} m · cuadrícula ${z.columnas}×${z.filas}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Aquí irán el mapa de humedad, la lectura actual y los controles.',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: alRepetirOnboarding,
            icon: const Icon(Icons.replay),
            label: const Text('Repetir bienvenida'),
          ),
        ],
      ),
    );
  }
}

String _m(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
