import 'package:flutter/material.dart';

/// Diseño común de cada paso del onboarding: insignia, etiqueta opcional, título y contenido.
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        esquema.primaryContainer,
                        esquema.secondaryContainer,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: esquema.primary.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Icon(icono, size: 32, color: esquema.onPrimaryContainer),
                ),
              ),
              if (etiqueta != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: esquema.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      etiqueta!,
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: esquema.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                titulo,
                style: tema.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
                textAlign: TextAlign.center,
              ),
              if (descripcion != null) ...[
                const SizedBox(height: 8),
                Text(
                  descripcion!,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: esquema.onSurfaceVariant,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 18),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
