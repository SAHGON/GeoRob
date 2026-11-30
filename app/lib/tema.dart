import 'package:flutter/material.dart';

const _semilla = Color(0xFF2E7D32); // verde cultivo

ThemeData temaClaro() =>
    ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: _semilla));

ThemeData temaOscuro() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: _semilla, brightness: Brightness.dark),
);
