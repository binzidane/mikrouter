import 'dart:io';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/voucher_batch_model.dart';
import '../models/template_settings_model.dart';

class ThermalVoucherWidget extends StatelessWidget {
  final VoucherItem voucher;
  final VoucherBatch batch;
  final TemplateSettings settings;
  final String hotspotLoginUrl;

  const ThermalVoucherWidget({
    super.key,
    required this.voucher,
    required this.batch,
    required this.settings,
    required this.hotspotLoginUrl,
  });

  @override
  Widget build(BuildContext context) {
    final qrData = voucher.buildQrLoginUrl(hotspotLoginUrl);

    return Container(
      width: 310,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black, width: 2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (settings.logoPath != null && File(settings.logoPath!).existsSync())
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Image.file(
                File(settings.logoPath!),
                height: 44,
                fit: BoxFit.contain,
              ),
            ),
          Text(
            settings.networkName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const Divider(color: Colors.black, thickness: 1.4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              border: Border.all(color: Colors.black, width: 1.4),
              borderRadius: BorderRadius.circular(6),
            ),
            child: voucher.isSingleCode
                ? Column(
                    children: [
                      const Text(
                        'رمز الدخول',
                        style: TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        voucher.username,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Text(
                        'المستخدم: ${voucher.username}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'كلمة المرور: ${voucher.password}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              if (batch.price.isNotEmpty)
                Text(
                  'السعر: ${batch.price}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              if (batch.validityLabel.isNotEmpty)
                Text(
                  batch.validityLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
            ],
          ),
          if (settings.showQrCode) ...[
            const SizedBox(height: 6),
            QrImageView(
              data: qrData,
              version: QrVersions.auto,
              size: 120,
              backgroundColor: Colors.white,
            ),
            Text(
              settings.footerNote,
              style: const TextStyle(fontSize: 11, color: Colors.black87),
            ),
          ],
          if (settings.supportPhone.isNotEmpty) ...[
            const Divider(color: Colors.black54),
            Text(
              'الدعم الفني: ${settings.supportPhone}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
