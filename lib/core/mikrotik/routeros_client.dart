import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class RouterOSException implements Exception {
  final String message;
  RouterOSException(this.message);

  @override
  String toString() => 'RouterOSException: $message';
}

class RouterOSClient {
  final String host;
  final int port;
  final bool useSsl;
  final Duration timeout;

  Socket? _socket;
  final List<int> _buffer = [];
  StreamSubscription? _subscription;
  Completer<void>? _dataCompleter;

  RouterOSClient({
    required this.host,
    this.port = 8728,
    this.useSsl = false,
    this.timeout = const Duration(seconds: 8),
  });

  bool get isConnected => _socket != null;

  Future<void> connect() async {
    try {
      if (useSsl) {
        _socket = await SecureSocket.connect(
          host,
          port,
          timeout: timeout,
          onBadCertificate: (_) => true,
        );
      } else {
        _socket = await Socket.connect(host, port, timeout: timeout);
      }

      _socket!.setOption(SocketOption.tcpNoDelay, true);

      _subscription = _socket!.listen(
        (Uint8List data) {
          _buffer.addAll(data);
          if (_dataCompleter != null && !_dataCompleter!.isCompleted) {
            _dataCompleter!.complete();
          }
        },
        onError: (_) => disconnect(),
        onDone: () => disconnect(),
      );
    } catch (e) {
      throw RouterOSException('تعذر الاتصال بالراوتر ($host:$port): تأكد من الشبكة ومنفذ API');
    }
  }

  Future<void> login(String username, String password) async {
    if (!isConnected) await connect();

    final response = await talk([
      '/login',
      '=name=$username',
      '=password=$password',
    ]);

    for (var sentence in response) {
      if (sentence['type'] == '!trap') {
        throw RouterOSException(
            sentence['message'] ?? 'اسم المستخدم أو كلمة المرور غير صحيحة');
      }
      if (sentence['type'] == '!done' && sentence.containsKey('ret')) {
        final String challengeHex = sentence['ret']!;
        final String hashedPassword = _encodeOldPassword(password, challengeHex);

        final legacyResponse = await talk([
          '/login',
          '=name=$username',
          '=response=$hashedPassword',
        ]);

        for (var legSentence in legacyResponse) {
          if (legSentence['type'] == '!trap') {
            throw RouterOSException(
                legSentence['message'] ?? 'فشل تسجيل الدخول (Legacy Auth)');
          }
        }
      }
    }
  }

  String _encodeOldPassword(String password, String hexChallenge) {
    final List<int> challengeBytes = [];
    for (int i = 0; i < hexChallenge.length; i += 2) {
      challengeBytes.add(int.parse(hexChallenge.substring(i, i + 2), radix: 16));
    }
    final List<int> payload = [0, ...utf8.encode(password), ...challengeBytes];
    final digest = md5.convert(payload);
    return '00${digest.toString()}';
  }

  Future<List<Map<String, String>>> talk(List<String> words) async {
    if (!isConnected) {
      throw RouterOSException('لا يوجد اتصال نشط بالراوتر');
    }

    for (final word in words) {
      _writeWord(word);
    }
    _socket!.add([0]);
    await _socket!.flush();

    final List<Map<String, String>> result = [];

    while (true) {
      final sentenceWords = await _readSentence();
      if (sentenceWords.isEmpty) continue;

      final Map<String, String> parsed = {'type': sentenceWords.first};
      for (int i = 1; i < sentenceWords.length; i++) {
        final w = sentenceWords[i];
        if (w.startsWith('=')) {
          final eqIndex = w.indexOf('=', 1);
          if (eqIndex != -1) {
            final key = w.substring(1, eqIndex);
            final val = w.substring(eqIndex + 1);
            parsed[key] = val;
          }
        }
      }

      result.add(parsed);

      if (parsed['type'] == '!done' || parsed['type'] == '!fatal') {
        break;
      }
    }

    return result;
  }

  void _writeWord(String word) {
    final bytes = utf8.encode(word);
    final len = bytes.length;
    final List<int> lengthBytes = [];

    if (len < 0x80) {
      lengthBytes.add(len);
    } else if (len < 0x4000) {
      final l = len | 0x8000;
      lengthBytes.add((l >> 8) & 0xFF);
      lengthBytes.add(l & 0xFF);
    } else if (len < 0x200000) {
      final l = len | 0xC00000;
      lengthBytes.add((l >> 16) & 0xFF);
      lengthBytes.add((l >> 8) & 0xFF);
      lengthBytes.add(l & 0xFF);
    } else if (len < 0x10000000) {
      final l = len | 0xE0000000;
      lengthBytes.add((l >> 24) & 0xFF);
      lengthBytes.add((l >> 16) & 0xFF);
      lengthBytes.add((l >> 8) & 0xFF);
      lengthBytes.add(l & 0xFF);
    } else {
      lengthBytes.add(0xF0);
      lengthBytes.add((len >> 24) & 0xFF);
      lengthBytes.add((len >> 16) & 0xFF);
      lengthBytes.add((len >> 8) & 0xFF);
      lengthBytes.add(len & 0xFF);
    }

    _socket!.add(lengthBytes);
    _socket!.add(bytes);
  }

  Future<List<String>> _readSentence() async {
    final List<String> words = [];
    while (true) {
      final len = await _readLength();
      if (len == 0) break;
      final wordBytes = await _readBytes(len);
      words.add(utf8.decode(wordBytes, allowMalformed: true));
    }
    return words;
  }

  Future<int> _readLength() async {
    final firstByte = (await _readBytes(1))[0];
    if ((firstByte & 0x80) == 0x00) {
      return firstByte;
    } else if ((firstByte & 0xC0) == 0x80) {
      final secondByte = (await _readBytes(1))[0];
      return ((firstByte & ~0xC0) << 8) + secondByte;
    } else if ((firstByte & 0xE0) == 0xC0) {
      final bytes = await _readBytes(2);
      return ((firstByte & ~0xE0) << 16) + (bytes[0] << 8) + bytes[1];
    } else if ((firstByte & 0xF0) == 0xE0) {
      final bytes = await _readBytes(3);
      return ((firstByte & ~0xF0) << 24) +
          (bytes[0] << 16) +
          (bytes[1] << 8) +
          bytes[2];
    } else if (firstByte == 0xF0) {
      final bytes = await _readBytes(4);
      return (bytes[0] << 24) + (bytes[1] << 16) + (bytes[2] << 8) + bytes[3];
    }
    throw RouterOSException('خطأ في قراءة طول البيانات من الراوتر');
  }

  Future<List<int>> _readBytes(int count) async {
    while (_buffer.length < count) {
      _dataCompleter = Completer<void>();
      await _dataCompleter!.future.timeout(
        timeout,
        onTimeout: () => throw RouterOSException('انتهت مهلة انتظار الرد من الراوتر'),
      );
    }
    final result = _buffer.sublist(0, count);
    _buffer.removeRange(0, count);
    return result;
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    await _socket?.close();
    _socket = null;
    _buffer.clear();
  }
}
