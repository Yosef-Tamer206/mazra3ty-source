import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mazra3ty/features/assistant/data/gemini_live_client.dart';

/// The real API, with the real key, on the same path the phone uses. Skipped
/// when the key secret is not in this run.
const String _key = String.fromEnvironment('GEMINI_API_KEY');

/// A WAV container around raw samples.
Uint8List wavOf(Uint8List pcm, {int rate = 24000}) {
  final out = BytesBuilder();
  void tag(String text) => out.add(text.codeUnits);
  void u32(int value) => out.add(
        (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List(),
      );
  void u16(int value) => out.add(
        (ByteData(2)..setUint16(0, value, Endian.little)).buffer.asUint8List(),
      );

  tag('RIFF');
  u32(36 + pcm.length);
  tag('WAVE');
  tag('fmt ');
  u32(16);
  u16(1);
  u16(1);
  u32(rate);
  u32(rate * 2);
  u16(2);
  u16(16);
  tag('data');
  u32(pcm.length);
  out.add(pcm);
  return out.toBytes();
}

/// The models worth asking about, cheapest first: a free key usually has
/// quota on one of these even when it has none on the rest.
const List<String> _models = <String>[
  'gemini-helium',
  'gemini-4-neon',
  'gemini-3.6-flash',
  'gemini-3.5-flash-lite',
  'gemini-3.1-flash-lite',
];

/// True when every attempt failed to reach Google at all (status 0, no
/// response). One answered request, of any status, makes this false.
bool _noResponse(GeminiLiveClient client) {
  final statuses =
      client.refusals.keys.map((key) => key.split(' ').last).toSet();
  return statuses.isNotEmpty && statuses.every((status) => status == '0');
}

void main() {
  // Informational: which models this key can actually reach today, with the
  // quota id Google names, so a 429 is read instead of guessed at.
  test('which models this key can reach', () async {
    if (_key.trim().isEmpty) {
      markTestSkipped('No GEMINI_API_KEY in this run.');
      return;
    }
    final client = http.Client();
    for (final model in _models) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '$model:generateContent?key=$_key',
      );
      try {
        final res = await client
            .post(
              uri,
              headers: const {'content-type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'text': 'قول تمام'},
                    ],
                  },
                ],
              }),
            )
            .timeout(const Duration(seconds: 25));
        var note = '';
        if (res.statusCode != 200) {
          final body = utf8.decode(res.bodyBytes, allowMalformed: true);
          try {
            final decoded = jsonDecode(body) as Map;
            final error = decoded['error'] as Map?;
            final details = error?['details'] as List?;
            final ids = <String>[];
            var retry = '-';
            for (final detail in details ?? const <dynamic>[]) {
              if (detail is! Map) continue;
              final violations = detail['violations'];
              if (violations is List) {
                for (final violation in violations) {
                  if (violation is Map) {
                    ids.add(
                      '${violation['quotaId']} limit=${violation['quotaValue']}',
                    );
                  }
                }
              }
              final delay = detail['retryDelay'];
              if (delay is String) retry = delay;
            }
            final message = (error?['message'] ?? '').toString();
            note = 'quota=${ids.join(' | ')} retry=$retry '
                'msg=${message.length > 90 ? message.substring(0, 90) : message}';
          } catch (_) {
            note = body.length > 120 ? body.substring(0, 120) : body;
          }
        }
        // ignore: avoid_print
        print('QUOTA $model -> ${res.statusCode} $note');
      } catch (error) {
        // ignore: avoid_print
        print('QUOTA $model -> threw $error');
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('the real key: the voice speaks, and the brain hears it', () async {
    if (_key.trim().isEmpty) {
      markTestSkipped('No GEMINI_API_KEY in this run.');
      return;
    }
    final said = <String>[];
    final tools = <String>[];
    final client = GeminiLiveClient(
      apiKey: _key,
      onAudio: (_) {},
      onHeard: (_) {},
      onReply: said.add,
      onTool: (name, args) async {
        tools.add(name);
        return <String, dynamic>{
          'status': 'ok',
          'message': 'تم إضافة الوزن لأحمد بنجاح.',
        };
      },
      onState: (state, note) {},
    );
    await client.connect();

    final pcm = await client.voiceForTest('أضف عشرة كيلو لأحمد');
    // ignore: avoid_print
    print('LIVE voice tts=${client.ttsMode} bytes=${pcm?.length} '
        'refusals=${client.refusals}');
    if (pcm == null && _noResponse(client)) {
      // Nothing reached Google at all: that is the network, not this code.
      // Skipped, and said out loud, so a green run is never read as a proof.
      // ignore: avoid_print
      print('LIVE_GATE_SKIPPED: no response from Google on the voice call '
          '(transport failure), not the code. ${client.refusals}');
      markTestSkipped('no response from Google: ${client.refusals}');
      return;
    }
    expect(pcm, isNotNull, reason: 'voice refused: ${client.refusals}');
    expect(client.ttsMode, 'gemini');
    expect(pcm!.length, greaterThan(16000), reason: 'a second of speech');

    String? reply;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) {
        // ignore: avoid_print
        print('LIVE brain retry $attempt after a pause: ${client.refusals}');
        await Future<void>.delayed(const Duration(seconds: 6));
      }
      reply = await client.hearForTest(wavOf(pcm));
      if (reply != null) break;
    }
    // ignore: avoid_print
    print('LIVE brain=${client.brain} refusals=${client.refusals}');

    if (reply == null) {
      final quota = client.refusals.isNotEmpty &&
          client.refusals.keys.every((key) => key.endsWith(' 429'));
      if (quota) {
        // ignore: avoid_print
        print('LIVE SKIPPED: free-tier quota is spent right now, not the code. '
            '${client.refusals}');
        // ignore: avoid_print
        print('LIVE_GATE_SKIPPED: free-tier quota is spent right now. '
            '${client.refusals}');
        markTestSkipped('Free-tier quota exhausted: ${client.refusals}');
        return;
      }
      if (_noResponse(client)) {
        // ignore: avoid_print
        print('LIVE_GATE_SKIPPED: no response from Google on the brain call '
            '(transport failure), not the code. ${client.refusals}');
        markTestSkipped('no response from Google: ${client.refusals}');
        return;
      }
      // Anything Google actually answered, 4xx or 5xx, is still a failure.
      fail('brain refused: ${client.refusals}');
    }

    final start = reply!.indexOf('{');
    final end = reply.lastIndexOf('}');
    expect(start, greaterThanOrEqualTo(0), reason: 'no JSON in: $reply');
    final decoded = jsonDecode(reply.substring(start, end + 1)) as Map;
    // The words he said are the model's job: when it writes them beside the
    // call the card shows them, and the turn stays one round either way. A
    // model that leaves them out is reported here, not failed, because the
    // spoken confirmation and the round count are what this gate guarantees.
    final heard = (decoded['heard'] as String? ?? '').trim();
    if (tools.isEmpty) {
      expect(heard, isNotEmpty,
          reason: 'it did not hear the sentence: $reply');
    } else {
      // ignore: avoid_print
      print('LIVE heard=${heard.isEmpty ? '(none beside the call)' : heard}');
    }
    expect((decoded['say'] as String? ?? '').trim(), isNotEmpty,
        reason: 'no answer in: $reply');

    // ignore: avoid_print
    print('LIVE heard=${decoded['heard']}');
    // ignore: avoid_print
    print('LIVE say=${decoded['say']} tools=$tools '
        'rounds=${client.roundsUsed} up=${client.up1Kb}/${client.up2Kb}KB '
        'ask=${client.ask1Ms}/${client.ask2Ms}ms');

    // The tool turn must cost one round, with the recording sent once, and the
    // sentence he hears must be the tool's own message - the words the card
    // shows. A regression here is what makes the answer slow again.
    expect(tools, contains('add_weight'),
        reason: 'the model did not call the tool');
    expect(client.roundsUsed, 1,
        reason: 'the tool turn took ${client.roundsUsed} rounds');
    expect(client.up2Kb, 0,
        reason: 'round two still carried ${client.up2Kb} KB of audio');
    expect(client.ask2Ms, 0, reason: 'round two ran: ${client.ask2Ms} ms');
    expect(client.up1Kb, greaterThan(0), reason: 'the recording never went up');
    expect((decoded['say'] as String).trim(), 'تم إضافة الوزن لأحمد بنجاح.',
        reason: 'the spoken words must be the tool message');
    expect(said, isEmpty, reason: 'the single-turn hooks do not speak');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
