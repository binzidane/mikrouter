import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/database/database_helper.dart';
import '../core/printing/pdf_voucher_service.dart';
import '../core/utils/csv_export_service.dart';
import '../providers/app_provider.dart';
import '../widgets/thermal_print_sheet.dart';

class BatchesScreen extends StatefulWidget {
  const BatchesScreen({super.key});

  @override
  State<BatchesScreen> createState() => _BatchesScreenState();
}

class _BatchesScreenState extends State<BatchesScreen> {
  String _serviceFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final filtered = provider.batches.where((b) {
      if (_serviceFilter == 'all') return true;
      return b.serviceType == _serviceFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('سجل الدفعات والطباعة', style: TextStyle(fontWeight: FontWeight.bold))),
      body: Column(
        children: [
          if (provider.batches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(
                children: [
                  _filterChip('الكل', 'all'),
                  const SizedBox(width: 8),
                  _filterChip('Hotspot', 'hotspot'),
                  const SizedBox(width: 8),
                  _filterChip('User Manager', 'userman'),
                ],
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      provider.batches.isEmpty
                          ? 'لا توجد دفعات محفوظة بعد'
                          : 'لا توجد دفعات مطابقة للتصفية الحالية',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final batch = filtered[index];
                      final isUM = batch.isUserManager;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isUM ? Colors.indigo.shade50 : Colors.teal.shade50,
                            child: Icon(
                              isUM ? Icons.manage_accounts : Icons.wifi_tethering,
                              color: isUM ? Colors.indigo : Colors.teal,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(batch.batchComment, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isUM ? Colors.indigo : Colors.teal,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isUM ? 'UM' : 'HS',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text('${batch.count} كرت • ${batch.profileName} • ${batch.routerName}'),
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) async {
                              final fullBatch = await DatabaseHelper.instance.getBatchWithItems(batch.id!);
                              if (fullBatch == null || !context.mounted) return;

                              if (action == 'pdf') {
                                await PdfVoucherService.printOrShareBatchPdf(
                                  batch: fullBatch,
                                  settings: provider.templateSettings,
                                  hotspotLoginUrl: provider.activeRouter?.hotspotDomain ?? 'http://10.0.0.1/login',
                                );
                              } else if (action == 'thermal') {
                                showThermalPrintSheet(context, fullBatch, provider);
                              } else if (action == 'csv') {
                                await CsvExportService.exportAndShareBatch(fullBatch);
                              } else if (action == 'delete') {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: const Text('حذف الدفعة'),
                                    content: Text('سيتم حذف دفعة "${batch.batchComment}" (${batch.count} كرت) من السجل والراوتر. هل تريد المتابعة؟'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dCtx, false),
                                        child: const Text('إلغاء'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                        onPressed: () => Navigator.pop(dCtx, true),
                                        child: const Text('حذف'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true) return;
                                final deleted = await provider.deleteBatchEverywhere(batch);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('تم حذف الدفعة ($deleted كرت من الراوتر)')),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'pdf', child: ListTile(dense: true, leading: Icon(Icons.picture_as_pdf, color: Colors.red), title: Text('طباعة PDF A4'))),
                              PopupMenuItem(value: 'thermal', child: ListTile(dense: true, leading: Icon(Icons.print, color: Colors.teal), title: Text('طباعة حرارية بلوتوث'))),
                              PopupMenuItem(value: 'csv', child: ListTile(dense: true, leading: Icon(Icons.table_chart, color: Colors.green), title: Text('تصدير CSV ومشاركة'))),
                              PopupMenuItem(value: 'delete', child: ListTile(dense: true, leading: Icon(Icons.delete_outline, color: Colors.red), title: Text('حذف الدفعة'))),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _serviceFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _serviceFilter = value),
    );
  }
}
