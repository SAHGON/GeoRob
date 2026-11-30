import 'package:flutter/material.dart';

import '../servicios/ajustes.dart';
import '../servicios/cliente_backend.dart';
import '../servicios/sesion.dart';
import '../servicios/wifi_carro.dart';

enum _Modo { entrar, crear }

/// Iniciar sesión o crear cuenta (correo y contraseña) con identidad ROMEX.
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF143D22), Color(0xFF2E7D32)],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2E7D32).withValues(alpha: 0.28),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.eco_rounded, size: 34, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'ROMEX',
                    style: tema.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.2,
                      color: esquema.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    crear ? 'Crea tu cuenta' : 'Inicia sesión',
                    style: tema.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Guarda y sincroniza tus recorridos en la nube.',
                    style: tema.textTheme.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Card(
                    color: esquema.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<_Modo>(
                              segments: const [
                                ButtonSegment(value: _Modo.entrar, label: Text('Iniciar sesión')),
                                ButtonSegment(value: _Modo.crear, label: Text('Crear cuenta')),
                              ],
                              selected: {_modo},
                              onSelectionChanged: _enviando
                                  ? null
                                  : (s) => setState(() {
                                      _modo = s.first;
                                      _error = null;
                                    }),
                            ),
                            const SizedBox(height: 18),
                            if (crear) ...[
                              TextFormField(
                                controller: _nombre,
                                textCapitalization: TextCapitalization.words,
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
                              autocorrect: false,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Correo',
                                prefixIcon: Icon(Icons.mail_outline),
                              ),
                              validator: (t) => RegExp(r'^\S+@\S+\.\S+$').hasMatch((t ?? '').trim())
                                  ? null
                                  : 'Escribe un correo válido',
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _clave,
                              obscureText: !_verClave,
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
                                  icon: Icon(_verClave ? Icons.visibility_off : Icons.visibility),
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
                                  : Text(crear ? 'Crear cuenta' : 'Entrar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _enviando ? null : _sinCuenta,
                    child: const Text('Continuar sin cuenta'),
                  ),
                  Text(
                    'Sin cuenta puedes usar el carro y el mapa; los datos quedan en el teléfono.',
                    style: tema.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
