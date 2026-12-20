import 'dart:math';
import 'routeros_client.dart';
import '../database/database_helper.dart';
import '../../models/router_model.dart';
import '../../models/voucher_batch_model.dart';

enum ServiceType {
  hotspot,
  userManager,
}

enum VoucherCharset {
  numbersOnly,
  lettersOnly,
  alphanumericClean,
}

enum VoucherAuthMode {
  pinUsernameOnly,
  pinSameAsUser,
  userAndPassword,
}

class VoucherGenerationConfig {
  final ServiceType serviceType;
  final int count;
  final String profileName;
  final String umCustomer;
  final VoucherAuthMode authMode;
  final VoucherCharset charset;
  final int usernameLength;
  final int passwordLength;
  final String prefix;
  final String suffix;
  final String? limitUptime;
  final int? limitBytesTotalMb;
  final String priceLabel;
  final String validityLabel;

  VoucherGenerationConfig({
    this.serviceType = ServiceType.hotspot,
    required this.count,
    required this.profileName,
    this.umCustomer = 'admin',
    this.authMode = VoucherAuthMode.pinUsernameOnly,
    this.charset = VoucherCharset.numbersOnly,
    this.usernameLength = 6,
    this.passwordLength = 4,
    this.prefix = '',
    this.suffix = '',
    this.limitUptime,
    this.limitBytesTotalMb,
    this.priceLabel = '',
    this.validityLabel = '',
  });
}

class BatchGenerationReport {
  final VoucherBatch batch;
  final int skippedDuplicates;
  final Duration elapsed;

  BatchGenerationReport({
    required this.batch,
    required this.skippedDuplicates,
    required this.elapsed,
  });
}

class VoucherGeneratorService {
  final RouterOSClient client;
  final Random _random = Random.secure();

  VoucherGeneratorService(this.client);

  Future<BatchGenerationReport> generateAndPushBatch({
    required RouterModel router,
    required int majorVersion,
    required VoucherGenerationConfig config,
    void Function(int current, int total)? onProgress,
  }) async {
    final stopwatch = Stopwatch()..start();
    final existingUsers = await _fetchExistingUsernames(config.serviceType, majorVersion);

    final now = DateTime.now();
    final serviceTag = config.serviceType == ServiceType.userManager ? 'UM' : 'HS';
    final batchComment =
        '${serviceTag}_${now.year}${_twoDigits(now.month)}${_twoDigits(now.day)}_${_twoDigits(now.hour)}${_twoDigits(now.minute)}${_twoDigits(now.second)}';

    final List<VoucherItem> generatedItems = [];
    final Set<String> sessionGenerated = {};
    int skippedDuplicates = 0;

    final String? limitBytesStr = (config.limitBytesTotalMb != null &&
            config.limitBytesTotalMb! > 0)
        ? (config.limitBytesTotalMb! * 1024 * 1024).toString()
        : null;

    int attempts = 0;
    final int maxAttempts = config.count * 20;

    while (generatedItems.length < config.count) {
      attempts++;
      if (attempts > maxAttempts) {
        throw RouterOSException('تعذر توليد رموز فريدة كافية. يرجى زيادة طول الرمز.');
      }

      final rawUser = _generateRandomString(config.usernameLength, config.charset);
      final fullUsername = '${config.prefix}$rawUser${config.suffix}';

      if (existingUsers.contains(fullUsername) || sessionGenerated.contains(fullUsername)) {
        skippedDuplicates++;
        continue;
      }

      String password = '';
      if (config.authMode == VoucherAuthMode.pinSameAsUser) {
        password = fullUsername;
      } else if (config.authMode == VoucherAuthMode.userAndPassword) {
        password = _generateRandomString(config.passwordLength, config.charset);
      }

      if (config.serviceType == ServiceType.hotspot) {
        await _addHotspotUser(
          username: fullUsername,
          password: password,
          profileName: config.profileName,
          comment: batchComment,
          limitUptime: config.limitUptime,
          limitBytesStr: limitBytesStr,
        );
      } else if (majorVersion >= 7) {
        await _addUserManagerV7User(
          username: fullUsername,
          password: password,
          profileName: config.profileName,
          comment: batchComment,
        );
      } else {
        await _addUserManagerV6User(
          username: fullUsername,
          password: password,
          profileName: config.profileName,
          customer: config.umCustomer,
          comment: batchComment,
        );
      }

      sessionGenerated.add(fullUsername);
      generatedItems.add(VoucherItem(
        batchId: 0,
        username: fullUsername,
        password: password,
      ));

      if (onProgress != null) {
        onProgress(generatedItems.length, config.count);
      }
    }

    final batch = VoucherBatch(
      routerId: router.id ?? 0,
      routerName: router.name,
      serviceType: config.serviceType == ServiceType.userManager ? 'userman' : 'hotspot',
      batchComment: batchComment,
      profileName: config.profileName,
      price: config.priceLabel,
      validityLabel: config.validityLabel,
      count: generatedItems.length,
      createdAt: now.toIso8601String(),
      items: generatedItems,
    );

    final savedBatchId = await DatabaseHelper.instance
        .saveBatchWithVouchers(batch, generatedItems);

    stopwatch.stop();

    return BatchGenerationReport(
      batch: VoucherBatch(
        id: savedBatchId,
        routerId: batch.routerId,
        routerName: batch.routerName,
        serviceType: batch.serviceType,
        batchComment: batch.batchComment,
        profileName: batch.profileName,
        price: batch.price,
        validityLabel: batch.validityLabel,
        count: batch.count,
        createdAt: batch.createdAt,
        items: generatedItems,
      ),
      skippedDuplicates: skippedDuplicates,
      elapsed: stopwatch.elapsed,
    );
  }

  Future<VoucherBatch> addSingleUser({
    required RouterModel router,
    required int majorVersion,
    required ServiceType serviceType,
    required String username,
    required String password,
    required String profileName,
    String umCustomer = 'admin',
    String? limitUptime,
    int? limitBytesTotalMb,
    String priceLabel = '',
    String validityLabel = '',
    bool bindMacOnFirstLogin = true,
  }) async {
    final cleanUser = username.trim();
    if (cleanUser.isEmpty) {
      throw RouterOSException('يرجى إدخال اسم المستخدم أو رمز الكرت');
    }

    final now = DateTime.now();
    final serviceTag = serviceType == ServiceType.userManager ? 'UM_SINGLE' : 'HS_SINGLE';
    final comment =
        '${serviceTag}_${now.year}${_twoDigits(now.month)}${_twoDigits(now.day)}_${_twoDigits(now.hour)}${_twoDigits(now.minute)}';

    final String? limitBytesStr = (limitBytesTotalMb != null && limitBytesTotalMb > 0)
        ? (limitBytesTotalMb * 1024 * 1024).toString()
        : null;

    if (serviceType == ServiceType.hotspot) {
      await _addHotspotUser(
        username: cleanUser,
        password: password,
        profileName: profileName,
        comment: comment,
        limitUptime: limitUptime,
        limitBytesStr: limitBytesStr,
      );

      if (bindMacOnFirstLogin) {
        await _ensureHotspotProfileMacBind(profileName);
      }
    } else if (majorVersion >= 7) {
      final addCmd = [
        '/user-manager/user/add',
        '=name=$cleanUser',
        '=password=$password',
        '=comment=$comment',
      ];
      if (bindMacOnFirstLogin) {
        addCmd.add('=shared-users=1');
      }
      final addRes = await client.talk(addCmd);
      for (var s in addRes) {
        if (s['type'] == '!trap') {
          throw RouterOSException('خطأ UserManager v7 ($cleanUser): ${s['message']}');
        }
      }
      final assignRes = await client.talk([
        '/user-manager/user-profile/add',
        '=user=$cleanUser',
        '=profile=$profileName',
      ]);
      for (var s in assignRes) {
        if (s['type'] == '!trap') {
          throw RouterOSException('خطأ ربط الباقة v7 ($cleanUser): ${s['message']}');
        }
      }
    } else {
      final addCmd = [
        '/tool/user-manager/user/add',
        '=customer=$umCustomer',
        '=username=$cleanUser',
        '=password=$password',
        '=comment=$comment',
      ];
      if (bindMacOnFirstLogin) {
        addCmd.add('=caller-id-bind-on-first-use=yes');
      }
      final addRes = await client.talk(addCmd);
      for (var s in addRes) {
        if (s['type'] == '!trap') {
          throw RouterOSException('خطأ UserManager v6 ($cleanUser): ${s['message']}');
        }
      }
      await client.talk([
        '/tool/user-manager/user/create-and-activate-profile',
        '=customer=$umCustomer',
        '=numbers=$cleanUser',
        '=profile=$profileName',
      ]);
    }

    final item = VoucherItem(batchId: 0, username: cleanUser, password: password);
    final batch = VoucherBatch(
      routerId: router.id ?? 0,
      routerName: router.name,
      serviceType: serviceType == ServiceType.userManager ? 'userman' : 'hotspot',
      batchComment: comment,
      profileName: profileName,
      price: priceLabel,
      validityLabel: validityLabel,
      count: 1,
      createdAt: now.toIso8601String(),
      items: [item],
    );

    final savedBatchId = await DatabaseHelper.instance.saveBatchWithVouchers(batch, [item]);

    return VoucherBatch(
      id: savedBatchId,
      routerId: batch.routerId,
      routerName: batch.routerName,
      serviceType: batch.serviceType,
      batchComment: batch.batchComment,
      profileName: batch.profileName,
      price: batch.price,
      validityLabel: batch.validityLabel,
      count: batch.count,
      createdAt: batch.createdAt,
      items: [item],
    );
  }

  Future<void> _ensureHotspotProfileMacBind(String profileName) async {
    final res = await client.talk([
      '/ip/hotspot/user/profile/print',
      '?name=$profileName',
      '=.proplist=.id,on-login',
    ]);

    for (var item in res) {
      if (item['type'] == '!re' && item.containsKey('.id')) {
        final id = item['.id']!;
        final currentOnLogin = item['on-login'] ?? '';

        if (currentOnLogin.contains('mac-address')) return;

        const macBindScript =
            ':local u \$user; :local m \$"mac-address"; :if ([/ip hotspot user get [find name=\$u] mac-address]="") do={/ip hotspot user set [find name=\$u] mac-address=\$m;}';

        final updatedScript = currentOnLogin.trim().isEmpty
            ? macBindScript
            : '$currentOnLogin\n$macBindScript';

        await client.talk([
          '/ip/hotspot/user/profile/set',
          '=.id=$id',
          '=on-login=$updatedScript',
        ]);
      }
    }
  }

  Future<void> _addHotspotUser({
    required String username,
    required String password,
    required String profileName,
    required String comment,
    String? limitUptime,
    String? limitBytesStr,
  }) async {
    final List<String> command = [
      '/ip/hotspot/user/add',
      '=name=$username',
      '=profile=$profileName',
      '=comment=$comment',
      '=password=$password',
    ];
    if (limitUptime != null && limitUptime.trim().isNotEmpty) {
      command.add('=limit-uptime=${limitUptime.trim()}');
    }
    if (limitBytesStr != null) {
      command.add('=limit-bytes-total=$limitBytesStr');
    }
    final res = await client.talk(command);
    for (var s in res) {
      if (s['type'] == '!trap') {
        throw RouterOSException('خطأ Hotspot ($username): ${s['message']}');
      }
    }
  }

  Future<void> _addUserManagerV7User({
    required String username,
    required String password,
    required String profileName,
    required String comment,
  }) async {
    final addRes = await client.talk([
      '/user-manager/user/add',
      '=name=$username',
      '=password=$password',
      '=comment=$comment',
    ]);
    for (var s in addRes) {
      if (s['type'] == '!trap') {
        throw RouterOSException('خطأ UserManager v7 ($username): ${s['message']}');
      }
    }
    final assignRes = await client.talk([
      '/user-manager/user-profile/add',
      '=user=$username',
      '=profile=$profileName',
    ]);
    for (var s in assignRes) {
      if (s['type'] == '!trap') {
        throw RouterOSException('خطأ ربط الباقة v7 ($username): ${s['message']}');
      }
    }
  }

  Future<void> _addUserManagerV6User({
    required String username,
    required String password,
    required String profileName,
    required String customer,
    required String comment,
  }) async {
    final addRes = await client.talk([
      '/tool/user-manager/user/add',
      '=customer=$customer',
      '=username=$username',
      '=password=$password',
      '=comment=$comment',
    ]);
    for (var s in addRes) {
      if (s['type'] == '!trap') {
        throw RouterOSException('خطأ UserManager v6 ($username): ${s['message']}');
      }
    }
    await client.talk([
      '/tool/user-manager/user/create-and-activate-profile',
      '=customer=$customer',
      '=numbers=$username',
      '=profile=$profileName',
    ]);
  }

  Future<Set<String>> _fetchExistingUsernames(ServiceType type, int majorVersion) async {
    final Set<String> names = {};
    try {
      List<String> cmd;
      String key = 'name';
      if (type == ServiceType.hotspot) {
        cmd = ['/ip/hotspot/user/print', '=.proplist=name'];
      } else if (majorVersion >= 7) {
        cmd = ['/user-manager/user/print', '=.proplist=name'];
      } else {
        cmd = ['/tool/user-manager/user/print', '=.proplist=username'];
        key = 'username';
      }
      final response = await client.talk(cmd);
      for (var item in response) {
        if (item['type'] == '!re' && item.containsKey(key)) {
          names.add(item[key]!);
        }
      }
    } catch (_) {}
    return names;
  }

  String _generateRandomString(int length, VoucherCharset charset) {
    String chars;
    switch (charset) {
      case VoucherCharset.numbersOnly:
        chars = '0123456789';
        break;
      case VoucherCharset.lettersOnly:
        chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
        break;
      case VoucherCharset.alphanumericClean:
        chars = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
        break;
    }
    return List.generate(length, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');
}
