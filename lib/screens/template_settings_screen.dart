import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/database/database_helper.dart';
import '../models/template_settings_model.dart';
import '../providers/app_provider.dart';

class TemplateSettingsScreen extends StatefulWidget {
  const TemplateSettingsScreen({super.key});

  @override
  State<TemplateSettingsScreen> createState() => _TemplateSettingsScreenState();
}

class _TemplateSettingsScreenState extends State<TemplateSettingsScreen> {
  late final TextEditingController _netNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _footerCtrl;
  late final TextEditingController _colsCtrl;
  late final TextEditingController _rowsCtrl;
  late final TextEditingController _marginCtrl;
  bool _showQr = true;
  int _thermalWidth = 58;
  int _pdfTheme = 1;
  String? _logoPath;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppProvider>().templateSettings;
    _netNameCtrl = TextEditingController(text: s.networkName);
    _phoneCtrl = TextEditingController(text: s.supportPhone);
    _footerCtrl = TextEditingController(text: s.footerNote);
    _colsCtrl = TextEditingController(text: s.pdfColumns.toString());
    _rowsCtrl = TextEditingController(text: s.pdfRows.toString());
    _marginCtrl = TextEditingController(text: s.pdfMargin.toStringAsFixed(0));
    _showQr = s.showQrCode;
    _thermalWidth = s.thermalPaperWidth;
    _pdfTheme = s.pdfTheme;
    _logoPath = s.logoPath;
  }

  @override
  void dispose() {
    _netNameCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    _colsCtrl.dispose();
    _rowsCtrl.dispose();
    _marginCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تخصيص القالب والنسخ الاحتياطي', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                      if (picked != null && mounted) setState(() => _logoPath = picked.path);
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(_logoPath == null ? 'اختيار شعار الشبكة (Logo)' : 'تم اختيار الشعار (اضغط للتغيير)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _netNameCtrl, decoration: const InputDecoration(labelText: 'اسم الشبكة')),
                  const SizedBox(height: 10),
                  TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'رقم الدعم الفني')),
                  const SizedBox(height: 10),
                  TextField(controller: _footerCtrl, decoration: const InputDecoration(labelText: 'عبارة أسفل الكرت')),
                  SwitchListTile(
                    title: const Text('تضمين رمز QR للدخول التلقائي'),
                    value: _showQr,
                    onChanged: (v) => setState(() => _showQr = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إعدادات A4 PDF والحرارية', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: _pdfTheme,
                    decoration: const InputDecoration(labelText: 'تصميم قالب PDF'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('عصري (ترويسة ملونة مع السعر)')),
                      DropdownMenuItem(value: 0, child: Text('كلاسيكي (إطار بسيط مع الشعار)')),
                      DropdownMenuItem(value: 2, child: Text('اقتصادي مدمج (لأكبر عدد كروت)')),
                    ],
                    onChanged: (v) => setState(() => _pdfTheme = v!),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _colsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الأعمدة'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _rowsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الصفوف'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _marginCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الهامش'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: _thermalWidth,
                    decoration: const InputDecoration(labelText: 'مقاس الطابعة الحرارية'),
                    items: const [
                      DropdownMenuItem(value: 58, child: Text('58mm (محمولة صغيرة)')),
                      DropdownMenuItem(value: 80, child: Text('80mm (كاشير عريضة)')),
                    ],
                    onChanged: (v) => setState(() => _thermalWidth = v!),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('النسخ الاحتياطي والأمان', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text(
                    'كلمات مرور الراوترات مشفّرة محلياً داخل قاعدة البيانات.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final backupFile = await DatabaseHelper.instance.createBackupFile();
                          await Share.shareXFiles(
                            [XFile(backupFile.path)],
                            text: 'نسخة احتياطية لتطبيق كروت مايكروتك Pro',
                          );
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تعذر إنشاء النسخة: $e'), backgroundColor: Colors.red),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.backup),
                      label: const Text('تصدير نسخة احتياطية (SQLite)'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              final updated = TemplateSettings(
                networkName: _netNameCtrl.text.trim(),
                supportPhone: _phoneCtrl.text.trim(),
                footerNote: _footerCtrl.text.trim(),
                logoPath: _logoPath,
                showQrCode: _showQr,
                pdfColumns: int.tryParse(_colsCtrl.text) ?? 4,
                pdfRows: int.tryParse(_rowsCtrl.text) ?? 10,
                pdfTheme: _pdfTheme,
                pdfMargin: (double.tryParse(_marginCtrl.text) ?? 10.0).clamp(4.0, 30.0),
                thermalPaperWidth: _thermalWidth,
              );
              await context.read<AppProvider>().updateTemplateSettings(updated);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حفظ إعدادات القالب بنجاح')),
                );
              }
            },
            child: const Text('حفظ الإعدادات'),
          ),
        ],
      ),
    );
  }
}
