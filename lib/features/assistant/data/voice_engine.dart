import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The phone's voice path, on the other side of a channel.
///
/// Capture, playback and the gate that keeps the model from hearing itself all
/// live in the native engine: this class only opens it, feeds it the model's
/// audio, and passes up what it decides to send.
class VoiceEngine {
  static const MethodChannel _methods = MethodChannel('mazra3ty/voice');
  static const EventChannel _events = EventChannel('mazra3ty/voice/events');

  /// mic: a frame to send upstream. barge: he took the turn. turnEnd: the
  /// reply has finished coming out of the phone. level: how loud he is.
  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .map((event) => Map<String, dynamic>.from(event as Map));

  Future<Map<String, dynamic>> start({
    int micRate = 16000,
    int modelRate = 24000,
  }) async {
    try {
      final raw = await _methods.invokeMethod('start', {
        'micRate': micRate,
        'modelRate': modelRate,
      });
      return raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{'ok': false};
    } catch (_) {
      return <String, dynamic>{'ok': false};
    }
  }

  /// The model's own voice, at the model's rate. The first frame of a turn
  /// closes the gate; the engine opens it again when the audio has drained.
  Future<void> write(Uint8List pcm) async {
    try {
      await _methods.invokeMethod('write', {'bytes': pcm});
    } catch (_) {
      // A frame that cannot be played is not worth an error card.
    }
  }

  /// A whole reply, in one piece, at the rate it was decoded at. Nothing is
  /// buffered against a network here: the track is paced by the system.
  Future<void> writeFile(Uint8List pcm, int rate) async {
    try {
      await _methods.invokeMethod('writeFile', {'bytes': pcm, 'rate': rate});
    } catch (_) {
      // A reply that cannot be played is not worth an error card.
    }
  }

  /// The utterance just spoken, compressed, and the buffer starts again.
  /// Null means the phone could not encode it and the caller sends the WAV.
  Future<Uint8List?> takeAudio() async {
    try {
      final raw = await _methods.invokeMethod('takeAudio');
      if (raw is Uint8List && raw.isNotEmpty) return raw;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// No more audio for this turn: what is queued plays out.
  Future<void> endTurn() async {
    try {
      await _methods.invokeMethod('endTurn');
    } catch (_) {}
  }

  /// Cut the reply now, and open the gate.
  Future<void> stopTurn() async {
    try {
      await _methods.invokeMethod('stopTurn');
    } catch (_) {}
  }

  /// Keep the microphone shut for a reason above the engine: the socket is
  /// down, or the app is not in front.
  Future<void> hold(bool value) async {
    try {
      await _methods.invokeMethod('hold', {'value': value});
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _methods.invokeMethod('stop');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> stats() async {
    try {
      final raw = await _methods.invokeMethod('stats');
      return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
