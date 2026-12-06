import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';
import 'archive_screen.dart';
import '../widgets/expert_letterhead.dart';

class ColorInspectionScreen extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final int? serverId;
  final bool viewOnly;
  const ColorInspectionScreen({
    super.key,
    this.initialData,
    this.serverId,
    this.viewOnly = false,
  });

  @override
  State<ColorInspectionScreen> createState() => _ColorInspectionScreenState();
}

class _ColorInspectionScreenState extends State<ColorInspectionScreen> {
  static const _apiUrl = 'https://esalatcar.ir/api.php';
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, SignatureController> _signatures = {};
  final Map<String, String> _colors = {};
  final List<String> _parts = const [
    'شاسی و سینی',
    'سقف خودرو',
    'کاپوت جلو',
    'صندوق عقب',
    'گلگیر جلو سمت راننده',
    'گلگیر جلو سمت شاگرد',
    'درب جلو سمت راننده',
    'درب جلو سمت شاگرد',
    'درب عقب سمت راننده',
    'درب عقب سمت شاگرد',
    'گلگیر عقب سمت راننده',
    'گلگیر عقب سمت شاگرد'
  ];
  final List<String> _statuses = const ['سالم', 'رنگ‌شده', 'تعویض‌شده', 'بررسی نشد'];
  bool _saving = false;
  bool _showElectronicSignature = false;
  String _selectedLogo = 'vokala';
  int? _serverId;

  @override
  void initState() {
    super.initState();
    _serverId = widget.serverId;
    _selectedLogo = widget.initialData?['letterhead_logo']?.toString() == 'kj' ? 'kj' : 'vokala';
    for (final id in [
      'expertName',
      'expertField',
      'caseNumber',
      'tarikh',
      'visitTime',
      'kilometer',
      'name',
      'phone',
      'vehicleType',
      'model',
      'pelak',
      'shasi',
      'motorNumber',
      'notes',
      'inspection',
      'contactInfo'
    ]) {
      _fields[id] = TextEditingController(text: widget.initialData?[id]?.toString() ?? '');
    }
    _signatures['customer'] =
        SignatureController(penStrokeWidth: 2, penColor: const Color(0xff1a237e));
    _signatures['expert'] =
        SignatureController(penStrokeWidth: 2, penColor: const Color(0xff1a237e));
    final storedSignatureFlag = widget.initialData?['expert_electronic_signature'];
    final savedExpertSignature =
        (widget.initialData?['signatures'] as Map?)?['expert']?.toString() ?? '';
    if (storedSignatureFlag != null) {
      _showElectronicSignature = ['1', 'true', 'yes'].contains(
        storedSignatureFlag.toString().toLowerCase(),
      );
    } else if (savedExpertSignature.isNotEmpty) {
      _showElectronicSignature = true;
    } else {
      ExpertLetterheadPreferences.isSignatureEnabled().then((enabled) {
        if (mounted && widget.initialData == null) {
          setState(() => _showElectronicSignature = enabled);
        }
      });
    }
    final colors = Map<String, dynamic>.from(widget.initialData?['colors'] as Map? ?? {});
    for (final part in _parts) {
      _colors[part] = colors[part]?.toString() ?? 'بررسی نشد';
    }
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    for (final signature in _signatures.values) {
      signature.dispose();
    }
    super.dispose();
  }

  Future<Uint8List?> _signaturePng(SignatureController controller) async {
    if (controller.isEmpty) return null;
    return controller.toPngBytes();
  }

  Map<String, dynamic> _data() {
    final signatures = Map<String, dynamic>.from(
      widget.initialData?['signatures'] as Map? ?? {},
    );
    if (!_showElectronicSignature) signatures.remove('expert');
    return {
      for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
      'colors': _colors,
      'signatures': signatures,
      'expert_electronic_signature': _showElectronicSignature ? '1' : '0',
      'letterhead_logo': _selectedLogo,
      'id': _serverId ?? 0,
    };
  }

  Future<void> _save() async {
    if (widget.viewOnly || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final record = _data();
      for (final entry in _signatures.entries) {
        if (entry.key == 'expert' && !_showElectronicSignature) continue;
        final png = await _signaturePng(entry.value);
        if (png != null) {
          (record['signatures'] as Map<String, dynamic>)[entry.key] =
              'data:image/png;base64,${base64Encode(png)}';
        }
      }
      final customerSignature =
          (record['signatures'] as Map)['customer']?.toString() ?? '';
      if (customerSignature.isEmpty) {
        throw Exception('امضای مشتری الزامی است. امضای الکترونیکی کارشناس اختیاری است.');
      }
      final prefs = await SharedPreferences.getInstance();
      final sid = prefs.getString('PHPSESSID');
      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_color_inspection'),
        headers: {
          'Content-Type': 'application/json',
          if (sid != null) 'Cookie': 'PHPSESSID=$sid',
        },
        body: jsonEncode(record),
      );
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || result['success'] != true) {
        throw Exception(result['message'] ?? 'ارسال گزارش انجام نشد');
      }
      _serverId = int.tryParse(result['report_id'].toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش تشخیص رنگ در سرور ثبت شد.')),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ArchiveScreen()),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ==================== متد PDF ====================
  Future<void> _pdf() async {
    final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    final font = pw.Font.ttf(fontData);

    // تلاش برای بارگذاری فونت بولد؛ اگر موجود نبود از فونت معمولی استفاده می‌شود
    pw.Font fontBold = font;
    try {
      final boldData = await rootBundle.load('assets/fonts/Peyda-Bold.ttf');
      fontBold = pw.Font.ttf(boldData);
    } catch (_) {
      fontBold = font;
    }

    final record = Map<String, dynamic>.from(
        widget.viewOnly ? (widget.initialData ?? _data()) : _data());
    final signatureData = Map<String, dynamic>.from(record['signatures'] as Map? ?? {});

    for (final entry in _signatures.entries) {
      if (entry.key == 'expert' && !_showElectronicSignature && !widget.viewOnly) {
        continue;
      }
      final png = await _signaturePng(entry.value);
      if (png != null) {
        signatureData[entry.key] = 'data:image/png;base64,${base64Encode(png)}';
      }
    }
    if (!widget.viewOnly && !_showElectronicSignature) {
      signatureData.remove('expert');
    }
    final customerSignature = (signatureData['customer'] ?? '').toString();
    final expertSignature = (signatureData['expert'] ?? '').toString();

    final colors = Map<String, dynamic>.from(record['colors'] as Map? ?? _colors);
    final selectedLogo = await ExpertLetterheadPreferences.pdfLogo(selection: _selectedLogo);

    // رنگ‌های مطابق HTML
    const primaryColor = PdfColor.fromInt(0xFF2A7F8F);
    const secondaryColor = PdfColor.fromInt(0xFFF4C430);
    const inputBgColor = PdfColor.fromInt(0xFFEAF4F7);
    const termsBgColor = PdfColor.fromInt(0xFFFFFBEA);
    const contactBgColor = PdfColor.fromInt(0xFFF0F8FA);

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: fontBold));

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(10),
      build: (_) => [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // ==================== بسمه تعالی (وسط‌چین) ====================
              pw.Container(
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(
                  'بسمه تعالی',
                  style: pw.TextStyle(font: fontBold, fontSize: 11, color: primaryColor),
                  textAlign: pw.TextAlign.center,
                ),
              ),

              // ==================== هدر فرم ====================
              pw.Container(
                decoration: const pw.BoxDecoration(
                  color: primaryColor,
                  borderRadius: pw.BorderRadius.only(
                    topLeft: pw.Radius.circular(6),
                    topRight: pw.Radius.circular(6),
                  ),
                ),
                padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                child: pw.Column(
                  children: [
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Image(selectedLogo, width: 48, height: 48, fit: pw.BoxFit.contain),
                        pw.SizedBox(width: 10),
                        pw.Expanded(
                          child: pw.Column(
                            children: [
                              pw.Text('کارشناس و تشخیص رنگ خودرو',
                                style: pw.TextStyle(font: fontBold, fontSize: 14, color: PdfColors.white),
                                textAlign: pw.TextAlign.center),
                              pw.SizedBox(height: 6),
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: pw.BoxDecoration(
                                  borderRadius: pw.BorderRadius.circular(12),
                                  border: pw.Border.all(color: PdfColor.fromInt(0x80FFFFFF), width: 0.6)),
                                child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
                                  pw.Text('نام کارشناس: ', style: pw.TextStyle(font: font, fontSize: 9, color: PdfColors.white)),
                                  pw.Text(record['expertName']?.toString() ?? '', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.white)),
                                ]),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Wrap(
                                spacing: 10,
                                runSpacing: 3,
                                children: [
                                  pw.Text('رشته: ${record['expertField']?.toString() ?? ''}', style: pw.TextStyle(font: font, fontSize: 8.5, color: PdfColors.white)),
                                  pw.Text('شماره پرونده: ${record['caseNumber']?.toString() ?? '---'}', style: pw.TextStyle(font: font, fontSize: 8.5, color: PdfColors.white)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ==================== اطلاعات خودرو (۴ ستونی) ====================
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFFAFAFA),
                  border: pw.Border(
                      bottom: pw.BorderSide(color: secondaryColor, width: 2)),
                ),
                child: pw.Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final field in [
                      ['tarikh', 'تاریخ مراجعه'],
                      ['visitTime', 'ساعت بازدید'],
                      ['kilometer', 'کیلومتر'],
                      ['name', 'مراجعه کننده / مشتری'],
                      ['phone', 'تلفن همراه'],
                      ['vehicleType', 'نوع وسیله نقلیه'],
                      ['model', 'مدل ماشین'],
                      ['pelak', 'شماره پلاک'],
                      ['shasi', 'شماره شاسی'],
                      ['motorNumber', 'شماره موتور'],
                    ])
                      pw.Container(
                        width: 130,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              '${field[1]}:',
                              style: pw.TextStyle(
                                  font: fontBold, fontSize: 7.5, color: PdfColors.grey800),
                            ),
                            pw.SizedBox(height: 1),
                            pw.Container(
                              width: double.infinity,
                              padding:
                                  const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              decoration: pw.BoxDecoration(
                                color: inputBgColor,
                                border: pw.Border.all(color: PdfColors.grey400),
                                borderRadius: pw.BorderRadius.circular(3),
                              ),
                              child: pw.Text(
                                record[field[0]]?.toString() ?? '',
                                style: pw.TextStyle(font: font, fontSize: 8.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              pw.SizedBox(height: 8),

              // ==================== نتایج بررسی رنگ ====================
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: primaryColor,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        'نتایج بررسی رنگ',
                        style:
                            pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.white),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                      columnWidths: const {
                        0: pw.FlexColumnWidth(2),
                        1: pw.FlexColumnWidth(3),
                      },
                      children: [
                        pw.TableRow(
                          decoration:
                              const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF0F0F0)),
                          children: [
                            // ستون راست: قطعه
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(4),
                              child: pw.Text('وضعیت',
                                  style: pw.TextStyle(font: fontBold, fontSize: 9),
                                  textAlign: pw.TextAlign.center),
                            ),
                            // ستون چپ: وضعیت
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(4),
                              child: pw.Text('قطعه',
                                  style: pw.TextStyle(font: fontBold, fontSize: 9),
                                  textAlign: pw.TextAlign.center),
                            ),
                          ],
                        ),
                        for (final part in _parts)
                          pw.TableRow(
                            children: [
                              // ستون راست: وضعیت
                              pw.Padding(
                                padding:
                                    const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                child: pw.Text(colors[part]?.toString() ?? 'بررسی نشد',
                                    style: pw.TextStyle(font: font, fontSize: 8.5)),
                              ),
                              // ستون چپ: نام قطعه
                              pw.Padding(
                                padding:
                                    const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                child: pw.Text(
                                  part,
                                  style: pw.TextStyle(font: font, fontSize: 8.5),
                                  textAlign: pw.TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 8),

              // ==================== توضیحات رنگ و کارشناسی ====================
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('توضیحات رنگ و کارشناسی',
                        style: pw.TextStyle(
                            font: fontBold, fontSize: 9.5, color: PdfColors.grey800)),
                    pw.Divider(color: PdfColors.grey400, height: 6),
                    pw.Container(
                      width: double.infinity,
                      constraints: const pw.BoxConstraints(minHeight: 35),
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        color: inputBgColor,
                        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        (record['notes']?.toString().isNotEmpty ?? false)
                            ? record['notes'].toString()
                            : 'توضیحی ثبت نشده است.',
                        style: pw.TextStyle(font: font, fontSize: 8.5),
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 6),

              // ==================== بازدید فنی خودرو (بدون ایموجی) ====================
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                    right: pw.BorderSide(color: primaryColor, width: 3),
                    bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                    left: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                  ),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'بازدید فنی خودرو شامل موتور، گیربکس، جلوبندی و دیسک و صفحه',
                      style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: primaryColor),
                    ),
                    pw.Divider(color: primaryColor, height: 6),
                    pw.Container(
                      width: double.infinity,
                      constraints: const pw.BoxConstraints(minHeight: 30),
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        color: inputBgColor,
                        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        (record['inspection']?.toString().isNotEmpty ?? false)
                            ? record['inspection'].toString()
                            : 'توضیحی ثبت نشده است.',
                        style: pw.TextStyle(font: font, fontSize: 8.5),
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 6),

              // ==================== شرایط و قوانین (بدون ایموجی) ====================
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  color: termsBgColor,
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                    right: pw.BorderSide(color: secondaryColor, width: 3),
                    bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                    left: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                  ),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'شرایط و قوانین کارشناسی',
                      style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 9.5,
                          color: PdfColor.fromInt(0xFF856404)),
                    ),
                    pw.Divider(color: PdfColor.fromInt(0xFFE0C97F), height: 6),
                    pw.Text(
                      '• اعتبار برگه کارشناسی فقط تا ۲۴ ساعت از تاریخ بازدید اعتبار دارد.',
                      style: pw.TextStyle(font: font, fontSize: 8.5),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '• لوازم پلاستیکی و فایبرگلاس شامل سپرها و جلو پنجره و فلاپ‌ها شامل رنگ بدنه نمی‌باشند.',
                      style: pw.TextStyle(font: font, fontSize: 8.5),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 6),

              // ==================== آدرس و تلفن کارشناسی (بدون ایموجی) ====================
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  color: contactBgColor,
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColor.fromInt(0xFFB8D4DA), width: 0.5),
                    right: pw.BorderSide(color: primaryColor, width: 3),
                    bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFB8D4DA), width: 0.5),
                    left: pw.BorderSide(color: PdfColor.fromInt(0xFFB8D4DA), width: 0.5),
                  ),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'آدرس و شماره تلفن کارشناسی رنگ',
                      style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: primaryColor),
                    ),
                    pw.Divider(color: PdfColor.fromInt(0xFFB8D4DA), height: 6),
                    pw.Text(
                      (record['contactInfo']?.toString().isNotEmpty ?? false)
                          ? record['contactInfo'].toString()
                          : 'آدرس و شماره تلفنی ثبت نشده است.',
                      style: pw.TextStyle(font: fontBold, fontSize: 8.5),
                    ),
                  ],
                ),
              ),

              // امضای مشتری در صورت ثبت نمایش داده می‌شود؛ محل امضای کارشناس همیشه چاپ می‌شود.
              pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('امضاها',
                          style: pw.TextStyle(
                              font: fontBold, fontSize: 9.5, color: PdfColors.grey800)),
                      pw.Divider(color: PdfColors.grey400, height: 6),
                      pw.Row(
                        children: [
                          if (customerSignature.isNotEmpty)
                            pw.Expanded(
                              child: _signaturePdfBox(
                                  'customer', 'امضای مشتری', signatureData, font, fontBold),
                            ),
                          if (customerSignature.isNotEmpty)
                            pw.SizedBox(width: 8),
                          pw.Expanded(
                            child: _signaturePdfBox(
                                'expert', 'امضای کارشناس', signatureData, font, fontBold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              pw.SizedBox(height: 6),


              pw.SizedBox(height: 10),
            ],
          ),
        ),
      ],
    ));

    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  // ==================== هلپر امضا در PDF ====================
  pw.Widget _signaturePdfBox(
    String key,
    String label,
    Map<String, dynamic> signatureData,
    pw.Font font,
    pw.Font fontBold,
  ) {
    final sigStr = (signatureData[key] ?? '').toString();
    final hasSig = sigStr.isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
            color: PdfColors.grey400, width: 0.5, style: pw.BorderStyle.dashed),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(label,
              style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: PdfColors.grey700)),
          pw.SizedBox(height: 3),
          pw.Container(
            height: 45,
            alignment: pw.Alignment.center,
            child: hasSig
                ? pw.Image(
                    pw.MemoryImage(
                      base64Decode(
                        sigStr.replaceFirst(RegExp(r'^data:image/[^;]+;base64,'), ''),
                      ),
                    ),
                    height: 45,
                    fit: pw.BoxFit.contain,
                  )
                : pw.Text('امضا ثبت نشده',
                    style: pw.TextStyle(font: font, fontSize: 7.5, color: PdfColors.grey500)),
          ),
        ],
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => Card(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xff1e293b)
            : Colors.white,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );

  Widget _field(
    String id,
    String label, {
    bool required = false,
    int lines = 1,
    TextInputType keyboard = TextInputType.text,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: TextFormField(
          controller: _fields[id],
          readOnly: widget.viewOnly,
          textDirection: TextDirection.rtl,
          maxLines: lines,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
          ),
          validator: required
              ? (v) => v == null || v.trim().isEmpty ? 'این فیلد الزامی است' : null
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xff0f172a) : const Color(0xfff5f7fa),
      appBar: AppBar(
        title: const Text('تشخیص رنگ خودرو'),
        centerTitle: true,
        backgroundColor: dark ? const Color(0xff1e1e1e) : Colors.white,
        actions: [
          IconButton(
            onPressed: _pdf,
            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
          ),
        ],
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                const Text(
                  'بسمه تعالی\nکارشناس و تشخیص رنگ خودرو',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Peyda', fontWeight: FontWeight.bold, fontSize: 20),
                ),
                ExpertLetterheadLogoSelector(
                  value: _selectedLogo,
                  onChanged: widget.viewOnly ? null : (value) => setState(() => _selectedLogo = value),
                ),
                _card('مشخصات بازدید و خودرو', [
                  _field('expertName', 'نام کارشناس', required: true),
                  _field('expertField', 'رشته کارشناسی'),
                  _field('caseNumber', 'شماره پرونده'),
                  _field('tarikh', 'تاریخ مراجعه'),
                  _field('visitTime', 'ساعت بازدید'),
                  _field('kilometer', 'کیلومتر', keyboard: TextInputType.number),
                  _field('name', 'مراجعه کننده / مشتری', required: true),
                  _field('phone', 'تلفن همراه', keyboard: TextInputType.phone),
                  _field('vehicleType', 'نوع وسیله نقلیه'),
                  _field('model', 'مدل ماشین'),
                  _field('pelak', 'شماره پلاک'),
                  _field('shasi', 'شماره شاسی'),
                  _field('motorNumber', 'شماره موتور'),
                ]),
                _card('نتایج بررسی رنگ', [_cardParts()]),
                _card('توضیحات کارشناسی', [
                  _field('notes', 'توضیحات رنگ', lines: 4),
                  _field('inspection', 'بازدید فنی خودرو', lines: 4),
                  _field('contactInfo', 'آدرس و شماره تلفن کارشناسی', lines: 2),
                ]),
                _card('امضاها', [
                  _signatureBox('customer', 'امضای مشتری'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _showElectronicSignature,
                    onChanged: widget.viewOnly
                        ? null
                        : (value) => setState(() => _showElectronicSignature = value),
                    title: const Text(
                      'امضای الکترونیکی کارشناس (اختیاری)',
                      style: TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'در صورت نیاز امضای خود را ثبت کنید؛ در غیر این صورت در PDF نمایش داده نمی‌شود.',
                      style: TextStyle(fontFamily: 'Peyda', fontSize: 10),
                    ),
                  ),
                  if (_showElectronicSignature)
                    _signatureBox('expert', 'امضای الکترونیکی کارشناس'),
                ]),
                const SizedBox(height: 84),
              ],
            ),
          ),
          if (_saving)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x33000000),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          if (!widget.viewOnly)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save, color: Colors.white),
                  label: const Text(
                    'ثبت در سرور و بازگشت به بایگانی',
                    style: TextStyle(
                        fontFamily: 'Peyda',
                        color: Colors.white,
                        fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cardParts() => Column(
        children: [
          for (final part in _parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(part)),
                  DropdownButton<String>(
                    value: _colors[part],
                    items: _statuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: widget.viewOnly
                        ? null
                        : (v) {
                            if (v != null) setState(() => _colors[part] = v);
                          },
                  ),
                ],
              ),
            ),
        ],
      );

  Widget _signatureBox(String key, String label) {
    final saved = (widget.initialData?['signatures'] as Map?)?[key]?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label),
          const SizedBox(height: 5),
          if (!widget.viewOnly)
            Container(
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.blueGrey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Signature(
                controller: _signatures[key]!,
                backgroundColor: Colors.white,
              ),
            ),
          if (widget.viewOnly && saved.isNotEmpty)
            Container(
              height: 90,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.all(8),
              color: Colors.white,
              child: Image.memory(
                base64Decode(
                  saved.replaceFirst(RegExp(r'^data:image/[^;]+;base64,'), ''),
                ),
                height: 72,
                fit: BoxFit.contain,
              ),
            ),
          if (!widget.viewOnly)
            TextButton(
              onPressed: _signatures[key]!.clear,
              child: const Text('پاک‌کردن امضا'),
            ),
        ],
      ),
    );
  }
}
