import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// PIN noktaları. [shakeKey] her değiştiğinde (yanlış PIN) sallanır.
class PinDots extends StatefulWidget {
  const PinDots({
    super.key,
    required this.count,
    required this.filled,
    this.shakeKey = 0,
  });

  final int count;
  final int filled;
  final int shakeKey;

  @override
  State<PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<PinDots> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(PinDots old) {
    super.didUpdateWidget(old);
    if (old.shakeKey != widget.shakeKey) {
      _shake.forward(from: 0);
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 6) * 18 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(widget.count, (i) {
          final on = i < widget.filled;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 9),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.brand : Colors.transparent,
              border: Border.all(
                color: on ? AppColors.brand : const Color(0xFF7F8BA6),
                width: 2,
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Rakam tuş takımı.
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onDelete,
    this.onClear,
    this.onBiometric,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final VoidCallback? onClear;
  final VoidCallback? onBiometric;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _Key(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onDigit(d);
            }
          : null,
      filled: true,
      child: Text(d, style: const TextStyle(fontSize: 28, color: Colors.white)),
    );

    Widget row(List<Widget> keys) =>
        Row(mainAxisSize: MainAxisSize.min, children: keys);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        row([digit('4'), digit('5'), digit('6')]),
        row([digit('7'), digit('8'), digit('9')]),
        row([
          onBiometric == null
              ? const _Key(child: SizedBox())
              : _Key(
                  onTap: enabled ? onBiometric : null,
                  child: const Icon(
                    Icons.fingerprint,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
          digit('0'),
          _Key(
            onTap: enabled ? onDelete : null,
            onLongPress: enabled ? onClear : null,
            child: const Icon(
              Icons.backspace_outlined,
              size: 26,
              color: Colors.white,
            ),
          ),
        ]),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.filled = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Material(
        color: filled
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: SizedBox(width: 76, height: 76, child: Center(child: child)),
        ),
      ),
    );
  }
}
