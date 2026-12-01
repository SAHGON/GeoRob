import 'package:flutter/material.dart';

import '../servicios/ajustes.dart';
import '../servicios/cliente_backend.dart';
import '../servicios/sesion.dart';
import '../servicios/wifi_carro.dart';

enum _Modo { entrar, crear }

/// Iniciar sesión o crear cuenta con la estética verde bosque y topográfica de ROMEX.
class SesionPantalla extends StatefulWidget {
  const SesionPantalla({
    super.key,
    required this.ajustes,
    this.urlBackend,
    required this.crearCliente,
    required this.wifi,
    required this.alIniciar,
    required this.alSeguirSinCuenta,
  });

  final Ajustes ajustes;
  final String? urlBackend;
  final ClienteBackend Function(String url) crearCliente;
  final WifiCarro wifi;
  final ValueChanged<Sesion> alIniciar;
  final VoidCallback alSeguirSinCuenta;

  @override
  State<SesionPantalla> createState() => _SesionPantallaState();
}

class _SesionPantallaState extends State<SesionPantalla> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _email = TextEditingController();
  final _clave = TextEditingController();

  _Modo _modo = _Modo.entrar;
  bool _verClave = false;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // El backend está en internet o en la red de la PC, no en la red del carro.
    widget.wifi.usarRedDelCarro(false);
  }

  @override
  void dispose() {
    _nombre.dispose();
    _email.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    final url = normalizarUrlServidor(widget.urlBackend ?? '');
    if (url == null) {
      setState(() => _error = 'No se configuró BACKEND_URL en el archivo .env.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    final cliente = widget.crearCliente(url);
    try {
      final r = _modo == _Modo.entrar
          ? await cliente.iniciarSesion(email: _email.text.trim(), clave: _clave.text)
          : await cliente.registrar(
              email: _email.text.trim(),
              nombre: _nombre.text.trim(),
              clave: _clave.text,
            );
      await widget.ajustes.guardarSinCuenta(false);
      widget.alIniciar(Sesion(token: r.token, usuario: r.usuario));
    } on ErrorBackend catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      cliente.cerrar();
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _sinCuenta() async {
    await widget.ajustes.guardarSinCuenta(true);
    widget.alSeguirSinCuenta();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final crear = _modo == _Modo.crear;
    final esOscuro = tema.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FondoTopograficoSesion(
                  colorLinea: esquema.primary.withValues(alpha: esOscuro ? 0.12 : 0.07),
                  colorBrillo: const Color(0xFF2E7D32).withValues(alpha: esOscuro ? 0.18 : 0.08),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0D2818), Color(0xFF1B5E20)],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFA5D6A7).withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.eco_rounded, size: 16, color: Color(0xFFA5D6A7)),
                              SizedBox(width: 6),
                              Text(
                                'ROMEX',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.6,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        crear ? 'Crea tu cuenta' : 'Inicia sesión',
                        style: tema.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sincroniza tus mapas y recorridos de ROMEX.',
                        style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Card(
                        color: esquema.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide(
                            color: esquema.outlineVariant.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Form(
                            key: _form,
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SegmentedButton<_Modo>(
                                    showSelectedIcon: false,
                                    segments: const [
                                      ButtonSegment(
                                        value: _Modo.entrar,
                                        label: Text('Iniciar sesión'),
                                      ),
                                      ButtonSegment(
                                        value: _Modo.crear,
                                        label: Text('Crear cuenta'),
                                      ),
                                    ],
                                    selected: {_modo},
                                    onSelectionChanged: _enviando
                                        ? null
                                        : (s) => setState(() {
                                            _modo = s.first;
                                            _error = null;
                                          }),
                                  ),
                                  const SizedBox(height: 16),
                                  if (crear) ...[
                                    TextFormField(
                                      controller: _nombre,
                                      textCapitalization: TextCapitalization.words,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Nombre',
                                        prefixIcon: Icon(Icons.badge_outlined),
                                      ),
                                      validator: (t) =>
                                          (t ?? '').trim().isEmpty ? 'Escribe tu nombre' : null,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    autofillHints: const [AutofillHints.email],
                                    decoration: const InputDecoration(
                                      labelText: 'Correo',
                                      prefixIcon: Icon(Icons.mail_outline),
                                    ),
                                    validator: (t) =>
                                        RegExp(r'^\S+@\S+\.\S+$').hasMatch((t ?? '').trim())
                                        ? null
                                        : 'Escribe un correo válido',
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _clave,
                                    obscureText: !_verClave,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: [
                                      crear ? AutofillHints.newPassword : AutofillHints.password,
                                    ],
                                    decoration: InputDecoration(
                                      labelText: 'Contraseña',
                                      helperText: crear ? 'Mínimo 8 caracteres' : null,
                                      prefixIcon: const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _verClave ? 'Ocultar' : 'Mostrar',
                                        onPressed: () => setState(() => _verClave = !_verClave),
                                        icon: Icon(
                                          _verClave ? Icons.visibility_off : Icons.visibility,
                                        ),
                                      ),
                                    ),
                                    onFieldSubmitted: (_) => _enviar(),
                                    validator: (t) {
                                      final v = t ?? '';
                                      if (v.isEmpty) return 'Escribe tu contraseña';
                                      if (crear && v.length < 8) return 'Mínimo 8 caracteres';
                                      return null;
                                    },
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: esquema.errorContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            size: 18,
                                            color: esquema.onErrorContainer,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _error!,
                                              style: tema.textTheme.bodySmall?.copyWith(
                                                color: esquema.onErrorContainer,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  FilledButton(
                                    onPressed: _enviando ? null : _enviar,
                                    child: _enviando
                                        ? const SizedBox.square(
                                            dimension: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                crear
                                                    ? Icons.person_add_alt_1_rounded
                                                    : Icons.login_rounded,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(crear ? 'Crear cuenta' : 'Entrar'),
                                            ],
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: Divider(color: esquema.outlineVariant)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'o',
                              style: tema.textTheme.labelMedium?.copyWith(
                                color: esquema.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: esquema.outlineVariant)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _enviando ? null : _sinCuenta,
                        icon: const Icon(Icons.person_off_outlined, size: 18),
                        label: const Text('Continuar sin cuenta'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sin cuenta los datos se guardan solo en tu teléfono.',
                        style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FondoTopograficoSesion extends CustomPainter {
  const _FondoTopograficoSesion({
    required this.colorLinea,
    required this.colorBrillo,
  });

  final Color colorLinea;
  final Color colorBrillo;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.12),
      radius: size.width * 0.65,
    );
    canvas.drawCircle(
      halo.center,
      halo.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [colorBrillo, colorBrillo.withValues(alpha: 0)],
        ).createShader(halo),
    );

    final linea = Paint()
      ..color = colorLinea
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    for (var i = 0; i < 4; i++) {
      final offset = i * 26.0;
      final path = Path()
        ..moveTo(-20, size.height * 0.14 + offset)
        ..quadraticBezierTo(
          size.width * 0.35,
          size.height * 0.05 + offset,
          size.width * 0.72,
          size.height * 0.18 + offset,
        )
        ..quadraticBezierTo(
          size.width * 0.92,
          size.height * 0.24 + offset,
          size.width + 20,
          size.height * 0.12 + offset,
        );
      canvas.drawPath(path, linea);
    }
  }

  @override
  bool shouldRepaint(_FondoTopograficoSesion old) =>
      old.colorLinea != colorLinea || old.colorBrillo != colorBrillo;
}
