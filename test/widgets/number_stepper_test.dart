import 'package:econplay/shared/widgets/number_stepper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a 3-digit value stays on one line at large system font', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NumberStepper(label: 'Cups to make', value: 120, min: 0, max: 120, onChanged: (_) {}),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    // titleLarge is 22 px with 28 px line height; at 1.5× one line is 42 px, two lines 84 px.
    expect(tester.getSize(find.text('120')).height, lessThan(60));
  });
}
