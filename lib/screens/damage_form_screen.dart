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

class DamageFormScreen extends StatefulWidget {
  const DamageFormScreen({Key? key}) : super(key: key);

  @override
  State<DamageFormScreen> createState() => _DamageFormScreenState();
}

class _DamageFormScreenState extends State<DamageFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _reportText = TextEditingController(
    text: 'با احترام در اجرای قرار صادره موضوع پرونده کلاسه فوق در تاریخ مندرج ضمن بازدید و معاینه فنی خودروی مذکور نظریه کارشناسی به شرح ذیل به آگاهی می رساند'
  );
  final TextEditingController _opinion = TextEditingController(
    text: 'با توجه به تعمیر و تعویض قطعات و با احتساب اجرت تعمیرات صافکاری ، نقاشی و مکانیکی میزان خسارت وارده جمعا مبلغ ریال معادل تومان برآورد و تعیین می گردد'
  );

  final TextEditingController _vehicleType = TextEditingController();
  final TextEditingController _system = TextEditingController();
  final TextEditingController _tip = TextEditingController();
  final TextEditingController _policeNumber = TextEditingController();
  final TextEditingController _engineNo = TextEditingController();
  final TextEditingController _chassisNo = TextEditingController();
  final TextEditingController _color = TextEditingController();
  final TextEditingController _axles = TextEditingController();
  final TextEditingController _model = TextEditingController();

  final TextEditingController _damageParts = TextEditingController();
  final TextEditingController _priceDrop = TextEditingController();
  final TextEditingController _expertSignature = TextEditingController();

  int _year = 1403, _month = 1, _day = 1;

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

  bool _hasVehicleData() {
    return _vehicleType.text.isNotEmpty ||
        _system.text.isNotEmpty ||
        _tip.text.isNotEmpty ||
        _policeNumber.text.isNotEmpty ||
        _engineNo.text.isNotEmpty ||
        _chassisNo.text.isNotEmpty ||
        _color.text.isNotEmpty ||
        _axles.text.isNotEmpty ||
        _model.text.isNotEmpty;
  }

  Future<void> _saveAndGeneratePdf() async {
    final Map<String, dynamic> data = {
      'type': 'ارزیابی خسارت',
      'caseNumber': _caseNumber.text,
      'date': '$_year/$_month/$_day',
      'damageParts': _damageParts.text,
      'priceDrop': _priceDrop.text,
      'reportText': _reportText.text,
      'opinion': _opinion.text,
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
                'گزارش ارزیابی خسارت',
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
            // گزارش
            // ==========================================
            pw.Text(
              'گزارش:',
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
                _reportText.text.isEmpty ? '--------------------' : _reportText.text,
                style: pw.TextStyle(
                  font: peydaFont,
                  fontSize: 10,
                ),
              ),
            ),
            pw.SizedBox(height: 16),

            // ==========================================
            // مشخصات وسیله نقلیه (فقط در صورت وجود داده)
            // ==========================================
            if (_hasVehicleData()) ...[
              pw.Text(
                'مشخصات وسیله نقلیه:',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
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
                    if (_vehicleType.text.isNotEmpty) _buildPdfRow(peydaFont, 'نوع وسیله', _vehicleType.text),
                    if (_system.text.isNotEmpty) _buildPdfRow(peydaFont, 'سیستم', _system.text),
                    if (_tip.text.isNotEmpty) _buildPdfRow(peydaFont, 'تیپ', _tip.text),
                    if (_policeNumber.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره انتظامی', _policeNumber.text),
                    if (_engineNo.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره موتور', _engineNo.text),
                    if (_chassisNo.text.isNotEmpty) _buildPdfRow(peydaFont, 'شماره شاسی', _chassisNo.text),
                    if (_color.text.isNotEmpty) _buildPdfRow(peydaFont, 'رنگ', _color.text),
                    if (_axles.text.isNotEmpty) _buildPdfRow(peydaFont, 'تعداد محور', _axles.text),
                    if (_model.text.isNotEmpty) _buildPdfRow(peydaFont, 'مدل', _model.text),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
            ],

            // ==========================================
            // اطلاعات خسارت
            // ==========================================
            pw.Text(
              'اطلاعات خسارت:',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.red50,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColors.red200, width: 1),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'قسمت‌های آسیب دیده:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.red800,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _damageParts.text.isEmpty ? '--------------------' : _damageParts.text,
                    style: pw.TextStyle(
                      font: peydaFont,
                      fontSize: 10,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'افت قیمت خودرو: ${_priceDrop.text.isEmpty ? '---' : _priceDrop.text} تومان',
                    style: pw.TextStyle(
                      font: peydaFont,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.red800,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // ==========================================
            // نظریه کارشناسی
            // ==========================================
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
                _opinion.text.isEmpty ? '--------------------' : _opinion.text,
                style: pw.TextStyle(
                  font: peydaFont,
                  fontSize: 10,
                ),
              ),
            ),
            pw.SizedBox(height: 16),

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
        const SnackBar(content: Text('گزارش ذخیره شد'), backgroundColor: Colors.green)
      );
    }

    await Printing.sharePdf(bytes: pdfBytes, filename: 'damage_report.pdf');
  }

  pw.TableRow _buildPdfRow(pw.Font font, String label, String value) {
    return pw.TableRow(
      children: [
        // ستون عنوان (سمت راست)
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Container(
            alignment: pw.Alignment.centerRight,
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
        ),
        // ستون مقدار (سمت چپ)
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Container(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              value.isEmpty ? '---' : value,
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(
                font: font,
                fontSize: 9,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                fontSize: 16,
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

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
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
        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          hintText: label,
          hintStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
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
          'ارزیابی خسارت',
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
                  'ارزیابی خسارت',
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
                const SizedBox(height: 10),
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
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _attachment,
                  label: 'پیوست',
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _reportText,
                  label: 'گزارش',
                  maxLines: 3,
                ),
              ]),
              _buildCard('مشخصات وسیله نقلیه', [
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _vehicleType,
                      label: 'نوع وسیله',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _system,
                      label: 'سیستم',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _tip,
                      label: 'تیپ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _policeNumber,
                      label: 'شماره انتظامی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _engineNo,
                      label: 'شماره موتور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _chassisNo,
                      label: 'شماره شاسی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _color,
                      label: 'رنگ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _axles,
                      label: 'تعداد محور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _model,
                      label: 'مدل',
                    )
                  ),
                ]),
              ]),
              _buildCard('اطلاعات خسارت', [
                _buildFormField(
                  controller: _damageParts,
                  label: 'قسمت‌های آسیب دیده وسیله نقلیه',
                  maxLines: 3,
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _priceDrop,
                  label: 'افت قیمت خودرو (تومان)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _opinion,
                  label: 'نظریه کارشناسی',
                  maxLines: 3,
                ),
              ]),
              _buildCard('نام و امضای کارشناس', [
                _buildFormField(
                  controller: _expertSignature,
                  label: 'نام کارشناس',
                ),
              ]),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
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
            ],
          ),
        ),
      ),
    );
  }
}