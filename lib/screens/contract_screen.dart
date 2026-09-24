import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import 'home_screen.dart';

class DamageFormScreen extends StatefulWidget {
  final Map<String, dynamic>? editData;
  final bool viewOnly;
  final String reportTitle;

  const DamageFormScreen({Key? key, this.editData, this.viewOnly = false, this.reportTitle = 'ارزیابی خسارت'}) : super(key: key);

  @override
  State<DamageFormScreen> createState() => _DamageFormScreenState();
}

class _DamageFormScreenState extends State<DamageFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final String _apiUrl = 'https://esalatcar.ir/api.php';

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

  int? _year, _month, _day;
  String _expertTitle = 'کارشناس رسمی دادگستری';

  bool _isEditing = false;
  int? _editingId;
  bool _isLoading = false;

  final List<String> _expertTitles = [
    'کارشناس رسمی دادگستری',
    'کارشناس عالی تصادفات و امور فنی',
  ];

  @override
  void initState() {
    super.initState();
    _checkEditData();
  }

  void _checkEditData() {
    if (widget.editData != null) {
      setState(() {
        _isEditing = true;
        _editingId = widget.editData!['id'];

        _caseNumber.text = widget.editData!['case_number'] ?? '';
        _attachment.text = widget.editData!['attachment'] ?? '';
        _reportText.text = widget.editData!['report_text'] ?? _reportText.text;
        _opinion.text = widget.editData!['opinion_text'] ?? _opinion.text;

        _vehicleType.text = widget.editData!['vehicle_type'] ?? '';
        _system.text = widget.editData!['vehicle_system'] ?? '';
        _tip.text = widget.editData!['vehicle_tip'] ?? '';
        _policeNumber.text = widget.editData!['police_number'] ?? '';
        _engineNo.text = widget.editData!['engine_no'] ?? '';
        _chassisNo.text = widget.editData!['chassis_no'] ?? '';
        _color.text = widget.editData!['color'] ?? '';
        _axles.text = widget.editData!['axles'] ?? '';
        _model.text = widget.editData!['model'] ?? '';

        _damageParts.text = widget.editData!['damage_parts'] ?? '';
        _priceDrop.text = widget.editData!['price_drop'] ?? '';
        _expertSignature.text = widget.editData!['expert_signature'] ?? '';
        _expertTitle = widget.editData!['expert_title'] ?? 'کارشناس رسمی دادگستری';

        if (widget.editData!['report_date'] != null) {
          List<String> dateParts = widget.editData!['report_date'].toString().split('/');
          if (dateParts.length == 3) {
            _year = int.tryParse(dateParts[0]);
            _month = int.tryParse(dateParts[1]);
            _day = int.tryParse(dateParts[2]);
          }
        }
      });
    }
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!widget.viewOnly && !_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 1) لود فونت‌ها به صورت bytes (قابل انتقال به Isolate)
      final peydaData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
      final peydaBytes = peydaData.buffer.asUint8List();

      Uint8List titrBytes;
      try {
        final titrData = await rootBundle.load('assets/fonts/B-Titr.ttf');
        titrBytes = titrData.buffer.asUint8List();
      } catch (e) {
        titrBytes = peydaBytes; // fallback
      }

      // 2) آماده‌سازی داده‌ها
      final now = Jalali.now();
      final dateStr = '${now.year}/${now.month}/${now.day}';

      final input = _DamagePdfInput(
        peydaFontBytes: peydaBytes,
        titrFontBytes: titrBytes,
        expertTitle: _expertTitle,
        caseNumber: _caseNumber.text,
        attachment: _attachment.text,
        reportText: _reportText.text,
        opinionText: _opinion.text,
        reportDate: (_year != null && _month != null && _day != null)
            ? '$_year/$_month/$_day'
            : '',
        reportTitle: widget.reportTitle,
        dateStr: dateStr,
        vehicleType: _vehicleType.text,
        system: _system.text,
        tip: _tip.text,
        policeNumber: _policeNumber.text,
        engineNo: _engineNo.text,
        chassisNo: _chassisNo.text,
        color: _color.text,
        axles: _axles.text,
        model: _model.text,
        damageParts: _damageParts.text,
        priceDrop: _priceDrop.text,
        expertSignature: _expertSignature.text,
      );

      // 3) ساخت PDF در Isolate جداگانه (UI هنگ نمی‌کنه)
      final pdfBytes = await compute(_buildDamagePdf, input);

      if (widget.viewOnly) {
        await Printing.sharePdf(bytes: pdfBytes, filename: 'damage_report.pdf');
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 4) ارسال به سرور
      String pdfBase64 = base64Encode(pdfBytes);

      final Map<String, dynamic> data = {
        'case_number': _caseNumber.text,
        'report_date': (_year != null && _month != null && _day != null) ? '$_year/$_month/$_day' : '',
        'attachment': _attachment.text,
        'report_text': _reportText.text,
        'opinion_text': _opinion.text,
        'expert_signature': _expertSignature.text,
        'expert_title': _expertTitle,
        'vehicle_type': _vehicleType.text,
        'vehicle_system': _system.text,
        'vehicle_tip': _tip.text,
        'police_number': _policeNumber.text,
        'engine_no': _engineNo.text,
        'chassis_no': _chassisNo.text,
        'color': _color.text,
        'axles': _axles.text,
        'model': _model.text,
        'damage_parts': _damageParts.text,
        'price_drop': _priceDrop.text,
        'pdf_base64': pdfBase64,
      };

      if (_isEditing && _editingId != null) {
        data['id'] = _editingId;
      }

      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_damage'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
        body: jsonEncode(data),
      );

      final res = jsonDecode(response.body);

      if (mounted) {
        if (res['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(res['message'] ?? 'با موفقیت ذخیره شد'),
                backgroundColor: _isEditing ? Colors.blue : Colors.green)
          );
          await Printing.sharePdf(bytes: pdfBytes, filename: 'damage_report.pdf');
          Navigator.pop(context, true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'خطایی رخ داد'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطا در ارتباط با سرور: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
            Text(title, style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.grey[800])),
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
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2D3748) : const Color(0xFFF8FAFC),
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
        title: Text(
          widget.viewOnly ? 'مشاهده ${widget.reportTitle}' : (_isEditing ? 'ویرایش ${widget.reportTitle}' : widget.reportTitle),
          style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700, fontSize: 16),
        ),
        centerTitle: true,
        actions: [
          _isLoading
              ? const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator(color: Colors.red))
              )
              : IconButton(
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
                  onPressed: _saveAndGeneratePdf,
                  tooltip: widget.viewOnly ? 'خروجی PDF' : 'ذخیره و خروجی PDF',
                ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(child: Text('بسمه تعالی', style: TextStyle(fontFamily: 'B Titr', fontSize: 16, color: AppColors.primary, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 8),
                  Center(child: Text(widget.reportTitle, style: const TextStyle(fontFamily: 'B Titr', fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 16),
                  _buildCard('اطلاعات پرونده', [
                    _buildFormField(controller: _caseNumber, label: 'شماره پرونده'),
                    const SizedBox(height: 10),
                    Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        const Text('تاریخ: ', style: TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w500)),
                        SizedBox(
                          width: 50,
                          child: TextField(
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            controller: TextEditingController(text: _year?.toString() ?? ''),
                            style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                            decoration: const InputDecoration(
                                hintText: 'سال',
                                hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
                                contentPadding: EdgeInsets.symmetric(vertical: 8)),
                            onChanged: (v) => _year = int.tryParse(v),
                          ),
                        ),
                        const Text(' / '),
                        SizedBox(
                          width: 40,
                          child: TextField(
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            controller: TextEditingController(text: _month?.toString() ?? ''),
                            style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                            decoration: const InputDecoration(
                                hintText: 'ماه',
                                hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
                                contentPadding: EdgeInsets.symmetric(vertical: 8)),
                            onChanged: (v) => _month = int.tryParse(v),
                          ),
                        ),
                        const Text(' / '),
                        SizedBox(
                          width: 40,
                          child: TextField(
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            controller: TextEditingController(text: _day?.toString() ?? ''),
                            style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                            decoration: const InputDecoration(
                                hintText: 'روز',
                                hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
                                contentPadding: EdgeInsets.symmetric(vertical: 8)),
                            onChanged: (v) => _day = int.tryParse(v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildFormField(controller: _attachment, label: 'پیوست'),
                    const SizedBox(height: 10),
                    _buildFormField(controller: _reportText, label: 'گزارش', maxLines: 3),
                  ]),
                  _buildCard('مشخصات وسیله نقلیه', [
                    Row(children: [
                      Expanded(child: _buildFormField(controller: _vehicleType, label: 'نوع وسیله')),
                      const SizedBox(width: 10),
                      Expanded(child: _buildFormField(controller: _system, label: 'سیستم')),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _buildFormField(controller: _tip, label: 'تیپ')),
                      const SizedBox(width: 10),
                      Expanded(child: _buildFormField(controller: _policeNumber, label: 'شماره انتظامی')),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _buildFormField(controller: _engineNo, label: 'شماره موتور')),
                      const SizedBox(width: 10),
                      Expanded(child: _buildFormField(controller: _chassisNo, label: 'شماره شاسی')),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _buildFormField(controller: _color, label: 'رنگ')),
                      const SizedBox(width: 10),
                      Expanded(child: _buildFormField(controller: _axles, label: 'تعداد محور')),
                      const SizedBox(width: 10),
                      Expanded(child: _buildFormField(controller: _model, label: 'مدل')),
                    ]),
                  ]),
                  _buildCard('اطلاعات خسارت', [
                    _buildFormField(controller: _damageParts, label: 'قسمت‌های آسیب دیده وسیله نقلیه', maxLines: 3),
                    const SizedBox(height: 10),
                    _buildFormField(controller: _priceDrop, label: 'افت قیمت خودرو (تومان)', keyboardType: TextInputType.number),
                    const SizedBox(height: 10),
                    _buildFormField(controller: _opinion, label: 'نظریه کارشناسی', maxLines: 3),
                  ]),
                  _buildCard('اطلاعات کارشناس', [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'عنوان کارشناس',
                            style: TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark ? Colors.grey[700]! : Colors.grey[300]!,
                              ),
                            ),
                            child: Column(
                              children: _expertTitles.map((title) {
                                return RadioListTile<String>(
                                  title: Text(
                                    title,
                                    style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                                  ),
                                  value: title,
                                  groupValue: _expertTitle,
                                  onChanged: widget.viewOnly ? null : (value) {
                                    setState(() {
                                      _expertTitle = value!;
                                    });
                                  },
                                  activeColor: AppColors.primary,
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildFormField(controller: _expertSignature, label: 'نام کارشناس'),
                  ]),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
          if (!widget.viewOnly)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _saveAndGeneratePdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isEditing ? Colors.blue : AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                  ),
                  icon: _isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: Text(
                    _isEditing ? 'اعمال تغییرات و خروجی PDF' : 'ذخیره و خروجی PDF',
                    style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// کد ساخت PDF در Isolate جداگانه
// ═══════════════════════════════════════════════════════════════════

class _DamagePdfInput {
  final Uint8List peydaFontBytes;
  final Uint8List titrFontBytes;
  final String expertTitle;
  final String caseNumber;
  final String attachment;
  final String reportText;
  final String opinionText;
  final String reportDate;
  final String reportTitle;
  final String dateStr;
  final String vehicleType;
  final String system;
  final String tip;
  final String policeNumber;
  final String engineNo;
  final String chassisNo;
  final String color;
  final String axles;
  final String model;
  final String damageParts;
  final String priceDrop;
  final String expertSignature;

  const _DamagePdfInput({
    required this.peydaFontBytes,
    required this.titrFontBytes,
    required this.expertTitle,
    required this.caseNumber,
    required this.attachment,
    required this.reportText,
    required this.opinionText,
    required this.reportDate,
    required this.reportTitle,
    required this.dateStr,
    required this.vehicleType,
    required this.system,
    required this.tip,
    required this.policeNumber,
    required this.engineNo,
    required this.chassisNo,
    required this.color,
    required this.axles,
    required this.model,
    required this.damageParts,
    required this.priceDrop,
    required this.expertSignature,
  });
}

Future<Uint8List> _buildDamagePdf(_DamagePdfInput input) async {
  final peydaFont = pw.Font.ttf(ByteData.sublistView(input.peydaFontBytes));
  final titrFont = pw.Font.ttf(ByteData.sublistView(input.titrFontBytes));

  final pdf = pw.Document();

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(14),
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: peydaFont, bold: titrFont),
      build: (pw.Context context) => [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.5),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          padding: const pw.EdgeInsets.all(14),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // ───── سربرگ: بسمه تعالی و اطلاعات پرونده ─────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'بسمه تعالی',
                          style: pw.TextStyle(font: titrFont, fontSize: 14, color: PdfColors.black),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          input.expertTitle,
                          style: pw.TextStyle(font: peydaFont, fontSize: 10, color: PdfColors.black),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'شماره پرونده: ${input.caseNumber.isEmpty ? '---' : input.caseNumber}',
                          style: pw.TextStyle(font: peydaFont, fontSize: 10, color: PdfColors.black),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'تاریخ: ${input.reportDate.isEmpty ? '---' : input.reportDate}',
                          style: pw.TextStyle(font: peydaFont, fontSize: 10, color: PdfColors.black),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'پیوست: ${input.attachment.isEmpty ? '---' : input.attachment}',
                          style: pw.TextStyle(font: peydaFont, fontSize: 10, color: PdfColors.black),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 14),

                // ───── عنوان ─────
                pw.Center(
                  child: pw.Text(
                    'گزارش ${input.reportTitle}',
                    style: pw.TextStyle(font: titrFont, fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                  ),
                ),
                pw.SizedBox(height: 10),

                // ───── گزارش ─────
                pw.Text('گزارش:',
                    style: pw.TextStyle(font: titrFont, fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    input.reportText.isEmpty ? '--------------------' : input.reportText,
                    textAlign: pw.TextAlign.right,
                    textDirection: pw.TextDirection.rtl,
                    style: pw.TextStyle(font: peydaFont, fontSize: 10),
                  ),
                ),
                pw.SizedBox(height: 14),

                // ───── مشخصات وسیله نقلیه ─────
                pw.Text('مشخصات وسیله نقلیه:',
                    style: pw.TextStyle(font: titrFont, fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                  columnWidths: const {
                    0: pw.FlexColumnWidth(0.4), // label
                    1: pw.FlexColumnWidth(0.6), // value
                  },
                  children: [
                    _buildPdfRow(peydaFont, 'نوع وسیله', input.vehicleType),
                    _buildPdfRow(peydaFont, 'سیستم', input.system),
                    _buildPdfRow(peydaFont, 'تیپ', input.tip),
                    _buildPdfRow(peydaFont, 'شماره انتظامی', input.policeNumber),
                    _buildPdfRow(peydaFont, 'شماره موتور', input.engineNo),
                    _buildPdfRow(peydaFont, 'شماره شاسی', input.chassisNo),
                    _buildPdfRow(peydaFont, 'رنگ', input.color),
                    _buildPdfRow(peydaFont, 'تعداد محور', input.axles),
                    _buildPdfRow(peydaFont, 'مدل', input.model),
                  ],
                ),
                pw.SizedBox(height: 14),

                // ───── اطلاعات خسارت ─────
                pw.Text('اطلاعات خسارت:',
                    style: pw.TextStyle(font: titrFont, fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.red50,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColors.red200, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('قسمت‌های آسیب دیده:',
                          style: pw.TextStyle(font: titrFont, fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        input.damageParts.isEmpty ? '--------------------' : input.damageParts,
                        textAlign: pw.TextAlign.right,
                        textDirection: pw.TextDirection.rtl,
                        style: pw.TextStyle(font: peydaFont, fontSize: 10),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'افت قیمت خودرو: ${input.priceDrop.isEmpty ? '---' : input.priceDrop} تومان',
                        textAlign: pw.TextAlign.right,
                        textDirection: pw.TextDirection.rtl,
                        style: pw.TextStyle(font: peydaFont, fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red800),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                // ───── نظریه کارشناسی ─────
                pw.Text('نظریه کارشناسی:',
                    style: pw.TextStyle(font: titrFont, fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    input.opinionText.isEmpty ? '--------------------' : input.opinionText,
                    textAlign: pw.TextAlign.right,
                    textDirection: pw.TextDirection.rtl,
                    style: pw.TextStyle(font: peydaFont, fontSize: 10),
                  ),
                ),
                pw.SizedBox(height: 14),

                // ───── خط جداکننده ─────
                pw.Divider(color: PdfColors.black, thickness: 0.7, height: 16),

                // ───── مهر و امضای کارشناس ─────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('مهر و امضای کارشناس',
                        style: pw.TextStyle(font: titrFont, fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(width: 120, height: 45),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    input.expertSignature.isEmpty ? '________________' : input.expertSignature,
                    textAlign: pw.TextAlign.right,
                    textDirection: pw.TextDirection.rtl,
                    style: pw.TextStyle(font: peydaFont, fontSize: 11),
                  ),
                ),
                pw.SizedBox(height: 8),

                // ───── فوتر ─────
                pw.Divider(color: PdfColors.grey400, thickness: 0.4),
                pw.SizedBox(height: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('تاریخ چاپ: ${input.dateStr}',
                        style: pw.TextStyle(font: peydaFont, fontSize: 8, color: PdfColors.grey600)),
                    pw.Text('نسخه چاپی',
                        style: pw.TextStyle(font: peydaFont, fontSize: 8, color: PdfColors.grey600)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  return pdf.save();
}

pw.TableRow _buildPdfRow(pw.Font font, String label, String value) {
  // نکته کلیدی: چون Directionality کل سند RTL است،
  // ستون اول (label) در سمت راست و ستون دوم (value) در سمت چپ قرار می‌گیرد.
  return pw.TableRow(
    children: [
      // ستون اول: label (سمت راست چون RTL است)
      pw.Container(
        padding: const pw.EdgeInsets.all(5),
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          label,
          textAlign: pw.TextAlign.right,
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(font: font, fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
      ),
      // ستون دوم: value (سمت چپ)
      pw.Container(
        padding: const pw.EdgeInsets.all(5),
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          value.isEmpty ? '---' : value,
          textAlign: pw.TextAlign.right,
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(font: font, fontSize: 9),
        ),
      ),
    ],
  );
}