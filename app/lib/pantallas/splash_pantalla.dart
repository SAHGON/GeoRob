import 'dart:async';

import 'package:flutter/material.dart';

/// Pantalla de bienvenida inicial de ROMEX que enlaza suavemente
/// el splash nativo con la primera pantalla de la app.
class SplashPantalla extends StatefulWidget {
  const SplashPantalla({
    super.key,
    required this.alTerminar,
    this.duracion = const Duration(milliseconds: 1200),
  });

  final VoidCallback alTerminar;
  final Duration duracion;

  @override
  State<SplashPantalla> createState() => _SplashPantallaState();
}

class _SplashPantallaState extends State<SplashPantalla> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duracion, () {
      if (mounted) widget.alTerminar();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D2818),
      body: SizedBox.expand(
        child: Image.asset(
          'assets/splash_romex.jpg',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
