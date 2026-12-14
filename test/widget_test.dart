import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistem_m/widgets/pin_pad.dart';

void main() {
  testWidgets('Tuş takımı basılan rakamları iletir', (tester) async {
    final pressed = <String>[];
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PinKeypad(onDigit: pressed.add, onDelete: () => deleted++),
          ),
        ),
      ),
    );

    await tester.tap(find.text('1'));
    await tester.tap(find.text('9'));
    await tester.tap(find.text('0'));
    await tester.tap(find.byIcon(Icons.backspace_outlined));

    expect(pressed, ['1', '9', '0']);
    expect(deleted, 1);
  });

  testWidgets('PIN noktaları dolu sayısını gösterir', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: PinDots(count: 4, filled: 2))),
      ),
    );
    expect(find.byType(AnimatedContainer), findsNWidgets(4));
  });
}
