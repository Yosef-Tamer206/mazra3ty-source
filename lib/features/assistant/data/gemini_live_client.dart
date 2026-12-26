import 'dart:async';
import 'dart:convert';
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

  /// How the socket is opened. The app uses the real one; the tests hand in a
  /// fake so the protocol can be checked without a key.
  final LiveSocket Function(Uri uri)? socketFactory;

  LiveSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  String _turnText = '';
  String? _resumeHandle;
  bool _disposed = false;

  bool get isOpen => _socket != null && !_disposed;

  Future<void> connect() async {
    await close();
    _disposed = false;
    onState(LiveState.connecting, null);
    try {
      final uri = Uri.parse('$_endpoint?key=$apiKey');
      final socket = socketFactory != null
          ? socketFactory!(uri)
          : WebSocketLiveSocket(WebSocketChannel.connect(uri));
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
          } else {
            _fail('الشبكة قطعت');
          }
        },
        onDone: () {
          if (!_disposed) onState(LiveState.closed, null);
        },
      );

      final setup = <String, dynamic>{
        'setup': {
          'model': model,
          'generationConfig': {
            // Text out, spoken by the phone's own voice. Audio out needs a PCM
            // player, and the ones that fit would not build with this Android
            // toolchain.
            'responseModalities': ['TEXT'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {'voiceName': 'Aoede'},
              },
              'languageCode': 'ar-EG',
            },
          },
          'systemInstruction': {
            'parts': [
              {'text': AssistantTools.systemInstruction},
            ],
          },
          'tools': [
            {'functionDeclarations': AssistantTools.declarations},
          ],
          'inputAudioTranscription': <String, dynamic>{},
          'outputAudioTranscription': <String, dynamic>{},
          // Longer sessions than the 15-minute audio cap.
          'contextWindowCompression': {
            'slidingWindow': <String, dynamic>{},
          },
          'sessionResumption': _resumeHandle == null
              ? <String, dynamic>{}
              : {'handle': _resumeHandle},
        },
      };
      socket.send(jsonEncode(setup));
    } catch (error) {
      _fail('مش قادر أفتح الجلسة');
    }
  }

  void sendAudio(Uint8List pcm16k) {
    final socket = _socket;
    if (socket == null || _disposed) return;
    socket.send(jsonEncode({
      'realtimeInput': {
        'audio': {
          'data': base64Encode(pcm16k),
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
      onState(LiveState.ready, null);
      return;
    }

    final serverContent = message['serverContent'];
    if (serverContent is Map) {
      final modelTurn = serverContent['modelTurn'];
      if (modelTurn is Map) {
        final parts = modelTurn['parts'];
        if (parts is List) {
          for (final part in parts) {
            if (part is! Map) continue;
            final spoken = part['text'];
            if (spoken is String && spoken.isNotEmpty) _turnText += spoken;
            final inline = part['inlineData'];
            if (inline is! Map) continue;
            final data = inline['data'];
            if (data is String && data.isNotEmpty) {
              onAudio(base64Decode(data));
            }
          }
        }
      }
      if (serverContent['turnComplete'] == true && _turnText.trim().isNotEmpty) {
        onReply(_turnText.trim());
        _turnText = '';
      }
      final heard = serverContent['inputTranscription'];
      if (heard is Map) {
        final t = heard['text'];
        if (t is String && t.trim().isNotEmpty) onHeard(t.trim());
      }
      final reply = serverContent['outputTranscription'];
      if (reply is Map) {
        final t = reply['text'];
        if (t is String && t.trim().isNotEmpty) onReply(t.trim());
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

  void _fail(String note) {
    if (_disposed) return;
    onState(LiveState.failed, note);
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
