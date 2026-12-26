import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mazra3ty/core/theme/app_theme.dart';
import 'package:mazra3ty/features/voice/domain/voice_intent.dart';
import 'package:mazra3ty/features/voice/domain/voice_parser.dart';
import 'package:mazra3ty/features/voice/presentation/voice_commands_screen.dart';
import 'package:mazra3ty/features/voice/presentation/voice_confirm_sheet.dart';
import 'package:mazra3ty/features/voice/presentation/voice_listening_card.dart';
import 'package:mazra3ty/shared/widgets/app_custom_app_bar.dart';

/// Renders the real voice widgets with the app's own theme and the app's own
/// Cairo font, so the pictures show the actual UI instead of a drawing.
/// Run with: flutter test test/voice_shots_test.dart --update-goldens
Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // A font problem must not hide the screens; falling back to the test font
    // still shows the real widget tree.
    try {
      await _loadFont('Cairo', 'assets/fonts/Cairo-Regular.ttf');
      await _loadFont('Cairo', 'assets/fonts/Cairo-Bold.ttf');
      // Without this every icon draws as an empty box.
      final root = Platform.environment['FLUTTER_ROOT'];
      if (root != null) {
        await _loadFont(
          'MaterialIcons',
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
      }
    } catch (_) {}
  });

  Future<void> shot(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: screen,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../shots/$name.png'),
    );
  }

  testWidgets('1 the header with the mic', (tester) async {
    await shot(
      tester,
      Scaffold(
        appBar: AppCustomAppBar(
          title: 'الرئيسية',
          subtitle: 'مزرعة الخير',
          isRootTab: true,
        ),
        body: Container(color: const Color(0xFFF3F7F4)),
      ),
      '1-header-mic',
    );
  });

  testWidgets('2 listening', (tester) async {
    final live = ValueNotifier<String>('ضيف وزن ٢٥٠ كيلو لأحمد');
    addTearDown(live.dispose);
    await shot(
      tester,
      Scaffold(
        backgroundColor: const Color(0xFFF3F7F4),
        body: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFFF3F7F4))),
            VoiceListeningCard(liveText: live, onClose: () {}),
          ],
        ),
      ),
      '2-listening',
    );
  });

  testWidgets('3 the confirmation sheet', (tester) async {
    await shot(
      tester,
      Scaffold(
        backgroundColor: const Color(0xFFF3F7F4),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: VoiceConfirmSheet(
            intent: const VoiceIntent(
              type: VoiceIntentType.addTrader,
              rawText: 'عايزك تضيف تاجر باسم محمد احمد ورقم العربيه اربع اصفر',
              traderName: 'محمد احمد',
              vehicleNumber: 'اربع اصفر',
            ),
          ),
        ),
      ),
      '3-confirm',
    );
  });

  test('the plate is split out of the name he said', () {
    final intent = VoiceParser.parse(
      'عايزك تضيف تاجر باسم محمد احمد ورقم العربيه اربع اصفر',
      traders: const [],
    );
    expect(intent.type, VoiceIntentType.addTrader);
    expect(intent.traderName, 'محمد احمد');
    expect(intent.vehicleNumber, 'اربع اصفر');
  });

  testWidgets('4 the command list', (tester) async {
    await shot(tester, const VoiceCommandsScreen(), '4-commands');
  });
}

// Kept in the repo so the renders can be produced again with one command.
