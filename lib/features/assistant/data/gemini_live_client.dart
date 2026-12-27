import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/assistant_tools.dart';

enum LiveState { idle, connecting, ready, closed, failed }

/// The little bit of a socket the client needs. The app opens a real
/// WebSocket; the tests hand in a fake one and check the frames.
abstract class LiveSocket {
  Stream<dynamic> get stream;
  void send(String text);
  Future<void> close();

  /// Why the server hung up, when it said so.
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

/// The app's own socket, so the address the session resolved to can be handed
/// to it instead of asking the carrier's DNS again.
class IoLiveSocket implements LiveSocket {
  IoLiveSocket(this._socket);

  final WebSocket _socket;

  @override
  Stream<dynamic> get stream => _socket;

  @override
  void send(String text) => _socket.add(text);

  @override
  Future<void> close() => _socket.close();

  @override
  int? get closeCode => _socket.closeCode;

  @override
  String? get closeReason => _socket.closeReason;
}

/// One Gemini Live session over the plain WebSocket route
/// (BidiGenerateContent). Audio goes up as 16 kHz PCM and comes back as
/// 24 kHz PCM; the model's tool calls come back here and are answered by the
/// app, never by the model itself.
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
    this.model = 'models/gemini-4-live',
    this.socketFactory,
  });

  static const String _endpoint =
      'wss://generativelanguage.googleapis.com/ws/'
      'google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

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

  /// He started talking over the reply: the speaker has to stop at once.
  final void Function()? onInterrupted;

  /// The mime type of the audio coming back, so the app can prove which rate
  /// it is playing instead of assuming.
  final void Function(String mimeType)? onAudioFormat;

  /// How the socket is opened. The app uses the real one; the tests hand in a
  /// fake so the protocol can be checked without a key.
  final LiveSocket Function(Uri uri)? socketFactory;

  /// While this is true nothing from the microphone is put on the socket, no
  /// matter who calls sendAudio. The screen sets it for the whole time the
  /// reply plays, so the model cannot hear itself even if a caller forgets.
  bool inputMuted = false;

  /// Frames that actually went up, and frames the mute swallowed: the numbers
  /// that tell us whether it ever hears itself.
  int framesSent = 0;
  int framesMuted = 0;

  /// The address this session resolved to, kept for the whole visit.
  InternetAddress? _address;

  /// Where he is right now: which farm, which role, which farms he belongs to.
  /// It rides on the system instruction of every connect, so the assistant
  /// knows the farm without asking a tool.
  String extraContext = '';

  /// Network trouble, counted so one screenshot says whether his line is
  /// dropping: lookups that failed, and sockets that died under us.
  int lookupFailures = 0;
  int netDrops = 0;

  LiveSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  String _turnText = '';
  int _turnAudioBytes = 0;
  bool _turnHadToolCall = false;
  bool _turnInterrupted = false;
  /// Set by the screen when a turn cannot be an answer to anything the user
  /// said. The reply is dropped where it arrives: it is never played, never
  /// transcribed into the card, and its text is never fed back in.
  bool suppressTurn = false;
  String? _resumeHandle;
  bool _disposed = false;
  bool _ready = false;
  bool _minimal = false;
  bool _failed = false;

  bool get isOpen => _socket != null && !_disposed;

  /// The setup frame. The first attempt asks for everything the session can
  /// use; [minimal] is the retry that sends only what a session cannot open
  /// without, for the case where one optional field is what the server refuses.
  Map<String, dynamic> _setupFrame({required bool minimal}) {
    final setup = <String, dynamic>{
      'model': model,
      'generationConfig': {
        // gemini-4-live is a native-audio model: it only answers in AUDIO.
        'responseModalities': ['AUDIO'],
      },
      'systemInstruction': {
        'parts': [
          {
            'text': extraContext.isEmpty
                ? AssistantTools.systemInstruction
                : '${AssistantTools.systemInstruction}\n\n$extraContext',
          },
        ],
      },
      'tools': [
        {'functionDeclarations': AssistantTools.declarations},
      ],
    };
    if (minimal) return {'setup': setup};
    // The transcription is the card he reads as his own words, so the
    // language is pinned instead of left to automatic detection: with no hint
    // the recogniser guessed Spanish on his Arabic.
    setup['inputAudioTranscription'] = {
      'languageCodes': ['ar-EG', 'ar'],
      'customVocabulary': [
        'مزرعتي',
        'تحصيل',
        'أقفاص',
        'كيلو',
        'تاجر',
        'وزن',
      ],
    };
    setup['outputAudioTranscription'] = {
      'languageCodes': ['ar-EG', 'ar'],
    };
    setup['contextWindowCompression'] = {
      'slidingWindow': <String, dynamic>{},
    };
    setup['sessionResumption'] = _resumeHandle == null
        ? <String, dynamic>{}
        : {'handle': _resumeHandle};
    return {'setup': setup};
  }

  Future<void> connect({bool minimal = false}) async {
    await close();
    _disposed = false;
    _ready = false;
    framesSent = 0;
    framesMuted = 0;
    _minimal = minimal;
    _failed = false;
    // A turn dropped on one socket must never silence the first answer on the
    // next one.
    suppressTurn = false;
    onState(LiveState.connecting, null);
    try {
      final key = apiKey.trim();
      final uri = Uri.parse(
        '$_endpoint?key=${Uri.encodeQueryComponent(key)}',
      );
      final socket = socketFactory != null
          ? socketFactory!(uri)
          : await _openSocket(uri);
      _socket = socket;
      _sub = socket.stream.listen(
        _onFrame,
        onError: (Object error) {
          final text = error.toString();
          if (text.contains('401') || text.contains('403')) {
            // The baked-in key is dead or was restricted away.
            _fail('مفتاح المساعد وقف شغال. هينزل تحديث بمفتاح جديد، '
                'أو الصق مفتاحك من الإعدادات.');
          } else if (text.contains('429')) {
            _fail('حد الاستخدام المجاني خلص دلوقتي. جرب بعد شوية.');
          } else if (_networkNote(error) != null) {
            // His line, not the assistant: say so plainly and let the session
            // come back by itself.
            _fail(_networkNote(error)!, technical: false);
          } else {
            final short = text.length > 180 ? text.substring(0, 180) : text;
            _fail('الاتصال فشل: $short');
          }
        },
        onDone: () {
          if (_disposed || _failed) return;
          final code = socket.closeCode;
          final reason = socket.closeReason;
          // A socket that closes before the setup completes means the server
          // refused the session: try once more with the bare minimum.
          if (!_ready && !_minimal) {
            connect(minimal: true);
            return;
          }
          onState(
            LiveState.closed,
            'الجلسة قفلت'
            '${code == null ? '' : ' (كود $code)'}'
            '${reason == null || reason.isEmpty ? '' : ': $reason'}',
          );
        },
      );

      socket.send(jsonEncode(_setupFrame(minimal: minimal)));
    } catch (error) {
      final network = _networkNote(error);
      if (network != null) {
        _fail(network, technical: false);
      } else {
        _fail('مش قادر أفتح الجلسة');
      }
    }
  }

  /// A carrier DNS failure or a dropped socket is not worth showing him as a
  /// stack trace: it is the line, and the session retries on its own.
  String? _networkNote(Object error) {
    final text = error.toString();
    if (text.contains('TimeoutException') || text.contains('Timeout')) {
      netDrops++;
      _address = null;
      return 'النت فصل، بحاول تاني…';
    }
    if (text.contains('Failed host lookup')) {
      lookupFailures++;
      return 'النت فصل، بحاول تاني…';
    }
    if (text.contains('SocketException') ||
        text.contains('WebSocketChannelException') ||
        text.contains('Connection')) {
      netDrops++;
      // The pinned address may belong to a network he has left.
      _address = null;
      return 'النت فصل، بحاول تاني…';
    }
    return null;
  }

  /// Opens the socket on the address this session resolved to, so a carrier
  /// that cannot answer DNS for a moment does not cost the session. Both the
  /// lookup and the handshake have a deadline: a connect that never returns is
  /// what left the sheet on «ثانية…» last time.
  Future<LiveSocket> _openSocket(Uri uri) async {
    if (_address == null) {
      try {
        final found = await InternetAddress.lookup(uri.host)
            .timeout(const Duration(seconds: 5));
        if (found.isNotEmpty) _address = found.first;
      } catch (_) {
        lookupFailures++;
        rethrow;
      }
    }
    final client = HttpClient();
    client.connectionFactory = (u, proxyHost, proxyPort) async {
      final address = _address;
      if (address == null) return Socket.startConnect(u.host, u.port);
      return Socket.startConnect(address, u.port);
    };
    final socket = await WebSocket.connect(uri.toString(), customClient: client)
        .timeout(const Duration(seconds: 8));
    return IoLiveSocket(socket);
  }

  void sendAudio(Uint8List pcm16k) {
    final socket = _socket;
    if (socket == null || _disposed) return;
    if (inputMuted) {
      framesMuted++;
      return;
    }
    framesSent++;
    socket.send(jsonEncode({
      'realtimeInput': {
        'audio': {
          'data': base64Encode(pcm16k),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    }));
  }

  /// Digital silence, sent even while the microphone is muted: it keeps the
  /// mobile network's flow alive so a carrier cannot throttle the downstream
  /// while the reply plays, and the model still hears nothing.
  void sendKeepAlive() {
    final socket = _socket;
    if (socket == null || _disposed) return;
    socket.send(jsonEncode({
      'realtimeInput': {
        'audio': {
          'data': base64Encode(Uint8List(640)),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    }));
  }

  void endAudio() {
    final socket = _socket;
    if (socket == null || _disposed) return;
    socket.send(jsonEncode({
      'realtimeInput': {'audioStreamEnd': true},
    }));
  }

  void _onFrame(dynamic frame) {
    if (_disposed) return;
    final String text;
    if (frame is String) {
      text = frame;
    } else if (frame is List<int>) {
      text = utf8.decode(frame);
    } else {
      return;
    }
    Map<String, dynamic> message;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      message = decoded;
    } catch (_) {
      return;
    }
    _handle(message);
  }

  void _handle(Map<String, dynamic> message) {
    if (message.containsKey('setupComplete')) {
      _ready = true;
      onState(LiveState.ready, null);
      return;
    }

    final error = message['error'];
    if (error is Map) {
      final code = error['code']?.toString() ?? '';
      final status = error['status']?.toString() ?? '';
      final detail = error['message']?.toString() ?? '';
      _fail('جوجل رفضت الجلسة ($code $status): $detail');
      return;
    }

    final serverContent = message['serverContent'];
    if (serverContent is Map) {
      if (serverContent['interrupted'] == true) {
        // Barge-in: the reply is cancelled, so stop the speaker now.
        _turnText = '';
        _turnAudioBytes = 0;
        _turnInterrupted = true;
        onInterrupted?.call();
      }
      final modelTurn = serverContent['modelTurn'];
      if (modelTurn is Map) {
        final parts = modelTurn['parts'];
        if (parts is List) {
          for (final part in parts) {
            if (part is! Map) continue;
            if (suppressTurn) continue;
            final spoken = part['text'];
            if (spoken is String && spoken.isNotEmpty) _turnText += spoken;
            final inline = part['inlineData'];
            if (inline is! Map) continue;
            final mime = inline['mimeType'];
            if (mime is String && mime.isNotEmpty) onAudioFormat?.call(mime);
            final data = inline['data'];
            if (data is String && data.isNotEmpty) {
              final bytes = base64Decode(data);
              _turnAudioBytes += bytes.length;
              onAudio(bytes);
            }
          }
        }
      }
      if (serverContent['turnComplete'] == true) {
        final suppressed = suppressTurn;
        final spoken = _turnText.trim();
        final hadAudio = _turnAudioBytes > 0;
        final hadTool = _turnHadToolCall;
        final interrupted = _turnInterrupted;
        suppressTurn = false;
        _turnText = '';
        _turnAudioBytes = 0;
        _turnHadToolCall = false;
        _turnInterrupted = false;
        if (suppressed || interrupted) {
          // Nothing to play and nothing to say: the screen already knows.
        } else if (hadAudio || spoken.isNotEmpty) {
          // A turn that ran a tool often ends silent; that is not a failure.
          onReply(spoken);
        } else if (!hadTool) {
          onReply('');
        }
      }
      final heard = serverContent['inputTranscription'];
      if (heard is Map) {
        final t = heard['text'];
        if (t is String && t.trim().isNotEmpty) onHeard(t.trim());
      }
      final reply = serverContent['outputTranscription'];
      if (reply is Map) {
        final t = reply['text'];
        if (t is String && t.isNotEmpty) _turnText += t;
      }
      return;
    }

    final toolCall = message['toolCall'];
    if (toolCall is Map) {
      _runTools(toolCall);
      return;
    }

    final resumption = message['sessionResumptionUpdate'];
    if (resumption is Map) {
      final handle = resumption['newHandle'];
      if (handle is String && handle.isNotEmpty) _resumeHandle = handle;
      return;
    }

    if (message.containsKey('goAway')) {
      // The server is about to drop the socket; the app reconnects with the
      // resumption handle so the same conversation carries on.
      onState(LiveState.closed, 'goAway');
    }
  }

  Future<void> _runTools(Map toolCall) async {
    final calls = toolCall['functionCalls'];
    if (calls is! List || calls.isEmpty) return;
    _turnHadToolCall = true;
    final responses = <Map<String, dynamic>>[];
    for (final call in calls) {
      if (call is! Map) continue;
      final id = call['id']?.toString() ?? '';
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
      responses.add({
        'id': id,
        'name': name,
        'response': result,
      });
    }
    if (responses.isEmpty || _disposed) return;
    _socket?.send(jsonEncode({
      'toolResponse': {'functionResponses': responses},
    }));
  }

  void _fail(String note, {bool technical = true}) {
    if (_disposed) return;
    if (!_ready && !_minimal) {
      // Try the bare setup once before telling him it failed.
      connect(minimal: true);
      return;
    }
    _failed = true;
    if (!technical) {
      onState(LiveState.failed, note);
      return;
    }
    final attempt = _minimal ? 'المحاولة البسيطة' : 'المحاولة الأولى';
    onState(LiveState.failed, '$note — $attempt');
  }

  Future<void> close() async {
    _disposed = true;
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    final socket = _socket;
    _socket = null;
    try {
      await socket?.close();
    } catch (_) {
      // A socket that is already gone is not an error worth showing him.
    }
  }
}
