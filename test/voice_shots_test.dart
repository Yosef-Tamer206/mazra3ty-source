import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mazra3ty/domain/entities/trader_entity.dart';
import 'package:mazra3ty/domain/repositories/farm_repository.dart';
import 'package:mazra3ty/domain/repositories/trader_repository.dart';
import 'package:mazra3ty/features/traders/cubit/traders_cubit.dart';
import 'package:mazra3ty/features/assistant/data/gemini_live_client.dart';
import 'package:mazra3ty/features/assistant/presentation/assistant_screen.dart';
import 'package:mazra3ty/features/traders/presentation/screens/trader_accounts_screen.dart';
import 'package:mazra3ty/core/theme/app_theme.dart';
import 'package:mazra3ty/features/voice/domain/voice_intent.dart';
import 'package:mazra3ty/features/voice/domain/voice_parser.dart';
import 'package:mazra3ty/features/voice/presentation/voice_commands_screen.dart';
import 'package:mazra3ty/features/voice/presentation/voice_confirm_sheet.dart';
import 'package:mazra3ty/features/voice/presentation/voice_listening_card.dart';
import 'package:mazra3ty/shared/widgets/app_custom_app_bar.dart';

/// The screen reads its draft from the repository; the shot needs it to come
/// back empty, nothing else.
class _EmptyTraderRepo implements TraderRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value(null);
}

class _EmptyFarmRepo implements FarmRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value(null);
}

/// Renders the real voice widgets with the app's own theme and the app's own
/// Cairo font, so the pictures show the actual UI instead of a drawing.
/// Run with: flutter test test/voice_shots_test.dart --update-goldens
Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}


/// A socket that goes nowhere: it records what the client sends and lets the
/// test push server frames in.
class _FakeSocket implements LiveSocket {
  final StreamController<dynamic> _in = StreamController<dynamic>();
  final List<String> sent = <String>[];

  @override
  Stream<dynamic> get stream => _in.stream;

  @override
  void send(String text) => sent.add(text);

  @override
  Future<void> close() async {
    await _in.close();
  }

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  void push(Map<String, dynamic> message) => _in.add(jsonEncode(message));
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



  /// A smaller render of the same real widget: small enough to be handed over
  /// as text when the pictures have to travel between agents.
  Future<void> shotCompact(
    WidgetTester tester,
    Widget screen,
    String name,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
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

  /// The real app bar and the real labels: easy_localization reads the app's
  /// own Arabic file, so the render shows «حسابات التاجر» and not the key.
  Future<void> shotWithAppStrings(
    WidgetTester tester,
    Widget screen,
    String name,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('ar'),
        startLocale: const Locale('ar'),
        child: Builder(
          builder: (context) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            locale: const Locale('ar'),
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: screen,
          ),
        ),
      ),
    );
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../shots/$name.png'),
    );
  }


  test('the live session speaks the Gemini wire protocol', () async {
    final socket = _FakeSocket();
    final audio = <int>[];
    final replies = <String>[];
    final heard = <String>[];
    final states = <LiveState>[];
    var toolCalls = 0;

    final client = GeminiLiveClient(
      apiKey: 'test-key',
      socketFactory: (_) => socket,
      onAudio: (bytes) => audio.addAll(bytes),
      onHeard: heard.add,
      onReply: replies.add,
      onState: (state, note) => states.add(state),
      onTool: (name, args) async {
        toolCalls++;
        expect(name, 'add_weight');
        expect(args['weight_kg'], 250);
        return {'status': 'ok', 'retryable': false, 'opened': 'احمد وليد'};
      },
    );

    await client.connect();
    expect(socket.sent.length, 1);
    final setup = jsonDecode(socket.sent.first) as Map<String, dynamic>;
    final config = setup['setup'] as Map<String, dynamic>;
    expect(config['model'], 'models/gemini-4-live');
    expect(
      (config['generationConfig'] as Map)['responseModalities'],
      ['AUDIO'],
    );
    expect((config['tools'] as List).length, 1);
    expect(config.containsKey('contextWindowCompression'), isTrue);

    socket.push({'setupComplete': <String, dynamic>{}});
    await Future<void>.delayed(Duration.zero);
    expect(states.last, LiveState.ready);

    client.sendAudio(Uint8List.fromList([1, 0, 2, 0]));
    final audioFrame = jsonDecode(socket.sent.last) as Map<String, dynamic>;
    final realtime = audioFrame['realtimeInput'] as Map<String, dynamic>;
    expect((realtime['audio'] as Map)['mimeType'], 'audio/pcm;rate=16000');

    socket.push({
      'serverContent': {
        'modelTurn': {
          'parts': [
            {'text': 'تمام يا فندم، '},
            {'text': 'سجلت 250 كيلو لأحمد وليد.'},
          ],
        },
        'inputTranscription': {'text': 'ضيف وزن 250 كيلو لأحمد'},
        'turnComplete': true,
      },
    });
    await Future<void>.delayed(Duration.zero);
    expect(replies.single, 'تمام يا فندم، سجلت 250 كيلو لأحمد وليد.');
    expect(heard.single, 'ضيف وزن 250 كيلو لأحمد');

    socket.push({
      'toolCall': {
        'functionCalls': [
          {
            'id': 'c1',
            'name': 'add_weight',
            'args': {'trader': 'احمد وليد', 'weight_kg': 250},
          },
        ],
      },
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(toolCalls, 1);
    final toolFrame = jsonDecode(socket.sent.last) as Map<String, dynamic>;
    final responses =
        (toolFrame['toolResponse'] as Map)['functionResponses'] as List;
    expect((responses.single as Map)['id'], 'c1');
    expect((responses.single as Map)['response']['status'], 'ok');

    await client.close();
  });

  test('inside a trader screen the trader is already known', () {
    const ahmed = VoiceTrader(id: 't1', name: 'احمد وليد', displayNumber: 4);
    final parsed = VoiceParser.parse(
      'ضيف وزن 250 كيلو لأحمد',
      traders: const [ahmed],
    );
    expect(parsed.type, VoiceIntentType.addWeight);
    expect(parsed.weightKg, 250);

    final bound = parsed.bindToTrader(ahmed);
    expect(bound.missing, isEmpty);
    expect(bound.traderId, 't1');
    expect(bound.traderName, 'احمد وليد');

    const other = VoiceTrader(id: 't2', name: 'محمود سيد');
    final clash = VoiceParser.parse(
      'ضيف وزن 250 كيلو لمحمود',
      traders: const [ahmed, other],
    ).bindToTrader(ahmed);
    expect(clash.traderId, 't2');
    expect(clash.missing, contains('التاجر'));
  });

  testWidgets('6 the sheet inside a trader account', (tester) async {
    const ahmed = VoiceTrader(id: 't1', name: 'احمد وليد', displayNumber: 4);
    final intent = VoiceParser.parse(
      'ضيف وزن 250 كيلو لأحمد',
      traders: const [ahmed],
    ).bindToTrader(ahmed);
    await shot(
      tester,
      Scaffold(
        backgroundColor: const Color(0xFFF3F7F4),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: VoiceConfirmSheet(intent: intent),
        ),
      ),
      '6-confirm-in-trader',
    );
  });

  testWidgets('7 the assistant asks for the key once', (tester) async {
    await shotWithAppStrings(
      tester,
      const AssistantScreen(),
      '7-assistant-key',
    );
  });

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

  test('the row values are read on their own', () {
    final cages = VoiceParser.parse('الأقفاص ٤', traders: const []);
    expect(cages.type, VoiceIntentType.setRow);
    expect(cages.cageCount, 4);

    final weight = VoiceParser.parse('الوزن ٢٥٠', traders: const []);
    expect(weight.type, VoiceIntentType.addWeight);
    expect(weight.weightKg, 250);

    final both = VoiceParser.parse('الوزن ٢٥٠ والأقفاص ٤', traders: const []);
    expect(both.type, VoiceIntentType.setRow);
    expect(both.weightKg, 250);
    expect(both.cageCount, 4);
  });

  testWidgets('5 the trader account screen carries the mic', (tester) async {
    final cubit = TradersCubit(
      traderRepository: _EmptyTraderRepo(),
      farmRepository: _EmptyFarmRepo(),
    );
    await shotWithAppStrings(
      tester,
      BlocProvider<TradersCubit>.value(
        value: cubit,
        child: TraderAccountsScreen(
          trader: TraderEntity(
            id: 'trader-1',
            farmId: 'farm-1',
            name: 'محمد احمد',
            vehicleNumber: 'اربع اصفر',
            createdAt: DateTime(2026, 12, 1),
            updatedAt: DateTime(2026, 12, 1),
          ),
        ),
      ),
      '5-trader-account',
    );
  });

  testWidgets('4 the command list', (tester) async {
    await shot(tester, const VoiceCommandsScreen(), '4-commands');
  });
  testWidgets('8 design orb', (tester) async {
    await shotCompact(tester, const _DesignOrb(), '8-design-orb');
  });

  testWidgets('9 design call', (tester) async {
    await shotCompact(tester, const _DesignCall(), '9-design-call');
  });

  testWidgets('10 design sheet', (tester) async {
    await shotCompact(tester, const _DesignSheet(), '10-design-sheet');
  });

  testWidgets('12 icon mic sparkle', (tester) async {
    await shotCompact(
      tester,
      const _HeaderIconOption(icon: _IconMicSparkle()),
      '12-icon-mic-sparkle',
    );
  });

  testWidgets('13 icon sparkle', (tester) async {
    await shotCompact(
      tester,
      const _HeaderIconOption(icon: _IconSparkle()),
      '13-icon-sparkle',
    );
  });

  testWidgets('14 icon ai badge', (tester) async {
    await shotCompact(
      tester,
      const _HeaderIconOption(icon: _IconBadge()),
      '14-icon-ai-badge',
    );
  });

}

// Kept in the repo so the renders can be produced again with one command.

/// Design A: one orb. Nothing on screen but the voice and his own sentence.
class _DesignOrb extends StatelessWidget {
  const _DesignOrb();

  static const Color _navy = Color(0xFF0E2233);
  static const Color _green = Color(0xFF27A277);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 6,
              left: 6,
              child: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
              ),
            ),
            Column(
              children: [
                const Spacer(),
                Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [Color(0xFF1C5C4A), _green],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _green.withValues(alpha: 0.45),
                        blurRadius: 60,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: Colors.white,
                    size: 78,
                  ),
                ),
                const SizedBox(height: 30),
                const Text(
                  'بتسمعك…',
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text(
                    'ضيف وزن ٢٥٠ كيلو لأحمد وليد',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Design B: a phone call. The assistant is the person you are talking to.
class _DesignCall extends StatelessWidget {
  const _DesignCall();

  static const Color _green = Color(0xFF27A277);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B1B29), Color(0xFF133A2E)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 22),
              const Text(
                'مساعد مزرعتي',
                style: TextStyle(color: Colors.white, fontSize: 19),
              ),
              const SizedBox(height: 6),
              const Text(
                'بتسمعك…',
                style: TextStyle(color: Colors.white60, fontSize: 14),
              ),
              const Spacer(),
              Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                  border: Border.all(
                    color: _green.withValues(alpha: 0.7),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 64,
                ),
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final height in [10.0, 22.0, 34.0, 18.0, 8.0])
                    Container(
                      width: 5,
                      height: height,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: _green,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 26),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'ضيف وزن ٢٥٠ كيلو لأحمد وليد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: 30),
              Container(
                width: 62,
                height: 62,
                decoration: const BoxDecoration(
                  color: Color(0xFFD64545),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(height: 26),
            ],
          ),
        ),
      ),
    );
  }
}

/// Design C: today's sheet, cleaned up: his words, one pill, one close.
class _DesignSheet extends StatelessWidget {
  const _DesignSheet();

  static const Color _navy = Color(0xFF0E2233);
  static const Color _green = Color(0xFF27A277);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F4),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'مساعد مزرعتي',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.close_rounded, color: _navy),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _navy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'ضيف وزن ٢٥٠ كيلو لأحمد وليد',
                        style: TextStyle(color: _navy, fontSize: 15),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _navy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'وكم باقي على محمود سيد؟',
                        style: TextStyle(color: _navy, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: _green,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'بتسمعك…',
                            style: TextStyle(color: _green, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (final height in [6.0, 12.0, 18.0, 10.0, 5.0])
                                Container(
                                  width: 4,
                                  height: height,
                                  margin: const EdgeInsets.only(right: 3),
                                  decoration: BoxDecoration(
                                    color: _navy.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  testWidgets('11 the built call screen', (tester) async {
    await shotCompact(
      tester,
      AssistantCallView(
        caption: 'بتسمعك…',
        level: ValueNotifier<double>(0.35),
        heard: const [
          'ضيف وزن ٢٥٠ كيلو لأحمد وليد',
          'وكم باقي على محمود سيد؟',
        ],
        onHangUp: () {},
      ),
      '11-assistant-call',
    );
  });

}
/// The header icon candidates: the same 34x34 rounded square as the mic that
/// is there today, white on the navy bar, beside the notification bell.
class _HeaderIconOption extends StatelessWidget {
  const _HeaderIconOption({required this.icon});

  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCustomAppBar(
        title: 'الرئيسية',
        subtitle: 'مزرعة الخير',
        showBackButton: false,
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
            ),
          ),
          icon,
        ],
      ),
      body: Container(color: const Color(0xFFF3F7F4)),
    );
  }
}

class _IconMicSparkle extends StatelessWidget {
  const _IconMicSparkle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Stack(
        children: [
          Center(
            child: Icon(Icons.mic_rounded, size: 18, color: Colors.white),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: Icon(Icons.auto_awesome, size: 9, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _IconSparkle extends StatelessWidget {
  const _IconSparkle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.auto_awesome_rounded,
        size: 18,
        color: Colors.white,
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'AI',
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
