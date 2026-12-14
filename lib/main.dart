import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'native.dart';
import 'screens/home_screen.dart';
import 'screens/setup_pin_screen.dart';
import 'screens/unlock_screen.dart';
import 'update.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  updater.init();
  runApp(const SistemMApp());
}

enum _Stage { loading, setup, locked, unlocked }

class SistemMApp extends StatefulWidget {
  const SistemMApp({super.key});

  @override
  State<SistemMApp> createState() => _SistemMAppState();
}

class _SistemMAppState extends State<SistemMApp> with WidgetsBindingObserver {
  final _navigator = GlobalKey<NavigatorState>();
  _Stage _stage = _Stage.loading;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init() async {
    final hasPin = await Native.hasPin();
    setState(() => _stage = hasPin ? _Stage.locked : _Stage.setup);
  }

  /// Sistem M arka plana alınınca kendini de kilitler (ayarlara gitme hariç).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Native.leavingForSettings = false;
    } else if (state == AppLifecycleState.hidden &&
        _stage == _Stage.unlocked &&
        !Native.leavingForSettings) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
      setState(() => _stage = _Stage.locked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sistem M',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: buildTheme(),
      home: switch (_stage) {
        _Stage.loading => const Scaffold(),
        _Stage.setup => SetupPinScreen(
          onDone: () => setState(() => _stage = _Stage.unlocked),
        ),
        _Stage.locked => UnlockScreen(
          onUnlocked: () => setState(() => _stage = _Stage.unlocked),
        ),
        _Stage.unlocked => const HomeScreen(),
      },
    );
  }
}
