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
      duration: const Duration(milliseconds: 300),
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
    final ultimo = _paso == _totalPasos - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: _paso > 0
                        ? TextButton(onPressed: () => _irA(_paso - 1), child: const Text('Atrás'))
                        : null,
                  ),
                  Expanded(
                    child: _Puntos(total: _totalPasos, actual: _paso),
                  ),
                  SizedBox(
                    width: 112,
                    child: FilledButton(
                      onPressed: _puedeAvanzar && !_guardando ? _siguiente : null,
                      child: Text(ultimo ? 'Empezar' : 'Siguiente'),
                    ),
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
              width: i == actual ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == actual ? esquema.primary : esquema.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
