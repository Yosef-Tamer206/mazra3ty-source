import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The Gemini key lives on the phone, never inside the APK.
///
/// He pastes it once in the assistant sheet; it is kept in Android's
/// keystore-backed storage and can be replaced at any time.
class AssistantKeyStore {
  AssistantKeyStore._();

  static const String _name = 'gemini_api_key';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static Future<String?> read() async {
    final value = await _storage.read(key: _name);
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static Future<void> save(String key) =>
      _storage.write(key: _name, value: key.trim());

  static Future<void> clear() => _storage.delete(key: _name);
}
