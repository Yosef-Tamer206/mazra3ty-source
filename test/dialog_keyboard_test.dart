import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mazra3ty/core/theme/app_theme.dart';
import 'package:mazra3ty/shared/widgets/app_dialog.dart';
import 'package:mazra3ty/shared/widgets/app_text_field.dart';

// Screen: 360 x 780 logical px (a common small Android phone).
const double screenHeight = 780;
const double keyboardHeight = 300;

void main() {
  testWidgets('dialog keeps both text fields visible with the keyboard open',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    final farmController = TextEditingController();
    final ownerController = TextEditingController();
    addTearDown(farmController.dispose);
    addTearDown(ownerController.dispose);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => AppDialog.show<void>(
                context: context,
                title: 'انشاء / اختيار مزرعة',
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppTextField(
                      label: 'اسم المزرعة',
                      controller: farmController,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'اسم المالك',
                      controller: ownerController,
                    ),
                  ],
                ),
                actions: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {},
                      child: const Text('حفظ'),
                    ),
                  ),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final noKeyboardRect = tester.getRect(find.byType(AppDialog));

    // The keyboard slides up.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900); // 300 logical
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    final dialogRect = tester.getRect(find.byType(AppDialog));
    final visibleBottom = screenHeight - keyboardHeight;

    // The card sits fully above the keyboard.
    expect(dialogRect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
    // It keeps its height instead of collapsing to a single row.
    expect(dialogRect.height, greaterThanOrEqualTo(noKeyboardRect.height - 40));

    // Both fields are laid out inside the card and above the keyboard.
    final fields = find.byType(AppTextField);
    expect(fields, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final rect = tester.getRect(fields.at(i));
      expect(rect.top, greaterThanOrEqualTo(dialogRect.top - 0.5));
      expect(rect.bottom, lessThanOrEqualTo(dialogRect.bottom + 0.5));
      expect(rect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
    }

    // The save button stays reachable too.
    final saveRect = tester.getRect(find.text('حفظ'));
    expect(saveRect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
  });

  testWidgets('long dialog stays above the keyboard and scrolls',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    final controllers = List.generate(8, (_) => TextEditingController());
    addTearDown(() {
      for (final c in controllers) {
        c.dispose();
      }
    });

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => AppDialog.show<void>(
                context: context,
                title: 'تعديل',
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in controllers) ...[
                      AppTextField(label: 'حقل', controller: c),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
                actions: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {},
                      child: const Text('حفظ'),
                    ),
                  ),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    final visibleBottom = screenHeight - keyboardHeight;
    final dialogRect = tester.getRect(find.byType(AppDialog));
    expect(dialogRect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
    // A tall dialog uses most of the space above the keyboard.
    expect(dialogRect.height, greaterThan(visibleBottom * 0.7));
  });
}
