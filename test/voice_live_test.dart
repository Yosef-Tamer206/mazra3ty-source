import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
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

void main() {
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
        return <String, dynamic>{'status': 'ok', 'message': 'تم'};
      },
      onState: (state, note) {},
    );
    await client.connect();

    final pcm = await client.voiceForTest('أضف عشرة كيلو لأحمد');
    // ignore: avoid_print
    print('LIVE voice tts=${client.ttsMode} bytes=${pcm?.length} '
        'refusals=${client.refusals}');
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
        markTestSkipped('Free-tier quota exhausted: ${client.refusals}');
        return;
      }
      fail('brain refused: ${client.refusals}');
    }

    final start = reply!.indexOf('{');
    final end = reply.lastIndexOf('}');
    expect(start, greaterThanOrEqualTo(0), reason: 'no JSON in: $reply');
    final decoded = jsonDecode(reply.substring(start, end + 1)) as Map;
    expect((decoded['heard'] as String? ?? '').trim(), isNotEmpty,
        reason: 'it did not hear the sentence: $reply');
    expect((decoded['say'] as String? ?? '').trim(), isNotEmpty,
        reason: 'no answer in: $reply');

    // ignore: avoid_print
    print('LIVE heard=${decoded['heard']}');
    // ignore: avoid_print
    print('LIVE say=${decoded['say']} tools=$tools');
    expect(said, isEmpty, reason: 'the single-turn hooks do not speak');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
