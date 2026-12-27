import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Plays the model's own voice as it arrives: 24 kHz mono 16-bit PCM chunks go
/// straight to an AudioTrack on the phone, so the first word is heard while the
/// rest of the sentence is still coming down the socket.
class PcmPlayer {
  static const MethodChannel _channel = MethodChannel('mazra3ty/audio');

  /// Fires when everything queued has played and the track is released.
  void Function()? onFinished;

  bool _open = false;

  Future<void> _start({int sampleRate = 24000}) async {
    if (_open) return;
    _open = true;
    try {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'finished') {
          _open = false;
          onFinished?.call();
        }
        return null;
      });
      await _channel.invokeMethod<void>('start', {'sampleRate': sampleRate});
    } catch (_) {
      _open = false;
    }
  }

  Future<void> write(Uint8List pcm) async {
    if (!_open) await _start();
    if (!_open) return;
    try {
      await _channel.invokeMethod<void>('write', {'data': pcm});
    } catch (_) {
      _open = false;
      onFinished?.call();
    }
  }

  /// Everything queued plays to the end, then [onFinished] fires.
  Future<void> end() async {
    if (!_open) {
      onFinished?.call();
      return;
    }
    try {
      await _channel.invokeMethod<void>('end');
    } catch (_) {
      _open = false;
      onFinished?.call();
    }
  }

  Future<void> stop() async {
    _open = false;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {
      // A track that is already gone is not worth showing him.
    }
  }
}
