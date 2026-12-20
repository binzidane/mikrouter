import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../core/printing/thermal_printer_service.dart';
import '../models/voucher_batch_model.dart';
import '../providers/app_provider.dart';
import 'thermal_voucher_widget.dart';

void showThermalPrintSheet(
  BuildContext context,
  VoucherBatch batch,
  AppProvider provider,
) {
  if (batch.items.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('لا توجد كروت داخل هذه الدفعة للطباعة')),
    );
    return;
  }

  final GlobalKey voucherKey = GlobalKey();
  int currentIndex = 0;
  BluetoothInfo? selectedPrinter;
  List<BluetoothInfo> pairedPrinters = [];
  bool isPrintingBatch = false;
  bool stopRequested = false;
  bool loadedPrinters = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        if (!loadedPrinters) {
          loadedPrinters = true;
          ThermalPrinterService.getPairedPrinters().then((list) {
            if (ctx.mounted) {
              setSheetState(() {
                pairedPrinters = list;
                if (list.isNotEmpty) selectedPrinter = list.first;
              });
            }
          }).catchError((_) {});
        }

        final currentVoucher = batch.items[currentIndex];
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'الطباعة الحرارية (${currentIndex + 1} / ${batch.items.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 10),
              if (pairedPrinters.isNotEmpty)
                DropdownButtonFormField<BluetoothInfo>(
                  value: selectedPrinter,
                  decoration: const InputDecoration(labelText: 'اختر الطابعة الحرارية'),
                  items: pairedPrinters
                      .map((p) => DropdownMenuItem(value: p, child: Text(p.name)))
                      .toList(),
                  onChanged: isPrintingBatch ? null : (v) => setSheetState(() => selectedPrinter = v),
                ),
              const SizedBox(height: 10),
              RepaintBoundary(
                key: voucherKey,
                child: ThermalVoucherWidget(
                  voucher: currentVoucher,
                  batch: batch,
                  settings: provider.templateSettings,
                  hotspotLoginUrl: provider.activeRouter?.hotspotDomain ?? 'http://10.0.0.1/login',
                ),
              ),
              const SizedBox(height: 8),
              if (isPrintingBatch) ...[
                LinearProgressIndicator(value: (currentIndex + 1) / batch.items.length),
                const SizedBox(height: 6),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios),
                    onPressed: currentIndex > 0 && !isPrintingBatch
                        ? () => setSheetState(() => currentIndex--)
                        : null,
                  ),
                  Text('كرت #${currentIndex + 1}'),
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios),
                    onPressed: currentIndex < batch.items.length - 1 && !isPrintingBatch
                        ? () => setSheetState(() => currentIndex++)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (isPrintingBatch)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => setSheetState(() => stopRequested = true),
                    icon: const Icon(Icons.stop),
                    label: const Text('إيقاف الطباعة'),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: selectedPrinter == null
                            ? null
                            : () async {
                                try {
                                  await ThermalPrinterService.connectPrinter(selectedPrinter!.macAdress);
                                  await ThermalPrinterService.printVoucherWidget(
                                    repaintBoundaryKey: voucherKey,
                                    paperWidthMm: provider.templateSettings.thermalPaperWidth,
                                  );
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(content: Text('$e'), backgroundColor: Colors.red),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.print),
                        label: const Text('طباعة الكرت'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: selectedPrinter == null
                            ? null
                            : () async {
                                setSheetState(() {
                                  isPrintingBatch = true;
                                  stopRequested = false;
                                });
                                try {
                                  await ThermalPrinterService.connectPrinter(selectedPrinter!.macAdress);
                                  for (int i = currentIndex; i < batch.items.length; i++) {
                                    if (stopRequested) break;
                                    setSheetState(() => currentIndex = i);
                                    await Future.delayed(const Duration(milliseconds: 250));
                                    await ThermalPrinterService.printVoucherWidget(
                                      repaintBoundaryKey: voucherKey,
                                      paperWidthMm: provider.templateSettings.thermalPaperWidth,
                                      cutPaper: i == batch.items.length - 1 || stopRequested,
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(content: Text('$e'), backgroundColor: Colors.red),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) setSheetState(() => isPrintingBatch = false);
                                }
                              },
                        icon: const Icon(Icons.layers),
                        label: const Text('طباعة الدفعة'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    ),
  );
}
