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
import 'package:signature/signature.dart';
import '../core/app_theme.dart';
import '../widgets/expert_letterhead.dart';

import 'home_screen.dart';

class DamageFormScreen extends StatefulWidget {
  final Map<String, dynamic>? editData;
  final bool viewOnly;
  final String reportTitle;
  final bool isPriceDrop;

  const DamageFormScreen({Key? key, this.editData, this.viewOnly = false, this.reportTitle = 'ارزیابی خسارت', this.isPriceDrop = false}) : super(key: key);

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
  final TextEditingController _marketValue = TextEditingController();
  bool _showElectronicSignature = false;
  final SignatureController _electronicSignatureController = SignatureController(penStrokeWidth: 2, penColor: Colors.black, exportBackgroundColor: Colors.white);
  final TextEditingController _expertSignature = TextEditingController();

  int? _year, _month, _day;
  String _expertTitle = 'کارشناس رسمی دادگستری';
  
  bool _isEditing = false;
  int? _editingId;
  bool _isLoading = false;

  final List<String> _expertTitles = [
    'کارشناس رسمی دادگستری',
    'کارشناس رسمی قوه قضائیه',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.editData == null) {
      ExpertLetterheadPreferences.isSignatureEnabled().then((enabled) {
        if (mounted) setState(() => _showElectronicSignature = enabled);
      });
    }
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
        _marketValue.text = widget.editData!['market_value'] ?? '';
        _showElectronicSignature = ['1', 'true', 'yes'].contains((widget.editData!['expert_electronic_signature'] ?? '').toString().toLowerCase());
        _expertSignature.text = widget.editData!['expert_signature'] ?? '';
        _expertTitle = widget.editData!['expert_title'] == 'کارشناس عالی تصادفات و امور فنی' ? 'کارشناس رسمی قوه قضائیه' : (widget.editData!['expert_title'] ?? 'کارشناس رسمی دادگستری');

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

  @override
  void dispose() {
    _electronicSignatureController.dispose();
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

  Future<void> _saveAndGeneratePdf() async {
    if (!widget.viewOnly && !_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final pw.Font peydaFont = await _loadPeydaFont();
    final pw.Font titrFont = await _loadTitrFont();
    

    final letterheadWidgets = await ExpertLetterheadPreferences.pdfHeader(
      documentNumber: _caseNumber.text.isEmpty ? '---' : _caseNumber.text,
      attachment: _attachment.text,
      reportTitle: widget.reportTitle,
      expertTitle: _expertTitle,
      textFont: peydaFont,
      titleFont: titrFont,
    );
    final Uint8List? electronicSignatureBytes = _showElectronicSignature ? await _electronicSignatureController.toPngBytes() : null;
    final signatureWidget = await ExpertLetterheadPreferences.pdfSignature(
      textFont: peydaFont,
      titleFont: titrFont,
      typedSignature: _expertSignature.text,
      electronicSignatureBytes: electronicSignatureBytes,
      showElectronicSignature: _showElectronicSignature,
    );

    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica()));
    
    final now = Jalali.now();
    final dateStr = '${now.year}/${now.month}/${now.day}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(56.7),
        textDirection: pw.TextDirection.rtl,
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        pageTheme: pw.PageTheme(
          // حاشیه محتوای صفحه و قاب بیرونی از یک مبنا محاسبه می‌شوند.
          margin: const pw.EdgeInsets.all(56.7),
          buildBackground: (context) => pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 2),
              borderRadius: pw.BorderRadius.circular(6),
            ),
          ),
        ),
        build: (pw.Context context) => [
                  ...letterheadWidgets,

                  pw.SizedBox(height: 16),
                  
                  pw.SizedBox(height: 12),
                  
                  // بخش گزارش
                  pw.Text(
                    'سلام علیکم:',
                    textDirection: pw.TextDirection.rtl,
                    textAlign: pw.TextAlign.right,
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
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  // مشخصات وسیله نقلیه
                  pw.Text(
                    'مشخصات وسیله نقلیه:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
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
                        _buildPdfRow(peydaFont, 'نوع وسیله', _vehicleType.text),
                        _buildPdfRow(peydaFont, 'سیستم', _system.text),
                        _buildPdfRow(peydaFont, 'تیپ', _tip.text),
                        _buildPdfRow(peydaFont, 'شماره انتظامی', _policeNumber.text),
                        _buildPdfRow(peydaFont, 'شماره موتور', _engineNo.text),
                        _buildPdfRow(peydaFont, 'شماره شاسی', _chassisNo.text),
                        _buildPdfRow(peydaFont, 'رنگ', _color.text),
                        _buildPdfRow(peydaFont, 'تعداد محور', _axles.text),
                        _buildPdfRow(peydaFont, 'مدل', _model.text),
                      ]
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  // اطلاعات خسارت
                  pw.Text(
                    'اطلاعات خسارت:',
                    style: pw.TextStyle(
                      font: titrFont,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    )
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.red50,
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(
                        color: PdfColors.red200,
                        width: 1,
                      ),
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
                          )
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          _damageParts.text.isEmpty ? '--------------------' : _damageParts.text,
                          textDirection: pw.TextDirection.rtl,
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            font: peydaFont,
                            fontSize: 10,
                          )
                        ),
                        pw.SizedBox(height: 10),
                        if (widget.isPriceDrop)
                          pw.Text(
                            'ارزش روز خودرو: ${_marketValue.text.isEmpty ? '---' : _marketValue.text} تومان',
                            style: pw.TextStyle(font: peydaFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'افت قیمت خودرو: ${_priceDrop.text.isEmpty ? '---' : _priceDrop.text} تومان',
                          style: pw.TextStyle(
                            font: peydaFont,
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.red800,
                          )
                        ),
                      ]
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  // نظریه کارشناسی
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
                      _opinion.text.isEmpty ? '--------------------' : _opinion.text,
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: peydaFont,
                        fontSize: 10,
                      )
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  
                  signatureWidget,
                  pw.Divider(
                    color: PdfColors.black,
                    thickness: 0.5,
                    height: 6,
                  ),
                  pw.SizedBox(height: 8),
                  
                  // خط جداکننده پایین
                  pw.Divider(
                    color: PdfColors.grey400,
                    thickness: 0.5,
                  ),
                  pw.SizedBox(height: 4),
                  
                  // فوتر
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
        ].map((widget) => pw.Container(
          width: double.infinity,
          // قاب بیرونی در لبه محدوده چاپ است؛ محتوا باید ۱۶ پوینت داخل قاب بماند.
          padding: const pw.EdgeInsets.symmetric(horizontal: 16),
          alignment: pw.Alignment.centerRight,
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: widget,
          ),
        )).toList(),
      ),
    );

    final pdfBytes = await pdf.save();

    if (widget.viewOnly) {
      await Printing.sharePdf(bytes: pdfBytes, filename: 'damage_report.pdf');
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    String pdfBase64 = base64Encode(pdfBytes);

    final Map<String, dynamic> data = {
      'case_number': _caseNumber.text,
      'report_date': _year != null && _month != null && _day != null ? '$_year/$_month/$_day' : '',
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
      'market_value': _marketValue.text,
      'expert_electronic_signature': _showElectronicSignature ? '1' : '0',
      'pdf_base64': pdfBase64,
      'report_type': widget.isPriceDrop ? 'price_drop' : 'damage',
    };

    if (_isEditing && _editingId != null) {
      data['id'] = _editingId;
    }

    try {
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
              backgroundColor: _isEditing ? Colors.blue : Colors.green
            )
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

  // متد ساخت ردیف های جدول با ترتیب صحیح (مقدار چپ، عنوان راست)
  pw.TableRow _buildPdfRow(pw.Font font, String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              value.isEmpty ? '---' : value,
              textDirection: pw.TextDirection.rtl,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(font: font, fontSize: 9),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              label,
              textDirection: pw.TextDirection.rtl,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(font: font, fontSize: 9, fontWeight: pw.FontWeight.bold),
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
                  const ExpertLetterheadSettingsCard(),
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
                              contentPadding: EdgeInsets.symmetric(vertical: 8)
                            ),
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
                              contentPadding: EdgeInsets.symmetric(vertical: 8)
                            ),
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
                              contentPadding: EdgeInsets.symmetric(vertical: 8)
                            ),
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
                    if (widget.isPriceDrop)
                      Row(children: [
                        Expanded(child: _buildFormField(controller: _marketValue, label: 'ارزش روز خودرو (تومان)', keyboardType: TextInputType.number)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildFormField(controller: _priceDrop, label: 'افت قیمت خودرو (تومان)', keyboardType: TextInputType.number)),
                      ])
                    else
                      _buildFormField(controller: _priceDrop, label: 'مبلغ خسارت خودرو (تومان)', keyboardType: TextInputType.number),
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
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('نمایش کادر امضای الکترونیکی کارشناس (اختیاری)', style: TextStyle(fontFamily: 'Peyda', fontSize: 13)),
                      value: _showElectronicSignature,
                      onChanged: widget.viewOnly ? null : (value) => setState(() => _showElectronicSignature = value),
                      activeColor: AppColors.primary,
                    ),
                    if (_showElectronicSignature) ...[
                      const SizedBox(height: 8),
                      Container(
                        height: 150,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Signature(
                          controller: _electronicSignatureController,
                          backgroundColor: Colors.white,
                          height: 150,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: widget.viewOnly ? null : () => _electronicSignatureController.clear(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('پاک کردن امضا'),
                        ),
                      ),
                    ],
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
