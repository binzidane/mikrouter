import 'routeros_client.dart';

class RouterSystemInfo {
  final String version;
  final int majorVersion;
  final String boardName;
  final String architecture;
  final double cpuPercent;
  final double memoryPercent;
  final String freeMemory;
  final String totalMemory;
  final String uptime;

  RouterSystemInfo({
    required this.version,
    required this.majorVersion,
    required this.boardName,
    required this.architecture,
    required this.cpuPercent,
    required this.memoryPercent,
    required this.freeMemory,
    required this.totalMemory,
    required this.uptime,
  });

  bool get isV7 => majorVersion >= 7;
  bool get isV6 => majorVersion == 6;
}

class MikrotikProfile {
  final String id;
  final String name;
  final String? price;
  final String? validity;
  final String? rateLimit;

  MikrotikProfile({
    required this.id,
    required this.name,
    this.price,
    this.validity,
    this.rateLimit,
  });
}

class ActiveUser {
  final String id;
  final String username;
  final String address;
  final String macAddress;
  final String uptime;
  final int bytesInRaw;
  final int bytesOutRaw;
  final String bytesIn;
  final String bytesOut;
  final String serviceType;

  ActiveUser({
    required this.id,
    required this.username,
    required this.address,
    required this.macAddress,
    required this.uptime,
    required this.bytesInRaw,
    required this.bytesOutRaw,
    required this.bytesIn,
    required this.bytesOut,
    this.serviceType = 'hotspot',
  });

  int get totalBytes => bytesInRaw + bytesOutRaw;
}

class UserManagerUser {
  final String id;
  final String username;
  final String password;
  final String comment;
  final bool disabled;
  final String callerId;

  UserManagerUser({
    required this.id,
    required this.username,
    required this.password,
    required this.comment,
    required this.disabled,
    required this.callerId,
  });
}

class MikrotikService {
  final RouterOSClient client;

  MikrotikService(this.client);

  Future<RouterSystemInfo> detectSystemInfo() async {
    final response = await client.talk(['/system/resource/print']);

    for (var item in response) {
      if (item['type'] == '!re') {
        final rawVersion = item['version'] ?? '0.0';
        final majorMatch = RegExp(r'^(\d+)').firstMatch(rawVersion);
        final major = majorMatch != null ? int.parse(majorMatch.group(1)!) : 6;

        final cpu = double.tryParse(item['cpu-load'] ?? '0') ?? 0;
        final freeMem = int.tryParse(item['free-memory'] ?? '0') ?? 0;
        final totalMem = int.tryParse(item['total-memory'] ?? '1') ?? 1;
        final memUsedPercent =
            totalMem > 0 ? ((totalMem - freeMem) / totalMem) * 100 : 0.0;

        return RouterSystemInfo(
          version: rawVersion.split(' ').first,
          majorVersion: major,
          boardName: item['board-name'] ?? 'MikroTik',
          architecture: item['architecture-name'] ?? '-',
          cpuPercent: cpu.clamp(0, 100),
          memoryPercent: memUsedPercent.clamp(0, 100),
          freeMemory: _formatBytes(freeMem),
          totalMemory: _formatBytes(totalMem),
          uptime: item['uptime'] ?? '-',
        );
      }
    }
    throw RouterOSException('تعذر قراءة معلومات النظام من الراوتر');
  }

  Future<List<MikrotikProfile>> getHotspotProfiles() async {
    final response = await client.talk(['/ip/hotspot/user/profile/print']);
    final List<MikrotikProfile> profiles = [];
    for (var item in response) {
      if (item['type'] == '!re') {
        profiles.add(MikrotikProfile(
          id: item['.id'] ?? '',
          name: item['name'] ?? 'default',
          rateLimit: item['rate-limit'],
        ));
      }
    }
    return profiles;
  }

  Future<List<MikrotikProfile>> getUserManagerProfiles(int majorVersion) async {
    final List<MikrotikProfile> profiles = [];
    try {
      final path = majorVersion >= 7
          ? '/user-manager/profile/print'
          : '/tool/user-manager/profile/print';
      final response = await client.talk([path]);
      for (var item in response) {
        if (item['type'] == '!re') {
          profiles.add(MikrotikProfile(
            id: item['.id'] ?? '',
            name: item['name'] ?? 'default',
            price: item['price'],
            validity: item['validity'],
          ));
        }
      }
    } catch (_) {}
    return profiles;
  }

  Future<List<String>> getUserManagerCustomersV6() async {
    final List<String> customers = [];
    try {
      final response = await client.talk(['/tool/user-manager/customer/print']);
      for (var item in response) {
        if (item['type'] == '!re' && item.containsKey('login')) {
          customers.add(item['login']!);
        }
      }
    } catch (_) {}
    if (customers.isEmpty) customers.add('admin');
    return customers;
  }

  Future<List<UserManagerUser>> getUserManagerUsers(int majorVersion) async {
    final List<UserManagerUser> users = [];
    final isV7 = majorVersion >= 7;
    final path = isV7 ? '/user-manager/user/print' : '/tool/user-manager/user/print';
    final nameKey = isV7 ? 'name' : 'username';

    final response = await client.talk([
      path,
      '=.proplist=.id,$nameKey,password,comment,disabled,caller-id',
    ]);

    for (var item in response) {
      if (item['type'] == '!re') {
        users.add(UserManagerUser(
          id: item['.id'] ?? '',
          username: item[nameKey] ?? '-',
          password: item['password'] ?? '',
          comment: item['comment'] ?? '',
          disabled: item['disabled'] == 'true',
          callerId: item['caller-id'] ?? '',
        ));
      }
    }
    return users;
  }

  Future<void> resetUserManagerMac(String id, int majorVersion) async {
    final path = majorVersion >= 7
        ? '/user-manager/user/set'
        : '/tool/user-manager/user/set';
    await client.talk([
      path,
      '=.id=$id',
      '=caller-id=',
    ]);
  }

  Future<void> setUserManagerDisabled(String id, bool disabled, int majorVersion) async {
    final path = majorVersion >= 7
        ? '/user-manager/user/set'
        : '/tool/user-manager/user/set';
    await client.talk([
      path,
      '=.id=$id',
      '=disabled=${disabled ? 'yes' : 'no'}',
    ]);
  }

  Future<void> deleteUserManagerUser(String id, int majorVersion) async {
    final path = majorVersion >= 7
        ? '/user-manager/user/remove'
        : '/tool/user-manager/user/remove';
    await client.talk([
      path,
      '=.id=$id',
    ]);
  }

  Future<Map<String, int>> getDashboardStats(int majorVersion) async {
    int totalHotspot = 0;
    int activeHotspot = 0;
    int totalUserMan = 0;

    try {
      final usersRes = await client.talk(['/ip/hotspot/user/print', '=count-only=']);
      for (var item in usersRes) {
        if (item['type'] == '!done' && item.containsKey('ret')) {
          totalHotspot = int.tryParse(item['ret']!) ?? 0;
        }
      }
    } catch (_) {}

    try {
      final activeRes = await client.talk(['/ip/hotspot/active/print', '=count-only=']);
      for (var item in activeRes) {
        if (item['type'] == '!done' && item.containsKey('ret')) {
          activeHotspot = int.tryParse(item['ret']!) ?? 0;
        }
      }
    } catch (_) {}

    try {
      final umPath = majorVersion >= 7
          ? '/user-manager/user/print'
          : '/tool/user-manager/user/print';
      final umRes = await client.talk([umPath, '=count-only=']);
      for (var item in umRes) {
        if (item['type'] == '!done' && item.containsKey('ret')) {
          totalUserMan = int.tryParse(item['ret']!) ?? 0;
        }
      }
    } catch (_) {}

    return {
      'totalHotspot': totalHotspot,
      'activeHotspot': activeHotspot,
      'totalUserMan': totalUserMan,
    };
  }

  Future<List<ActiveUser>> getActiveHotspotUsers() async {
    final response = await client.talk([
      '/ip/hotspot/active/print',
      '=.proplist=.id,user,address,mac-address,uptime,bytes-in,bytes-out',
    ]);

    final List<ActiveUser> activeUsers = [];
    for (var item in response) {
      if (item['type'] == '!re') {
        final bIn = int.tryParse(item['bytes-in'] ?? '0') ?? 0;
        final bOut = int.tryParse(item['bytes-out'] ?? '0') ?? 0;
        activeUsers.add(ActiveUser(
          id: item['.id'] ?? '',
          username: item['user'] ?? '-',
          address: item['address'] ?? '-',
          macAddress: item['mac-address'] ?? '-',
          uptime: item['uptime'] ?? '-',
          bytesInRaw: bIn,
          bytesOutRaw: bOut,
          bytesIn: formatBytes(bIn),
          bytesOut: formatBytes(bOut),
          serviceType: 'hotspot',
        ));
      }
    }
    return activeUsers;
  }

  Future<void> disconnectActiveHotspotUser(String activeId) async {
    await client.talk([
      '/ip/hotspot/active/remove',
      '=.id=$activeId',
    ]);
  }

  Future<void> blockHotspotMacAndKick(String activeId, String macAddress, String username) async {
    await client.talk([
      '/ip/hotspot/ip-binding/add',
      '=mac-address=$macAddress',
      '=type=blocked',
      '=comment=Blocked_$username',
    ]);
    await disconnectActiveHotspotUser(activeId);
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    if (bytes >= 1024 * 1024 * 1024) {
      final gb = bytes / (1024 * 1024 * 1024);
      return '${gb.toStringAsFixed(2)} GB';
    }
    final mb = bytes / (1024 * 1024);
    if (mb < 1) {
      final kb = bytes / 1024;
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  String _formatBytes(int bytes) => formatBytes(bytes);
}
