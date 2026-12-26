import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why listening ended without a usable sentence.
enum VoiceListenError {
  permission, // the user has not allowed the microphone
  unavailable, // the phone has no Arabic recogniser
  network, // the recogniser needs the internet and there is none
  noMatch, // heard something, understood nothing
  busy, // recogniser already running
  unknown,
}

/// Thin wrapper over the phone's own recogniser.
///
/// No account, no key, no cost: this is the Android recogniser that ships with
/// the device. On most phones it sends the audio to Google, so it needs a
/// connection; when it does not have one it reports [VoiceListenError.network]
/// and the UI says so instead of failing silently.
class VoiceRecognizer {
  final SpeechToText _speech = SpeechToText();
  bool _initialised = false;

  /// Set while a listen session is running: speech_to_text 7 reports errors
  /// through initialize(), not through listen(), so the running session hands
  /// its finish callback over here.
  void Function(VoiceListenError error)? _onError;

  bool get isListening => _speech.isListening;

  Future<bool> ensureReady() async {
    if (_initialised) return true;
    try {
      _initialised = await _speech.initialize(
        onError: (SpeechRecognitionError error) {
          _onError?.call(_mapError(error.errorMsg));
        },
        onStatus: (_) {},
      );
    } catch (_) {
      _initialised = false;
    }
    return _initialised;
  }

  /// Starts dictation. [onText] fires with partial and final text;
  /// [onDone] fires once, with null when a sentence came through.
  Future<void> start({
    required void Function(String text, bool isFinal) onText,
    required void Function(VoiceListenError? error) onDone,
    String localeId = 'ar_EG',
  }) async {
    if (!await ensureReady()) {
      onDone(VoiceListenError.unavailable);
      return;
    }

    var finished = false;

    void finish(VoiceListenError? error) {
      if (finished) return;
      finished = true;
      _onError = null;
      onDone(error);
    }

    _onError = finish;

    try {
      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (SpeechRecognitionResult result) {
          onText(result.recognizedWords, result.finalResult);
          if (result.finalResult) finish(null);
        },
      );
    } catch (_) {
      finish(VoiceListenError.unknown);
    }
  }

  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
  }

  Future<void> cancel() async {
    _onError = null;
    try {
      await _speech.cancel();
    } catch (_) {}
  }

  static VoiceListenError _mapError(String message) {
    final m = message.toLowerCase();
    if (m.contains('permission')) return VoiceListenError.permission;
    if (m.contains('network')) return VoiceListenError.network;
    if (m.contains('no_match') || m.contains('speech_timeout')) {
      return VoiceListenError.noMatch;
    }
    if (m.contains('busy')) return VoiceListenError.busy;
    if (m.contains('not_available') || m.contains('client')) {
      return VoiceListenError.unavailable;
    }
    return VoiceListenError.unknown;
  }
}
