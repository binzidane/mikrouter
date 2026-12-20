import 'package:flutter/material.dart';
import '../core/database/database_helper.dart';
import '../core/mikrotik/routeros_client.dart';
import '../core/mikrotik/mikrotik_service.dart';
import '../core/mikrotik/voucher_generator.dart';
import '../core/mikrotik/mikrotik_cleanup_service.dart';
import '../models/router_model.dart';
import '../models/voucher_batch_model.dart';
import '../models/template_settings_model.dart';

class AppProvider extends ChangeNotifier {
  List<RouterModel> routers = [];
  RouterModel? activeRouter;
  RouterSystemInfo? systemInfo;
  List<MikrotikProfile> hotspotProfiles = [];
  List<MikrotikProfile> userManagerProfiles = [];
  List<String> umCustomersV6 = ['admin'];
  Map<String, int> stats = {'totalHotspot': 0, 'activeHotspot': 0, 'totalUserMan': 0};
  List<VoucherBatch> batches = [];
  TemplateSettings templateSettings = TemplateSettings();

  bool isConnecting = false;
  bool isConnected = false;
  String? connectionError;

  Future<void> initApp() async {
    templateSettings = await DatabaseHelper.instance.getTemplateSettings();
    await loadRouters();
    await loadBatches();
  }

  Future<void> loadRouters() async {
    routers = await DatabaseHelper.instance.getAllRouters();
    activeRouter = await DatabaseHelper.instance.getDefaultRouter();
    notifyListeners();
  }

  Future<void> loadBatches() async {
    batches = await DatabaseHelper.instance.getAllBatches();
    notifyListeners();
  }

  Future<bool> connectToRouter(RouterModel router) async {
    isConnecting = true;
    connectionError = null;
    notifyListeners();

    final client = RouterOSClient(
      host: router.host,
      port: router.port,
      useSsl: router.useSsl,
    );

    try {
      await client.connect();
      await client.login(router.username, router.password);

      final service = MikrotikService(client);
      final info = await service.detectSystemInfo();
      final hsProfiles = await service.getHotspotProfiles();
      final umProfiles = await service.getUserManagerProfiles(info.majorVersion);
      final customers = info.isV6
          ? await service.getUserManagerCustomersV6()
          : ['admin'];
      final fetchedStats = await service.getDashboardStats(info.majorVersion);

      final updatedRouter = router.copyWith(
        detectedVersion: info.version,
        majorVersion: info.majorVersion,
        isDefault: true,
      );
      if (updatedRouter.id != null) {
        await DatabaseHelper.instance.updateRouter(updatedRouter);
      }

      activeRouter = updatedRouter;
      systemInfo = info;
      hotspotProfiles = hsProfiles;
      userManagerProfiles = umProfiles;
      umCustomersV6 = customers;
      stats = fetchedStats;
      isConnected = true;

      await loadRouters();
      await client.disconnect();
      isConnecting = false;
      notifyListeners();
      return true;
    } catch (e) {
      isConnected = false;
      systemInfo = null;
      connectionError = e.toString().replaceFirst('RouterOSException: ', '');
      await client.disconnect();
      isConnecting = false;
      notifyListeners();
      return false;
    }
  }

  void disconnectSession() {
    isConnected = false;
    systemInfo = null;
    hotspotProfiles = [];
    userManagerProfiles = [];
    notifyListeners();
  }

  Future<List<ActiveUser>> fetchActiveUsers() async {
    if (activeRouter == null) throw Exception('لا يوجد راوتر متصل');

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      final service = MikrotikService(client);
      final users = await service.getActiveHotspotUsers();
      stats['activeHotspot'] = users.length;
      notifyListeners();
      return users;
    } finally {
      await client.disconnect();
    }
  }

  Future<void> kickActiveUser(String activeId) async {
    if (activeRouter == null) throw Exception('لا يوجد راوتر متصل');

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      final service = MikrotikService(client);
      await service.disconnectActiveHotspotUser(activeId);
    } finally {
      await client.disconnect();
    }
  }

  Future<void> blockMacAndKick(String activeId, String mac, String username) async {
    if (activeRouter == null) throw Exception('لا يوجد راوتر متصل');

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      final service = MikrotikService(client);
      await service.blockHotspotMacAndKick(activeId, mac, username);
    } finally {
      await client.disconnect();
    }
  }

  Future<List<UserManagerUser>> fetchUserManagerUsers() async {
    if (activeRouter == null || systemInfo == null) throw Exception('لا يوجد راوتر متصل');

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      final service = MikrotikService(client);
      final users = await service.getUserManagerUsers(systemInfo!.majorVersion);
      stats['totalUserMan'] = users.length;
      notifyListeners();
      return users;
    } finally {
      await client.disconnect();
    }
  }

  Future<void> resetUmUserMac(String id) async {
    if (activeRouter == null || systemInfo == null) throw Exception('لا يوجد راوتر متصل');
    final client = RouterOSClient(host: activeRouter!.host, port: activeRouter!.port, useSsl: activeRouter!.useSsl);
    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      await MikrotikService(client).resetUserManagerMac(id, systemInfo!.majorVersion);
    } finally {
      await client.disconnect();
    }
  }

  Future<void> toggleUmUserDisabled(String id, bool disabled) async {
    if (activeRouter == null || systemInfo == null) throw Exception('لا يوجد راوتر متصل');
    final client = RouterOSClient(host: activeRouter!.host, port: activeRouter!.port, useSsl: activeRouter!.useSsl);
    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      await MikrotikService(client).setUserManagerDisabled(id, disabled, systemInfo!.majorVersion);
    } finally {
      await client.disconnect();
    }
  }

  Future<void> removeUmUser(String id) async {
    if (activeRouter == null || systemInfo == null) throw Exception('لا يوجد راوتر متصل');
    final client = RouterOSClient(host: activeRouter!.host, port: activeRouter!.port, useSsl: activeRouter!.useSsl);
    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);
      await MikrotikService(client).deleteUserManagerUser(id, systemInfo!.majorVersion);
    } finally {
      await client.disconnect();
    }
  }

  Future<VoucherBatch> createSingleUser({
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
    if (activeRouter == null || systemInfo == null) {
      throw Exception('يرجى تسجيل الدخول إلى الراوتر أولاً');
    }

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);

      final generator = VoucherGeneratorService(client);
      final batch = await generator.addSingleUser(
        router: activeRouter!,
        majorVersion: systemInfo!.majorVersion,
        serviceType: serviceType,
        username: username,
        password: password,
        profileName: profileName,
        umCustomer: umCustomer,
        limitUptime: limitUptime,
        limitBytesTotalMb: limitBytesTotalMb,
        priceLabel: priceLabel,
        validityLabel: validityLabel,
        bindMacOnFirstLogin: bindMacOnFirstLogin,
      );

      final service = MikrotikService(client);
      stats = await service.getDashboardStats(systemInfo!.majorVersion);
      await loadBatches();
      notifyListeners();
      return batch;
    } finally {
      await client.disconnect();
    }
  }

  Future<BatchGenerationReport> generateBatch({
    required VoucherGenerationConfig config,
    void Function(int current, int total)? onProgress,
  }) async {
    if (activeRouter == null || systemInfo == null) {
      throw Exception('يرجى تسجيل الدخول إلى الراوتر أولاً');
    }

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);

      final generator = VoucherGeneratorService(client);
      final report = await generator.generateAndPushBatch(
        router: activeRouter!,
        majorVersion: systemInfo!.majorVersion,
        config: config,
        onProgress: onProgress,
      );

      final service = MikrotikService(client);
      stats = await service.getDashboardStats(systemInfo!.majorVersion);
      await loadBatches();
      notifyListeners();
      return report;
    } finally {
      await client.disconnect();
    }
  }

  Future<int> cleanupExpiredHotspotUsers() async {
    if (activeRouter == null || systemInfo == null) throw Exception('لا يوجد راوتر متصل');

    final client = RouterOSClient(
      host: activeRouter!.host,
      port: activeRouter!.port,
      useSsl: activeRouter!.useSsl,
    );

    try {
      await client.connect();
      await client.login(activeRouter!.username, activeRouter!.password);

      final cleanup = MikrotikCleanupService(client);
      final deletedCount = await cleanup.deleteExpiredHotspotVouchers();

      final service = MikrotikService(client);
      stats = await service.getDashboardStats(systemInfo!.majorVersion);
      notifyListeners();
      return deletedCount;
    } finally {
      await client.disconnect();
    }
  }

  Future<int> deleteBatchEverywhere(VoucherBatch batch, {bool fromRouter = true}) async {
    int deletedFromRouter = 0;
    if (fromRouter && activeRouter != null) {
      final client = RouterOSClient(
        host: activeRouter!.host,
        port: activeRouter!.port,
        useSsl: activeRouter!.useSsl,
      );
      try {
        await client.connect();
        await client.login(activeRouter!.username, activeRouter!.password);
        final cleanup = MikrotikCleanupService(client);
        deletedFromRouter = await cleanup.deleteBatchFromRouter(
          batchComment: batch.batchComment,
          isUserManager: batch.isUserManager,
          majorVersion: systemInfo?.majorVersion ?? activeRouter!.majorVersion ?? 6,
        );
      } finally {
        await client.disconnect();
      }
    }

    if (batch.id != null) {
      await DatabaseHelper.instance.deleteBatchLocal(batch.id!);
      await loadBatches();
    }
    return deletedFromRouter;
  }

  Future<void> updateTemplateSettings(TemplateSettings newSettings) async {
    await DatabaseHelper.instance.saveTemplateSettings(newSettings);
    templateSettings = newSettings;
    notifyListeners();
  }
}
