import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shamsi_date/shamsi_date.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import '../widgets/expert_letterhead.dart';

import 'home_screen.dart';

class AccidentFormScreen extends StatefulWidget {
  final Map<String, dynamic>? editData;
  final bool viewOnly;

  const AccidentFormScreen({Key? key, this.editData, this.viewOnly = false}) : super(key: key);

  @override
  State<AccidentFormScreen> createState() => _AccidentFormScreenState();
}

class _AccidentFormScreenState extends State<AccidentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final String _apiUrl = 'https://esalatcar.ir/api.php';

  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _weather = TextEditingController();
  
  final TextEditingController _reportText = TextEditingController(
    text: 'با احترام در اجرای قرار صادره موضوع پرونده کلاسه فوق در تاریخ مندرج ضمن بازدید و معاینه فنی خودروی مذکور نظریه کارشناسی به شرح ذیل به آگاهی می رساند'
  );

  final TextEditingController _briefDescription = TextEditingController();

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

  // ============================================================
  // اضافه شدن متغیر عنوان کارشناس
  // ============================================================
  String _expertTitle = 'کارشناس رسمی دادگستری';
  final List<String> _expertTitles = [
    'کارشناس رسمی دادگستری',
    'کارشناس عالی تصادفات و امور فنی',
  ];
  // ============================================================

  int _year = 1403;
  int _month = 1;
  int _day = 1;

  bool _showGuilty1 = true;
  bool _showGuilty2 = true;
  bool _showVictim1 = true;
  bool _showVictim2 = true;
  bool _showVictim3 = true;

  bool _isLoading = false;
  bool _isEditing = false;
  int? _editingId;

  @override
  void initState() {
    super.initState();
    if (widget.editData != null) {
      setState(() {
        _isEditing = true;
        _editingId = widget.editData!['id'];
        _caseNumber.text = widget.editData!['case_number'] ?? '';
        _attachment.text = widget.editData!['attachment'] ?? '';
        _address.text = widget.editData!['address'] ?? '';
        _time.text = widget.editData!['time'] ?? '';
        _weather.text = widget.editData!['weather'] ?? '';
        _reportText.text = widget.editData!['report_text'] ?? _reportText.text;
        _briefDescription.text = widget.editData!['brief_description'] ?? '';
        _analysis.text = widget.editData!['analysis'] ?? '';
        _theory.text = widget.editData!['theory'] ?? '';
        _expertSignature.text = widget.editData!['expert_signature'] ?? '';
        
        // ============================================================
        // بارگذاری عنوان کارشناس از دیتابیس
        // ============================================================
        _expertTitle = widget.editData!['expert_title'] ?? 'کارشناس رسمی دادگستری';
        // ============================================================

        var g1 = widget.editData!['guilty1'] ?? {};
        _guilty1Vehicle.text = g1['vehicle'] ?? '';
        _guilty1Police.text = g1['police'] ?? '';
        _guilty1Name.text = g1['name'] ?? '';
        _guilty1Father.text = g1['father'] ?? '';
        _guilty1License.text = g1['license'] ?? '';
        _guilty1Route.text = g1['route'] ?? '';

        var g2 = widget.editData!['guilty2'] ?? {};
        _guilty2Vehicle.text = g2['vehicle'] ?? '';
        _guilty2Police.text = g2['police'] ?? '';
        _guilty2Name.text = g2['name'] ?? '';
        _guilty2Father.text = g2['father'] ?? '';
        _guilty2License.text = g2['license'] ?? '';
        _guilty2Route.text = g2['route'] ?? '';

        var v1 = widget.editData!['victim1'] ?? {};
        _victim1Vehicle.text = v1['vehicle'] ?? '';
        _victim1Police.text = v1['police'] ?? '';
        _victim1Name.text = v1['name'] ?? '';
        _victim1Father.text = v1['father'] ?? '';
        _victim1License.text = v1['license'] ?? '';
        _victim1Route.text = v1['route'] ?? '';

        var v2 = widget.editData!['victim2'] ?? {};
        _victim2Vehicle.text = v2['vehicle'] ?? '';
        _victim2Police.text = v2['police'] ?? '';
        _victim2Name.text = v2['name'] ?? '';
        _victim2Father.text = v2['father'] ?? '';
        _victim2License.text = v2['license'] ?? '';
        _victim2Route.text = v2['route'] ?? '';

        var v3 = widget.editData!['victim3'] ?? {};
        _victim3Vehicle.text = v3['vehicle'] ?? '';
        _victim3Police.text = v3['police'] ?? '';
        _victim3Name.text = v3['name'] ?? '';
        _victim3Father.text = v3['father'] ?? '';
        _victim3License.text = v3['license'] ?? '';
        _victim3Route.text = v3['route'] ?? '';

        if (widget.editData!['report_date'] != null) {
          List<String> dateParts = widget.editData!['report_date'].toString().split('/');
          if (dateParts.length == 3) {
            _year = int.tryParse(dateParts[0]) ?? 1403;
            _month = int.tryParse(dateParts[1]) ?? 1;
            _day = int.tryParse(dateParts[2]) ?? 1;
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _caseNumber.dispose();
    _attachment.dispose();
    _address.dispose();
    _time.dispose();
    _weather.dispose();
    _reportText.dispose();
    _briefDescription.dispose();
    _guilty1Vehicle.dispose(); _guilty1Police.dispose(); _guilty1Name.dispose(); _guilty1Father.dispose(); _guilty1License.dispose(); _guilty1Route.dispose();
    _guilty2Vehicle.dispose(); _guilty2Police.dispose(); _guilty2Name.dispose(); _guilty2Father.dispose(); _guilty2License.dispose(); _guilty2Route.dispose();
    _victim1Vehicle.dispose(); _victim1Police.dispose(); _victim1Name.dispose(); _victim1Father.dispose(); _victim1License.dispose(); _victim1Route.dispose();
    _victim2Vehicle.dispose(); _victim2Police.dispose(); _victim2Name.dispose(); _victim2Father.dispose(); _victim2License.dispose(); _victim2Route.dispose();
    _victim3Vehicle.dispose(); _victim3Police.dispose(); _victim3Name.dispose(); _victim3Father.dispose(); _victim3License.dispose(); _victim3Route.dispose();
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

  bool _hasData(List<TextEditingController> controllers) {
    return controllers.any((c) => c.text.trim().isNotEmpty);
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!widget.viewOnly && !_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final pw.Font peydaFont = await _loadPeydaFont();
    final pw.Font titrFont = await _loadTitrFont();
    
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica()));
    
    final now = Jalali.now();
    final dateStr = '${now.year}/${now.month}/${now.day}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (pw.Context context) => [
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColors.black,
                width: 2.0,
              ),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            padding: const pw.EdgeInsets.all(18),
            child: pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  ...await ExpertLetterheadPreferences.pdfHeader(
                    documentNumber: _caseNumber.text.isEmpty ? '---' : _caseNumber.text,
                    attachment: _attachment.text,
                    reportTitle: 'گزارش کارشناسی تصادفات',
                    textFont: peydaFont,
                    titleFont: titrFont,
                  ),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'بسمه تعالی',
                            style: pw.TextStyle(
                              font: titrFont,
                              fontSize: 16,
                              color: PdfColors.black,
                            )
                          ),
                          // ============================================================
                          // اضافه شدن عنوان کارشناس در PDF زیر بسمه تعالی
                          // ============================================================
                          pw.SizedBox(height: 4),
                          pw.Text(
                            _expertTitle,
                            style: pw.TextStyle(
                              font: peydaFont,
                              fontSize: 11,
                              color: PdfColors.black,
                            )
                          ),
                          // ============================================================
                        ]
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'شماره پرونده: ${_caseNumber.text.isEmpty ? '---' : _caseNumber.text}',
                            style: pw.TextStyle(
                              font: peydaFont,
                              fontSize: 10,
                              color: PdfColors.black,
                            )
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'تاریخ: $_year/$_month/$_day',
                            style: pw.TextStyle(
                              font: peydaFont,
                              fontSize: 10,
                              color: PdfColors.black,
                            )
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'پیوست: ${_attachment.text.isEmpty ? '---' : _attachment.text}',
                            style: pw.TextStyle(
                              font: peydaFont,
                              fontSize: 10,
                              color: PdfColors.black,
                            )
                          ),
                        ]
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 16),
                  
                  pw.Center(
                    child: pw.Text(
                      'گزارش کارشناسی تصادفات',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                      )
                    )
                  ),
                  pw.SizedBox(height: 12),
                  
                  pw.Text(
                    'سلام علیکم:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      _reportText.text.isEmpty ? '--------------------' : _reportText.text,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Table(
                      border: pw.TableBorder.all(
                        color: PdfColors.grey400,
                        width: 0.5,
                      ),
                      columnWidths: const {
                        0: pw.FlexColumnWidth(0.35),
                        1: pw.FlexColumnWidth(0.65),
                      },
                      children: [
                        _buildPdfRow(peydaFont, 'آدرس', _address.text),
                        _buildPdfRow(peydaFont, 'زمان حادثه', _time.text),
                        _buildPdfRow(peydaFont, 'وضعیت آب و هوا', _weather.text),
                      ]
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  pw.Text(
                    'شرح مختصر حادثه:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      _briefDescription.text.isEmpty ? '---' : _briefDescription.text,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  if (_hasData([_guilty1Vehicle, _guilty1Police, _guilty1Name, _guilty1Father, _guilty1License, _guilty1Route])) ...[
                    pw.Text(
                      'مقصر',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red800,
                      )
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400, width: 1),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                        columnWidths: const {0: pw.FlexColumnWidth(0.35), 1: pw.FlexColumnWidth(0.65)},
                        children: [
                          _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _guilty1Vehicle.text),
                          _buildPdfRow(peydaFont, 'شماره انتظامی', _guilty1Police.text),
                          _buildPdfRow(peydaFont, 'نام راننده', _guilty1Name.text),
                          _buildPdfRow(peydaFont, 'نام پدر', _guilty1Father.text),
                          _buildPdfRow(peydaFont, 'شماره گواهینامه', _guilty1License.text),
                          _buildPdfRow(peydaFont, 'مسیر حرکت', _guilty1Route.text),
                        ]
                      ),
                    ),
                    pw.SizedBox(height: 12),
                  ],
                  
                  if (_hasData([_guilty2Vehicle, _guilty2Police, _guilty2Name, _guilty2Father, _guilty2License, _guilty2Route])) ...[
                    pw.Text(
                      'مقصر دوم',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.orange800,
                      )
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400, width: 1),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                        columnWidths: const {0: pw.FlexColumnWidth(0.35), 1: pw.FlexColumnWidth(0.65)},
                        children: [
                          _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _guilty2Vehicle.text),
                          _buildPdfRow(peydaFont, 'شماره انتظامی', _guilty2Police.text),
                          _buildPdfRow(peydaFont, 'نام راننده', _guilty2Name.text),
                          _buildPdfRow(peydaFont, 'نام پدر', _guilty2Father.text),
                          _buildPdfRow(peydaFont, 'شماره گواهینامه', _guilty2License.text),
                          _buildPdfRow(peydaFont, 'مسیر حرکت', _guilty2Route.text),
                        ]
                      ),
                    ),
                    pw.SizedBox(height: 12),
                  ],
                  
                  if (_hasData([_victim1Vehicle, _victim1Police, _victim1Name, _victim1Father, _victim1License, _victim1Route])) ...[
                    pw.Text(
                      'زیاندیده',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green800,
                      )
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400, width: 1),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                        columnWidths: const {0: pw.FlexColumnWidth(0.35), 1: pw.FlexColumnWidth(0.65)},
                        children: [
                          _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim1Vehicle.text),
                          _buildPdfRow(peydaFont, 'شماره انتظامی', _victim1Police.text),
                          _buildPdfRow(peydaFont, 'نام راننده', _victim1Name.text),
                          _buildPdfRow(peydaFont, 'نام پدر', _victim1Father.text),
                          _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim1License.text),
                          _buildPdfRow(peydaFont, 'مسیر حرکت', _victim1Route.text),
                        ]
                      ),
                    ),
                    pw.SizedBox(height: 12),
                  ],
                  
                  if (_hasData([_victim2Vehicle, _victim2Police, _victim2Name, _victim2Father, _victim2License, _victim2Route])) ...[
                    pw.Text(
                      'زیاندیده دوم',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      )
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400, width: 1),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                        columnWidths: const {0: pw.FlexColumnWidth(0.35), 1: pw.FlexColumnWidth(0.65)},
                        children: [
                          _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim2Vehicle.text),
                          _buildPdfRow(peydaFont, 'شماره انتظامی', _victim2Police.text),
                          _buildPdfRow(peydaFont, 'نام راننده', _victim2Name.text),
                          _buildPdfRow(peydaFont, 'نام پدر', _victim2Father.text),
                          _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim2License.text),
                          _buildPdfRow(peydaFont, 'مسیر حرکت', _victim2Route.text),
                        ]
                      ),
                    ),
                    pw.SizedBox(height: 12),
                  ],
                  
                  if (_hasData([_victim3Vehicle, _victim3Police, _victim3Name, _victim3Father, _victim3License, _victim3Route])) ...[
                    pw.Text(
                      'زیاندیده سوم',
                      style: pw.TextStyle(
                        font: titrFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.purple800,
                      )
                    ),
                    pw.SizedBox(height: 4),
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400, width: 1),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                        columnWidths: const {0: pw.FlexColumnWidth(0.35), 1: pw.FlexColumnWidth(0.65)},
                        children: [
                          _buildPdfRow(peydaFont, 'نوع وسیله نقلیه', _victim3Vehicle.text),
                          _buildPdfRow(peydaFont, 'شماره انتظامی', _victim3Police.text),
                          _buildPdfRow(peydaFont, 'نام راننده', _victim3Name.text),
                          _buildPdfRow(peydaFont, 'نام پدر', _victim3Father.text),
                          _buildPdfRow(peydaFont, 'شماره گواهینامه', _victim3License.text),
                          _buildPdfRow(peydaFont, 'مسیر حرکت', _victim3Route.text),
                        ]
                      ),
                    ),
                    pw.SizedBox(height: 12),
                  ],
                  
                  pw.Text(
                    'تجزیه و تحلیل:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      _analysis.text.isEmpty ? '---' : _analysis.text,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 12),
                  
                  pw.Text(
                    'نظریه کارشناسی:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      _theory.text.isEmpty ? '---' : _theory.text,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  await ExpertLetterheadPreferences.pdfSignature(
                    textFont: peydaFont,
                    titleFont: titrFont,
                    typedSignature: _expertSignature.text,
                  ),
                  pw.Divider(
                    color: PdfColors.black,
                    thickness: 1,
                    height: 20,
                  ),
                  pw.SizedBox(height: 8),
                  
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'مهر و امضای کارشناس',
                        style: pw.TextStyle(
                          font: titrFont,
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        )
                      ),
                      pw.SizedBox(
                        width: 120,
                        height: 50,
                      ),
                    ]
                  ),
                  pw.SizedBox(height: 4),
                  pw.Align(
                    alignment: pw.Alignment.centerRight,
                    child: pw.Text(
                      _expertSignature.text.isEmpty ? '________________' : _expertSignature.text,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.normal,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  
                  pw.Divider(
                    color: PdfColors.grey400,
                    thickness: 0.5,
                  ),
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
                        )
                      ),
                      pw.Text(
                        'نسخه چاپی',
                        style: pw.TextStyle(
                          font: peydaFont,
                          fontSize: 8,
                          color: PdfColors.grey600,
                        )
                      ),
                    ]
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final pdfBytes = await pdf.save();

    if (widget.viewOnly) {
      await Printing.sharePdf(bytes: pdfBytes, filename: 'accident_report.pdf');
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    String pdfBase64 = base64Encode(pdfBytes);

    final Map<String, dynamic> data = {
      'case_number': _caseNumber.text,
      'report_date': '$_year/$_month/$_day',
      'attachment': _attachment.text,
      'address': _address.text,
      'time': _time.text,
      'weather': _weather.text,
      'report_text': _reportText.text,
      'brief_description': _briefDescription.text,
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
      'expert_signature': _expertSignature.text,
      // ============================================================
      // اضافه شدن expert_title به داده‌های ارسالی
      // ============================================================
      'expert_title': _expertTitle,
      // ============================================================
      'pdf_base64': pdfBase64,
    };

    if (_isEditing && _editingId != null) {
      data['id'] = _editingId;
    }

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_accident'),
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
              backgroundColor: _isEditing ? Colors.blue : Colors.green
            )
          );
          await Printing.sharePdf(bytes: pdfBytes, filename: 'accident_report.pdf');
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
          SnackBar(
            content: Text('خطا در ارتباط با سرور: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  pw.TableRow _buildPdfRow(pw.Font font, String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(value.isEmpty ? '---' : value, textDirection: pw.TextDirection.rtl, style: pw.TextStyle(font: font, fontSize: 9))),
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(label, textDirection: pw.TextDirection.rtl, style: pw.TextStyle(font: font, fontSize: 9, fontWeight: pw.FontWeight.bold))),
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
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
            Text(title, style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.bold, fontSize: 14, color: isDark ? Colors.white : Colors.grey[800])),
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
            title: Text(title, style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.bold, fontSize: 14, color: isDark ? Colors.white : Colors.grey[800])),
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

  Widget _buildFormField({required TextEditingController controller, required String label, String? hint, int maxLines = 1, TextInputType? keyboardType}) {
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
          hintText: hint ?? label,
          hintStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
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
          widget.viewOnly ? 'مشاهده کارشناسی تصادفات' : (_isEditing ? 'ویرایش کارشناسی تصادفات' : 'کارشناسی تصادفات'), 
          style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700, fontSize: 16)
        ),
        centerTitle: true,
        actions: [
          _isLoading 
            ? const Padding(padding: EdgeInsets.all(16.0), child: Center(child: CircularProgressIndicator(color: Colors.red)))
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
                  const ExpertLetterheadSettingsCard(),
                  const Center(child: Text('بسمه تعالی', style: TextStyle(fontFamily: 'B Titr', fontSize: 16, color: AppColors.primary, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 8),
                  const Center(child: Text('کارشناسی تصادفات', style: TextStyle(fontFamily: 'B Titr', fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 16),
                  _buildCard('اطلاعات پرونده', [
                    _buildFormField(controller: _caseNumber, label: 'شماره پرونده'),
                    _buildFormField(controller: _attachment, label: 'پیوست'),
                    Row(textDirection: TextDirection.rtl, children: [
                      const Text('تاریخ: ', style: TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w500)),
                      SizedBox(width: 50, child: TextField(textAlign: TextAlign.center, keyboardType: TextInputType.number, style: const TextStyle(fontFamily: 'Peyda', fontSize: 13), decoration: const InputDecoration(hintText: 'سال', hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))), contentPadding: EdgeInsets.symmetric(vertical: 8)), onChanged: (v) => _year = int.tryParse(v) ?? 1403)),
                      const Text(' / '),
                      SizedBox(width: 40, child: TextField(textAlign: TextAlign.center, keyboardType: TextInputType.number, style: const TextStyle(fontFamily: 'Peyda', fontSize: 13), decoration: const InputDecoration(hintText: 'ماه', hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))), contentPadding: EdgeInsets.symmetric(vertical: 8)), onChanged: (v) => _month = int.tryParse(v) ?? 1)),
                      const Text(' / '),
                      SizedBox(width: 40, child: TextField(textAlign: TextAlign.center, keyboardType: TextInputType.number, style: const TextStyle(fontFamily: 'Peyda', fontSize: 13), decoration: const InputDecoration(hintText: 'روز', hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))), contentPadding: EdgeInsets.symmetric(vertical: 8)), onChanged: (v) => _day = int.tryParse(v) ?? 1)),
                    ]),
                    const SizedBox(height: 8),
                    _buildFormField(controller: _address, label: 'آدرس'),
                    _buildFormField(controller: _time, label: 'زمان حادثه (ساعت)', hint: 'مثال: 14:30'),
                    _buildFormField(controller: _weather, label: 'وضعیت آب و هوا', hint: 'آفتابی / بارانی / برفی / ابری'),
                    _buildFormField(controller: _reportText, label: 'گزارش کارشناسی', maxLines: 3),
                    _buildFormField(
                      controller: _briefDescription, 
                      label: 'شرح مختصر حادثه', 
                      maxLines: 3,
                      hint: 'توضیحات مختصر در مورد نحوه وقوع حادثه'
                    ),
                  ]),
                  // ============================================================
                  // کارت جدید برای انتخاب عنوان کارشناس
                  // ============================================================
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
                  // ============================================================
                  _buildToggleCard('مقصر', _showGuilty1, (val) => setState(() => _showGuilty1 = val), [
                    _buildFormField(controller: _guilty1Vehicle, label: 'نوع وسیله نقلیه'),
                    _buildFormField(controller: _guilty1Police, label: 'شماره انتظامی'),
                    _buildFormField(controller: _guilty1Name, label: 'نام راننده'),
                    _buildFormField(controller: _guilty1Father, label: 'نام پدر'),
                    _buildFormField(controller: _guilty1License, label: 'شماره گواهینامه'),
                    _buildFormField(controller: _guilty1Route, label: 'مسیر حرکت'),
                  ]),
                  _buildToggleCard('مقصر دوم', _showGuilty2, (val) => setState(() => _showGuilty2 = val), [
                    _buildFormField(controller: _guilty2Vehicle, label: 'نوع وسیله نقلیه'),
                    _buildFormField(controller: _guilty2Police, label: 'شماره انتظامی'),
                    _buildFormField(controller: _guilty2Name, label: 'نام راننده'),
                    _buildFormField(controller: _guilty2Father, label: 'نام پدر'),
                    _buildFormField(controller: _guilty2License, label: 'شماره گواهینامه'),
                    _buildFormField(controller: _guilty2Route, label: 'مسیر حرکت'),
                  ]),
                  _buildToggleCard('زیاندیده', _showVictim1, (val) => setState(() => _showVictim1 = val), [
                    _buildFormField(controller: _victim1Vehicle, label: 'نوع وسیله نقلیه'),
                    _buildFormField(controller: _victim1Police, label: 'شماره انتظامی'),
                    _buildFormField(controller: _victim1Name, label: 'نام راننده'),
                    _buildFormField(controller: _victim1Father, label: 'نام پدر'),
                    _buildFormField(controller: _victim1License, label: 'شماره گواهینامه'),
                    _buildFormField(controller: _victim1Route, label: 'مسیر حرکت'),
                  ]),
                  _buildToggleCard('زیاندیده دوم', _showVictim2, (val) => setState(() => _showVictim2 = val), [
                    _buildFormField(controller: _victim2Vehicle, label: 'نوع وسیله نقلیه'),
                    _buildFormField(controller: _victim2Police, label: 'شماره انتظامی'),
                    _buildFormField(controller: _victim2Name, label: 'نام راننده'),
                    _buildFormField(controller: _victim2Father, label: 'نام پدر'),
                    _buildFormField(controller: _victim2License, label: 'شماره گواهینامه'),
                    _buildFormField(controller: _victim2Route, label: 'مسیر حرکت'),
                  ]),
                  _buildToggleCard('زیاندیده سوم', _showVictim3, (val) => setState(() => _showVictim3 = val), [
                    _buildFormField(controller: _victim3Vehicle, label: 'نوع وسیله نقلیه'),
                    _buildFormField(controller: _victim3Police, label: 'شماره انتظامی'),
                    _buildFormField(controller: _victim3Name, label: 'نام راننده'),
                    _buildFormField(controller: _victim3Father, label: 'نام پدر'),
                    _buildFormField(controller: _victim3License, label: 'شماره گواهینامه'),
                    _buildFormField(controller: _victim3Route, label: 'مسیر حرکت'),
                  ]),
                  _buildCard('تجزیه و تحلیل', [
                    _buildFormField(controller: _analysis, label: 'تجزیه و تحلیل', maxLines: 4),
                  ]),
                  _buildCard('نظریه کارشناسی', [
                    _buildFormField(controller: _theory, label: 'نظریه کارشناسی', maxLines: 4),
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
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _saveAndGeneratePdf,
                style: ElevatedButton.styleFrom(backgroundColor: _isEditing ? Colors.blue : AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
                icon: _isLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.picture_as_pdf, color: Colors.white),
                label: Text(_isEditing ? 'اعمال تغییرات و خروجی PDF' : 'ذخیره و خروجی PDF', style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}