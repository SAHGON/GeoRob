import 'package:flutter/material.dart';

import 'paso_base.dart';

class PasoBienvenida extends StatelessWidget {
  const PasoBienvenida({super.key});

  @override
  Widget build(BuildContext context) {
    return const PasoBase(
      icono: Icons.agriculture,
      titulo: 'Bienvenido a Carrito Humedad',
      descripcion: 'Mide la humedad de tu zona de cultivo con el carro robot.',
      children: [
        _Punto(
          icono: Icons.route,
          titulo: 'Recorre la zona',
          texto: 'El carro avanza por tramos y esquiva obstáculos.',
        ),
        _Punto(
          icono: Icons.water_drop,
          titulo: 'Mide humedad y temperatura',
          texto: 'Se detiene cada tramo y guarda la lectura con su posición.',
        ),
        _Punto(
          icono: Icons.grid_on,
          titulo: 'Dibuja el mapa',
          texto: 'Colorea la zona de seco a húmedo con las lecturas.',
        ),
        _Punto(
          icono: Icons.bug_report,
          titulo: 'Estima el riesgo de plagas',
          texto: 'Según la humedad y la temperatura de cada parte de la zona.',
        ),
      ],
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto({required this.icono, required this.titulo, required this.texto});

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icono, color: Theme.of(context).colorScheme.primary),
      title: Text(titulo),
      subtitle: Text(texto),
    );
  }
}
