class VoucherItem {
  final int? id;
  final int batchId;
  final String username;
  final String password;

  VoucherItem({
    this.id,
    required this.batchId,
    required this.username,
    this.password = '',
  });

  bool get isSingleCode => password.isEmpty || password == username;

  String buildQrLoginUrl(String hotspotLoginUrl) {
    final cleanBase = hotspotLoginUrl.endsWith('/')
        ? hotspotLoginUrl.substring(0, hotspotLoginUrl.length - 1)
        : hotspotLoginUrl;
    if (password.isEmpty) {
      return '$cleanBase?username=${Uri.encodeComponent(username)}';
    }
    return '$cleanBase?username=${Uri.encodeComponent(username)}&password=${Uri.encodeComponent(password)}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'batch_id': batchId,
      'username': username,
      'password': password,
    };
  }

  factory VoucherItem.fromMap(Map<String, dynamic> map) {
    return VoucherItem(
      id: map['id'] as int?,
      batchId: map['batch_id'] as int,
      username: map['username'] as String,
      password: map['password'] as String? ?? '',
    );
  }
}

class VoucherBatch {
  final int? id;
  final int routerId;
  final String routerName;
  final String serviceType;
  final String batchComment;
  final String profileName;
  final String price;
  final String validityLabel;
  final int count;
  final String createdAt;
  final List<VoucherItem> items;

  VoucherBatch({
    this.id,
    required this.routerId,
    required this.routerName,
    this.serviceType = 'hotspot',
    required this.batchComment,
    required this.profileName,
    this.price = '',
    this.validityLabel = '',
    required this.count,
    required this.createdAt,
    this.items = const [],
  });

  bool get isUserManager => serviceType == 'userman';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'router_id': routerId,
      'router_name': routerName,
      'service_type': serviceType,
      'batch_comment': batchComment,
      'profile_name': profileName,
      'price': price,
      'validity_label': validityLabel,
      'count': count,
      'created_at': createdAt,
    };
  }

  factory VoucherBatch.fromMap(Map<String, dynamic> map, {List<VoucherItem> items = const []}) {
    return VoucherBatch(
      id: map['id'] as int?,
      routerId: map['router_id'] as int,
      routerName: map['router_name'] as String,
      serviceType: map['service_type'] as String? ?? 'hotspot',
      batchComment: map['batch_comment'] as String,
      profileName: map['profile_name'] as String,
      price: map['price'] as String? ?? '',
      validityLabel: map['validity_label'] as String? ?? '',
      count: map['count'] as int,
      createdAt: map['created_at'] as String,
      items: items,
    );
  }
}
