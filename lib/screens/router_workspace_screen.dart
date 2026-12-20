import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/mikrotik/voucher_generator.dart';
import '../core/printing/pdf_voucher_service.dart';
import '../models/voucher_batch_model.dart';
import '../providers/app_provider.dart';
import '../widgets/active_users_sheet.dart';
import '../widgets/thermal_print_sheet.dart';
import '../widgets/thermal_voucher_widget.dart';
import '../widgets/user_manager_sheet.dart';

class RouterWorkspaceScreen extends StatefulWidget {
  final VoidCallback onBackToRouters;

  const RouterWorkspaceScreen({
    super.key,
    required this.onBackToRouters,
  });

  @override
  State<RouterWorkspaceScreen> createState() => _RouterWorkspaceScreenState();
}

class _RouterWorkspaceScreenState extends State<RouterWorkspaceScreen> {
  ServiceType _serviceType = ServiceType.hotspot;
  String? _selectedProfile;
  String _selectedCustomer = 'admin';

  final _countCtrl = TextEditingController(text: '40');
  final _userLenCtrl = TextEditingController(text: '6');
  final _passLenCtrl = TextEditingController(text: '4');
  final _prefixCtrl = TextEditingController();
  final _uptimeCtrl = TextEditingController();
  final _dataMbCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '200 ريال');
  final _validityLabelCtrl = TextEditingController(text: '24 ساعة');

  VoucherAuthMode _authMode = VoucherAuthMode.pinUsernameOnly;
  VoucherCharset _charset = VoucherCharset.numbersOnly;

  bool _isGenerating = false;
  int _progressCurrent = 0;
  int _progressTotal = 0;

  @override
  void dispose() {
    _countCtrl.dispose();
    _userLenCtrl.dispose();
    _passLenCtrl.dispose();
    _prefixCtrl.dispose();
    _uptimeCtrl.dispose();
    _dataMbCtrl.dispose();
    _priceCtrl.dispose();
    _validityLabelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    if (!provider.isConnected || provider.activeRouter == null || provider.systemInfo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('الأجهزة والطباعة', style: TextStyle(fontWeight: FontWeight.bold))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_open_rounded, size: 60, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                const Text(
                  'سجّل الدخول إلى راوتر أولاً',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'بعد تسجيل الدخول ستظهر معلومات الجهاز، المشتركون الحاليون، إدارة User Manager، وأدوات توليد وطباعة الكروت.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: widget.onBackToRouters,
                  icon: const Icon(Icons.router),
                  label: const Text('الذهاب إلى شاشة الراوترات'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final router = provider.activeRouter!;
    final info = provider.systemInfo!;
    final isUM = _serviceType == ServiceType.userManager;
    final currentProfiles = isUM ? provider.userManagerProfiles : provider.hotspotProfiles;

    final validSelectedProfile =
        currentProfiles.any((p) => p.name == _selectedProfile)
            ? _selectedProfile
            : (currentProfiles.isNotEmpty ? currentProfiles.first.name : null);

    final validCustomer = provider.umCustomersV6.contains(_selectedCustomer)
        ? _selectedCustomer
        : (provider.umCustomersV6.isNotEmpty ? provider.umCustomersV6.first : 'admin');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(router.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text('${info.boardName} • RouterOS v${info.version}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'تحديث معلومات الجهاز',
            onPressed: provider.isConnecting ? null : () => provider.connectToRouter(router),
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'تبديل أو فصل الراوتر',
            onPressed: () {
              provider.disconnectSession();
              widget.onBackToRouters();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF115E59)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'المعمارية: ${info.architecture} • التشغيل: ${info.uptime}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: info.isV7 ? Colors.indigoAccent : Colors.amber.shade700,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        info.isV7 ? 'RouterOS v7' : 'RouterOS v6',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _gaugeTile('المعالج CPU', info.cpuPercent, Colors.amberAccent),
                    _gaugeTile('الذاكرة RAM', info.memoryPercent, Colors.lightBlueAccent),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(child: _statBox('Hotspot', '${provider.stats['totalHotspot'] ?? 0}', Icons.wifi_tethering, Colors.teal)),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showUserManagerUsersSheet(context, provider),
                  child: _statBox('UserMan', '${provider.stats['totalUserMan'] ?? 0}', Icons.manage_accounts, Colors.indigo, subtitle: 'إدارة'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showActiveUsersSheet(context, provider),
                  child: _statBox('المتصلون', '${provider.stats['activeHotspot'] ?? 0}', Icons.people, Colors.green, subtitle: 'عرض'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          SegmentedButton<ServiceType>(
            segments: const [
              ButtonSegment(
                value: ServiceType.hotspot,
                icon: Icon(Icons.wifi_tethering),
                label: Text('Hotspot'),
              ),
              ButtonSegment(
                value: ServiceType.userManager,
                icon: Icon(Icons.manage_accounts),
                label: Text('User Manager'),
              ),
            ],
            selected: {_serviceType},
            onSelectionChanged: (set) => setState(() {
              _serviceType = set.first;
              _selectedProfile = null;
            }),
          ),
          const SizedBox(height: 10),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _isGenerating || validSelectedProfile == null
                ? null
                : () => _showSingleUserDialog(context, provider, validSelectedProfile, validCustomer),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('إضافة مستخدم واحد فقط (مع ربط الماك)'),
          ),
          const SizedBox(height: 10),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إعدادات الدفعة والطباعة', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: validSelectedProfile,
                    decoration: InputDecoration(
                      labelText: isUM ? 'باقة User Manager' : 'باقة Hotspot (Profile)',
                    ),
                    items: currentProfiles
                        .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedProfile = v),
                  ),
                  if (isUM && info.isV6) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: validCustomer,
                      decoration: const InputDecoration(labelText: 'العميل (Customer - v6)'),
                      items: provider.umCustomersV6
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedCustomer = v ?? 'admin'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _countCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'عدد الكروت'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _prefixCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'بادئة الرمز'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<VoucherAuthMode>(
                    value: _authMode,
                    decoration: const InputDecoration(labelText: 'نظام الكرت'),
                    items: const [
                      DropdownMenuItem(value: VoucherAuthMode.pinUsernameOnly, child: Text('رمز واحد فقط (بدون كلمة مرور)')),
                      DropdownMenuItem(value: VoucherAuthMode.pinSameAsUser, child: Text('رمز واحد (المستخدم = كلمة المرور)')),
                      DropdownMenuItem(value: VoucherAuthMode.userAndPassword, child: Text('اسم مستخدم + كلمة مرور')),
                    ],
                    onChanged: (v) => setState(() => _authMode = v!),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<VoucherCharset>(
                    value: _charset,
                    decoration: const InputDecoration(labelText: 'تركيبة الرموز'),
                    items: const [
                      DropdownMenuItem(value: VoucherCharset.numbersOnly, child: Text('أرقام فقط (0-9)')),
                      DropdownMenuItem(value: VoucherCharset.alphanumericClean, child: Text('أرقام وحروف (بدون 0/O و 1/I)')),
                      DropdownMenuItem(value: VoucherCharset.lettersOnly, child: Text('حروف فقط (A-Z)')),
                    ],
                    onChanged: (v) => setState(() => _charset = v!),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _userLenCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'طول الرمز'),
                        ),
                      ),
                      if (_authMode == VoucherAuthMode.userAndPassword) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _passLenCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'طول كلمة المرور'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _priceCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'السعر للطباعة'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _validityLabelCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'الصلاحية الظاهرة'),
                        ),
                      ),
                    ],
                  ),
                  if (!isUM) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _uptimeCtrl,
                            decoration: const InputDecoration(labelText: 'حد الوقت (1d / 12h)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _dataMbCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'حد البيانات (MB)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          const Center(child: Text('معاينة الكرت', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
          const SizedBox(height: 4),
          Center(
            child: Transform.scale(
              scale: 0.85,
              child: ThermalVoucherWidget(
                voucher: VoucherItem(
                  batchId: 0,
                  username: '${_prefixCtrl.text.trim()}847291',
                  password: _authMode == VoucherAuthMode.userAndPassword ? '3914' : '',
                ),
                batch: VoucherBatch(
                  routerId: router.id ?? 0,
                  routerName: router.name,
                  serviceType: isUM ? 'userman' : 'hotspot',
                  batchComment: 'PREVIEW',
                  profileName: validSelectedProfile ?? '',
                  price: _priceCtrl.text.trim(),
                  validityLabel: _validityLabelCtrl.text.trim(),
                  count: 1,
                  createdAt: '',
                ),
                settings: provider.templateSettings,
                hotspotLoginUrl: router.hotspotDomain,
              ),
            ),
          ),

          if (_isGenerating) ...[
            LinearProgressIndicator(value: _progressTotal > 0 ? _progressCurrent / _progressTotal : null),
            const SizedBox(height: 6),
            Text('جاري التوليد والضخ: $_progressCurrent / $_progressTotal', textAlign: TextAlign.center),
            const SizedBox(height: 10),
          ],

          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: (_isGenerating || validSelectedProfile == null)
                      ? null
                      : () => _generateAndPrint(provider, validSelectedProfile, validCustomer, printMode: 'pdf'),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('توليد وطباعة PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: (_isGenerating || validSelectedProfile == null)
                      ? null
                      : () => _generateAndPrint(provider, validSelectedProfile, validCustomer, printMode: 'thermal'),
                  icon: const Icon(Icons.print),
                  label: const Text('توليد وحراري', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),

          if (!isUM) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                foregroundColor: Colors.red.shade700,
              ),
              onPressed: _isGenerating
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dCtx) => AlertDialog(
                          title: const Text('تنظيف الكروت المنتهية'),
                          content: const Text('سيتم حذف جميع كروت Hotspot التي انتهى وقتها أو حجم بياناتها من الراوتر. هل تريد المتابعة؟'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx, false),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: Colors.red),
                              onPressed: () => Navigator.pop(dCtx, true),
                              child: const Text('تنظيف الآن'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                      final deleted = await provider.cleanupExpiredHotspotUsers();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تم حذف $deleted كرت منتهي الصلاحية من الراوتر')),
                        );
                      }
                    },
              icon: const Icon(Icons.cleaning_services_outlined),
              label: const Text('تنظيف وحذف كروت Hotspot المنتهية'),
            ),
          ],
        ],
      ),
    );
  }

  void _showSingleUserDialog(
    BuildContext context,
    AppProvider provider,
    String profileName,
    String customer,
  ) {
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool bindMac = true;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            _serviceType == ServiceType.userManager
                ? 'إضافة مستخدم User Manager'
                : 'إضافة مستخدم Hotspot',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: userCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المستخدم / رمز الكرت',
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور (اتركها فارغة لكرت بدون رمز)',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('ربط بالماك أدرس عند أول تسجيل دخول'),
                  subtitle: const Text('يمنع استخدام الكرت من جهاز آخر بعد أول دخول'),
                  value: bindMac,
                  onChanged: (v) => setDialogState(() => bindMac = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        final batch = await provider.createSingleUser(
                          serviceType: _serviceType,
                          username: userCtrl.text.trim(),
                          password: passCtrl.text,
                          profileName: profileName,
                          umCustomer: customer,
                          limitUptime: _uptimeCtrl.text.trim(),
                          limitBytesTotalMb: int.tryParse(_dataMbCtrl.text.trim()),
                          priceLabel: _priceCtrl.text.trim(),
                          validityLabel: _validityLabelCtrl.text.trim(),
                          bindMacOnFirstLogin: bindMac,
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تم إنشاء المستخدم "${userCtrl.text.trim()}" بنجاح')),
                          );
                          showThermalPrintSheet(context, batch, provider);
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
                          );
                        }
                      }
                    },
              icon: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check),
              label: const Text('إضافة وطباعة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateAndPrint(
    AppProvider provider,
    String profileName,
    String customer, {
    required String printMode,
  }) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isGenerating = true;
      _progressCurrent = 0;
      _progressTotal = (int.tryParse(_countCtrl.text) ?? 10).clamp(1, 500);
    });

    try {
      final config = VoucherGenerationConfig(
        serviceType: _serviceType,
        count: _progressTotal,
        profileName: profileName,
        umCustomer: customer,
        authMode: _authMode,
        charset: _charset,
        usernameLength: int.tryParse(_userLenCtrl.text) ?? 6,
        passwordLength: int.tryParse(_passLenCtrl.text) ?? 4,
        prefix: _prefixCtrl.text.trim(),
        limitUptime: _uptimeCtrl.text.trim(),
        limitBytesTotalMb: int.tryParse(_dataMbCtrl.text.trim()),
        priceLabel: _priceCtrl.text.trim(),
        validityLabel: _validityLabelCtrl.text.trim(),
      );

      final report = await provider.generateBatch(
        config: config,
        onProgress: (curr, tot) {
          if (mounted) {
            setState(() {
              _progressCurrent = curr;
              _progressTotal = tot;
            });
          }
        },
      );

      if (!mounted) return;
      final secs = (report.elapsed.inMilliseconds / 1000).toStringAsFixed(1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم إضافة ${report.batch.count} كرت في $secs ث (المستبعد للتكرار: ${report.skippedDuplicates})',
          ),
        ),
      );

      if (printMode == 'thermal') {
        showThermalPrintSheet(context, report.batch, provider);
      } else {
        await PdfVoucherService.printOrShareBatchPdf(
          batch: report.batch,
          settings: provider.templateSettings,
          hotspotLoginUrl: provider.activeRouter!.hotspotDomain,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Widget _gaugeTile(String label, double percent, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: percent / 100,
                strokeWidth: 4.5,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              Center(
                child: Text(
                  '${percent.toInt()}%',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }

  Widget _statBox(String label, String value, IconData icon, Color color, {String? subtitle}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            if (subtitle != null)
              Text(subtitle, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
