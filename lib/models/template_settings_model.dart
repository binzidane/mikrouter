class TemplateSettings {
  final String networkName;
  final String supportPhone;
  final String footerNote;
  final String? logoPath;
  final bool showQrCode;
  final int pdfColumns;
  final int pdfRows;
  final int pdfTheme;
  final double pdfMargin;
  final int thermalPaperWidth;

  TemplateSettings({
    this.networkName = 'شبكة الواي فاي السريعة',
    this.supportPhone = '',
    this.footerNote = 'امسح رمز QR للدخول التلقائي',
    this.logoPath,
    this.showQrCode = true,
    this.pdfColumns = 4,
    this.pdfRows = 10,
    this.pdfTheme = 1,
    this.pdfMargin = 10.0,
    this.thermalPaperWidth = 58,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': 1,
      'network_name': networkName,
      'support_phone': supportPhone,
      'footer_note': footerNote,
      'logo_path': logoPath,
      'show_qr_code': showQrCode ? 1 : 0,
      'pdf_columns': pdfColumns,
      'pdf_rows': pdfRows,
      'pdf_theme': pdfTheme,
      'pdf_margin': pdfMargin,
      'thermal_paper_width': thermalPaperWidth,
    };
  }

  factory TemplateSettings.fromMap(Map<String, dynamic> map) {
    return TemplateSettings(
      networkName: map['network_name'] as String? ?? 'شبكة الواي فاي السريعة',
      supportPhone: map['support_phone'] as String? ?? '',
      footerNote: map['footer_note'] as String? ?? 'امسح رمز QR للدخول التلقائي',
      logoPath: map['logo_path'] as String?,
      showQrCode: (map['show_qr_code'] as int? ?? 1) == 1,
      pdfColumns: map['pdf_columns'] as int? ?? 4,
      pdfRows: map['pdf_rows'] as int? ?? 10,
      pdfTheme: map['pdf_theme'] as int? ?? 1,
      pdfMargin: (map['pdf_margin'] as num?)?.toDouble() ?? 10.0,
      thermalPaperWidth: map['thermal_paper_width'] as int? ?? 58,
    );
  }
}
