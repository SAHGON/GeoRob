import 'package:flutter/material.dart';

import '../../servicios/ajustes.dart';
import '../../servicios/sesion.dart';
import '../../widgets/ajustes_perfil.dart';

/// Pestaña 5 (Perfil): cuenta, configuración de carro/zona/servidor,
/// parámetros del carro, apariencia y repetir bienvenida.
class PestanaPerfil extends StatelessWidget {
  const PestanaPerfil({
    super.key,
    required this.ajustes,
    required this.sesion,
    required this.urlBackend,
    required this.vel,
    required this.distStop,
    required this.tramoMs,
    required this.enviandoConfig,
    required this.mensajeConfig,
    required this.errorConfig,
    required this.temaActual,
    required this.alIniciarSesion,
    required this.alCerrarSesion,
    required this.alEditarIp,
    required this.alEditarZona,
    required this.alCambiarVel,
    required this.alCambiarDistStop,
    required this.alCambiarTramoMs,
    required this.alAplicarConfigCarro,
    required this.alCambiarTema,
    required this.alRepetirOnboarding,
  });

  final Ajustes ajustes;
  final Sesion? sesion;
  final String? urlBackend;
  final int vel;
  final int distStop;
  final int tramoMs;
  final bool enviandoConfig;
  final String? mensajeConfig;
  final bool errorConfig;
  final ThemeMode temaActual;
  final VoidCallback alIniciarSesion;
  final VoidCallback alCerrarSesion;
  final VoidCallback alEditarIp;
  final VoidCallback alEditarZona;
  final ValueChanged<int> alCambiarVel;
  final ValueChanged<int> alCambiarDistStop;
  final ValueChanged<int> alCambiarTramoMs;
  final VoidCallback alAplicarConfigCarro;
  final ValueChanged<ThemeMode>? alCambiarTema;
  final VoidCallback alRepetirOnboarding;

  @override
  Widget build(BuildContext context) {
    final z = ajustes.zona;
    final s = sesion;
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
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
            child: s != null
                ? _FilaCuenta(
                    avatar: CircleAvatar(
                      backgroundColor: const Color(0xFFA5D6A7),
                      foregroundColor: const Color(0xFF0D2818),
                      child: Text(
                        _inicial(s.usuario.nombre),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    titulo: s.usuario.nombre,
                    subtitulo: s.usuario.email,
                    accion: 'Cerrar sesión',
                    enFondoOscuro: true,
                    alTocar: alCerrarSesion,
                  )
                : _FilaCuenta(
                    avatar: const CircleAvatar(
                      backgroundColor: Color(0x33FFFFFF),
                      foregroundColor: Color(0xFFA5D6A7),
                      child: Icon(Icons.person_off_outlined),
                    ),
                    titulo: 'Sin cuenta',
                    subtitulo: 'Los datos quedan solo en el teléfono',
                    accion: 'Iniciar sesión',
                    enFondoOscuro: true,
                    alTocar: alIniciarSesion,
                  ),
          ),
          const SizedBox(height: 12),
          Card(
            color: esquema.surfaceContainerLow,
            child: Column(
              children: [
                ListTile(
                  leading: _IconoAjuste(icono: Icons.wifi_rounded, color: esquema.primary),
                  title: const Text('Carro', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(ajustes.ipCarro),
                  trailing: const Icon(Icons.wifi_find_rounded, size: 20),
                  onTap: alEditarIp,
                ),
                Divider(height: 1, indent: 60, color: esquema.outlineVariant.withValues(alpha: 0.5)),
                ListTile(
                  leading: _IconoAjuste(icono: Icons.grid_on_rounded, color: esquema.primary),
                  title: const Text('Zona', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${_m(z.anchoM)} × ${_m(z.largoM)} m · cuadrícula ${z.columnas}×${z.filas}',
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 20),
                  onTap: alEditarZona,
                ),
                if (urlBackend != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    color: esquema.outlineVariant.withValues(alpha: 0.5),
                  ),
                  ListTile(
                    leading: _IconoAjuste(icono: Icons.dns_outlined, color: esquema.primary),
                    title: const Text('Servidor', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(urlBackend!),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TarjetaConfigCarro(
            vel: vel,
            distStop: distStop,
            tramoMs: tramoMs,
            enviando: enviandoConfig,
            mensaje: mensajeConfig,
            esError: errorConfig,
            alCambiarVel: alCambiarVel,
            alCambiarDistStop: alCambiarDistStop,
            alCambiarTramoMs: alCambiarTramoMs,
            alEnviar: alAplicarConfigCarro,
          ),
          if (alCambiarTema != null) ...[
            const SizedBox(height: 12),
            Card(
              color: esquema.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_outlined, color: esquema.primary, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Apariencia',
                          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('Sistema')),
                        ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                        ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro')),
                      ],
                      selected: {temaActual},
                      onSelectionChanged: (s) => alCambiarTema?.call(s.first),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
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

class _IconoAjuste extends StatelessWidget {
  const _IconoAjuste({required this.icono, required this.color});

  final IconData icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icono, size: 19, color: color),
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
    this.enFondoOscuro = false,
  });

  final Widget avatar;
  final String titulo;
  final String subtitulo;
  final String accion;
  final VoidCallback alTocar;
  final bool enFondoOscuro;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: tema.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: enFondoOscuro ? Colors.white : null,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitulo,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: enFondoOscuro
                        ? const Color(0xFFC8E6C9)
                        : tema.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: alTocar,
            style: enFondoOscuro
                ? TextButton.styleFrom(foregroundColor: const Color(0xFFA5D6A7))
                : null,
            child: Text(accion, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

String _inicial(String nombre) => nombre.trim().isEmpty ? '?' : nombre.trim()[0].toUpperCase();

String _m(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
