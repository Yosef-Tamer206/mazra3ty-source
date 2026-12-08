import 'dart:math';

/// Generates a random RFC 4122 version 4 UUID.
///
/// The Supabase schema stores ids as `uuid`, so client-generated ids must be
/// real UUIDs (not timestamp strings) or PostgREST rejects the write with
/// 22P02 "invalid input syntax for type uuid".
String newId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}
