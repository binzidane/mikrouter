import '../core/utils/credential_cipher.dart';

class RouterModel {
  final int? id;
  final String name;
  final String host;
  final int port;
  final bool useSsl;
  final String username;
  final String password;
  final String hotspotDomain;
  final String? detectedVersion;
  final int? majorVersion;
  final bool isDefault;

  RouterModel({
    this.id,
    required this.name,
    required this.host,
    this.port = 8728,
    this.useSsl = false,
    required this.username,
    required this.password,
    this.hotspotDomain = 'http://10.0.0.1/login',
    this.detectedVersion,
    this.majorVersion,
    this.isDefault = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'host': host,
      'port': port,
      'use_ssl': useSsl ? 1 : 0,
      'username': username,
      'password': CredentialCipher.encrypt(password),
      'hotspot_domain': hotspotDomain,
      'detected_version': detectedVersion,
      'major_version': majorVersion,
      'is_default': isDefault ? 1 : 0,
    };
  }

  factory RouterModel.fromMap(Map<String, dynamic> map) {
    return RouterModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      host: map['host'] as String,
      port: map['port'] as int? ?? 8728,
      useSsl: (map['use_ssl'] as int? ?? 0) == 1,
      username: map['username'] as String,
      password: CredentialCipher.decrypt(map['password'] as String? ?? ''),
      hotspotDomain: map['hotspot_domain'] as String? ?? 'http://10.0.0.1/login',
      detectedVersion: map['detected_version'] as String?,
      majorVersion: map['major_version'] as int?,
      isDefault: (map['is_default'] as int? ?? 0) == 1,
    );
  }

  RouterModel copyWith({
    int? id,
    String? name,
    String? host,
    int? port,
    bool? useSsl,
    String? username,
    String? password,
    String? hotspotDomain,
    String? detectedVersion,
    int? majorVersion,
    bool? isDefault,
  }) {
    return RouterModel(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      useSsl: useSsl ?? this.useSsl,
      username: username ?? this.username,
      password: password ?? this.password,
      hotspotDomain: hotspotDomain ?? this.hotspotDomain,
      detectedVersion: detectedVersion ?? this.detectedVersion,
      majorVersion: majorVersion ?? this.majorVersion,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}
