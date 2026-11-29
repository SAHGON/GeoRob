import 'package:flutter/material.dart';
import 'screens/bluetooth_screen.dart';
import 'screens/control_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/simulator_screen.dart';
import 'services/bluetooth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AgroRobotApp());
}

class AgroRobotApp extends StatefulWidget {
  const AgroRobotApp({super.key});

  @override
  State<AgroRobotApp> createState() => _AgroRobotAppState();
}

class _AgroRobotAppState extends State<AgroRobotApp> {
  final RobotStateController _controller = RobotStateController();
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller.inicializar();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(controller: _controller),
      ControlScreen(controller: _controller),
      SimulatorScreen(controller: _controller),
      BluetoothScreen(controller: _controller),
    ];

    return MaterialApp(
      title: 'AgroBot ESP32-S3',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2E7D32),
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F7F4),
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('AgroBot · Detector de Plagas'),
          centerTitle: false,
          actions: [
            IconButton(
              tooltip: 'Actualizar telemetría',
              onPressed: _controller.sincronizarTodo,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: IndexedStack(
          index: _tabIndex,
          children: screens,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.eco_outlined),
              selectedIcon: Icon(Icons.eco),
              label: 'Cultivo',
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(Icons.route),
              label: 'Mover',
            ),
            NavigationDestination(
              icon: Icon(Icons.science_outlined),
              selectedIcon: Icon(Icons.science),
              label: 'Simulador',
            ),
            NavigationDestination(
              icon: Icon(Icons.bluetooth_outlined),
              selectedIcon: Icon(Icons.bluetooth),
              label: 'Conexión',
            ),
          ],
        ),
      ),
    );
  }
}
