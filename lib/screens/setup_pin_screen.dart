import 'package:material_ui/material_ui.dart';

import '../native.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';

/// İlk kurulumda veya ayarlardan PIN belirleme ekranı (yaz + tekrar yaz).
class SetupPinScreen extends StatefulWidget {
  const SetupPinScreen({
    super.key,
    required this.onDone,
    this.isChange = false,
  });

  final VoidCallback onDone;
  final bool isChange;

  @override
  State<SetupPinScreen> createState() => _SetupPinScreenState();
}

class _SetupPinScreenState extends State<SetupPinScreen> {
  static const _min = 4;
  static const _max = 6;

  String _first = '';
  String _input = '';
  bool _confirming = false;
  bool _saving = false;
  String? _error;
  int _shake = 0;

  void _digit(String d) {
    if (_saving) return;
    final limit = _confirming ? _first.length : _max;
    if (_input.length >= limit) return;
    setState(() {
      _input += d;
      _error = null;
    });
    if (_confirming && _input.length == _first.length) _confirm();
  }

  void _delete() {
    if (_input.isEmpty) return;
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _next() {
    if (_input.length < _min) return;
    setState(() {
      _first = _input;
      _input = '';
      _confirming = true;
    });
  }

  Future<void> _confirm() async {
    if (_input != _first) {
      setState(() {
        _error = 'PIN kodları eşleşmedi. Baştan deneyin.';
        _input = '';
        _first = '';
        _confirming = false;
        _shake++;
      });
      return;
    }
    setState(() => _saving = true);
    await Native.setPin(_first);
    // İlk kurulumda kaldırma ekranları da kilitlenir; kimse Sistem M'yi PIN'siz silemesin.
    if (!widget.isChange) await Native.protectUninstall();
    if (!mounted) return;
    widget.onDone();
  }

  void _back() {
    setState(() {
      _input = '';
      _first = '';
      _confirming = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _confirming
        ? 'PIN kodunu tekrar girin'
        : (widget.isChange ? 'Yeni PIN kodu' : 'PIN kodu belirleyin');
    final subtitle = _confirming
        ? 'Doğrulamak için aynı kodu yazın'
        : 'Kilitli uygulamaları açarken bu kodu gireceksiniz (4-6 rakam)';
    final dotCount = _confirming
        ? _first.length
        : (_input.length < _min ? _min : _input.length.clamp(_min, _max));

    return PopScope(
      canPop: !_confirming,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: widget.isChange || _confirming
            ? AppBar(
                leading: _confirming
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: _back,
                      )
                    : null,
              )
            : null,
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
                        if (!widget.isChange && !_confirming) ...[
                          const AppLogo(size: 76),
                          const SizedBox(height: 18),
                          const Text(
                            'Sistem M',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            _error ?? subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _error != null
                                  ? AppColors.danger
                                  : AppColors.textDim,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        PinDots(
                          count: dotCount,
                          filled: _input.length,
                          shakeKey: _shake,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              PinKeypad(
                enabled: !_saving,
                onDigit: _digit,
                onDelete: _delete,
                onClear: () => setState(() => _input = ''),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: _confirming
                    ? null
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _input.length >= _min ? _next : null,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Devam',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
