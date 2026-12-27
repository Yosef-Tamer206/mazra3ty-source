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
}

// Kept in the repo so the renders can be produced again with one command.
