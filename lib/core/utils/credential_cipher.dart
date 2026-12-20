import 'dart:convert';

/// تشفير خفيف محلي لكلمات مرور الراوترات لمنع حفظها كنص صريح داخل SQLite
class CredentialCipher {
  static const String _prefix = 'ENC:';
  static const List<int> _key = [77, 105, 107, 114, 111, 84, 105, 107, 52, 48];

  static String encrypt(String plain) {
    if (plain.isEmpty || plain.startsWith(_prefix)) return plain;
    final bytes = utf8.encode(plain);
    final out = List<int>.generate(
      bytes.length,
      (i) => bytes[i] ^ _key[i % _key.length],
    );
    return '$_prefix${base64Encode(out)}';
  }

  static String decrypt(String stored) {
    if (!stored.startsWith(_prefix)) return stored;
    try {
      final raw = base64Decode(stored.substring(_prefix.length));
      final out = List<int>.generate(
        raw.length,
        (i) => raw[i] ^ _key[i % _key.length],
      );
      return utf8.decode(out);
    } catch (_) {
      return stored;
    }
  }
}
