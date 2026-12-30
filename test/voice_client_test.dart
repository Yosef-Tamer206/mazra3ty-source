import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mazra3ty/features/assistant/data/gemini_live_client.dart';

/// A network that answers from a script and remembers what it was asked.
class _Fake extends http.BaseClient {
  _Fake(this.answer);

  final Future<http.Response> Function(http.Request request) answer;
  final List<http.Request> calls = <http.Request>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    calls.add(req);
    final res = await answer(req);
    return http.StreamedResponse(
      Stream<List<int>>.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
      request: request,
    );
  }
}

String modelOf(http.Request request) =>
    request.url.pathSegments.last.split(':').first;

bool isVoice(http.Request request) => modelOf(request).contains('tts');

/// One 20 ms frame of the microphone, 16 kHz mono 16-bit, like the engine's.
Uint8List frame(double amplitude, {int seed = 0}) {
  const samples = 320;
  final data = ByteData(samples * 2);
  for (var i = 0; i < samples; i++) {
    final value =
        (amplitude * 32767 * math.sin(2 * math.pi * 300 * (i + seed) / 16000))
            .round();
    data.setInt16(i * 2, value, Endian.little);
  }
  return data.buffer.asUint8List();
}

Future<void> speak(
  GeminiLiveClient client, {
  int ms = 600,
  double amplitude = 0.25,
}) async {
  for (var i = 0; i < ms ~/ 20; i++) {
    client.sendAudio(frame(amplitude, seed: i * 320));
  }
}

Future<void> silence(GeminiLiveClient client, {int ms = 900}) async {
  for (var i = 0; i < ms ~/ 20; i++) {
    client.sendAudio(frame(0));
  }
}

/// A WAV container around raw samples, with an optional extra chunk first.
Uint8List wavOf(
  Uint8List pcm, {
  int rate = 24000,
  Uint8List? junkBeforeData,
}) {
  final out = BytesBuilder();
  void tag(String text) => out.add(text.codeUnits);
  void u32(int value) => out.add(
        (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List(),
      );
  void u16(int value) => out.add(
        (ByteData(2)..setUint16(0, value, Endian.little)).buffer.asUint8List(),
      );

  final junk = junkBeforeData ?? Uint8List(0);
  final body = 4 +
      (8 + 16) +
      (junk.isEmpty ? 0 : 8 + junk.length + (junk.length.isOdd ? 1 : 0)) +
      (8 + pcm.length);
  tag('RIFF');
  u32(body);
  tag('WAVE');
  tag('fmt ');
  u32(16);
  u16(1);
  u16(1);
  u32(rate);
  u32(rate * 2);
  u16(2);
  u16(16);
  if (junk.isNotEmpty) {
    tag('LIST');
    u32(junk.length);
    out.add(junk);
    if (junk.length.isOdd) out.addByte(0);
  }
  tag('data');
  u32(pcm.length);
  out.add(pcm);
  return out.toBytes();
}

const Map<String, String> _jsonHeaders = {
  'content-type': 'application/json; charset=utf-8',
};

http.Response ok(Object body) =>
    http.Response(jsonEncode(body), 200, headers: _jsonHeaders);

http.Response refuse(int code, [String message = 'no']) => http.Response(
      jsonEncode({
        'error': {'code': code, 'message': message},
      }),
      code,
      headers: _jsonHeaders,
    );

Object brainSays(String say, {String heard = 'أضف عشرة كيلو لأحمد'}) => {
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': jsonEncode({'heard': heard, 'say': say})},
            ],
          },
        },
      ],
    };

Object voiceOf(Uint8List wav) => {
      'candidates': [
        {
          'content': {
            'parts': [
              {
                'inlineData': {
                  'mimeType': 'audio/wav',
                  'data': base64Encode(wav),
                },
              },
            ],
          },
        },
      ],
    };

/// A 429 that names a daily allowance and how long it needs.
http.Response spent() => http.Response(
      jsonEncode({
        'error': {
          'code': 429,
          'message': 'You exceeded your current quota',
          'details': [
            {
              '@type': 'type.googleapis.com/google.rpc.QuotaFailure',
              'violations': [
                {
                  'quotaId': 'GenerateRequestsPerDayPerProjectPerModel-FreeTier',
                },
              ],
            },
            {
              '@type': 'type.googleapis.com/google.rpc.RetryInfo',
              'retryDelay': '44255s',
            },
          ],
        },
      }),
      429,
      headers: _jsonHeaders,
    );

class Harness {
  Harness(this.fake, {this.toolResult = const {'status': 'ok', 'message': 'تم'}});

  final _Fake fake;
  final Map<String, dynamic> toolResult;
  final List<String> heard = <String>[];
  final List<String> said = <String>[];
  final List<Uint8List> audio = <Uint8List>[];
  final List<LiveState> states = <LiveState>[];
  final List<String> tools = <String>[];

  late final GeminiLiveClient client = GeminiLiveClient(
    apiKey: 'test-key',
    httpClient: fake,
    onAudio: audio.add,
    onHeard: heard.add,
    onReply: said.add,
    onTool: (name, args) async {
      tools.add(name);
      return Map<String, dynamic>.from(toolResult);
    },
    onState: (state, note) => states.add(state),
  );

  Future<void> turn() async {
    await client.connect();
    await speak(client);
    await silence(client);
    // The turn runs on its own; give it room to finish the fake round trip.
    await Future<void>.delayed(const Duration(milliseconds: 3600));
  }
}

void main() {
  test('a sentence in, a spoken answer out, over a real WAV', () async {
    final pcm = Uint8List.fromList(
      List<int>.generate(3200, (i) => (i * 7) % 256),
    );
    final wav = wavOf(pcm);
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wav));
      return ok(brainSays('تم، عشرة كيلو لأحمد'));
    });
    final harness = Harness(fake);
    await harness.turn();
    // ignore: avoid_print
    print('DEBUG states=${harness.states} error=${harness.client.lastError} '
        'ref=${harness.client.lastRefusal} note=${harness.client.lastNote} '
        'calls=${fake.calls.length}');

    expect(harness.states, contains(LiveState.ready));
    expect(harness.client.utts, 1);
    expect(harness.heard, ['أضف عشرة كيلو لأحمد']);
    expect(harness.said, ['تم، عشرة كيلو لأحمد']);
    expect(harness.client.ttsMode, 'gemini');
    expect(harness.client.lastNote, 'ok');
    // The WAV header is gone and only the samples are played.
    expect(harness.audio.single, equals(pcm));

    final brain = fake.calls.firstWhere((call) => !isVoice(call));
    final body = jsonDecode(brain.body) as Map<String, dynamic>;
    final parts = ((body['contents'] as List).last as Map)['parts'] as List;
    final inline = (parts.first as Map)['inlineData'] as Map;
    expect(inline['mimeType'], 'audio/wav');
    final sent = base64Decode(inline['data'] as String);
    expect(String.fromCharCodes(sent.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(sent.sublist(8, 12)), 'WAVE');
    expect(brain.url.queryParameters['key'], 'test-key');
    expect(body['tools'], isNotEmpty);
  });

  test('a busy model is tried on the next one, not given up on', () async {
    var brainCalls = 0;
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wavOf(Uint8List(1600))));
      brainCalls++;
      if (brainCalls == 1) return refuse(503, 'high demand');
      return ok(brainSays('أهلاً يا يوسف'));
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(brainCalls, 2);
    expect(harness.client.brain, 'gemini-3.1-flash-lite');
    expect(harness.said, ['أهلاً يا يوسف']);
  });

  test('when every model is busy it says so out loud', () async {
    final fake = _Fake((request) async {
      if (isVoice(request)) return refuse(503, 'busy');
      return refuse(503, 'busy');
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.said, ['جوجل مشغولة دلوقتي، بحاول تاني.']);
    expect(harness.client.lastNote, 'ref 503');
    expect(harness.audio, isEmpty);
    expect(harness.client.ttsMode, '-');
    // Three models, then one more go at the first.
    expect(fake.calls.length, 4);
  });

  test('a daily limit says so instead of "try again"', () async {
    final fake = _Fake((request) async => spent());
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.said, ['الحد اليومي خلص، جرّب بعد كام ساعة.']);
    expect(harness.client.dailyLimit, isTrue);
    expect(harness.client.lastNote, startsWith('ref 429 day'));
    // Three models, and no pointless retry two seconds later.
    expect(fake.calls.length, 3);
  });

  test('a refused voice still gets the words out', () async {
    final fake = _Fake((request) async {
      if (isVoice(request)) return refuse(403, 'no tts for this key');
      return ok(brainSays('أهلاً'));
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.said, ['أهلاً']);
    expect(harness.audio, isEmpty);
    expect(harness.client.ttsMode, 'dev');
  });

  test('a reply wrapped in a fence is still read', () async {
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wavOf(Uint8List(1600))));
      return ok(<String, dynamic>{
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text': '```json\n{"heard":"إيه الأخبار","say":"تمام"}\n```',
                },
              ],
            },
          },
        ],
      });
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.heard, ['إيه الأخبار']);
    expect(harness.said, ['تمام']);
  });

  test('a reply in plain prose is still said', () async {
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wavOf(Uint8List(1600))));
      return ok(<String, dynamic>{
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'أهلاً بيك، تحت أمرك.'},
              ],
            },
          },
        ],
      });
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.said, ['أهلاً بيك، تحت أمرك.']);
    expect(harness.heard, isEmpty);
  });

  test('a quiet room sends nothing to Google', () async {
    final fake = _Fake((request) async => ok(brainSays('مافيش')));
    final harness = Harness(fake);
    await harness.client.connect();
    await silence(harness.client, ms: 4000);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(fake.calls, isEmpty);
    expect(harness.client.utts, 0);
    expect(harness.client.framesSeen, greaterThan(100));
  });

  test('a tool call that succeeds is said in the tool own words, one round',
      () async {
    var brainCalls = 0;
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wavOf(Uint8List(1600))));
      brainCalls++;
      if (brainCalls == 1) {
        return ok({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '{"heard":"ضيف ٢٠ كيلو لأحمد"}'},
                  {
                    'functionCall': {
                      'name': 'add_weight',
                      'args': {'trader': 'أحمد', 'cages': 3, 'weight_kg': 20},
                    },
                  },
                ],
              },
            },
          ],
        });
      }
      return ok(brainSays('ماكانش المفروض يتسأل تاني'));
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.tools, ['add_weight']);
    // What he hears is the tool's own message: the same words the card shows.
    expect(harness.said.single, 'تم');
    expect(harness.heard.single, 'ضيف ٢٠ كيلو لأحمد');
    // One round, and the recording went up once.
    expect(brainCalls, 1, reason: 'a second round ran');
    expect(harness.client.roundsUsed, 1);
    expect(harness.client.up1Kb, greaterThan(0));
    expect(harness.client.up2Kb, 0);
  });

  test('a tool that fails asks the model again, without the recording',
      () async {
    var brainCalls = 0;
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wavOf(Uint8List(1600))));
      brainCalls++;
      if (brainCalls == 1) {
        return ok({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'functionCall': {
                      'name': 'add_weight',
                      'args': {'trader': 'أحمد', 'cages': 3, 'weight_kg': 20},
                    },
                  },
                ],
              },
            },
          ],
        });
      }
      return ok(brainSays('مش لاقي أحمد، قولي اسمه إيه'));
    });
    final harness = Harness(fake, toolResult: const {
      'status': 'error',
      'message': 'مش لاقي التاجر',
    });
    await harness.turn();

    expect(brainCalls, 2,
        reason: 'the failure must be explained by the model; '
            'tools=${harness.tools} note=${harness.client.lastNote} '
            'err=${harness.client.lastError} drops=${harness.client.netDrops}');
    expect(harness.said.single, contains('مش لاقي'));
    final second = fake.calls.where((call) => !isVoice(call)).last;
    expect(second.body, contains('functionResponse'));
    // The recording is not uploaded a second time.
    expect(second.body, isNot(contains('inlineData')));
    expect(harness.client.up2Kb, 0);
    expect(harness.client.roundsUsed, 2);
  });

  test('a WAV with an extra chunk before the samples is read correctly', () async {
    final pcm = Uint8List.fromList(List<int>.generate(2000, (i) => i % 128));
    final junk = Uint8List.fromList(List<int>.generate(9, (i) => 1));
    final wav = wavOf(pcm, junkBeforeData: junk);
    final fake = _Fake((request) async {
      if (isVoice(request)) return ok(voiceOf(wav));
      return ok(brainSays('تمام'));
    });
    final harness = Harness(fake);
    await harness.turn();

    expect(harness.audio.single, equals(pcm));
  });
}
