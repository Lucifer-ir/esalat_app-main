import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shamsi_date/shamsi_date.dart';
import 'package:share_plus/share_plus.dart';
import '../core/app_theme.dart';
import 'home_screen.dart';

class AccidentFormScreen extends StatefulWidget {
  const AccidentFormScreen({Key? key}) : super(key: key);

  @override
  State<AccidentFormScreen> createState() => _AccidentFormScreenState();
}

class _AccidentFormScreenState extends State<AccidentFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _weather = TextEditingController();

  final TextEditingController _guilty1Vehicle = TextEditingController();
  final TextEditingController _guilty1Police = TextEditingController();
  final TextEditingController _guilty1Name = TextEditingController();
  final TextEditingController _guilty1Father = TextEditingController();
  final TextEditingController _guilty1License = TextEditingController();
  final TextEditingController _guilty1Route = TextEditingController();

  final TextEditingController _guilty2Vehicle = TextEditingController();
  final TextEditingController _guilty2Police = TextEditingController();
  final TextEditingController _guilty2Name = TextEditingController();
  final TextEditingController _guilty2Father = TextEditingController();
  final TextEditingController _guilty2License = TextEditingController();
  final TextEditingController _guilty2Route = TextEditingController();

  final TextEditingController _victim1Vehicle = TextEditingController();
  final TextEditingController _victim1Police = TextEditingController();
  final TextEditingController _victim1Name = TextEditingController();
  final TextEditingController _victim1Father = TextEditingController();
  final TextEditingController _victim1License = TextEditingController();
  final TextEditingController _victim1Route = TextEditingController();

  final TextEditingController _victim2Vehicle = TextEditingController();
  final TextEditingController _victim2Police = TextEditingController();
  final TextEditingController _victim2Name = TextEditingController();
  final TextEditingController _victim2Father = TextEditingController();
  final TextEditingController _victim2License = TextEditingController();
  final TextEditingController _victim2Route = TextEditingController();

  final TextEditingController _victim3Vehicle = TextEditingController();
  final TextEditingController _victim3Police = TextEditingController();
  final TextEditingController _victim3Name = TextEditingController();
  final TextEditingController _victim3Father = TextEditingController();
  final TextEditingController _victim3License = TextEditingController();
  final TextEditingController _victim3Route = TextEditingController();

  final TextEditingController _analysis = TextEditingController();
  final TextEditingController _theory = TextEditingController();
  final TextEditingController _expertSignature = TextEditingController();

  int _year = 1403;
  int _month = 1;
  int _day = 1;

  bool _showGuilty1 = true;
  bool _showGuilty2 = true;
  bool _showVictim1 = true;
  bool _showVictim2 = true;
  bool _showVictim3 = true;

  @override
  void dispose() {
    _caseNumber.dispose();
    _attachment.dispose();
    _address.dispose();
    _time.dispose();
    _weather.dispose();
    _guilty1Vehicle.dispose();
    _guilty1Police.dispose();
    _guilty1Name.dispose();
    _guilty1Father.dispose();
    _guilty1License.dispose();
    _guilty1Route.dispose();
    _guilty2Vehicle.dispose();
    _guilty2Police.dispose();
    _guilty2Name.dispose();
    _guilty2Father.dispose();
    _guilty2License.dispose();
    _guilty2Route.dispose();
    _victim1Vehicle.dispose();
    _victim1Police.dispose();
    _victim1Name.dispose();
    _victim1Father.dispose();
    _victim1License.dispose();
    _victim1Route.dispose();
    _victim2Vehicle.dispose();
    _victim2Police.dispose();
    _victim2Name.dispose();
    _victim2Father.dispose();
    _victim2License.dispose();
    _victim2Route.dispose();
    _victim3Vehicle.dispose();
    _victim3Police.dispose();
    _victim3Name.dispose();
    _victim3Father.dispose();
    _victim3License.dispose();
    _victim3Route.dispose();
    _analysis.dispose();
    _theory.dispose();
    _expertSignature.dispose();
    super.dispose();
  }

  Future<pw.Font> _loadPeydaFont() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
      return pw.Font.ttf(byteData);
    } catch (e) {
      return pw.Font.helvetica();
    }
  }

  Future<pw.Font> _loadTitrFont() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/fonts/B-Titr.ttf');
      return pw.Font.ttf(byteData);
    } catch (e) {
      return await _loadPeydaFont();
    }
  }

  bool _hasGuilty1Data() {
    return _guilty1Vehicle.text.isNotEmpty ||
        _guilty1Police.text.isNotEmpty ||
        _guilty1Name.text.isNotEmpty ||
        _guilty1Father.text.isNotEmpty ||
        _guilty1License.text.isNotEmpty ||
        _guilty1Route.text.isNotEmpty;
  }

  bool _hasGuilty2Data() {
    return _guilty2Vehicle.text.isNotEmpty ||
        _guilty2Police.text.isNotEmpty ||
        _guilty2Name.text.isNotEmpty ||
        _guilty2Father.text.isNotEmpty ||
        _guilty2License.text.isNotEmpty ||
        _guilty2Route.text.isNotEmpty;
  }

  bool _hasVictim1Data() {
    return _victim1Vehicle.text.isNotEmpty ||
        _victim1Police.text.isNotEmpty ||
        _victim1Name.text.isNotEmpty ||
        _victim1Father.text.isNotEmpty ||
        _victim1License.text.isNotEmpty ||
        _victim1Route.text.isNotEmpty;
  }

  bool _hasVictim2Data() {
    return _victim2Vehicle.text.isNotEmpty ||
        _victim2Police.text.isNotEmpty ||
        _victim2Name.text.isNotEmpty ||
        _victim2Father.text.isNotEmpty ||
        _victim2License.text.isNotEmpty ||
        _victim2Route.text.isNotEmpty;
  }

  bool _hasVictim3Data() {
    return _victim3Vehicle.text.isNotEmpty ||
        _victim3Police.text.isNotEmpty ||
        _victim3Name.text.isNotEmpty ||
        _victim3Father.text.isNotEmpty ||
        _victim3License.text.isNotEmpty ||
        _victim3Route.text.isNotEmpty;
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final Map<String, dynamic> data = {
      'type': 'کارشناسی تصادفات',
      'caseNumber': _caseNumber.text,
      'attachment': _attachment.text,
      'date': '$_year/$_month/$_day',
      'address': _address.text,
      'time': _time.text,
      'weather': _weather.text,
      'guilty1': {
        'vehicle': _guilty1Vehicle.text,
        'police': _guilty1Police.text,
        'name': _guilty1Name.text,
        'father': _guilty1Father.text,
        'license': _guilty1License.text,
        'route': _guilty1Route.text,
      },
      'guilty2': {
        'vehicle': _guilty2Vehicle.text,
        'police': _guilty2Police.text,
        'name': _guilty2Name.text,
        'father': _guilty2Father.text,
        'license': _guilty2License.text,
        'route': _guilty2Route.text,
      },
      'victim1': {
        'vehicle': _victim1Vehicle.text,
        'police': _victim1Police.text,
        'name': _victim1Name.text,
        'father': _victim1Father.text,
        'license': _victim1License.text,
        'route': _victim1Route.text,
      },
      'victim2': {
        'vehicle': _victim2Vehicle.text,
        'police': _victim2Police.text,
        'name': _victim2Name.text,
        'father': _victim2Father.text,
        'license': _victim2License.text,
        'route': _victim2Route.text,
      },
      'victim3': {
        'vehicle': _victim3Vehicle.text,
        'police': _victim3Police.text,
        'name': _victim3Name.text,
        'father': _victim3Father.text,
        'license': _victim3License.text,
        'route': _victim3Route.text,
      },
      'analysis': _analysis.text,
      'theory': _theory.text,
      'expertSignature': _expertSignature.text,
    };

    final pw.Font peydaFont = await _loadPeydaFont();
    final pw.Font titrFont = await _loadTitrFont();
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: peydaFont));

    final now = Jalali.now();
    final dateStr = '${now.year}/${now.month}/${now.day}';

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (pw.Context context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // ==========================================
            // هدر: بسمه تعالی در راست و اطلاعات در چپ
            // ==========================================
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // سمت راست: بسمه تعالی
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'بسمه تعالی',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 16,
                        color: PdfColors.black,
                      ),
                    ),
                  ],
                ),
                // سمت چپ: اطلاعات پرونده
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'شماره پرونده: ${_caseNumber.text.isEmpty ? '---' : _caseNumber.text}',
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'تاریخ: $_year/$_month/$_day',
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'پیوست: ${_attachment.text.isEmpty ? '---' : _attachment.text}',
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                        color: PdfColors.black,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // ==========================================
            // عنوان اصلی
            // ==========================================
            pw.Center(
              child: pw.Text(
                'گزارش کارشناسی تصادفات',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
            ),
            pw.SizedBox(height: 12),

            // ==========================================
            // اطلاعات اضافی (آدرس، زمان، آب و هوا)
            // ==========================================
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.35),
                  1: pw.FlexColumnWidth(0.65),
                },
                children: [
                  _buildPdfRow(peydaFont, 'آدرس', _address.text),
                  _buildPdfRow(peydaFont, 'زمان حادثه', _time.text),
                  _buildPdfRow(peydaFont, 'وضعیت آب و هوا', _weather.text),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // ==========================================
            // بخش‌های مختلف (فقط در صورت وجود داده)
            // ==========================================
            if (_hasGuilty1Data()) ...[
              pw.Text(
                'مقصر اول',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.red800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.35),
                    1: pw.FlexColumnWidth(0.65),
                  },
                  children: [
                    if (_guilty1Vehicle.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _guilty1Vehicle.text),
                    if (_guilty1Police.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _guilty1Police.text),
                    if (_guilty1Name.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام راننده', _guilty1Name.text),
                    if (_guilty1Father.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام پدر', _guilty1Father.text),
                    if (_guilty1License.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره گواهینامه', _guilty1License.text),
                    if (_guilty1Route.text.isNotEmpty) _buildPdfRow(peydaFont, 'مسیر حرکت', _guilty1Route.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            if (_hasGuilty2Data()) ...[
              pw.Text(
                'مقصر دوم',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.orange800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.35),
                    1: pw.FlexColumnWidth(0.65),
                  },
                  children: [
                    if (_guilty2Vehicle.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _guilty2Vehicle.text),
                    if (_guilty2Police.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _guilty2Police.text),
                    if (_guilty2Name.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام راننده', _guilty2Name.text),
                    if (_guilty2Father.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام پدر', _guilty2Father.text),
                    if (_guilty2License.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره گواهینامه', _guilty2License.text),
                    if (_guilty2Route.text.isNotEmpty) _buildPdfRow(peydaFont, 'مسیر حرکت', _guilty2Route.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            if (_hasVictim1Data()) ...[
              pw.Text(
                'زیان‌دیده اول',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.35),
                    1: pw.FlexColumnWidth(0.65),
                  },
                  children: [
                    if (_victim1Vehicle.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim1Vehicle.text),
                    if (_victim1Police.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _victim1Police.text),
                    if (_victim1Name.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام راننده', _victim1Name.text),
                    if (_victim1Father.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام پدر', _victim1Father.text),
                    if (_victim1License.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim1License.text),
                    if (_victim1Route.text.isNotEmpty) _buildPdfRow(peydaFont, 'مسیر حرکت', _victim1Route.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            if (_hasVictim2Data()) ...[
              pw.Text(
                'زیان‌دیده دوم',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.35),
                    1: pw.FlexColumnWidth(0.65),
                  },
                  children: [
                    if (_victim2Vehicle.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim2Vehicle.text),
                    if (_victim2Police.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _victim2Police.text),
                    if (_victim2Name.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام راننده', _victim2Name.text),
                    if (_victim2Father.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام پدر', _victim2Father.text),
                    if (_victim2License.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim2License.text),
                    if (_victim2Route.text.isNotEmpty) _buildPdfRow(peydaFont, 'مسیر حرکت', _victim2Route.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            if (_hasVictim3Data()) ...[
              pw.Text(
                'زیان‌دیده سوم',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.purple800,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.35),
                    1: pw.FlexColumnWidth(0.65),
                  },
                  children: [
                    if (_victim3Vehicle.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim3Vehicle.text),
                    if (_victim3Police.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _victim3Police.text),
                    if (_victim3Name.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام راننده', _victim3Name.text),
                    if (_victim3Father.text.isNotEmpty) _buildPdfRow(peydaFont, 'نام پدر', _victim3Father.text),
                    if (_victim3License.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim3License.text),
                    if (_victim3Route.text.isNotEmpty) _buildPdfRow(peydaFont, 'مسیر حرکت', _victim3Route.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            // ==========================================
            // تجزیه و تحلیل و نظریه
            // ==========================================
            if (_analysis.text.isNotEmpty) ...[
              pw.Text(
                'تجزیه و تحلیل:',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  _analysis.text,
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 10,
                  ),
                ),
              ),
              pw.SizedBox(height: 12),
            ],

            if (_theory.text.isNotEmpty) ...[
              pw.Text(
                'نظریه کارشناسی:',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 1),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  _theory.text,
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 10,
                  ),
                ),
              ),
              pw.SizedBox(height: 16),
            ],

            // ==========================================
            // خط چین و امضا
            // ==========================================
            pw.Divider(
              color: PdfColors.black,
              thickness: 1,
              height: 20,
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'مهر و امضای کارشناس',
                  style: pw.TextStyle(
                    font: titrFont,
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _expertSignature.text.isEmpty ? '________________' : _expertSignature.text,
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'نام کارشناس: ${_expertSignature.text.isEmpty ? '________________' : _expertSignature.text}',
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey400, thickness: 0.5),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'تاریخ چاپ: $dateStr',
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.Text(
                  'نسخه چاپی',
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ));

    final pdfBytes = await pdf.save();
    data['pdfBytes'] = pdfBytes;

    ArchiveDatabase.addReport(data);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش در بایگانی ذخیره شد'), backgroundColor: Colors.green)
      );
    }

    await Printing.sharePdf(bytes: pdfBytes, filename: 'accident_report.pdf');
  }

  pw.TableRow _buildPdfRow(pw.Font font, String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            label,
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(
              font: font,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            value.isEmpty ? '---' : value,
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(
              font: font,
              fontSize: 9,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ویجت‌های UI
  // ==========================================
  
  Widget _buildCard(String title, List<Widget> children, {bool isExpanded = true}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildToggleCard(String title, bool isVisible, Function(bool) onChange, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Column(
        children: [
          CheckboxListTile(
            title: Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            value: isVisible,
            onChanged: (v) => onChange(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.primary,
          ),
          if (isVisible)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(children: children),
            ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textDirection: TextDirection.rtl,
        style: const TextStyle(
          fontFamily: 'Peyda',
          fontSize: 13,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint ?? label,
          hintStyle: const TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
          ),
          labelStyle: const TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2D3748)
              : const Color(0xFFF8FAFC),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'لطفاً $label را وارد کنید';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'کارشناسی تصادفات',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
            onPressed: _saveAndGeneratePdf,
            tooltip: 'ذخیره و خروجی PDF',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'بسمه تعالی',
                  style: TextStyle(
                    fontFamily: 'B Titr',
                    fontSize: 16,
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'کارشناسی تصادفات',
                  style: TextStyle(
                    fontFamily: 'B Titr',
                    fontSize: 14,
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildCard('اطلاعات پرونده', [
                _buildFormField(
                  controller: _caseNumber,
                  label: 'شماره پرونده',
                ),
                _buildFormField(
                  controller: _attachment,
                  label: 'پیوست',
                ),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    const Text(
                      'تاریخ: ',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'سال',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _year = int.tryParse(v) ?? 1403,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'ماه',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _month = int.tryParse(v) ?? 1,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'روز',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _day = int.tryParse(v) ?? 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildFormField(
                  controller: _address,
                  label: 'آدرس',
                ),
                _buildFormField(
                  controller: _time,
                  label: 'زمان حادثه (ساعت)',
                  hint: 'مثال: 14:30',
                ),
                _buildFormField(
                  controller: _weather,
                  label: 'وضعیت آب و هوا',
                  hint: 'آفتابی / بارانی / برفی / ابری',
                ),
              ]),
              _buildToggleCard('مقصر اول', _showGuilty1, (val) => setState(() => _showGuilty1 = val), [
                _buildFormField(
                  controller: _guilty1Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _guilty1Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _guilty1Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _guilty1Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _guilty1License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _guilty1Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('مقصر دوم', _showGuilty2, (val) => setState(() => _showGuilty2 = val), [
                _buildFormField(
                  controller: _guilty2Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _guilty2Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _guilty2Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _guilty2Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _guilty2License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _guilty2Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده اول', _showVictim1, (val) => setState(() => _showVictim1 = val), [
                _buildFormField(
                  controller: _victim1Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim1Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim1Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim1Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim1License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim1Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده دوم', _showVictim2, (val) => setState(() => _showVictim2 = val), [
                _buildFormField(
                  controller: _victim2Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim2Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim2Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim2Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim2License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim2Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده سوم', _showVictim3, (val) => setState(() => _showVictim3 = val), [
                _buildFormField(
                  controller: _victim3Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim3Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim3Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim3Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim3License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim3Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildCard('تجزیه و تحلیل', [
                _buildFormField(
                  controller: _analysis,
                  label: 'تجزیه و تحلیل',
                  maxLines: 4,
                ),
              ]),
              _buildCard('نظریه کارشناسی', [
                _buildFormField(
                  controller: _theory,
                  label: 'نظریه کارشناسی',
                  maxLines: 4,
                ),
              ]),
              _buildCard('مهر و امضای کارشناس', [
                _buildFormField(
                  controller: _expertSignature,
                  label: 'نام و امضای کارشناس',
                  hint: 'نام خود را وارد کنید',
                ),
              ]),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _saveAndGeneratePdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    'ذخیره و خروجی PDF',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}