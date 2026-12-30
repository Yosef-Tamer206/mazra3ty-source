import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/assistant_tools.dart';

enum LiveState { idle, connecting, ready, closed, failed }

/// The little bit of a socket the client used to need. Nothing opens a socket
/// any more; the types stay so the protocol tests still compile.
abstract class LiveSocket {
  Stream<dynamic> get stream;
  void send(String text);
  Future<void> close();
  int? get closeCode;
  String? get closeReason;
}

class WebSocketLiveSocket implements LiveSocket {
  WebSocketLiveSocket(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<dynamic> get stream => _channel.stream;

  @override
  void send(String text) => _channel.sink.add(text);

  @override
  Future<void> close() async {
    await _channel.sink.close();
  }

  @override
  int? get closeCode => _channel.closeCode;

  @override
  String? get closeReason => _channel.closeReason;
}

/// The conversation, without a live stream.
///
/// The microphone belongs to the native engine. This class waits for the end
/// of what he said, uploads that one piece of audio with a plain request, and
/// gets the answer back as text. The voice is made afterwards, as one complete
/// file, and only then handed to the engine to play. Nothing is streamed down,
/// so a thin line can make the answer late but it cannot make it stutter.
class GeminiLiveClient {
  GeminiLiveClient({
    required this.apiKey,
    required this.onAudio,
    required this.onHeard,
    required this.onReply,
    required this.onTool,
    required this.onState,
    this.onInterrupted,
    this.onAudioFormat,
    this.takeAudio,
    this.model = 'gemini-helium',
    this.socketFactory,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const String _host =
      'https://generativelanguage.googleapis.com/v1beta';

  /// Fast, multimodal and able to hear the uploaded audio directly.
  /// Ordered by what this key can actually reach, measured against the real
  /// API: the flash-lite models answer on the free tier where the bigger ones
  /// come back 429 with a twelve-hour retry.
  static const List<String> _brains = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-3.6-flash',
  ];

  /// The voice models, best first. Both answer a plain request with one whole
  /// file instead of a stream.
  static const List<String> _voices = [
    'gemini-3.8-flash-tts',
    'gemini-3.8-flash-lite-tts',
  ];

  /// Warm and clear, and it speaks Arabic.
  static const String _voiceName = 'Kore';

  /// 20 ms frames, at least 240 ms of speech before it counts as a sentence,
  /// and 640 ms of quiet to close it.
  static const int _frameMs = 20;
  static const int _minSpeechMs = 240;
  static const int _closeAfterMs = 640;

  final String apiKey;
  final String model;
  final void Function(Uint8List pcm24k) onAudio;
  final void Function(String text) onHeard;
  final void Function(String text) onReply;
  final Future<Map<String, dynamic>> Function(
    String name,
    Map<String, dynamic> args,
  ) onTool;
  final void Function(LiveState state, String? note) onState;
  /// The compressed utterance the engine kept, if it managed to encode it.
  final Future<Uint8List?> Function()? takeAudio;

  /// Kept for the screen: with nothing streaming, the reply is stopped by the
  /// engine's own barge-in, never by the server.
  final void Function()? onInterrupted;

  /// The mime type of the audio that came back, so the line can prove what is
  /// being played instead of assuming it.
  final void Function(String mimeType)? onAudioFormat;

  final LiveSocket Function(Uri uri)? socketFactory;

  /// The network underneath, so the whole path can be exercised against a
  /// fake in a test instead of only on a phone.
  final http.Client _http;

  /// While this is true nothing from the microphone is kept, no matter who
  /// calls sendAudio.
  bool inputMuted = false;

  /// Frames kept for an answer, and frames thrown away while the microphone
  /// was shut or an answer was already on its way.
  int framesSent = 0;
  int framesMuted = 0;

  /// Where he is right now, appended to the instruction on every request.
  String extraContext = '';

  int lookupFailures = 0;
  int netDrops = 0;

  /// Set by the screen when a turn cannot be an answer to anything he said.
  bool suppressTurn = false;

  // Everything below is shown on the phone's own line.
  String ttsMode = '-';
  String brain = '-';
  int lastTurnMs = 0;
  int ttsMs = 0;
  /// The turn, in parts: the first brain round (which carries the recording),
  /// any later round, and how much audio went up in each.
  int ask1Ms = 0;
  int ask2Ms = 0;
  int up1Kb = 0;
  int up2Kb = 0;
  int roundsUsed = 0;
  /// How the utterance went up this turn: 'aac', 'wav', or 'wav' after Google
  /// refused the container.
  String audioMime = '-';
  int lastSay = 0;
  int lastAudioBytes = 0;
  int turns = 0;
  int lastRefusal = 0;
  int ttsRate = 0;
  /// The rate the reply must be played at. Zero means it was not usable, and
  /// the phone's own voice reads that sentence instead of a wrong-speed one.
  int playRate = 24000;
  int framesSeen = 0;
  int utts = 0;
  int lastThr = 0;
  int lastPeak = 0;
  String lastNote = '-';
  String lastBody = '';
  String lastError = '';
  /// What a refusal said about waiting: seconds until it clears, and whether
  /// it named a daily allowance that a retry cannot fix.
  int retrySeconds = 0;
  bool dailyLimit = false;
  /// Every refusal this session, model and code to the words Google used, so
  /// one screenshot names what was refused and why.
  final Map<String, String> refusals = <String, String>{};

  final BytesBuilder _utter = BytesBuilder(copy: true);
  final List<Map<String, dynamic>> _history = <Map<String, dynamic>>[];
  int _speechMs = 0;
  int _quietMs = 0;
  double _floor = 0.0015;
  double _peak = 0;
  double _bufferPeak = 0;
  bool _busy = false;
  bool _disposed = false;
  bool _ready = false;
  int _gen = 0;
  int _status = 0;
  bool _retryable = false;

  bool get isOpen => _ready && !_disposed;

  /// The reply format: he hears one field, he reads the other.
  static const String _replyFormat = '''
طريقة الرد:
إنت مش بتتكلم على طول. اللي بيتقال له بصوت هو حقل say بس.
كل رد ليك يكون JSON صحيح لوحده، من غير أي كلام قبله أو بعده، بالشكل ده:
{"heard": "كلامه زي ما سمعته", "say": "الرد اللي هيتقال له بصوت"}
- heard: اللي هو قاله بالحرف، عربي مصري. لو مفيش كلام مفهوم سيبه فاضي.
- say: ردك المختصر اللي هيتقرأ عليه بصوت عالي. جملة أو جملتين، عربي مصري بسيط، من غير رموز ولا إيموجي.
- لو محتاج أداة: نادي الأداة، وابعت معاها في نفس الرد جزء نص فيه JSON كمان، فيه heard (اللي هو قاله بالحرف) وsay لو الأداة نجحت. الـJSON ده هو اللي بيخلي الرد يطلع بسرعة، فمتنسهوش.
مثال رد فيه أداة:
{"heard": "ضيف عشرة كيلو لأحمد", "say": "تمام"}

- كل أداة بتناديها، لازم معاها جزء النص اللي فيه heard.''';

  String _instruction() {
    final buffer = StringBuffer(AssistantTools.systemInstruction)
      ..writeln()
      ..writeln(_replyFormat);
    if (extraContext.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(extraContext);
    }
    return buffer.toString();
  }

  /// There is nothing to open: the microphone and the speaker belong to the
  /// engine, and the first request is the first thing that needs the network.
  Future<void> connect({bool minimal = false}) async {
    _disposed = false;
    _ready = false;
    framesSent = 0;
    framesMuted = 0;
    _speechMs = 0;
    _quietMs = 0;
    _floor = 0.0015;
    _peak = 0;
    _bufferPeak = 0;
    _utter.clear();
    onState(LiveState.connecting, null);
    _ready = true;
    onState(LiveState.ready, null);
  }

  /// A frame from the microphone, 16 kHz mono 16-bit, 20 ms long.
  void sendAudio(Uint8List pcm16k) {
    if (_disposed) return;
    if (inputMuted || _busy) {
      framesMuted++;
      return;
    }
    framesSent++;
    framesSeen++;
    _utter.add(pcm16k);
    final level = _rms(pcm16k);
    // The floor follows the quiet of the room at once and its noise slowly,
    // so his voice stands out on a farm and not only in a quiet room. The
    // threshold also follows the loudest thing heard this session, because a
    // quiet phone never reaches a fixed number that was picked for a loud one.
    if (level < _floor) {
      _floor = level;
    } else {
      _floor = _floor + (level - _floor) * 0.02;
    }
    _peak = math.max(level, _peak * 0.998);
    _bufferPeak = math.max(_bufferPeak, level);
    final threshold = math.max(_floor * 2.5, _peak * 0.22);
    lastThr = (threshold * 1000).round();
    lastPeak = (_peak * 1000).round();
    final talking = level > threshold && threshold > 0.0008;
    if (talking) {
      _speechMs += _frameMs;
      _quietMs = 0;
    } else if (_speechMs > 0) {
      _quietMs += _frameMs;
    }
    if (_speechMs >= _minSpeechMs && _quietMs >= _closeAfterMs) {
      _flush();
    } else if (_utter.length > 16000 * 2 * 6) {
      // Six seconds without a pause. Anything real in there goes up even if
      // no sentence boundary was ever found; a room full of nothing is
      // dropped instead of being sent to the model as a question.
      if (_bufferPeak > 0.0015) {
        _flush();
      } else {
        _utter.clear();
        _bufferPeak = 0;
      }
    }
  }

  void _flush() {
    final bytes = _utter.takeBytes();
    final speech = _speechMs;
    final loud = _bufferPeak;
    _speechMs = 0;
    _quietMs = 0;
    _bufferPeak = 0;
    // A detector that never found a sentence boundary still must not swallow
    // what he said: seconds of real sound go up anyway.
    final stuck = bytes.length > 16000 * 2 * 4 && loud > 0.0015;
    if ((speech < _minSpeechMs && !stuck) || bytes.isEmpty) {
      // A room with no sentence in it: the compressed copy goes with it.
      unawaited(_dropCompressed());
      return;
    }
    utts++;
    unawaited(_turn(Uint8List.fromList(bytes)));
  }

  Future<void> _dropCompressed() async {
    try {
      await takeAudio?.call();
    } catch (_) {
      // Nothing to drop.
    }
  }

  /// Nothing is streamed up any more, so nothing keeps the line warm.
  void sendKeepAlive() {}

  void endAudio() {}

  Future<void> _turn(Uint8List audio) async {
    Uint8List? compressed;
    try {
      compressed = await takeAudio?.call();
    } catch (_) {
      compressed = null;
    }
    _busy = true;
    final gen = ++_gen;
    ask1Ms = 0;
    ask2Ms = 0;
    up1Kb = 0;
    up2Kb = 0;
    roundsUsed = 0;
    final watch = Stopwatch()..start();
    // Something is happening: the card says so instead of looking deaf.
    onState(LiveState.connecting, null);
    try {
      final raw = await _askAudio(compressed, _wav(audio));
      if (_disposed || gen != _gen) return;
      if (suppressTurn) {
        suppressTurn = false;
        return;
      }
      if (raw == null) {
        // A refusal is not his line: name it so it shows on the line instead
        // of being guessed at.
        final busy = lastRefusal == 429 || lastRefusal >= 500;
        final spent = dailyLimit;
        final hours = retrySeconds > 0 ? (retrySeconds / 3600).ceil() : 0;
        lastNote = spent
            ? 'ref $lastRefusal day ${hours}h'
            : lastRefusal == 0
                ? 'net'
                : 'ref $lastRefusal';
        onState(
          LiveState.failed,
          lastRefusal == 0
              ? 'النت فصل، جرب تاني.'
              : spent
                  ? 'الحد اليومي خلص. هيرجع بعد $hours ساعة.'
                  : busy
                      ? 'جوجل مشغولة دلوقتي. جرب تاني.'
                      : 'جوجل رفضت الطلب ($lastRefusal). جرب تاني.',
        );
        // Silence is the worst answer there is: the phone says it out loud,
        // and it says which of the three it was. A limit that needs hours is
        // not "try again": saying so is what stops him retrying all night.
        onReply(
          lastRefusal == 0
              ? 'مش قادر أوصل دلوقتي. جرب تاني.'
              : spent
                  ? 'الحد اليومي خلص، جرّب بعد كام ساعة.'
                  : busy
                      ? 'جوجل مشغولة دلوقتي، بحاول تاني.'
                      : 'مش قادر أوصل دلوقتي. جرب تاني.',
        );
        return;
      }
      final parsed = _parse(raw);
      final heard = parsed.$1;
      final say = parsed.$2;
      if (heard.isNotEmpty) onHeard(heard);
      if (say.isEmpty) {
        lastNote = 'empty';
        onReply('مش سامعك، قول تاني.');
        return;
      }
      lastSay = say.length;
      turns++;
      lastNote = 'ok';
      final pcm = await _say(say);
      if (_disposed || gen != _gen) return;
      lastTurnMs = watch.elapsedMilliseconds;
      if (pcm != null && pcm.isNotEmpty) {
        lastAudioBytes = pcm.length;
        onAudio(pcm);
      }
      onReply(say);
      if (heard.isNotEmpty) {
        _history.add({
          'role': 'user',
          'parts': [
            {'text': heard},
          ],
        });
        _history.add({
          'role': 'model',
          'parts': [
            {'text': say},
          ],
        });
        if (_history.length > 16) {
          _history.removeRange(0, _history.length - 16);
        }
      }
    } catch (error) {
      netDrops++;
      final text = error.toString();
      lastError = text.length > 140 ? text.substring(0, 140) : text;
      if (!_disposed) onState(LiveState.failed, 'النت فصل، جرب تاني.');
    } finally {
      if (gen == _gen) _busy = false;
      watch.stop();
    }
  }

  /// The utterance goes up compressed when the phone managed to encode it, and
  /// as a WAV when it did not, or when Google refuses the container. A tool
  /// call is answered here, then the same request runs again.
  Future<String?> _askAudio(Uint8List? aac, Uint8List wav) async {
    if (aac != null && aac.isNotEmpty) {
      audioMime = 'aac';
      final text = await _askBody(aac, 'audio/aac');
      if (text != null) return text;
      // A refusal of the container is worth one retry as a WAV; a network
      // failure or a busy model is not.
      if (_status != 400 && _status != 415) return null;
      audioMime = 'wav';
    } else {
      audioMime = 'wav';
    }
    return _askBody(wav, 'audio/wav');
  }

  Future<String?> _askWav(Uint8List wav) => _askBody(wav, 'audio/wav');

  Future<String?> _askBody(Uint8List bytes, String mime) async {
    final contents = <Map<String, dynamic>>[..._history];
    contents.add({
      'role': 'user',
      'parts': [
        {
          'inlineData': {
            // A container, not bare samples: generateContent documents
            // audio/wav, and a header costs forty-four bytes.
            'mimeType': mime,
            'data': base64Encode(bytes),
          },
        },
      ],
    });
    for (var round = 0; round < 3; round++) {
      final upKb = _audioKb(contents);
      final watch = Stopwatch()..start();
      final parts = await _brain(contents);
      final roundMs = watch.elapsedMilliseconds;
      roundsUsed = round + 1;
      if (round == 0) {
        ask1Ms = roundMs;
        up1Kb = upKb;
      } else {
        ask2Ms += roundMs;
        up2Kb = upKb;
      }
      if (parts == null) return null;
      final calls = <Map<String, dynamic>>[];
      final texts = <String>[];
      for (final part in parts) {
        final call = part['functionCall'];
        if (call is Map) {
          calls.add(Map<String, dynamic>.from(call));
          continue;
        }
        final text = part['text'];
        if (text is String && text.isNotEmpty) texts.add(text);
      }
      if (calls.isEmpty) return texts.join();
      // The sentence the model wrote beside its call, if it wrote one.
      final preview = _parse(texts.join('\n'));
      final responses = <Map<String, dynamic>>[];
      var allOk = true;
      final messages = <String>[];
      for (final call in calls) {
        final name = call['name']?.toString() ?? '';
        final rawArgs = call['args'];
        final args = rawArgs is Map
            ? Map<String, dynamic>.from(rawArgs)
            : <String, dynamic>{};
        Map<String, dynamic> result;
        try {
          result = await onTool(name, args);
        } catch (error) {
          result = {
            'status': 'error',
            'retryable': false,
            'message': 'الأداة وقعت: $error',
          };
        }
        if (result['status'] != 'ok') allOk = false;
        final message = result['message'];
        if (message is String && message.trim().isNotEmpty) {
          messages.add(message.trim());
        }
        responses.add({
          'functionResponse': {'name': name, 'response': result},
        });
      }
      // A write that succeeded and named its own confirmation needs no second
      // round: the words spoken are the words the card shows, taken from the
      // result itself, so nothing can claim something the write did not do.
      if (allOk && messages.length == calls.length) {
        return jsonEncode({'heard': preview.$1, 'say': messages.join(' ')});
      }
      contents.add({'role': 'model', 'parts': parts});
      contents.add({'role': 'user', 'parts': responses});
      // It has been heard. Sending the recording again would upload the same
      // sentence twice and cost more than the answer itself.
      _dropAudio(contents, preview.$1);
    }
    return null;
  }

  /// How much audio is still riding along in this conversation, in KB.
  int _audioKb(List<Map<String, dynamic>> contents) {
    var chars = 0;
    for (final turn in contents) {
      final parts = turn['parts'];
      if (parts is! List) continue;
      for (final part in parts) {
        if (part is! Map) continue;
        final inline = part['inlineData'];
        if (inline is Map) {
          final data = inline['data'];
          if (data is String) chars += data.length;
        }
      }
    }
    return (chars / 1024).round();
  }

  /// The utterance is heard once. Later rounds keep the conversation and drop
  /// the recording.
  void _dropAudio(List<Map<String, dynamic>> contents, String heard) {
    for (final turn in contents) {
      final parts = turn['parts'];
      if (parts is! List) continue;
      var audio = false;
      for (final part in parts) {
        if (part is Map && part.containsKey('inlineData')) audio = true;
      }
      if (!audio) continue;
      // A new list, not an element assignment: the list behind this part was
      // inferred as List<Map<String, Object>>, and it refuses a part written as
      // a Map<String, dynamic>. Replacing the whole value sidesteps that.
      turn['parts'] = <Map<String, dynamic>>[
        for (final part in parts)
          if (part is Map && part.containsKey('inlineData'))
            <String, dynamic>{
              // His words travel with it when the model wrote them down, so a
              // later round still knows what he said without the recording.
              'text': heard.isEmpty
                  ? '(رسالة صوتية من المستخدم، سمعتها في أول الرد)'
                  : '(قال بالصوت: "$heard")',
            }
          else if (part is Map)
            Map<String, dynamic>.from(part),
      ];
    }
  }

  /// Every model in the chain gets a turn: a model at peak demand is not a
  /// model this key cannot use, and his question must not die because of it.
  Future<List<Map<String, dynamic>>?> _brain(
    List<Map<String, dynamic>> contents,
  ) async {
    for (final candidate in _brains) {
      final parts = await _brainOnce(candidate, contents);
      if (parts != null) return parts;
      if (!_retryable) return null;
    }
    // All of them busy or refusing: one more go at the first after a breath,
    // because a spike is usually gone by the next second.
    if (_retryable && !dailyLimit) {
      await Future<void>.delayed(const Duration(milliseconds: 2000));
      final parts = await _brainOnce(_brains.first, contents);
      if (parts != null) return parts;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>?> _brainOnce(
    String candidate,
    List<Map<String, dynamic>> contents,
  ) async {
    final body = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': _instruction()},
        ],
      },
      'contents': contents,
      'tools': [
        {'functionDeclarations': AssistantTools.declarations},
      ],
      'generationConfig': {'temperature': 0.4},
    };
    final res = await _post('models/$candidate:generateContent', body);
    if (res == null) {
      refusals['$candidate $_status'] = lastBody;
      // Another model may well answer where this one would not.
      _retryable = _status == 400 ||
          _status == 404 ||
          _status == 429 ||
          _status >= 500;
      return null;
    }
    _retryable = false;
    brain = candidate;
    final candidates = res['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      return <Map<String, dynamic>>[];
    }
    final first = candidates.first;
    if (first is! Map) return <Map<String, dynamic>>[];
    final content = first['content'];
    if (content is! Map) return <Map<String, dynamic>>[];
    final parts = content['parts'];
    if (parts is! List) return <Map<String, dynamic>>[];
    return [
      for (final part in parts)
        if (part is Map) Map<String, dynamic>.from(part),
    ];
  }

  /// The voice of the reply: one request, one whole file, no stream. Null
  /// means the voice model refused, and the phone's own voice takes over.
  Future<Uint8List?> _say(String text) async {
    final watch = Stopwatch()..start();
    for (final model in _voices) {
      final body = <String, dynamic>{
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': text},
            ],
          },
        ],
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': _voiceName},
            },
          },
        },
      };
      final res = await _post('models/$model:generateContent', body);
      if (res == null) refusals['$model $_status'] = lastBody;
      if (res != null) {
        final pcm = _pcm(_inlineAudio(res));
        if (pcm != null && pcm.isNotEmpty && _rateOk()) {
          ttsMode = 'gemini';
          ttsMs = watch.elapsedMilliseconds;
          return pcm;
        }
      }
      if (_status == 404) continue;
      // The other documented shape for the same models.
      final body2 = <String, dynamic>{
        'model': model,
        'input': [
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': text},
            ],
          },
        ],
        'response_format': {'type': 'audio'},
        'generation_config': {
          'speech_config': [
            {'voice': _voiceName},
          ],
        },
      };
      final res2 = await _post('interactions', body2);
      if (res2 != null) {
        final pcm = _pcm(_stepAudio(res2));
        if (pcm != null && pcm.isNotEmpty && _rateOk()) {
          ttsMode = 'gemini';
          ttsMs = watch.elapsedMilliseconds;
          return pcm;
        }
      }
      if (_status == 404) continue;
    }
    ttsMode = 'dev';
    ttsMs = watch.elapsedMilliseconds;
    return null;
  }

  Future<Map<String, dynamic>?> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final key = apiKey.trim();
    if (key.isEmpty) return null;
    // The key rides in the query, exactly like the session that used to open:
    // that form is the one proven to work with this key.
    final uri = Uri.parse('$_host/$path?key=${Uri.encodeQueryComponent(key)}');
    try {
      final res = await _http
          .post(
            uri,
            headers: {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          // Long enough for a slow answer, short enough that a model which
          // never answers does not swallow the whole turn.
          .timeout(const Duration(seconds: 12));
      _status = res.statusCode;
      // Decoded as UTF-8 whatever the header says: the answer is Arabic, and
      // a body read with the wrong charset turns it into question marks.
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      if (res.statusCode != 200) {
        lastRefusal = res.statusCode;
        var raw = text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (raw.length > 240) raw = raw.substring(0, 240);
        lastBody = raw;
        _readLimit(text);
        return null;
      }
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on TimeoutException {
      _status = 0;
      netDrops++;
      return null;
    } catch (error) {
      _status = 0;
      final text = error.toString();
      lastError = text.length > 140 ? text.substring(0, 140) : text;
      if (text.contains('Failed host lookup') || text.contains('lookup')) {
        lookupFailures++;
      } else {
        netDrops++;
      }
      return null;
    }
  }

  /// Reads Google's own words about waiting: retryDelay in the details, and a
  /// PerDay quota id, which no amount of retrying will clear.
  void _readLimit(String body) {
    retrySeconds = 0;
    dailyLimit = false;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          final details = error['details'];
          if (details is List) {
            for (final detail in details) {
              if (detail is! Map) continue;
              final delay = detail['retryDelay'];
              if (delay is String) {
                final match = RegExp(r'^(\d+)').firstMatch(delay);
                if (match != null) {
                  retrySeconds = int.tryParse(match.group(1)!) ?? 0;
                }
              }
              final violations = detail['violations'];
              if (violations is List) {
                for (final violation in violations) {
                  if (violation is! Map) continue;
                  final id = violation['quotaId']?.toString() ?? '';
                  if (id.contains('PerDay')) dailyLimit = true;
                }
              }
            }
          }
        }
      }
    } catch (_) {
      // A body that is not JSON says nothing about waiting.
    }
    if (retrySeconds >= 3600) dailyLimit = true;
  }

  String? _inlineAudio(Map<String, dynamic> res) {
    final candidates = res['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map) return null;
    final content = first['content'];
    if (content is! Map) return null;
    final parts = content['parts'];
    if (parts is! List) return null;
    for (final part in parts) {
      if (part is! Map) continue;
      final inline = part['inlineData'];
      if (inline is! Map) continue;
      final data = inline['data'];
      if (data is String && data.isNotEmpty) {
        final mime = inline['mimeType'];
        if (mime is String && mime.isNotEmpty) onAudioFormat?.call(mime);
        return data;
      }
    }
    return null;
  }

  String? _stepAudio(Map<String, dynamic> res) {
    final steps = res['steps'];
    if (steps is! List) return null;
    for (final step in steps) {
      if (step is! Map) continue;
      final content = step['content'];
      if (content is! List) continue;
      for (final item in content) {
        if (item is! Map) continue;
        final data = item['data'];
        if (data is String && data.isNotEmpty) {
          final mime = item['mime_type'] ?? item['mimeType'];
          if (mime is String && mime.isNotEmpty) onAudioFormat?.call(mime);
          return data;
        }
      }
    }
    return null;
  }

  /// Whether the reply's rate is one a speaker track can open. A reply at a
  /// rate we cannot play is never played at the wrong speed: that sentence
  /// goes to the phone's own voice, and the line says why.
  bool _rateOk() {
    final rate = ttsRate > 0 ? ttsRate : 24000;
    if (rate < 8000 || rate > 192000) {
      lastNote = 'tts rate $rate';
      playRate = 0;
      return false;
    }
    playRate = rate;
    return true;
  }

  /// Base64 to the bare samples: a WAV header is removed, a raw buffer is used
  /// as it is, and the rate it was written at is read from the header.
  Uint8List? _pcm(String? data) {
    if (data == null || data.isEmpty) return null;
    ttsRate = 0;
    Uint8List bytes;
    try {
      bytes = base64Decode(data);
    } catch (_) {
      return null;
    }
    if (bytes.length < 4 ||
        bytes[0] != 0x52 ||
        bytes[1] != 0x49 ||
        bytes[2] != 0x46 ||
        bytes[3] != 0x46) {
      return bytes;
    }
    if (bytes.length >= 28) {
      ttsRate = bytes[24] | (bytes[25] << 8) | (bytes[26] << 16) | (bytes[27] << 24);
    }
    var i = 12;
    while (i + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(i, i + 4));
      final size =
          bytes[i + 4] | (bytes[i + 5] << 8) | (bytes[i + 6] << 16) | (bytes[i + 7] << 24);
      if (id == 'data') {
        final start = i + 8;
        if (size <= 0 || start >= bytes.length) {
          return Uint8List.sublistView(bytes, math.min(start, bytes.length));
        }
        final end = math.min(bytes.length, start + size);
        return Uint8List.sublistView(bytes, start, end);
      }
      if (size <= 0) break;
      i += 8 + size + (size.isOdd ? 1 : 0);
    }
    return bytes.length > 44 ? Uint8List.sublistView(bytes, 44) : null;
  }

  /// One JSON object, with or without a code fence around it.
  (String, String) _parse(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      final line = text.indexOf('\n');
      if (line >= 0) text = text.substring(line + 1).trim();
      if (text.endsWith('```')) {
        text = text.substring(0, text.length - 3).trim();
      }
    }
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        final decoded = jsonDecode(text.substring(start, end + 1));
        if (decoded is Map) {
          final heard = decoded['heard']?.toString().trim() ?? '';
          final say = decoded['say']?.toString().trim() ?? '';
          if (say.isNotEmpty) return (heard, say);
          if (heard.isNotEmpty) return (heard, text);
        }
      } catch (_) {
        // A reply that is not JSON is still an answer: say it as it came.
      }
    }
    return ('', text);
  }

  /// The microphone's samples in a WAV container at 16 kHz, mono, 16-bit.
  Uint8List _wav(Uint8List pcm16k) {
    final size = pcm16k.length;
    final header = ByteData(44);
    void tag(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        header.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    header.setUint32(4, 36 + size, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, 16000, Endian.little);
    header.setUint32(28, 32000, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    header.setUint32(40, size, Endian.little);
    final out = Uint8List(44 + size);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + size, pcm16k);
    return out;
  }

  double _rms(Uint8List pcm) {
    if (pcm.length < 4) return 0;
    var sum = 0.0;
    var i = 0;
    while (i + 1 < pcm.length) {
      final sample = (pcm[i] | (pcm[i + 1] << 8)).toSigned(16).toDouble();
      sum += sample * sample;
      i += 2;
    }
    final value = math.sqrt(sum / (pcm.length / 2)) / 32768.0;
    return value > 1.0 ? 1.0 : value;
  }

  /// The voice on its own: text in, the reply's samples out. Used by the
  /// live test that runs in CI with the real key.
  Future<Uint8List?> voiceForTest(String text) => _say(text);

  /// The brain on its own: a WAV of someone speaking in, the reply text out.
  Future<String?> hearForTest(Uint8List wav) => _askWav(wav);

  Future<void> close() async {
    _disposed = true;
    _ready = false;
    _gen++;
    _busy = false;
    _utter.clear();
    _speechMs = 0;
    _quietMs = 0;
  }
}
