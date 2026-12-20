import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/voucher_batch_model.dart';

class CsvExportService {
  /// تصدير دفعة كروت إلى ملف CSV ومشاركتها
  static Future<File> exportAndShareBatch(VoucherBatch batch) async {
    final buffer = StringBuffer();
    buffer.writeln('username,password,profile,price,validity,service,batch');

    for (final item in batch.items) {
      final u = _escape(item.username);
      final p = _escape(item.password);
      final pr = _escape(batch.profileName);
      final price = _escape(batch.price);
      final val = _escape(batch.validityLabel);
      final svc = _escape(batch.serviceType);
      final cm = _escape(batch.batchComment);
      buffer.writeln('$u,$p,$pr,$price,$val,$svc,$cm');
    }

    final dir = await getTemporaryDirectory();
    final safeName = batch.batchComment.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}/$safeName.csv');
    await file.writeAsString(buffer.toString());

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'تصدير دفعة ${batch.batchComment} (${batch.count} كرت)',
    );
    return file;
  }

  static String _escape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
