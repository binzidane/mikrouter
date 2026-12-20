import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/voucher_batch_model.dart';
import '../../models/template_settings_model.dart';

class PdfVoucherService {
  static Future<void> printOrShareBatchPdf({
    required VoucherBatch batch,
    required TemplateSettings settings,
    required String hotspotLoginUrl,
  }) async {
    final pdfBytes = await generateBatchPdfBytes(
      batch: batch,
      settings: settings,
      hotspotLoginUrl: hotspotLoginUrl,
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: '${batch.batchComment}.pdf',
    );
  }

  static Future<Uint8List> generateBatchPdfBytes({
    required VoucherBatch batch,
    required TemplateSettings settings,
    required String hotspotLoginUrl,
  }) async {
    final pdf = pw.Document();
    final fontRegular = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();

    pw.MemoryImage? logoImage;
    if (settings.logoPath != null && settings.logoPath!.isNotEmpty) {
      final file = File(settings.logoPath!);
      if (await file.exists()) {
        logoImage = pw.MemoryImage(await file.readAsBytes());
      }
    }

    final int cols = settings.pdfColumns.clamp(2, 6);
    final int rows = settings.pdfRows.clamp(4, 15);
    final int itemsPerPage = cols * rows;

    final double pageMargin = settings.pdfMargin.clamp(4.0, 30.0);
    const double cellSpacing = 4.0;
    final double availableHeight =
        PdfPageFormat.a4.height - (pageMargin * 2) - (cellSpacing * (rows - 1));
    final double rowHeight = availableHeight / rows;

    final List<List<VoucherItem>> pages = [];
    for (int i = 0; i < batch.items.length; i += itemsPerPage) {
      final end = (i + itemsPerPage < batch.items.length)
          ? i + itemsPerPage
          : batch.items.length;
      pages.add(batch.items.sublist(i, end));
    }

    for (final pageItems in pages) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(pageMargin),
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
          build: (pw.Context context) {
            final List<pw.Widget> rowWidgets = [];

            for (int r = 0; r < rows; r++) {
              final int startIndex = r * cols;
              if (startIndex >= pageItems.length) break;

              final List<pw.Widget> cellWidgets = [];
              for (int c = 0; c < cols; c++) {
                final int itemIndex = startIndex + c;
                if (itemIndex < pageItems.length) {
                  cellWidgets.add(
                    pw.Expanded(
                      child: pw.SizedBox(
                        height: rowHeight,
                        child: _buildCardByTheme(
                          voucher: pageItems[itemIndex],
                          batch: batch,
                          settings: settings,
                          hotspotLoginUrl: hotspotLoginUrl,
                          logoImage: logoImage,
                        ),
                      ),
                    ),
                  );
                } else {
                  cellWidgets.add(
                    pw.Expanded(
                      child: pw.SizedBox(height: rowHeight),
                    ),
                  );
                }

                if (c < cols - 1) {
                  cellWidgets.add(pw.SizedBox(width: cellSpacing));
                }
              }

              rowWidgets.add(
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: cellWidgets,
                ),
              );

              if (r < rows - 1 && (startIndex + cols) < pageItems.length) {
                rowWidgets.add(pw.SizedBox(height: cellSpacing));
              }
            }

            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: rowWidgets,
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  static pw.Widget _buildCardByTheme({
    required VoucherItem voucher,
    required VoucherBatch batch,
    required TemplateSettings settings,
    required String hotspotLoginUrl,
    pw.MemoryImage? logoImage,
  }) {
    final qrData = voucher.buildQrLoginUrl(hotspotLoginUrl);
    final isModern = settings.pdfTheme == 1;
    final isCompact = settings.pdfTheme == 2;
    final accentColor = batch.isUserManager
        ? PdfColor.fromHex('#3730A3')
        : PdfColor.fromHex('#0F766E');

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
          color: isCompact ? PdfColors.grey500 : accentColor,
          width: isCompact ? 0.6 : 0.9,
          style: pw.BorderStyle.dashed,
        ),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        children: [
          if (isModern)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              decoration: pw.BoxDecoration(
                color: accentColor,
                borderRadius: const pw.BorderRadius.only(
                  topLeft: pw.Radius.circular(3),
                  topRight: pw.Radius.circular(3),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      settings.networkName,
                      style: pw.TextStyle(
                        fontSize: 6.2,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  if (batch.price.isNotEmpty)
                    pw.Text(
                      batch.price,
                      style: pw.TextStyle(
                        fontSize: 6.0,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.amber200,
                      ),
                    ),
                ],
              ),
            ),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    flex: 3,
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (!isModern)
                          pw.Row(
                            children: [
                              if (logoImage != null) ...[
                                pw.Image(logoImage, width: 12, height: 12),
                                pw.SizedBox(width: 2),
                              ],
                              pw.Expanded(
                                child: pw.Text(
                                  settings.networkName,
                                  style: pw.TextStyle(
                                    fontSize: 6.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: accentColor,
                                  ),
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        pw.Container(
                          width: double.infinity,
                          padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.grey100,
                            borderRadius: pw.BorderRadius.circular(2),
                            border: pw.Border.all(color: PdfColors.grey300, width: 0.4),
                          ),
                          child: voucher.isSingleCode
                              ? pw.Center(
                                  child: pw.Text(
                                    voucher.username,
                                    textDirection: pw.TextDirection.ltr,
                                    style: pw.TextStyle(
                                      fontSize: isCompact ? 8.2 : 9.0,
                                      fontWeight: pw.FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                )
                              : pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text(
                                      'U: ${voucher.username}',
                                      textDirection: pw.TextDirection.ltr,
                                      style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold),
                                    ),
                                    pw.Text(
                                      'P: ${voucher.password}',
                                      textDirection: pw.TextDirection.ltr,
                                      style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold),
                                    ),
                                  ],
                                ),
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            if (!isModern && batch.price.isNotEmpty)
                              pw.Text(
                                batch.price,
                                style: pw.TextStyle(
                                  fontSize: 5.8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.red800,
                                ),
                              ),
                            if (batch.validityLabel.isNotEmpty)
                              pw.Text(
                                batch.validityLabel,
                                style: const pw.TextStyle(fontSize: 5.4, color: PdfColors.grey800),
                              ),
                          ],
                        ),
                        if (settings.supportPhone.isNotEmpty && !isCompact)
                          pw.Text(
                            'الدعم: ${settings.supportPhone}',
                            style: const pw.TextStyle(fontSize: 4.8, color: PdfColors.grey600),
                          ),
                      ],
                    ),
                  ),
                  if (settings.showQrCode) ...[
                    pw.SizedBox(width: 3),
                    pw.Container(
                      width: 30,
                      height: 30,
                      child: pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: qrData,
                        drawText: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
