import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../core/routes/app_routes.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';
import '../../../shared/widgets/app_custom_app_bar.dart';
import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../../voice/presentation/shell_tabs.dart';
import '../data/assistant_key_store.dart';
import '../data/gemini_live_client.dart';

/// The conversation sheet: he talks, the model answers out loud, and every
/// number it says came from the app.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _Bubble {
  final bool fromUser;
  final String text;
  const _Bubble(this.fromUser, this.text);
}

class _AssistantScreenState extends State<AssistantScreen> {
  final TextEditingController _keyController = TextEditingController();
  // Built on first use: the plugin touches the platform, and the screen must
  // draw (and the tests must run) before any microphone exists.
  AudioRecorder? _recorder;
  final List<_Bubble> _bubbles = [];

  GeminiLiveClient? _client;
  StreamSubscription<Uint8List>? _micSub;
  String? _key;
  String _status = 'بحمّل…';
  String? _error;
  bool _testingKey = false;
  bool _speaking = false;
  bool _ttsReady = false;
  final FlutterTts _tts = FlutterTts();
  // The model answers with its own voice: 24 kHz PCM chunks that are collected
  // for one turn and played back as a WAV file.
  final AudioPlayer _player = AudioPlayer();
  final BytesBuilder _audio = BytesBuilder(copy: false);
  StreamSubscription<void>? _played;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _played = _player.onPlayerComplete.listen((_) {
      _muted = false;
      if (!mounted) return;
      setState(() {
        _speaking = false;
        _status = 'بتكلم…';
      });
    });
    _boot();
  }

  @override
  void dispose() {
    _micSub?.cancel();
    _recorder?.dispose();
    _client?.close();
    _tts.stop();
    _played?.cancel();
    _player.dispose();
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
        _status = 'محتاج مفتاح Gemini مرة واحدة';
      });
      return;
    }
    setState(() => _key = key);
    await _startSession();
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
        _status = 'المفتاح شغال';
      });
      if (hasLive) await _startSession();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingKey = false;
        _error = 'مش قادر أوصل لجوجل. اتأكد من النت.';
      });
    }
  }

  // -------------------------------------------------------- the session

  Future<void> _startSession() async {
    final key = _key;
    if (key == null) return;
    await _prepareVoice();
    final client = GeminiLiveClient(
      apiKey: key,
      onAudio: (bytes) => _audio.add(bytes),
      onHeard: (text) => _addBubble(_Bubble(true, text)),
      onReply: _answer,
      onTool: _runTool,
      onState: _onLiveState,
    );
    _client = client;
    await client.connect();
    await _startMic();
  }

  /// The answer is the model's own voice. The phone's Arabic voice is only a
  /// fallback for a reply that came back as text with no audio at all.
  Future<void> _answer(String text) async {
    final pcm = _audio.takeBytes();
    if (pcm.isNotEmpty) {
      await _play(pcm);
      return;
    }
    if (text.isNotEmpty) {
      await _speak(text);
      return;
    }
    if (!mounted) return;
    setState(() {
      _status = 'مفيش رد';
      _error = 'الموديل مردش بصوت. جرب تقول تاني.';
    });
  }

  Future<void> _play(Uint8List pcm24k) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/mazra3ty_reply.wav');
      await file.writeAsBytes(_wav(pcm24k), flush: true);
      _muted = true;
      if (mounted) {
        setState(() {
          _speaking = true;
          _status = 'بيرد…';
          _error = null;
        });
      }
      await _player.stop();
      await _player.play(DeviceFileSource(file.path));
    } catch (_) {
      _muted = false;
      if (!mounted) return;
      setState(() {
        _speaking = false;
        _status = 'بتكلم…';
        _error = 'مش قادر أشغل صوت الرد. جرب تاني.';
      });
    }
  }

  /// A 44-byte WAV header in front of the raw 24 kHz mono 16-bit PCM.
  Uint8List _wav(Uint8List pcm, {int sampleRate = 24000, int channels = 1}) {
    const bits = 16;
    final byteRate = sampleRate * channels * bits ~/ 8;
    final out = BytesBuilder(copy: false);
    final header = ByteData(44);
    void ascii(int at, String text) {
      for (var i = 0; i < text.length; i++) {
        header.setUint8(at + i, text.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, channels * bits ~/ 8, Endian.little);
    header.setUint16(34, bits, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);
    out.add(header.buffer.asUint8List());
    out.add(pcm);
    return out.takeBytes();
  }

  /// The reply is spoken by the phone's own Arabic voice.
  Future<void> _prepareVoice() async {
    if (_ttsReady) return;
    try {
      await _tts.setLanguage('ar-EG');
      await _tts.setSpeechRate(0.5);
      await _tts.awaitSpeakCompletion(true);
      _tts.setCompletionHandler(() {
        _muted = false;
        if (mounted) setState(() => _speaking = false);
      });
      _tts.setErrorHandler((_) {
        _muted = false;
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
      if (mounted) setState(() => _speaking = true);
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      _muted = false;
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _startMic() async {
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
        ),
      );
      _micSub = stream.listen((chunk) {
        // The speaker is playing the model's own voice: sending that back
        // makes it answer itself.
        if (_muted) return;
        _client?.sendAudio(chunk);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'مش قادر أفتح المايك.');
    }
  }

  void _onLiveState(LiveState state, String? note) {
    if (!mounted) return;
    switch (state) {
      case LiveState.connecting:
        setState(() => _status = 'بفتح الجلسة…');
      case LiveState.ready:
        setState(() {
          _status = 'بتكلم…';
          _error = null;
        });
      case LiveState.closed:
        setState(() {
          _status = 'الجلسة قفلت';
          _error = note ?? 'الجلسة قفلت من غير سبب واضح. جرب تاني.';
        });
      case LiveState.failed:
        setState(() {
          _status = 'مش شغال';
          _error = note ?? 'حصلت مشكلة في الاتصال.';
        });
      case LiveState.idle:
        break;
    }
  }

  void _addBubble(_Bubble bubble) {
    if (!mounted) return;
    setState(() => _bubbles.add(bubble));
  }

  // ----------------------------------------------------------- the tools

  Future<Map<String, dynamic>> _runTool(
    String name,
    Map<String, dynamic> args,
  ) async {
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
    return Scaffold(
      appBar: const AppCustomAppBar(title: 'مساعد مزرعتي'),
      body: Column(
        children: [
          _statusBar(context),
          if (_error != null) _errorBar(context),
          Expanded(
            child: _key == null ? _keyForm(context) : _conversation(context),
          ),
          if (_key != null) _footer(context),
        ],
      ),
    );
  }

  Widget _statusBar(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: theme.colorScheme.primary.withValues(alpha: 0.08),
      child: Row(
        children: [
          Icon(
            _speaking ? Icons.graphic_eq_rounded : Icons.mic_rounded,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _status,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.primary),
            ),
          ),
          if (_key != null && _error == null)
            TextButton(
              onPressed: _forgetKey,
              child: const Text('تغيير المفتاح'),
            ),
        ],
      ),
    );
  }

  Widget _errorBar(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: theme.colorScheme.errorContainer,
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

  Widget _conversation(BuildContext context) {
    final theme = Theme.of(context);
    if (_bubbles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'اتكلم براحتك… اسألني عن أي تاجر، أو قولي ضيف وزن أو تحصيل.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _bubbles.length,
      itemBuilder: (context, index) {
        final bubble = _bubbles[index];
        return Align(
          alignment:
              bubble.fromUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: const BoxConstraints(maxWidth: 300),
            decoration: BoxDecoration(
              color: bubble.fromUser
                  ? theme.colorScheme.primary.withValues(alpha: 0.12)
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(bubble.text, style: theme.textTheme.bodyMedium),
          ),
        );
      },
    );
  }

  Widget _footer(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _closeSession,
                icon: const Icon(Icons.stop_rounded),
                label: const Text('إنهاء'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _status = 'بحمّل…';
    });
    _audio.clear();
    _muted = false;
    await _player.stop();
    await _micSub?.cancel();
    _micSub = null;
    await _client?.close();
    await _startSession();
  }

  Future<void> _closeSession() async {
    await _tts.stop();
    _muted = false;
    await _player.stop();
    await _micSub?.cancel();
    _micSub = null;
    await _client?.close();
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _forgetKey() async {
    await _closeSession();
    await AssistantKeyStore.clear();
    if (!mounted) return;
    setState(() {
      _key = null;
      _status = 'محتاج مفتاح Gemini مرة واحدة';
      _bubbles.clear();
    });
  }
}
