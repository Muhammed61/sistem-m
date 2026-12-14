import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../native.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';

/// Sistem M'nin kendisini açarken sorulan PIN ekranı.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  int _length = 4;
  String _input = '';
  String? _message;
  bool _error = false;
  bool _busy = false;
  int _shake = 0;
  bool _biometric = false;
  Timer? _timer;
  int _lockoutLeft = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final length = await Native.pinLength();
    final status = await Native.getStatus();
    final wait = await Native.lockoutRemaining();
    if (!mounted) return;
    setState(() {
      _length = length;
      _biometric = status.biometric && status.biometricAvailable;
    });
    if (wait > 0) {
      _startLockout(wait);
    } else if (_biometric) {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    if (_lockoutLeft > 0) return;
    final ok = await Native.authenticate('Sistem M kilidini aç');
    if (ok && mounted) widget.onUnlocked();
  }

  void _digit(String d) {
    if (_busy || _input.length >= _length) return;
    setState(() {
      _input += d;
      _message = null;
    });
    if (_input.length == _length) _check();
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    final r = await Native.verifyPin(_input);
    if (!mounted) return;
    if (r.ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _busy = false;
      _input = '';
      _shake++;
      _error = true;
      _message = 'Yanlış PIN. ${r.attemptsLeft} deneme hakkınız kaldı.';
    });
    if (r.lockoutMs > 0) _startLockout(r.lockoutMs);
  }

  void _startLockout(int ms) {
    _timer?.cancel();
    _lockoutLeft = (ms / 1000).ceil();
    void tick() {
      setState(() {
        _busy = _lockoutLeft > 0;
        _error = _lockoutLeft > 0;
        _message = _lockoutLeft > 0
            ? 'Çok fazla hatalı deneme. $_lockoutLeft sn bekleyin.'
            : null;
      });
    }

    tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      _lockoutLeft--;
      if (_lockoutLeft <= 0) t.cancel();
      tick();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogo(size: 76),
                      const SizedBox(height: 18),
                      const Text(
                        'Sistem M',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            _message ?? 'PIN kodunu girin',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _error && _message != null
                                  ? AppColors.danger
                                  : AppColors.textDim,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PinDots(
                        count: _length,
                        filled: _input.length,
                        shakeKey: _shake,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PinKeypad(
              enabled: !_busy,
              onDigit: _digit,
              onDelete: () {
                if (_input.isEmpty) return;
                setState(() => _input = _input.substring(0, _input.length - 1));
              },
              onClear: () => setState(() => _input = ''),
              onBiometric: _biometric ? _tryBiometric : null,
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}
