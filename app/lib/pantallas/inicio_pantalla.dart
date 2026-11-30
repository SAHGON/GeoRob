import 'package:flutter/material.dart';

import '../servicios/ajustes.dart';
import '../servicios/sesion.dart';

/// Pantalla provisional hasta que existan el mapa, la lectura y los controles.
class InicioPantalla extends StatelessWidget {
  const InicioPantalla({
    super.key,
    required this.ajustes,
    required this.sesion,
    required this.alIniciarSesion,
    required this.alCerrarSesion,
    required this.alRepetirOnboarding,
  });

  final Ajustes ajustes;
  final Sesion? sesion;
  final VoidCallback alIniciarSesion;
  final VoidCallback alCerrarSesion;
  final VoidCallback alRepetirOnboarding;

  @override
  Widget build(BuildContext context) {
    final z = ajustes.zona;
    final s = sesion;
    return Scaffold(
      appBar: AppBar(title: const Text('Carrito Humedad')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: s != null
                ? _FilaCuenta(
                    avatar: CircleAvatar(child: Text(_inicial(s.usuario.nombre))),
                    titulo: s.usuario.nombre,
                    subtitulo: s.usuario.email,
                    accion: 'Cerrar sesión',
                    alTocar: alCerrarSesion,
                  )
                : _FilaCuenta(
                    avatar: const CircleAvatar(child: Icon(Icons.person_off_outlined)),
                    titulo: 'Sin cuenta',
                    subtitulo: 'Los datos quedan solo en el teléfono',
                    accion: 'Iniciar sesión',
                    alTocar: alIniciarSesion,
                  ),
          ),
          const SizedBox(height: 8),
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
                if (ajustes.urlBackend != null)
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Servidor'),
                    subtitle: Text(ajustes.urlBackend!),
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

/// Avatar + nombre + botón. Con Row/Expanded el texto siempre tiene espacio
/// (como `trailing` de ListTile el botón se comía casi todo el ancho).
class _FilaCuenta extends StatelessWidget {
  const _FilaCuenta({
    required this.avatar,
    required this.titulo,
    required this.subtitulo,
    required this.accion,
    required this.alTocar,
  });

  final Widget avatar;
  final String titulo;
  final String subtitulo;
  final String accion;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: tema.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                Text(
                  subtitulo,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(onPressed: alTocar, child: Text(accion)),
        ],
      ),
    );
  }
}

String _inicial(String nombre) => nombre.trim().isEmpty ? '?' : nombre.trim()[0].toUpperCase();

String _m(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
