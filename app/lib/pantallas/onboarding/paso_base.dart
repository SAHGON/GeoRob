import 'package:flutter/material.dart';

/// Diseño común de cada paso: ícono, título, texto y contenido desplazable.
class PasoBase extends StatelessWidget {
  const PasoBase({
    super.key,
    required this.icono,
    required this.titulo,
    this.descripcion,
    this.children = const [],
  });

  final IconData icono;
  final String titulo;
  final String? descripcion;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: tema.colorScheme.primaryContainer,
            child: Icon(icono, size: 36, color: tema.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: 24),
          Text(titulo, style: tema.textTheme.headlineSmall, textAlign: TextAlign.center),
          if (descripcion != null) ...[
            const SizedBox(height: 12),
            Text(
              descripcion!,
              style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}
