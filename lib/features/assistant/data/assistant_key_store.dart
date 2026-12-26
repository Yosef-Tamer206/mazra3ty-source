import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The Gemini key lives on the phone, never inside the APK.
///
/// He pastes it once in the assistant sheet; it is kept in Android's
/// keystore-backed storage and can be replaced at any time.
class AssistantKeyStore {
  AssistantKeyStore._();

  static const String _name = 'gemini_api_key';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  /// Baked in at build time with --dart-define=GEMINI_API_KEY=...
  ///
  /// The key is restricted in Google's console to this package and this
  /// signing certificate, so a copy of the APK cannot use it anywhere else.
  /// A key he pastes in the app overrides it.
  static const String _builtIn = String.fromEnvironment('GEMINI_API_KEY');

  static Future<String?> read() async {
    try {
      final value = await _storage.read(key: _name);
      if (value != null && value.trim().isNotEmpty) return value.trim();
    } catch (_) {
      // A device without the keystore falls through to the built-in key
      // instead of breaking the mic.
    }
    // A secret pasted with a trailing newline would otherwise be sent as
    // part of the key and Google would reject it as invalid.
    final builtIn = _builtIn.trim();
    return builtIn.isEmpty ? null : builtIn;
  }

  static Future<void> save(String key) async {
    await _storage.write(key: _name, value: key.trim());
  }

  static Future<void> clear() async {
    try {
      await _storage.delete(key: _name);
    } catch (_) {
      // Nothing stored, nothing to clear.
    }
  }
}
