import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;

class ThermalPrinterService {
  static Future<List<BluetoothInfo>> getPairedPrinters() async {
    final bool isEnabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!isEnabled) {
      throw Exception('يرجى تفعيل البلوتوث في الهاتف أولاً');
    }
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<bool> connectPrinter(String macAddress) async {
    final bool alreadyConnected = await PrintBluetoothThermal.connectionStatus;
    if (alreadyConnected) {
      await PrintBluetoothThermal.disconnect;
    }
    return await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
  }

  static Future<void> disconnectPrinter() async {
    await PrintBluetoothThermal.disconnect;
  }

  static Future<void> printVoucherWidget({
    required GlobalKey repaintBoundaryKey,
    required int paperWidthMm,
    bool cutPaper = true,
  }) async {
    final bool isConnected = await PrintBluetoothThermal.connectionStatus;
    if (!isConnected) {
      throw Exception('الطابعة الحرارية غير متصلة');
    }

    final RenderRepaintBoundary? boundary = repaintBoundaryKey.currentContext
        ?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('تعذر تجهيز صورة الكرت للطباعة');
    }

    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('فشل تحويل الكرت إلى بيانات نقطية');
    }

    final Uint8List pngBytes = byteData.buffer.asUint8List();
    final img.Image? decodedImage = img.decodeImage(pngBytes);
    if (decodedImage == null) {
      throw Exception('خطأ في فك تشفير صورة الكرت');
    }

    final int targetWidth = paperWidthMm == 80 ? 576 : 384;
    final img.Image resizedImage = img.copyResize(
      decodedImage,
      width: targetWidth,
      interpolation: img.Interpolation.linear,
    );

    final profile = await CapabilityProfile.load();
    final PaperSize paper =
        paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;
    final Generator generator = Generator(paper, profile);

    final List<int> escPosBytes = [];
    escPosBytes.addAll(generator.reset());
    escPosBytes.addAll(generator.imageRaster(resizedImage, align: PosAlign.center));
    escPosBytes.addAll(generator.feed(2));

    if (cutPaper) {
      escPosBytes.addAll(generator.cut());
    }

    final bool success = await PrintBluetoothThermal.writeBytes(escPosBytes);
    if (!success) {
      throw Exception('فشل إرسال البيانات إلى الطابعة الحرارية');
    }
  }
}
