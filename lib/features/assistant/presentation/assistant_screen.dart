import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

import '../../../core/routes/app_routes.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';
import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../../voice/presentation/shell_tabs.dart';
import '../data/assistant_key_store.dart';
import '../data/gemini_live_client.dart';
import '../data/pcm_player.dart';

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
  AudioRecorder? _recorder;
  final List<_Bubble> _bubbles = [];
  int? _heardIndex;
  final ValueNotifier<double> _micLevel = ValueNotifier<double>(0);
  final FlutterTts _tts = FlutterTts();
  final PcmPlayer _player = PcmPlayer();

  GeminiLiveClient? _client;
  StreamSubscription<Uint8List>? _micSub;
  Timer? _levelTimer;
  Timer? _muteSafety;
  Timer? _reconnect;
  Timer? _keepAlive;
  Timer? _stall;
  Timer? _micRestart;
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
  int _bargeHits = 0;
  int _micSeen = 0;
  // Frames kept from the model while it was talking, and frames kept after it
  // finished while the speaker was still sounding. Counted apart, because a
  // single "held" number would claim both.
  int _micHeld = 0;
  int _micHeldTail = 0;
  int _micSent = 0;
  // Frames that went upstream while a reply was playing. This must stay 0
  // unless he cuts in, and it is the number that proves the mute.
  int _micSentWhileSpeaking = 0;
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
  // While the reply plays the model gets nothing at all. Barge-in is decided
  // here, from the microphone, against the echo the speaker itself produces.
  double _echoPeak = 0;
  bool _calibrating = false;
  DateTime? _playbackAt;
  DateTime? _tailGuardUntil;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player.onFinished = _onAudioFinished;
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
    _micRestart?.cancel();
    _levelTimer?.cancel();
    _micSub?.cancel();
    _recorder?.dispose();
    _client?.close();
    _tts.stop();
    _player.stop();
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
    await _startMic();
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
  }

  Future<void> _startMic() async {
    if (_micSub != null) return;
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission()) {
        if (!mounted) return;
        setState(() => _error = 'المايك مقفول. افتح إذن المايك للتطبيق.');
        return;
      }
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          // Take the speaker's own voice out of the microphone: that is what
          // makes talking over the reply work without the model hearing itself.
          echoCancel: true,
          noiseSuppress: true,
          autoGain: false,
          // The speech-recognition source: still tuned for a voice, but it
          // does not switch the phone onto the voice-call path, which is what
          // made the reply sound chopped while the microphone was open.
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition,
          ),
        ),
      );
      _micSub = stream.listen((chunk) {
        _micSeen++;
        // A voice note playing in another app is not him talking to the
        // assistant: while the sheet is not in front, nothing goes upstream.
        if (!_appActive) {
          _micHeldTail++;
          return;
        }
        final level = _rms(chunk);
        if (level > _micLevel.value) _micLevel.value = level;
        if (_speaking) {
          // Answering its own voice is worse than missing a barge-in, so while
          // the reply plays the model receives nothing at all. The decision to
          // stop the reply is taken here, on the phone.
          final startedAt = _playbackAt;
          final elapsed = startedAt == null
              ? 0
              : DateTime.now().difference(startedAt).inMilliseconds;
          _micHeld++;
          if (_calibrating) {
            if (level > _echoPeak) _echoPeak = level;
            if (elapsed > 500) _calibrating = false;
            return;
          }
          // If the echo alone is already as loud as a voice, no threshold can
          // tell them apart: stay quiet rather than answer ourselves.
          final reliable = _echoPeak < 0.8;
          final floor = math.max(_echoPeak * 1.6, 0.45);
          if (reliable && level > floor) {
            _bargeHits++;
            if (_bargeHits >= 4) {
              _bargeHits = 0;
              if (_speaking) _micSentWhileSpeaking++;
              _stopSpeaking();
              _client?.inputMuted = false;
              // He took the turn: the tail guard from the reply he cut off
              // must not swallow what he is saying now.
              _tailGuardUntil = null;
              _micSent++;
              _client?.sendAudio(chunk);
            }
          } else {
            _bargeHits = 0;
          }
          return;
        }
        // The speaker keeps sounding for a moment after the last chunk; do not
        // let that tail reach the model either.
        final guard = _tailGuardUntil;
        if (guard != null && DateTime.now().isBefore(guard)) {
          _micHeldTail++;
          return;
        }
        _bargeHits = 0;
        if (_muted) {
          _micHeldTail++;
          return;
        }
        _micSent++;
        _client?.sendAudio(chunk);
      }, onError: (_) => _micDied(), onDone: _micDied);
      _levelTimer ??= Timer.periodic(const Duration(milliseconds: 120), (_) {
        final next = _micLevel.value * 0.65;
        _micLevel.value = next < 0.01 ? 0 : next;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'مش قادر أفتح المايك.');
    }
  }

  /// The phone can take the microphone away at any moment: a call arrives,
  /// another app grabs it, the OS reclaims it. Losing his words is not an
  /// option, so the stream is reopened and the card says why for a moment.
  void _micDied() {
    if (_leaving || !mounted) return;
    _micSub?.cancel();
    _micSub = null;
    setState(() => _caption = 'المايك وقف، برجعه…');
    _micRestart?.cancel();
    _micRestart = Timer(const Duration(milliseconds: 700), () async {
      if (_leaving || !mounted) return;
      await _startMic();
      if (!mounted) return;
      setState(() {
        _caption = _speaking ? 'بتتكلم…' : (_micSub == null ? '' : 'بتسمعك…');
      });
    });
  }

  double _rms(Uint8List pcm) {
    if (pcm.length < 4) return 0;
    final data = ByteData.sublistView(pcm);
    final samples = pcm.length ~/ 2;
    final step = samples > 480 ? samples ~/ 480 : 1;
    var sum = 0.0;
    var count = 0;
    for (var i = 0; i < samples; i += step) {
      final value = data.getInt16(i * 2, Endian.little) / 32768.0;
      sum += value * value;
      count++;
    }
    if (count == 0) return 0;
    final rms = math.sqrt(sum / count);
    return (rms * 6).clamp(0.0, 1.0);
  }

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
      // The client refuses microphone frames while this is set, so no path in
      // this screen can leak the speaker back into the session.
      _client?.inputMuted = true;
      // The first half second of the reply is the speaker's own echo: it sets
      // the floor that his voice has to clear to take the turn.
      _heardIndex = null;
      _echoPeak = 0;
      _calibrating = true;
      _playbackAt = DateTime.now();
      _tailGuardUntil = null;
      // Silence upstream keeps the mobile network's flow alive while the
      // model's own voice plays. The model hears nothing: it is digital
      // silence, and the hard mute still decides what it may hear.
      _keepAlive?.cancel();
      _keepAlive = Timer.periodic(const Duration(milliseconds: 1000), (_) {
        if (!_speaking) return;
        _client?.sendKeepAlive();
      });
      if (mounted) {
        setState(() {
          _speaking = true;
          _caption = 'بتتكلم…';
          _error = null;
        });
      }
    }
    _player.write(chunk);
    // Backstop that follows the audio: it only fires when the player has been
    // silent for 45 s, so a long reply is never cut for being long, and a stuck
    // player still cannot leave the microphone shut.
    _muteSafety?.cancel();
    _muteSafety = Timer(const Duration(seconds: 45), _stopSpeaking);
    _stall?.cancel();
    _stall = Timer(const Duration(seconds: 2), () {
      // Once the turn is complete no more audio is coming: the phone is only
      // playing out what it already holds, which is not a slow network.
      if (!mounted || !_speaking || !_audioStarted) return;
      setState(() => _caption = 'النت بطيء…');
    });
  }

  Future<void> _answer(String text) async {
    _turnComplete = true;
    _heardIndex = null;
    final hadAudio = _audioStarted;
    _audioStarted = false;
    if (hadAudio) {
      // Everything already queued plays out, then _onAudioFinished unmutes.
      await _player.end();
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
    _player.stop();
    _onAudioFinished();
  }

  void _onAudioFinished([Map<String, dynamic>? stats]) {
    // Anything else that claims the reply is over while the model has not
    // finished its turn keeps the microphone shut and waits for the real end.
    // A player that reports a failure (no stats) is not going to deliver that
    // end, so the reply is closed here rather than leaving him unheard.
    if (_speaking && !_turnComplete) {
      if (stats == null) {
        _stopSpeaking();
      }
      return;
    }
    if (stats != null && mounted) {
      setState(() => _audioStats = stats);
    }
    _calibrating = false;
    _echoPeak = 0;
    _playbackAt = null;
    _keepAlive?.cancel();
    _keepAlive = null;
    _stall?.cancel();
    _stall = null;
    _tailGuardUntil = DateTime.now().add(const Duration(milliseconds: 500));
    _framesSentAtDrain = _framesSentNow;
    _client?.inputMuted = false;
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

  Future<Map<String, dynamic>> _runTool(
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
        final kg = (args['weight_kg'] as num?)?.toDouble();
        if (kg == null || kg <= 0) {
          return {
            'status': 'bad_value',
            'retryable': false,
            'message': 'الوزن لازم يكون رقم أكبر من صفر',
          };
        }
        Navigator.pushNamed(
          context,
          AppRoutes.traderAccounts,
          arguments: {
            'trader': trader,
            'isExistingTraderNewTransaction': true,
            'initialWeightKg': kg,
          },
        );
        return {
          'status': 'ok',
          'retryable': false,
          'opened': trader.name,
          'weight_kg': kg,
          'note': 'الشاشة مفتوحة والوزن متكتب، محتاج يدوس حفظ',
        };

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
    final stats = _audioStats;
    if (stats == null) return null;
    // Each number here is counted where the thing it names happens: the
    // microphone frames at the read, the held ones at the gate that held them,
    // and the sent ones inside the client, on the wire.
    final micSeen = _micSeen;
    final micSent = _framesSentNow;
    final micMuted = _client?.framesMuted ?? 0;
    return '${_audioFormat ?? 'pcm'} · chunks ${stats['chunks']} · '
        'gaps>40ms ${stats['gapsOver40']} (max ${stats['maxGapMs']}ms) · '
        'underruns ${stats['underruns']} · drops ${stats['drops']} · '
        'buf ${stats['bufferMs']}ms · lead ${stats['leadMs'] ?? '?'}ms · '
        'mic $micSeen / held $_micHeld / tail $_micHeldTail / up $micSent / '
        'muted $micMuted / upw $_micSentWhileSpeaking / '
        'drain ${stats['tailMs'] ?? 0}ms · '
        'dev ${stats['devRate'] ?? '?'}Hz · mode ${stats['mode'] ?? '?'} · '
        'self $_selfTurns · net ${_client?.lookupFailures ?? 0}'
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
    _bargeHits = 0;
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
    _micRestart?.cancel();
    _connectWatch?.cancel();
    _levelTimer?.cancel();
    _levelTimer = null;
    _muted = false;
    await _tts.stop();
    await _player.stop();
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {
      // The recorder may already be gone; nothing to stop.
    }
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
