import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id_generator.dart';
import '../../../domain/entities/farm_entity.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';
import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../../voice/presentation/shell_tabs.dart';
import '../data/assistant_key_store.dart';
import '../data/gemini_live_client.dart';
import '../data/voice_engine.dart';

/// The conversation: tap the mic, it listens, it answers in its own voice.
/// There is no session to open or reopen, and a dropped socket is reconnected
/// in the background with the resumption handle.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _Bubble {
  final bool fromUser;
  String text;
  _Bubble(this.fromUser, this.text);
}

class _AssistantScreenState extends State<AssistantScreen>
    with WidgetsBindingObserver {
  final TextEditingController _keyController = TextEditingController();
  // Built on first use: the plugin touches the platform, and the screen must
  // draw (and the tests must run) before any microphone exists.
  final List<_Bubble> _bubbles = [];
  int? _heardIndex;
  final ValueNotifier<double> _micLevel = ValueNotifier<double>(0);
  final FlutterTts _tts = FlutterTts();

  GeminiLiveClient? _client;
  final VoiceEngine _voice = VoiceEngine();
  StreamSubscription<Map<String, dynamic>>? _voiceSub;
  Map<String, dynamic> _engineStats = <String, dynamic>{};
  Timer? _levelTimer;
  Timer? _statsTimer;
  Timer? _muteSafety;
  Timer? _reconnect;
  Timer? _keepAlive;
  Timer? _stall;
  Timer? _connectWatch;
  bool _sessionReady = false;
  bool _appActive = true;
  String? _key;
  String _caption = '';
  String? _error;
  bool _testingKey = false;
  bool _speaking = false;
  bool _ttsReady = false;
  bool _muted = false;
  bool _audioStarted = false;
  bool _leaving = false;
  String? _audioFormat;
  Map<String, dynamic>? _audioStats;
  int _reconnects = 0;
  // Frames kept from the model while it was talking, and frames kept after it
  // finished while the speaker was still sounding. Counted apart, because a
  // single "held" number would claim both.
  // Frames that went upstream while a reply was playing. This must stay 0
  // unless he cuts in, and it is the number that proves the mute.
  // The microphone count at the moment the last reply finished playing. If a
  // new reply starts with the count unchanged, nothing he said reached the
  // model since, so the reply cannot be an answer to him.
  int _framesSentAtDrain = 0;
  // Replies already played in this session, so a spontaneous first greeting
  // is never mistaken for the model talking to itself.
  int _answered = 0;
  bool _toolRan = false;
  // The model's turn is over only when it says so. A player that reports
  // "finished" before that is not the end of the reply, and must not open the
  // microphone: that is the leak that lets it hear itself.
  bool _turnComplete = false;
  int _selfTurns = 0;
  String? _lastTool;
  // While the reply plays the model gets nothing at all. Barge-in is decided
  // here, from the microphone, against the echo the speaker itself produces.
  DateTime? _tailGuardUntil;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void dispose() {
    _leaving = true;
    WidgetsBinding.instance.removeObserver(this);
    _connectWatch?.cancel();
    _reconnect?.cancel();
    _muteSafety?.cancel();
    _keepAlive?.cancel();
    _stall?.cancel();
    _levelTimer?.cancel();
    _statsTimer?.cancel();
    _voiceSub?.cancel();
    _voice.stop();
    _client?.close();
    _tts.stop();
    _micLevel.dispose();
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    String? key;
    try {
      key = await AssistantKeyStore.read();
    } catch (_) {
      key = null;
    }
    if (!mounted) return;
    if (key == null) {
      setState(() {
        _key = null;
        _caption = '';
      });
      return;
    }
    setState(() => _key = key);
    await _open();
  }

  // ------------------------------------------------------------ the key

  Future<void> _testAndSaveKey() async {
    final candidate = _keyController.text.trim();
    if (candidate.isEmpty) return;
    setState(() {
      _testingKey = true;
      _error = null;
    });
    try {
      final response = await http.get(
        Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models?key=$candidate',
        ),
      );
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _testingKey = false;
          _error = response.statusCode == 400 || response.statusCode == 403
              ? 'المفتاح مش مقبول. اتأكد إنك نسخته كله.'
              : 'جوجل ردت بـ ${response.statusCode}. جرب تاني بعد شوية.';
        });
        return;
      }
      final hasLive = response.body.contains('gemini-4-live');
      await AssistantKeyStore.save(candidate);
      if (!mounted) return;
      setState(() {
        _testingKey = false;
        _key = candidate;
        _keyController.clear();
        _error = hasLive
            ? null
            : 'المفتاح شغال، بس مش شايف gemini-4-live في حسابك.';
      });
      if (hasLive) await _open();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingKey = false;
        _error = 'مش قادر أوصل لجوجل. اتأكد من النت.';
      });
    }
  }

  // -------------------------------------------------------- the conversation

  /// One client for the whole visit: it keeps the resumption handle, so a
  /// dropped socket comes back into the same conversation.
  GeminiLiveClient _ensureClient(String key) {
    final existing = _client;
    if (existing != null) return existing;
    final client = GeminiLiveClient(
      apiKey: key,
      onAudio: _onAudio,
      onHeard: _appendHeard,
      onReply: _answer,
      onInterrupted: _stopSpeaking,
      onAudioFormat: (mime) {
        if (mime != _audioFormat) setState(() => _audioFormat = mime);
      },
      onTool: _runTool,
      onState: _onLiveState,
      takeAudio: () => _voice.takeAudio(),
    );
    _client = client;
    return client;
  }

  /// Connects and starts listening. The microphone stream is opened once and
  /// kept for the whole visit, so a reconnect never loses his first words.
  Future<void> _open() async {
    final key = _key;
    if (key == null || _leaving) return;
    await _prepareVoice();
    _ensureClient(key);
    await _refreshContext();
    await _startVoice();
    if (_leaving) return;
    _sessionReady = false;
    _armConnectWatch();
    await _client!.connect();
  }

  /// The opening state tells the truth: what it is doing after two seconds,
  /// and a plain failure he can retry after eight. A session that never comes
  /// up must never leave him on a screen that does not move.
  void _armConnectWatch() {
    _connectWatch?.cancel();
    _connectWatch = Timer(const Duration(seconds: 2), () {
      if (!mounted || _leaving) return;
      if (!_sessionReady) setState(() => _caption = 'بحاول أتصل…');
      _connectWatch = Timer(const Duration(seconds: 6), _connectTimedOut);
    });
  }

  void _connectTimedOut() {
    if (!mounted || _leaving) return;
    if (_sessionReady) return;
    setState(() {
      _caption = '';
      _error = 'مش قادر أتصل. جرب تاني.';
    });
    _client?.close();
    _scheduleReconnect();
  }

  /// Nothing the phone is playing somewhere else should reach the model: when
  /// the app is not in front, the microphone is held.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    // While the app is not in front nothing it plays can reach the model.
    _voice.hold(!_appActive);
  }

  /// The engine owns the microphone and the speaker. This screen only opens
  /// it and listens to what it decides to send.
  /// Which farm he is in, his role, and the farms he belongs to. It goes on the
  /// session's instruction, so «أنا في أنهي مزرعة» is answered from the context
  /// rather than from a tool call.
  Future<void> _refreshContext() async {
    final client = _client;
    if (client == null || !mounted) return;
    try {
      final cubit = context.read<TradersCubit>();
      final active = await cubit.farmRepository.getActiveFarm();
      final all = await cubit.farmRepository.getAllFarms();
      final names = <String>[];
      for (final farm in all) {
        if (farm is FarmEntity && farm.farmName.trim().isNotEmpty) {
          names.add(farm.farmName);
        }
      }
      final buffer = StringBuffer()
        ..writeln('السياق الحالي (استخدمه في ردودك، ومتسألوش عنه):');
      if (active != null) {
        buffer.writeln('- المزرعة المفتوحة: ${active.farmName}');
        buffer.writeln('- دوره فيها: ${active.myRole}');
      }
      if (names.isNotEmpty) {
        buffer.writeln('- المزارع اللي هو عضو فيها: ${names.join('، ')}');
      }
      buffer.writeln('- الشاشة الحالية: مساعد مزرعتي بالصوت');
      client.extraContext = buffer.toString();
    } catch (_) {
      // A context that cannot be read is not worth an error card.
    }
  }

  Future<void> _startVoice() async {
    if (_voiceSub != null) return;
    final started = await _voice.start(micRate: 16000, modelRate: 24000);
    if (started['ok'] != true) {
      if (!mounted) return;
      setState(() => _error = 'مش قادر أفتح المايك.');
      return;
    }
    if (mounted) {
      setState(() => _engineStats = Map<String, dynamic>.from(started));
    }
    _voiceSub = _voice.events.listen(
      _onVoiceEvent,
      onError: (_) {},
      cancelOnError: false,
    );
    // The meter falls away when he stops talking, on the same rhythm it did
    // when the screen read the microphone itself.
    _levelTimer ??= Timer.periodic(const Duration(milliseconds: 120), (_) {
      final next = _micLevel.value * 0.65;
      _micLevel.value = next < 0.01 ? 0 : next;
    });
    // The line has to describe now, not the moment the engine started: a
    // snapshot once said "mic 0" while the microphone was working perfectly.
    _statsTimer ??= Timer.periodic(const Duration(seconds: 1), (_) async {
      final live = await _voice.stats();
      if (!mounted || live.isEmpty) return;
      setState(() => _engineStats = live);
    });
  }

  /// Everything the engine decided: a frame to send, a barge-in, the end of a
  /// reply, how loud he is.
  void _onVoiceEvent(Map<String, dynamic> event) {
    switch (event['type']) {
      case 'mic':
        final bytes = event['bytes'];
        if (bytes is Uint8List) _client?.sendAudio(bytes);
      case 'level':
        final value = (event['value'] as num?)?.toDouble() ?? 0;
        if (value > _micLevel.value) _micLevel.value = value;
      case 'barge':
        // The engine stopped the speaker and is sending his voice; the screen
        // only has to stop showing that it is still answering.
        _heardIndex = null;
        _tailGuardUntil = null;
        _turnComplete = true;
        _audioStarted = false;
        if (mounted) {
          setState(() {
            _speaking = false;
            _caption = 'بتسمعك…';
          });
        }
      case 'turnEnd':
        final stats = event['stats'];
        _onAudioFinished(
          stats is Map ? Map<String, dynamic>.from(stats) : null,
        );
    }
  }

  /// The phone can take the microphone away at any moment: a call arrives,
  /// another app grabs it, the OS reclaims it. Losing his words is not an
  /// option, so the stream is reopened and the card says why for a moment.




  void _onLiveState(LiveState state, String? note) {
    if (!mounted || _leaving) return;
    switch (state) {
      case LiveState.connecting:
        setState(() => _caption = 'ثانية…');
      case LiveState.ready:
        _reconnects = 0;
        _sessionReady = true;
        _connectWatch?.cancel();
        setState(() {
          _error = null;
          if (!_speaking) _caption = 'بتسمعك…';
        });
      case LiveState.closed:
        // Nothing to tell him: come back into the same conversation quietly.
        // If a reply is still playing out of the buffer the microphone stays
        // muted until it finishes, or the reconnect would hand the speaker's
        // own tail to the new session.
        // The socket cannot finish the turn, but the audio already queued is
        // his answer: let it play out, and the microphone opens when it has
        // drained instead of the reply being cut mid-word.
        if (_speaking) {
          _turnComplete = true;
        } else {
          _onAudioFinished();
        }
        _scheduleReconnect();
      case LiveState.failed:
        setState(() {
          _caption = '';
          _error = note ?? 'حصلت مشكلة في الاتصال.';
        });
        // A dropped line or a failed lookup is not the end of the visit: the
        // session keeps coming back on its own, without him doing anything.
        _scheduleReconnect();
      case LiveState.idle:
        break;
    }
  }

  void _scheduleReconnect() {
    if (_leaving || !mounted) return;
    // Keep trying: a carrier that drops DNS for a minute should not cost him
    // the session, so the wait tops out at five seconds and never stops.
    if (_reconnects > 10) _reconnects = 10;
    _reconnects++;
    _reconnect?.cancel();
    final wait = math.min(5000, 500 * _reconnects);
    _reconnect = Timer(Duration(milliseconds: wait), () async {
      if (_leaving || !mounted) return;
      await _refreshContext();
      // Every attempt is watched, not only the first: a retry that hangs must
      // fail out loud too.
      _sessionReady = false;
      _armConnectWatch();
      await _client?.connect();
    });
  }

  // ---------------------------------------------------------- the answer

  /// True when a reply starting now has no new speech behind it: the model is
  /// continuing on its own, which is exactly what "it answers itself" sounds
  /// like when the microphone is already silent.
  bool _isSelfTurn() {
    if (_answered == 0) return false;
    if (_toolRan) return false;
    // Frames the socket actually carried, not frames we meant to send: a
    // dropped connection would otherwise look like new speech.
    return _framesSentNow == _framesSentAtDrain;
  }

  /// What the socket really carried this session, counted in the client where
  /// a frame is only counted once it is on the wire.
  int get _framesSentNow => _client?.framesSent ?? 0;

  void _onAudio(Uint8List chunk) {
    if (!_audioStarted) {
      // Already dropped this turn: do not count its remaining chunks twice.
      if (_client?.suppressTurn == true) return;
      if (_isSelfTurn()) {
        // Drop the whole turn: not played, not written to the card, and its
        // text never goes back into the session.
        _selfTurns++;
        _client?.suppressTurn = true;
        _heardIndex = null;
        return;
      }
      _answered++;
      _toolRan = false;
      _turnComplete = false;
      _audioStarted = true;
      _muted = true;
      _heardIndex = null;
      _tailGuardUntil = null;
      // Silence upstream keeps the mobile network's flow alive while the
      // reply plays. The engine keeps the microphone shut regardless.
      _keepAlive?.cancel();
      _keepAlive = Timer.periodic(const Duration(milliseconds: 1000), (_) {
        if (_speaking) _client?.sendKeepAlive();
      });
      if (mounted) {
        setState(() {
          _speaking = true;
          _caption = 'بتتكلم…';
          _error = null;
        });
      }
    }
    // The whole reply is here already: it goes to the track in one piece, at
    // the rate it was written at, and the system paces it.
    _voice.writeFile(chunk, _client?.playRate ?? 24000);
    // Watchdog: if the engine never reports the end of a turn, the screen ends
    // it rather than leaving him unheard for ever.
    _muteSafety?.cancel();
    _muteSafety = Timer(const Duration(seconds: 60), _stopSpeaking);
    _stall?.cancel();
    _stall = Timer(const Duration(seconds: 2), () {
      if (!mounted || !_speaking || !_audioStarted) return;
      setState(() => _caption = 'النت بطيء…');
    });
  }

  Future<void> _answer(String text) async {
    _turnComplete = true;
    _heardIndex = null;
    // The whole reply is already here: nothing more is coming, so the
    // slow-line warning belongs to a wait that has already ended.
    _stall?.cancel();
    _stall = null;
    final hadAudio = _audioStarted;
    _audioStarted = false;
    if (hadAudio) {
      // Everything already queued plays out, then the engine reports the end.
      await _voice.endTurn();
      return;
    }
    if (text.isNotEmpty) {
      await _speak(text);
      return;
    }
    if (!mounted || _leaving) return;
    setState(() => _caption = 'مردش… قول تاني');
  }

  void _stopSpeaking() {
    // He took the turn, or the backstop fired: either way the reply is over.
    _turnComplete = true;
    _voice.stopTurn();
    _onAudioFinished();
  }

  void _onAudioFinished([Map<String, dynamic>? stats]) {
    // A player that claims the reply is over before the model has finished its
    // turn is not the end of the reply: the microphone stays shut.
    if (_speaking && !_turnComplete) return;
    if (stats != null && mounted) {
      setState(() {
        _audioStats = stats;
        _engineStats = stats;
      });
    }
    _keepAlive?.cancel();
    _keepAlive = null;
    _stall?.cancel();
    _stall = null;
    _tailGuardUntil = DateTime.now().add(const Duration(milliseconds: 500));
    _framesSentAtDrain = _framesSentNow;
    _muteSafety?.cancel();
    _muteSafety = null;
    _audioStarted = false;
    _muted = false;
    if (!mounted || _leaving) return;
    setState(() {
      _speaking = false;
      _caption = 'بتسمعك…';
    });
  }

  /// The phone's own Arabic voice, used only if a reply somehow arrives as
  /// text with no audio at all.
  Future<void> _prepareVoice() async {
    if (_ttsReady) return;
    try {
      await _tts.setLanguage('ar-EG');
      await _tts.setSpeechRate(0.5);
      await _tts.awaitSpeakCompletion(true);
      _tts.setCompletionHandler(() {
        _muted = false;
        _client?.inputMuted = false;
        if (mounted) setState(() => _speaking = false);
      });
      _tts.setErrorHandler((_) {
        _muted = false;
        _client?.inputMuted = false;
        if (mounted) setState(() => _speaking = false);
      });
      _ttsReady = true;
    } catch (_) {
      _ttsReady = false;
    }
  }

  Future<void> _speak(String text) async {
    if (!_ttsReady || text.isEmpty) return;
    try {
      _muted = true;
      _client?.inputMuted = true;
      if (mounted) setState(() => _speaking = true);
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      _muted = false;
      _client?.inputMuted = false;
      if (mounted) setState(() => _speaking = false);
    }
  }

  /// The recogniser streams an utterance in pieces; he should see one card
  /// that grows, not a pile of fragments.
  void _appendHeard(String text) {
    final piece = text.trim();
    if (piece.isEmpty || !mounted) return;
    setState(() {
      _caption = 'ثانية…';
      final index = _heardIndex;
      if (index != null && index < _bubbles.length) {
        _bubbles[index].text = '${_bubbles[index].text} $piece'.trim();
      } else {
        _bubbles.add(_Bubble(true, piece));
        _heardIndex = _bubbles.length - 1;
      }
    });
  }

  // ----------------------------------------------------------- the tools

  /// Every call the model makes, and what the app did with it, in one line on
  /// the card: his next screenshot says exactly where an action stopped.
  Future<Map<String, dynamic>> _runTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    Map<String, dynamic> result;
    try {
      result = await _runToolInner(name, args);
    } catch (error) {
      result = {
        'status': 'error',
        'retryable': true,
        'message': 'الأداة وقعت: $error',
      };
    }
    final shown = args.isEmpty
        ? name
        : '$name(${args.entries.map((e) => '${e.key}=${e.value}').join(', ')})';
    _lastTool = '$shown → ${result['status']}';
    return result;
  }

  Future<Map<String, dynamic>> _runToolInner(
    String name,
    Map<String, dynamic> args,
  ) async {
    _toolRan = true;
    final cubit = context.read<TradersCubit>();
    final state = cubit.state;
    if (state is! TradersLoaded) {
      return {
        'status': 'not_ready',
        'retryable': true,
        'message': 'بيانات التجار لسه بتتحمل',
      };
    }
    final traders = state.traders;
    final transactions = state.allTransactions;

    switch (name) {
      case 'list_traders':
        return {
          'status': 'ok',
          'retryable': false,
          'count': traders.length,
          'traders': [
            for (final trader in traders)
              {
                'name': trader.name,
                'plate': trader.vehicleNumber,
                'remaining': _remainingOf(trader, transactions),
              },
          ],
        };

      case 'farms':
        final active = await cubit.farmRepository.getActiveFarm();
        final all = await cubit.farmRepository.getAllFarms();
        return {
          'status': 'ok',
          'retryable': false,
          'active': active?.farmName ?? '',
          'role': active?.myRole ?? '',
          'farms': [
            for (final farm in all)
              if (farm is FarmEntity)
                {
                  'name': farm.farmName,
                  'role': farm.myRole,
                  'active': farm.id == active?.id,
                },
          ],
        };

      case 'farm_stats':
        final wanted = args['farm']?.toString().trim() ?? '';
        FarmEntity? farm;
        if (wanted.isEmpty) {
          farm = await cubit.farmRepository.getActiveFarm();
        } else {
          farm = await cubit.farmRepository.findFarmByName(wanted);
        }
        if (farm == null) {
          final all = await cubit.farmRepository.getAllFarms();
          return {
            'status': 'not_found',
            'retryable': false,
            'message': 'مفيش مزرعة بالاسم ده عنده',
            'farms': [
              for (final other in all)
                if (other is FarmEntity) other.farmName,
            ],
          };
        }
        final farmTraders = await cubit.traderRepository.getTraders(farm.id);
        final farmTx =
            await cubit.traderRepository.getAllTransactions(farm.id);
        var cages = 0;
        var weight = 0.0;
        var net = 0.0;
        var total = 0.0;
        var received = 0.0;
        for (final tx in farmTx) {
          cages += tx.totalCages;
          weight += tx.totalWeight;
          net += tx.netWeight;
          total += tx.totalAmount;
          received += tx.receivedAmount;
        }
        return {
          'status': 'ok',
          'retryable': false,
          'farm': farm.farmName,
          'role': farm.myRole,
          'traders': farmTraders.length,
          'cages': cages,
          'weight_kg': weight,
          'net_weight_kg': net,
          'total': total,
          'received': received,
          'remaining': total - received,
        };

      case 'farm_summary':
        final totalWeight = transactions.fold<double>(
          0,
          (sum, tx) => sum + tx.totalWeight,
        );
        final totalCages = transactions.fold<int>(
          0,
          (sum, tx) => sum + tx.totalCages,
        );
        final owed = transactions.fold<double>(
          0,
          (sum, tx) => sum + (tx.totalAmount - tx.receivedAmount),
        );
        return {
          'status': 'ok',
          'retryable': false,
          'traders': traders.length,
          'total_owed': owed,
          'total_weight_kg': totalWeight,
          'total_cages': totalCages,
        };

      case 'trader_account':
        final trader = _findTrader(traders, args['trader']?.toString() ?? '');
        if (trader == null) return _notFound();
        final mine = transactions
            .where((tx) => tx.traderId == trader.id)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return {
          'status': 'ok',
          'retryable': false,
          'name': trader.name,
          'plate': trader.vehicleNumber,
          'remaining': _remainingOf(trader, transactions),
          'total_weight_kg': mine.fold<double>(
            0,
            (sum, tx) => sum + tx.totalWeight,
          ),
          'total_cages': mine.fold<int>(0, (sum, tx) => sum + tx.totalCages),
          'last_transactions': [
            for (final tx in mine.take(3))
              {
                'date': tx.createdAt.toIso8601String().split('T').first,
                'weight_kg': tx.totalWeight,
                'cages': tx.totalCages,
                'total': tx.totalAmount,
                'received': tx.receivedAmount,
              },
          ],
        };

      case 'open_trader_account':
        final trader = _findTrader(traders, args['trader']?.toString() ?? '');
        if (trader == null) return _notFound();
        Navigator.pushNamed(
          context,
          AppRoutes.traderAccounts,
          arguments: {'trader': trader},
        );
        return {'status': 'ok', 'retryable': false, 'opened': trader.name};

      case 'add_weight':
        final trader = _findTrader(traders, args['trader']?.toString() ?? '');
        if (trader == null) return _notFound();
        final cages = (args['cages'] as num?)?.toInt() ?? 0;
        final kg = (args['weight_kg'] as num?)?.toDouble() ?? 0;
        if (cages <= 0) return _bad('محتاج عدد الأقفاص');
        if (kg <= 0) return _bad('محتاج الوزن بالكيلو');
        return _addWeight(cubit, trader, cages, kg);

      case 'create_trader':
        final traderName = args['name']?.toString().trim() ?? '';
        final plate = args['plate']?.toString().trim() ?? '';
        if (traderName.isEmpty) return _bad('محتاج اسم التاجر');
        return _createTrader(cubit, traderName, plate);

      case 'add_collection':
        final trader = _findTrader(traders, args['trader']?.toString() ?? '');
        if (trader == null) return _notFound();
        final amount = (args['amount'] as num?)?.toDouble();
        if (amount == null || amount <= 0) {
          return {
            'status': 'bad_value',
            'retryable': false,
            'message': 'المبلغ لازم يكون رقم أكبر من صفر',
          };
        }
        Navigator.pushNamed(
          context,
          AppRoutes.addCollection,
          arguments: {
            'initialAmount': amount,
            'traderId': trader.id,
            'initialTraderName': trader.name,
          },
        );
        return {
          'status': 'ok',
          'retryable': false,
          'opened': trader.name,
          'amount': amount,
          'note': 'شاشة التحصيل مفتوحة بالمبلغ، محتاج يدوس حفظ',
        };

      case 'add_trader':
        final traderName = args['name']?.toString().trim() ?? '';
        if (traderName.isEmpty) {
          return {
            'status': 'bad_value',
            'retryable': false,
            'message': 'محتاج اسم التاجر',
          };
        }
        Navigator.pushNamed(
          context,
          AppRoutes.addTrader,
          arguments: {
            'initialName': traderName,
            'initialVehicle': args['plate']?.toString(),
          },
        );
        return {
          'status': 'ok',
          'retryable': false,
          'opened': traderName,
          'note': 'شاشة التاجر الجديد مفتوحة، محتاج يدوس حفظ',
        };

      case 'open_screen':
        final screen = args['screen']?.toString().toLowerCase() ?? '';
        switch (screen) {
          case 'home':
          case 'traders':
            ShellTabs.open(ShellTabs.home);
          case 'history':
          case 'statistics':
            ShellTabs.open(ShellTabs.history);
          case 'collections':
            ShellTabs.open(ShellTabs.collections);
          case 'outgoings':
            ShellTabs.open(ShellTabs.outgoings);
          default:
            return {
              'status': 'unknown_screen',
              'retryable': false,
              'message': 'مفيش شاشة بالاسم ده',
            };
        }
        return {'status': 'ok', 'retryable': false, 'opened': screen};

      default:
        return {
          'status': 'unknown_tool',
          'retryable': false,
          'message': 'الأداة دي مش موجودة',
        };
    }
  }

  /// A weight row the app actually saves, then a quiet refresh so the screen
  /// behind the assistant never flashes a spinner. The price and the cage
  /// weight come from his own last entry for this trader when he does not say
  /// them, and the message says which price was used.
  Future<Map<String, dynamic>> _addWeight(
    TradersCubit cubit,
    TraderEntity trader,
    int cages,
    double kg,
  ) async {
    try {
      final farm = await cubit.farmRepository.getActiveFarm();
      final farmId = farm?.id ?? '';
      if (farmId.isEmpty) return _bad('مفيش مزرعة مفعّلة');
      // The price is his to set, not ours: a row added by voice records the
      // cages and the kilos he said and leaves the money at zero, and the
      // confirmation never mentions a price.
      const price = 0.0;
      const cageWeight = 0.0;
      const netCageWeight = 0.0;
      final netWeight = kg;
      final balance = AppFormatters.calculateBalanceStatus(0, 0);
      final now = DateTime.now();
      final transaction = TraderTransactionEntity(
        id: newId(),
        traderId: trader.id,
        farmId: farmId,
        vehicleNumber: trader.vehicleNumber,
        entries: [
          TraderAccountEntryEntity(cageCount: cages, weight: kg),
        ],
        totalCages: cages,
        totalWeight: kg,
        cageWeight: cageWeight,
        netCageWeight: netCageWeight,
        netWeight: netWeight,
        pricePerKg: price,
        totalAmount: balance.normTotal,
        receivedAmount: balance.normReceived,
        remainingAmount: balance.remainingAmount,
        isDueToTrader: balance.isDueToTrader,
        createdAt: now,
        updatedAt: now,
      );
      await cubit.traderRepository.saveTransaction(
        transaction,
        farmId: farmId,
        farmName: farm?.farmName ?? '',
        traderName: trader.name,
      );
      await cubit.loadTraders(farmId, true);
      final message = 'تم · $cages قفص · $kg كيلو لـ${trader.name}';
      _confirm('✅ $message');
      return {
        'status': 'ok',
        'retryable': false,
        'cages': cages,
        'weight_kg': kg,
        'message': message,
      };
    } catch (error) {
      return {
        'status': 'error',
        'retryable': true,
        'message': 'مقدرتش أسجل الوزن: $error',
      };
    }
  }

  Future<Map<String, dynamic>> _createTrader(
    TradersCubit cubit,
    String name,
    String plate,
  ) async {
    try {
      final farm = await cubit.farmRepository.getActiveFarm();
      final farmId = farm?.id ?? '';
      if (farmId.isEmpty) return _bad('مفيش مزرعة مفعّلة');
      final now = DateTime.now();
      final trader = TraderEntity(
        id: newId(),
        farmId: farmId,
        name: name,
        vehicleNumber: plate,
        createdAt: now,
        updatedAt: now,
      );
      await cubit.traderRepository.addTrader(trader);
      await cubit.loadTraders(farmId, true);
      final message = plate.isEmpty
          ? 'التاجر $name اتضاف'
          : 'التاجر $name اتضاف برقم $plate';
      _confirm('✅ $message');
      return {
        'status': 'ok',
        'retryable': false,
        'trader': name,
        'plate': plate,
        'message': message,
      };
    } catch (error) {
      return {
        'status': 'error',
        'retryable': true,
        'message': 'مقدرتش أضيف التاجر: $error',
      };
    }
  }

  /// What the app did, on the card as well as in his ear.
  void _confirm(String text) {
    if (!mounted) return;
    setState(() {
      _heardIndex = null;
      _bubbles.add(_Bubble(false, text));
    });
  }

  Map<String, dynamic> _bad(String message) {
    return {'status': 'bad_value', 'retryable': false, 'message': message};
  }

  Map<String, dynamic> _notFound() => {
        'status': 'not_found',
        'retryable': false,
        'message': 'مفيش تاجر بالاسم ده',
      };

  double _remainingOf(
    TraderEntity trader,
    List<TraderTransactionEntity> transactions,
  ) {
    var remaining = 0.0;
    for (final tx in transactions) {
      if (tx.traderId != trader.id) continue;
      remaining += tx.totalAmount - tx.receivedAmount;
    }
    return remaining;
  }

  /// "لأحمد" has to find "احمد وليد": match on any word of the name.
  TraderEntity? _findTrader(List<TraderEntity> traders, String spoken) {
    final text = _normalize(spoken);
    if (text.isEmpty) return null;
    for (final trader in traders) {
      final name = _normalize(trader.name);
      if (name.isNotEmpty && text.contains(name)) return trader;
    }
    TraderEntity? best;
    var bestHits = 0;
    for (final trader in traders) {
      final tokens = _normalize(trader.name)
          .split(' ')
          .where((word) => word.length >= 3);
      var hits = 0;
      for (final token in tokens) {
        if (text.contains(token)) hits++;
      }
      if (hits > bestHits) {
        bestHits = hits;
        best = trader;
      }
    }
    return best;
  }

  String _normalize(String input) {
    var text = input.trim().toLowerCase();
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(arabicDigits[i], '$i');
    }
    return text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[\u064B-\u0652]'), '');
  }

  // --------------------------------------------------------------- ui

  @override
  Widget build(BuildContext context) {
    if (_key == null) {
      // The one-time key form stays on a plain surface: it is a form, not a
      // call.
      return Scaffold(
        appBar: AppBar(title: const Text('مساعد مزرعتي')),
        body: Column(
          children: [
            if (_error != null) _errorBar(context),
            Expanded(child: _keyForm(context)),
          ],
        ),
      );
    }
    return AssistantCallView(
      caption: _caption,
      level: _micLevel,
      heard: [for (final bubble in _bubbles) bubble.text],
      error: _error,
      onRetry: _retry,
      onKey: _forgetKey,
      onHangUp: _leave,
      diagnostics: _diagnostics(),
    );
  }

  /// One line of numbers from the last reply, so a stutter can be judged from
  /// the phone instead of guessed at.
  String? _diagnostics() {
    final stats = _engineStats;
    if (stats.isEmpty) return null;
    // Every number is counted in the engine where the thing it names happens:
    // frames read from the phone, frames the gate held, frames handed to the
    // socket, frames that took the turn back.
    return '${_audioFormat ?? 'pcm'} · chunks ${stats['chunks']} · '
        'gaps>40ms ${stats['gapsOver40']} (max ${stats['maxGapMs']}ms) · '
        'underruns ${stats['underruns']} · drops ${stats['drops']} · '
        'buf ${stats['bufferMs']}ms · lead ${stats['leadMs']}ms · '
        'mic ${stats['mic']} / held ${stats['held']} / up ${stats['sent']} / '
        'barge off / drain ${stats['tailMs']}ms · '
        'au ${_client?.audioMime ?? '-'} ${stats['aac']} · '
        'dry ${stats['dry']} · '
        'rec ${stats['rec']}/${stats['recording']} first ${stats['first']}ms '
        'rd ${stats['readErr']} ${stats['recErr']} · '
        'dev ${stats['devRate']}Hz · wav ${stats['wavRate']}/'
        '${stats['trackRate']} · file ${stats['file']} · '
        'mode ${stats['mode']} · '
        'lvl ${stats['lvl']}/${stats['thr']} · '
        'live ${_sessionReady ? 'up' : 'down'} · self $_selfTurns · '
        'tool ${_lastTool ?? '-'} · '
        'heard ${_client?.framesSeen ?? 0}f/${_client?.utts ?? 0}u · '
        'lvl ${_client?.lastPeak ?? 0}/${_client?.lastThr ?? 0} · '
        'note ${_client?.lastNote ?? '-'} ${_client?.lastBody ?? ''} · '
        'tts ${_client?.ttsMode ?? '-'} ${_client?.ttsMs ?? 0}ms · '
        'ask ${_client?.ask1Ms ?? 0}/${_client?.ask2Ms ?? 0}ms · '
        'up ${_client?.up1Kb ?? 0}/${_client?.up2Kb ?? 0}KB · '
        'r ${_client?.roundsUsed ?? 0} · '
        'brain ${_client?.brain ?? '-'} · turn ${_client?.lastTurnMs ?? 0}ms · '
        'say ${_client?.lastSay ?? 0} · pcm ${_client?.lastAudioBytes ?? 0} · '
        'rate ${_client?.ttsRate ?? 0} · ref ${_client?.lastRefusal ?? 0} · '
        'net ${_client?.lookupFailures ?? 0}'
        '/${_client?.netDrops ?? 0} · recon $_reconnects';
  }

  Widget _errorBar(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onErrorContainer),
            ),
          ),
          TextButton(
            onPressed: _retry,
            child: const Text('جرب تاني'),
          ),
          if (_key != null)
            TextButton(
              onPressed: _forgetKey,
              child: const Text('المفتاح'),
            ),
        ],
      ),
    );
  }

  Widget _keyForm(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 8),
        Text('مساعد مزرعتي بالصوت', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'عشان يتكلم معاك، التطبيق محتاج مفتاح Gemini بتاعك. بتعمله مجانًا من '
          'aistudio.google.com، مفيش كارت ولا اشتراك، وتلصقه هنا مرة واحدة '
          'ويفضل محفوظ على تليفونك.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _keyController,
          obscureText: true,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'مفتاح Gemini',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _testingKey ? null : _testAndSaveKey,
          child: Text(_testingKey ? 'بختبر المفتاح…' : 'اختبر واحفظ'),
        ),
        const SizedBox(height: 12),
        Text(
          'المفتاح بيتحفظ على التليفون بس، مش جوه التطبيق.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Future<void> _retry() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _caption = '';
    });
    _reconnects = 0;
    _stopSpeaking();
    await _client?.close();
    _client = null;
    await _open();
  }

  /// The red button ends the conversation: the socket, the speaker and the
  /// microphone all go, then the sheet closes. It never leaves a session
  /// running behind a closed screen.
  Future<void> _leave() async {
    _leaving = true;
    _reconnect?.cancel();
    _muteSafety?.cancel();
    _keepAlive?.cancel();
    _stall?.cancel();
    _connectWatch?.cancel();
    _levelTimer?.cancel();
    _levelTimer = null;
    _muted = false;
    await _tts.stop();
    _voiceSub?.cancel();
    _voiceSub = null;
    await _voice.stop();
    await _client?.close();
    _client = null;
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _forgetKey() async {
    await AssistantKeyStore.clear();
    if (!mounted) return;
    setState(() {
      _key = null;
      _caption = '';
      _bubbles.clear();
    });
    await _leave();
  }
}

/// The call itself: a title, the state as a word, the assistant circle, a
/// meter that moves with his voice, his own words, and one red button that
/// ends it. It holds no state, so the tests render exactly what ships.
class AssistantCallView extends StatelessWidget {
  const AssistantCallView({
    super.key,
    required this.caption,
    required this.level,
    required this.heard,
    required this.onHangUp,
    this.error,
    this.onRetry,
    this.onKey,
    this.diagnostics,
  });

  static const Color navy = Color(0xFF0E2233);
  static const Color green = Color(0xFF27A277);
  static const Color hangUp = Color(0xFFD64545);

  final String caption;
  final ValueListenable<double> level;
  final List<String> heard;
  final VoidCallback onHangUp;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onKey;
  final String? diagnostics;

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
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                caption,
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
              if (error != null) _errorCard(),
              const Spacer(),
              _micCircle(),
              const SizedBox(height: 26),
              _wave(),
              const Spacer(),
              _heard(),
              const SizedBox(height: 26),
              _hangUpButton(),
              if (diagnostics != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text(
                    diagnostics!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ),
              const SizedBox(height: 26),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: hangUp.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error ?? '',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              TextButton(
                onPressed: onRetry,
                child: const Text('جرب تاني'),
              ),
              if (onKey != null)
                TextButton(
                  onPressed: onKey,
                  child: const Text('المفتاح'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _micCircle() {
    return Container(
      width: 170,
      height: 170,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.07),
        border: Border.all(
          color: green.withValues(alpha: 0.7),
          width: 2,
        ),
      ),
      child: const Icon(Icons.mic_rounded, color: Colors.white, size: 64),
    );
  }

  /// The level meter: it moves with his voice, so a deaf microphone shows.
  Widget _wave() {
    return ValueListenableBuilder<double>(
      valueListenable: level,
      builder: (context, value, _) {
        final heights = <double>[
          10 + 8 * value,
          22 + 18 * value,
          34 + 26 * value,
          18 + 14 * value,
          8 + 8 * value,
        ];
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final height in heights)
              Container(
                width: 5,
                height: height,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _heard() {
    if (heard.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          'اتكلم براحتك… اسألني عن أي تاجر، أو قولي ضيف وزن أو تحصيل.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 15, height: 1.6),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 190),
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 26),
        itemCount: heard.length,
        itemBuilder: (context, index) {
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              heard[index],
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                height: 1.6,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hangUpButton() {
    return Semantics(
      button: true,
      label: 'إنهاء المحادثة',
      child: GestureDetector(
        onTap: onHangUp,
        child: Container(
          width: 62,
          height: 62,
          decoration: const BoxDecoration(
            color: hangUp,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.call_end_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }
}
