import 'package:flutter/material.dart';

import '../../servicios/ajustes.dart';
import '../../servicios/cliente_carro.dart';
import '../../servicios/wifi_carro.dart';
import 'paso_aviso.dart';
import 'paso_bienvenida.dart';
import 'paso_conexion.dart';
import 'paso_zona.dart';

/// Bienvenida de la primera vez: bienvenida → conexión → aviso → zona.
class OnboardingPantalla extends StatefulWidget {
  const OnboardingPantalla({
    super.key,
    required this.ajustes,
    required this.crearCliente,
    required this.wifi,
    required this.alTerminar,
  });

  final Ajustes ajustes;
  final ClienteCarro Function(String ip) crearCliente;
  final WifiCarro wifi;
  final VoidCallback alTerminar;

  @override
  State<OnboardingPantalla> createState() => _OnboardingPantallaState();
}

class _OnboardingPantallaState extends State<OnboardingPantalla> {
  static const _totalPasos = 4;
  static const _pasoAviso = 2;
  static const _pasoZona = 3;

  final _paginas = PageController();
  final _formZona = GlobalKey<FormState>();
  late final _ip = TextEditingController(text: widget.ajustes.ipCarro);
  late final _zona = ControladoresZona(widget.ajustes.zona);

  int _paso = 0;
  bool _aceptoAviso = false;
  bool _guardando = false;

  @override
  void dispose() {
    _paginas.dispose();
    _ip.dispose();
    _zona.dispose();
    super.dispose();
  }

  bool get _puedeAvanzar => _paso != _pasoAviso || _aceptoAviso;

  void _irA(int paso) {
    FocusScope.of(context).unfocus();
    setState(() => _paso = paso);
    _paginas.animateToPage(
      paso,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _siguiente() async {
    if (_paso < _pasoZona) {
      _irA(_paso + 1);
      return;
    }
    final zona = _zona.zona;
    if (!(_formZona.currentState?.validate() ?? false) || zona == null) return;

    setState(() => _guardando = true);
    final ip = _ip.text.trim();
    await widget.ajustes.guardarIp(ip.isEmpty ? Ajustes.ipPorDefecto : ip);
    await widget.ajustes.guardarZona(zona);
    await widget.ajustes.completarOnboarding();
    if (mounted) widget.alTerminar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final ultimo = _paso == _totalPasos - 1;
    final progreso = (_paso + 1) / _totalPasos;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.eco_rounded, size: 20, color: esquema.primary),
                          const SizedBox(width: 6),
                          Text(
                            'ROMEX',
                            style: tema.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: esquema.primary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        'Paso ${_paso + 1} de $_totalPasos',
                        style: tema.textTheme.labelMedium?.copyWith(
                          color: esquema.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: progreso),
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      builder: (context, valor, _) => LinearProgressIndicator(
                        value: valor,
                        minHeight: 6,
                        backgroundColor: esquema.surfaceContainerHighest,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _paginas,
                // Solo se avanza con los botones, para respetar las validaciones.
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  const PasoBienvenida(),
                  PasoConexion(
                    controladorIp: _ip,
                    crearCliente: widget.crearCliente,
                    wifi: widget.wifi,
                  ),
                  PasoAviso(
                    aceptado: _aceptoAviso,
                    alCambiar: (v) => setState(() => _aceptoAviso = v),
                  ),
                  PasoZona(formKey: _formZona, controladores: _zona),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: esquema.surface,
                border: Border(top: BorderSide(color: esquema.outlineVariant.withValues(alpha: 0.6))),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Puntos(total: _totalPasos, actual: _paso),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (_paso > 0) ...[
                        OutlinedButton.icon(
                          onPressed: () => _irA(_paso - 1),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('Atrás'),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _puedeAvanzar && !_guardando ? _siguiente : null,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  ultimo ? 'Empezar' : 'Siguiente',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(ultimo ? Icons.check : Icons.arrow_forward, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Puntos extends StatelessWidget {
  const _Puntos({required this.total, required this.actual});

  final int total;
  final int actual;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Paso ${actual + 1} de $total',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == actual ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i <= actual ? esquema.primary : esquema.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
