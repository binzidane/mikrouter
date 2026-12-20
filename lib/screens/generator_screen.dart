import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/mikrotik/voucher_generator.dart';
import '../core/printing/pdf_voucher_service.dart';
import '../models/voucher_batch_model.dart';
import '../providers/app_provider.dart';
import '../widgets/thermal_voucher_widget.dart';

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key});

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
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
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final isUM = _serviceType == ServiceType.userManager;
    final currentProfiles = isUM ? provider.userManagerProfiles : provider.hotspotProfiles;

    if (_selectedProfile == null || !currentProfiles.any((p) => p.name == _selectedProfile)) {
      _selectedProfile = currentProfiles.isNotEmpty ? currentProfiles.first.name : null;
    }

    if (provider.umCustomersV6.isNotEmpty &&
        !provider.umCustomersV6.contains(_selectedCustomer)) {
      _selectedCustomer = provider.umCustomersV6.first;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('توليد دفعة كروت', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // مفتاح التبديل السريع بين Hotspot و User Manager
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
          const SizedBox(height: 14),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إعدادات الباقة والعدد', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedProfile,
                    decoration: InputDecoration(
                      labelText: isUM ? 'باقة User Manager' : 'باقة Hotspot (Profile)',
                    ),
                    items: currentProfiles
                        .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedProfile = v),
                  ),
                  if (isUM && (provider.systemInfo?.isV6 ?? true)) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _selectedCustomer,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('صيغة الكرت', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<VoucherAuthMode>(
                    value: _authMode,
                    decoration: const InputDecoration(labelText: 'نظام الدخول'),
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
                ],
              ),
            ),
          ),

          if (!isUM) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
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
              ),
            ),
          ],

          const SizedBox(height: 14),

          // معاينة حية للكرت قبل التوليد
          const Center(child: Text('معاينة الكرت', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
          const SizedBox(height: 6),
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
                  routerId: 0,
                  routerName: '',
                  serviceType: isUM ? 'userman' : 'hotspot',
                  batchComment: 'PREVIEW',
                  profileName: _selectedProfile ?? '',
                  price: _priceCtrl.text.trim(),
                  validityLabel: _validityLabelCtrl.text.trim(),
                  count: 1,
                  createdAt: '',
                ),
                settings: provider.templateSettings,
                hotspotLoginUrl: provider.activeRouter?.hotspotDomain ?? 'http://10.0.0.1/login',
              ),
            ),
          ),

          const SizedBox(height: 10),
          if (_isGenerating) ...[
            LinearProgressIndicator(value: _progressTotal > 0 ? _progressCurrent / _progressTotal : null),
            const SizedBox(height: 6),
            Text('جاري الضخ: $_progressCurrent / $_progressTotal', textAlign: TextAlign.center),
            const SizedBox(height: 10),
          ],

          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: (_isGenerating || !provider.isConnected || _selectedProfile == null)
                ? null
                : () => _startGeneration(provider),
            icon: const Icon(Icons.bolt),
            label: Text(
              isUM ? 'توليد وضخ كروت User Manager' : 'توليد وضخ كروت Hotspot',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startGeneration(AppProvider provider) async {
    setState(() {
      _isGenerating = true;
      _progressCurrent = 0;
      _progressTotal = int.tryParse(_countCtrl.text) ?? 10;
    });

    try {
      final config = VoucherGenerationConfig(
        serviceType: _serviceType,
        count: _progressTotal,
        profileName: _selectedProfile!,
        umCustomer: _selectedCustomer,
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

      final batch = await provider.generateBatch(
        config: config,
        onProgress: (curr, tot) => setState(() {
          _progressCurrent = curr;
          _progressTotal = tot;
        }),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم توليد وضخ ${batch.count} كرت بنجاح!')),
        );
        await PdfVoucherService.printOrShareBatchPdf(
          batch: batch,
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
}
