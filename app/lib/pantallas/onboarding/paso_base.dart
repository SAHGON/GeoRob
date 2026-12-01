import 'package:flutter/material.dart';

/// Diseño común de cada paso del onboarding con la estética esmeralda del splash ROMEX.
class PasoBase extends StatelessWidget {
  const PasoBase({
    super.key,
    required this.icono,
    required this.titulo,
    this.etiqueta,
    this.descripcion,
    this.children = const [],
  });

  final IconData icono;
  final String titulo;
  final String? etiqueta;
  final String? descripcion;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0D2818), Color(0xFF1B5E20)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFA5D6A7).withValues(alpha: 0.45),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1B5E20).withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(icono, size: 30, color: const Color(0xFFE8F5E9)),
                ),
              ),
              if (etiqueta != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: esquema.primaryContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: esquema.primary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      etiqueta!,
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: esquema.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                titulo,
                style: tema.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
                textAlign: TextAlign.center,
              ),
              if (descripcion != null) ...[
                const SizedBox(height: 6),
                Text(
                  descripcion!,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: esquema.onSurfaceVariant,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
