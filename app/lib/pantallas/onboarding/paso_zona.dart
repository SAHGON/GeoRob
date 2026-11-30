import 'package:flutter/material.dart';

import '../../servicios/ajustes.dart';
import 'paso_base.dart';

/// Controladores del formulario de la zona (los crea y libera la pantalla padre).
class ControladoresZona {
  ControladoresZona(ConfigZona z)
    : ancho = TextEditingController(text: _fmt(z.anchoM)),
      largo = TextEditingController(text: _fmt(z.largoM)),
      columnas = TextEditingController(text: '${z.columnas}'),
      filas = TextEditingController(text: '${z.filas}');

  final TextEditingController ancho;
  final TextEditingController largo;
  final TextEditingController columnas;
  final TextEditingController filas;

  Listenable get todos => Listenable.merge([ancho, largo, columnas, filas]);

  /// La zona escrita, o null si algún campo no es válido.
  ConfigZona? get zona {
    final a = leerMetros(ancho.text), l = leerMetros(largo.text);
    final c = leerCeldas(columnas.text), f = leerCeldas(filas.text);
    if (a == null || l == null || c == null || f == null) return null;
    return ConfigZona(anchoM: a, largoM: l, columnas: c, filas: f);
  }

  void aplicar(ConfigZona z) {
    ancho.text = _fmt(z.anchoM);
    largo.text = _fmt(z.largoM);
    columnas.text = '${z.columnas}';
    filas.text = '${z.filas}';
  }

  void dispose() {
    ancho.dispose();
    largo.dispose();
    columnas.dispose();
    filas.dispose();
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

/// Metros entre 0.5 y 100; acepta coma decimal.
double? leerMetros(String texto) {
  final v = double.tryParse(texto.trim().replaceAll(',', '.'));
  return v != null && v >= 0.5 && v <= 100 ? v : null;
}

/// Celdas por lado entre 1 y 30.
int? leerCeldas(String texto) {
  final v = int.tryParse(texto.trim());
  return v != null && v >= 1 && v <= 30 ? v : null;
}

const _plantillas = [
  ('Pequeña · 2×2 m', ConfigZona(anchoM: 2, largoM: 2, columnas: 4, filas: 4)),
  ('Mediana · 4×3 m', ConfigZona.porDefecto),
  ('Grande · 8×6 m', ConfigZona(anchoM: 8, largoM: 6, columnas: 12, filas: 9)),
];

class PasoZona extends StatelessWidget {
  const PasoZona({super.key, required this.formKey, required this.controladores});

  final GlobalKey<FormState> formKey;
  final ControladoresZona controladores;

  @override
  Widget build(BuildContext context) {
    final c = controladores;
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return PasoBase(
      icono: Icons.grid_on_rounded,
      etiqueta: 'TU PARCELA',
      titulo: 'Tamaño de la zona',
      descripcion:
          'Mide la parcela que va a recorrer el carro. '
          'El mapa la divide en una cuadrícula.',
      children: [
        ListenableBuilder(
          listenable: c.todos,
          builder: (context, _) {
            final actual = c.zona;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final (nombre, preset) in _plantillas)
                  ChoiceChip(
                    label: Text(nombre),
                    selected:
                        actual != null &&
                        actual.anchoM == preset.anchoM &&
                        actual.largoM == preset.largoM &&
                        actual.columnas == preset.columnas &&
                        actual.filas == preset.filas,
                    onSelected: (_) => c.aplicar(preset),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Card(
          color: esquema.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dimensiones y cuadrícula',
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Campo(
                          controlador: c.ancho,
                          etiqueta: 'Ancho (m)',
                          decimal: true,
                          validar: (t) => leerMetros(t) == null ? 'Entre 0.5 y 100' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Campo(
                          controlador: c.largo,
                          etiqueta: 'Largo (m)',
                          decimal: true,
                          validar: (t) => leerMetros(t) == null ? 'Entre 0.5 y 100' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Campo(
                          controlador: c.columnas,
                          etiqueta: 'Columnas',
                          validar: (t) => leerCeldas(t) == null ? 'Entre 1 y 30' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Campo(
                          controlador: c.filas,
                          etiqueta: 'Filas',
                          validar: (t) => leerCeldas(t) == null ? 'Entre 1 y 30' : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: c.todos,
          builder: (context, _) {
            final z = c.zona;
            if (z == null) return const SizedBox.shrink();
            return Card(
              color: esquema.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Vista previa',
                            style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${z.columnas * z.filas} celdas',
                          style: tema.textTheme.labelMedium?.copyWith(
                            color: esquema.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _VistaCuadricula(zona: z),
                    const SizedBox(height: 10),
                    Text(
                      'Cada celda mide ${(z.celdaAnchoCm).round()} × ${(z.celdaLargoCm).round()} cm',
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: esquema.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Campo extends StatelessWidget {
  const _Campo({
    required this.controlador,
    required this.etiqueta,
    required this.validar,
    this.decimal = false,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final String? Function(String) validar;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controlador,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      decoration: InputDecoration(labelText: etiqueta),
      validator: (t) => validar(t ?? ''),
    );
  }
}

/// Vista previa de la cuadrícula con la proporción real de la parcela.
class _VistaCuadricula extends StatelessWidget {
  const _VistaCuadricula({required this.zona});

  final ConfigZona zona;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final proporcion = (zona.anchoM / zona.largoM).clamp(0.25, 4.0);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 190),
      child: AspectRatio(
        aspectRatio: proporcion,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: CustomPaint(
            painter: _PintorCuadricula(
              columnas: zona.columnas,
              filas: zona.filas,
              relleno: esquema.primaryContainer.withValues(alpha: 0.45),
              linea: esquema.primary.withValues(alpha: 0.35),
              borde: esquema.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorCuadricula extends CustomPainter {
  _PintorCuadricula({
    required this.columnas,
    required this.filas,
    required this.relleno,
    required this.linea,
    required this.borde,
  });

  final int columnas;
  final int filas;
  final Color relleno;
  final Color linea;
  final Color borde;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = relleno);
    final p = Paint()
      ..color = linea
      ..strokeWidth = 1;
    for (var i = 1; i < columnas; i++) {
      final x = size.width * i / columnas;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var j = 1; j < filas; j++) {
      final y = size.height * j / filas;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..color = borde
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_PintorCuadricula old) =>
      old.columnas != columnas ||
      old.filas != filas ||
      old.relleno != relleno ||
      old.linea != linea ||
      old.borde != borde;
}
