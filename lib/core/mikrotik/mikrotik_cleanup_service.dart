import 'routeros_client.dart';

class MikrotikCleanupService {
  final RouterOSClient client;

  MikrotikCleanupService(this.client);

  Future<int> deleteExpiredHotspotVouchers() async {
    final response = await client.talk([
      '/ip/hotspot/user/print',
      '=.proplist=.id,name,uptime,limit-uptime,bytes-in,bytes-out,limit-bytes-total',
    ]);

    final List<String> expiredIds = [];

    for (var item in response) {
      if (item['type'] != '!re') continue;
      final id = item['.id'];
      final name = item['name'] ?? '';
      if (id == null || name == 'default-trial') continue;

      bool isExpired = false;
      final limitUptimeStr = item['limit-uptime'];
      if (limitUptimeStr != null && limitUptimeStr.isNotEmpty) {
        final limitSec = _parseMikrotikDuration(limitUptimeStr);
        final usedSec = _parseMikrotikDuration(item['uptime'] ?? '0s');
        if (limitSec > 0 && usedSec >= limitSec) isExpired = true;
      }

      if (!isExpired) {
        final limitBytes = int.tryParse(item['limit-bytes-total'] ?? '0') ?? 0;
        if (limitBytes > 0) {
          final bytesIn = int.tryParse(item['bytes-in'] ?? '0') ?? 0;
          final bytesOut = int.tryParse(item['bytes-out'] ?? '0') ?? 0;
          if ((bytesIn + bytesOut) >= limitBytes) isExpired = true;
        }
      }

      if (isExpired) expiredIds.add(id);
    }

    if (expiredIds.isEmpty) return 0;

    await client.talk([
      '/ip/hotspot/user/remove',
      '=.id=${expiredIds.join(',')}',
    ]);

    return expiredIds.length;
  }

  Future<int> deleteBatchFromRouter({
    required String batchComment,
    required bool isUserManager,
    required int majorVersion,
  }) async {
    final String basePath = !isUserManager
        ? '/ip/hotspot/user'
        : (majorVersion >= 7 ? '/user-manager/user' : '/tool/user-manager/user');

    final response = await client.talk([
      '$basePath/print',
      '?comment=$batchComment',
      '=.proplist=.id',
    ]);

    final List<String> idsToDelete = [];
    for (var item in response) {
      if (item['type'] == '!re' && item.containsKey('.id')) {
        idsToDelete.add(item['.id']!);
      }
    }

    if (idsToDelete.isEmpty) return 0;

    await client.talk([
      '$basePath/remove',
      '=.id=${idsToDelete.join(',')}',
    ]);

    return idsToDelete.length;
  }

  int _parseMikrotikDuration(String duration) {
    if (duration.isEmpty) return 0;
    int totalSeconds = 0;

    final weeksMatch = RegExp(r'(\d+)w').firstMatch(duration);
    if (weeksMatch != null) totalSeconds += int.parse(weeksMatch.group(1)!) * 7 * 86400;

    final daysMatch = RegExp(r'(\d+)d').firstMatch(duration);
    if (daysMatch != null) totalSeconds += int.parse(daysMatch.group(1)!) * 86400;

    final hoursMatch = RegExp(r'(\d+)h').firstMatch(duration);
    if (hoursMatch != null) totalSeconds += int.parse(hoursMatch.group(1)!) * 3600;

    final minsMatch = RegExp(r'(\d+)m').firstMatch(duration);
    if (minsMatch != null) totalSeconds += int.parse(minsMatch.group(1)!) * 60;

    final secsMatch = RegExp(r'(\d+)s').firstMatch(duration);
    if (secsMatch != null) totalSeconds += int.parse(secsMatch.group(1)!);

    final colonMatch = RegExp(r'(\d+):(\d+):(\d+)').firstMatch(duration);
    if (colonMatch != null) {
      totalSeconds += int.parse(colonMatch.group(1)!) * 3600;
      totalSeconds += int.parse(colonMatch.group(2)!) * 60;
      totalSeconds += int.parse(colonMatch.group(3)!);
    }

    return totalSeconds;
  }
}
