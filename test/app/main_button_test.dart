import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/app/main_button.dart';
import 'package:service_visits/app/theme.dart';

void main() {
  Future<void> show(WidgetTester tester, {bool isNext = true, double textScale = 1}) => tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: MainButton(label: 'Iniciar visita', icon: Icons.place, isNext: isNext, onPressed: () {}),
          ),
        ),
      ),
    ),
  );

  Color? background(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).style!.backgroundColor!.resolve({});

  testWidgets('is easy to hit with gloves', (tester) async {
    for (final isNext in [true, false]) {
      await show(tester, isNext: isNext);
      expect(tester.getSize(find.byType(FilledButton)).height, greaterThanOrEqualTo(64));
    }
  });

  testWidgets('is orange only when it is what comes next', (tester) async {
    await show(tester);
    expect(background(tester), AppColors.next);
    await show(tester, isNext: false);
    expect(background(tester), isNot(AppColors.next));
  });

  testWidgets('fits with large text', (tester) async {
    await show(tester, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
