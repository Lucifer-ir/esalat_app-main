import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';

import '../core/app_theme.dart';
import '../widgets/expert_letterhead.dart';

class PriceAssessmentScreen extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  const PriceAssessmentScreen({super.key, this.initialData});
  @override
  State<PriceAssessmentScreen> createState() => _PriceAssessmentScreenState();
}

class _PriceAssessmentScreenState extends State<PriceAssessmentScreen> {
  static const _storageKey = 'local_price_assessment_records_v1';
  final _formKey = GlobalKey<FormState>();
  final _caseNumber = TextEditingController();
  final _attachment = TextEditingController();
  final _reportText = TextEditingController(
    text: 'با احترام در اجرای قرار صادره موضوع پرونده کلاسه فوق در تاریخ مندرج ضمن بازدید و معاینه فنی خودروی مذکور نظریه کارشناسی به شرح ذیل به آگاهی می رساند'
  );
  final _opinion = TextEditingController(
    text: 'با توجه به بررسی وضعیت و مشخصات وسیله نقلیه، ارزش پایه خودرو با لحاظ شرایط و اوصاف اعلام‌شده، مبلغ ریال معادل تومان برآورد و تعیین می‌گردد.'
  );
  final _expertName = TextEditingController();
  final _expertField = TextEditingController();
  final _expertLicense = TextEditingController();
  final _vehicleType = TextEditingController();
  final _system = TextEditingController();
  final _tip = TextEditingController();
  final _policeNumber = TextEditingController();
  final _engineNo = TextEditingController();
  final _chassisNo = TextEditingController();
  final _color = TextEditingController();
  final _axles = TextEditingController();
  final _model = TextEditingController();

  final _bodyStatus = TextEditingController();
  final _dashboard = TextEditingController();
  final _seats = TextEditingController();
  final _equipment = TextEditingController();
  final _appearanceDefects = TextEditingController();
  final _depreciation = TextEditingController();
  final _registration = TextEditingController();
  final _engine = TextEditingController();
  final _gearbox = TextEditingController();
  final _differential = TextEditingController();
  final _tires = TextEditingController();
  final _baseValue = TextEditingController();

  final _electronicSignatureController = SignatureController(
    penStrokeWidth: 2,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );
  String? _savedElectronicSignatureBase64;
  bool _showElectronicSignature = false;
  String _expertTitle = 'کارشناس رسمی دادگستری';
  String _logo = 'vokala';
  String _recordDate = '';
  int? _recordId;
  bool _loading = false;
  bool _viewOnly = false;
  final _expertTitles = const ['کارشناس رسمی دادگستری', 'کارشناس رسمی قوه قضائیه'];

  @override
  void initState() {
    super.initState();
    _viewOnly = widget.initialData?['viewOnly'] == true;
    if (widget.initialData != null) {
      _loadFormData(widget.initialData!);
    } else {
      _recordDate = _jalaliToday();
    }
    _loadSignaturePreference();
  }

  Future<void> _loadSignaturePreference() async {
    final enabled = await ExpertLetterheadPreferences.isSignatureEnabled();
    if (!mounted || widget.initialData != null) return;
    setState(() => _showElectronicSignature = enabled);
  }

  String _jalaliToday() {
    final date = Jalali.now();
    return '${date.year}/${date.month}/${date.day}';
  }

  void _loadFormData(Map<String, dynamic> data) {
    _recordId = int.tryParse(data['id']?.toString() ?? '');
    _recordDate = data['date']?.toString() ?? _jalaliToday();
    _caseNumber.text = data['caseNumber']?.toString() ?? '';
    _attachment.text = data['attachment']?.toString() ?? '';
    _reportText.text = data['reportText']?.toString() ?? _reportText.text;
    _opinion.text = data['opinion']?.toString() ?? _opinion.text;
    _expertName.text = data['expertName']?.toString() ?? '';
    _expertField.text = data['expertField']?.toString() ?? '';
    _expertLicense.text = data['expertLicense']?.toString() ?? '';
    _expertTitle = data['expertTitle']?.toString() ?? _expertTitle;
    _logo = data['logo']?.toString() == 'kj' ? 'kj' : 'vokala';
    _vehicleType.text = data['vehicleType']?.toString() ?? '';
    _system.text = data['system']?.toString() ?? '';
    _tip.text = data['tip']?.toString() ?? '';
    _policeNumber.text = data['policeNumber']?.toString() ?? '';
    _engineNo.text = data['engineNo']?.toString() ?? '';
    _chassisNo.text = data['chassisNo']?.toString() ?? '';
    _color.text = data['color']?.toString() ?? '';
    _axles.text = data['axles']?.toString() ?? '';
    _model.text = data['model']?.toString() ?? '';
    _bodyStatus.text = data['bodyStatus']?.toString() ?? '';
    _dashboard.text = data['dashboard']?.toString() ?? '';
    _seats.text = data['seats']?.toString() ?? '';
    _equipment.text = data['equipment']?.toString() ?? '';
    _appearanceDefects.text = data['appearanceDefects']?.toString() ?? '';
    _depreciation.text = data['depreciation']?.toString() ?? '';
    _registration.text = data['registration']?.toString() ?? '';
    _engine.text = data['engine']?.toString() ?? '';
    _gearbox.text = data['gearbox']?.toString() ?? '';
    _differential.text = data['differential']?.toString() ?? '';
    _tires.text = data['tires']?.toString() ?? '';
    _baseValue.text = data['baseValue']?.toString() ?? '';
    _showElectronicSignature = data['showElectronicSignature'] == true;
    _savedElectronicSignatureBase64 = data['electronicSignatureBase64']?.toString();
  }

  @override
  void dispose() {
    for (final controller in [
      _caseNumber, _attachment, _reportText, _opinion, _expertName, _expertField, _expertLicense,
      _vehicleType, _system, _tip, _policeNumber, _engineNo, _chassisNo, _color, _axles, _model,
      _bodyStatus, _dashboard, _seats, _equipment, _appearanceDefects,
      _depreciation, _registration, _engine, _gearbox, _differential,
      _tires, _baseValue,
    ]) {
      controller.dispose();
    }
    _electronicSignatureController.dispose();
    super.dispose();
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(fontFamily: 'Peyda')),
      backgroundColor: isError ? Colors.red : AppColors.primary,
    ));
  }

  Map<String, dynamic> _serialize() => {
    'id': _recordId ?? DateTime.now().microsecondsSinceEpoch,
    'type': 'price_assessment',
    'label': 'ذخیره در گوشی',
    'date': _recordDate,
    'caseNumber': _caseNumber.text.trim(),
    'attachment': _attachment.text.trim(),
    'reportText': _reportText.text,
    'opinion': _opinion.text,
    'expertName': _expertName.text.trim(),
    'expertField': _expertField.text.trim(),
    'expertLicense': _expertLicense.text.trim(),
    'expertTitle': _expertTitle,
    'logo': _logo,
    'vehicleType': _vehicleType.text,
    'system': _system.text,
    'tip': _tip.text,
    'policeNumber': _policeNumber.text,
    'engineNo': _engineNo.text,
    'chassisNo': _chassisNo.text,
    'color': _color.text,
    'axles': _axles.text,
    'model': _model.text,
    'bodyStatus': _bodyStatus.text,
    'dashboard': _dashboard.text,
    'seats': _seats.text,
    'equipment': _equipment.text,
    'appearanceDefects': _appearanceDefects.text,
    'depreciation': _depreciation.text,
    'registration': _registration.text,
    'engine': _engine.text,
    'gearbox': _gearbox.text,
    'differential': _differential.text,
    'tires': _tires.text,
    'baseValue': _baseValue.text,
    'showElectronicSignature': _showElectronicSignature,
    'electronicSignatureBase64': _savedElectronicSignatureBase64,
    'updatedAt': DateTime.now().toIso8601String(),
  };

  Future<List<Map<String, dynamic>>> _readRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalRecord() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      if (_showElectronicSignature && !_electronicSignatureController.isEmpty) {
        final signatureBytes = await _electronicSignatureController.toPngBytes();
        if (signatureBytes != null && signatureBytes.isNotEmpty) {
          _savedElectronicSignatureBase64 = base64Encode(signatureBytes);
        }
      } else if (!_showElectronicSignature) {
        _savedElectronicSignatureBase64 = null;
      }
      final data = _serialize();
      final records = await _readRecords();
      final index = records.indexWhere((item) => item['id'].toString() == data['id'].toString());
      if (index >= 0) {
        records[index] = data;
      } else {
        records.insert(0, data);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(records));
      _recordId = data['id'] as int;
      _notify('فرم ارزیابی قیمت فقط در فضای داخلی گوشی ذخیره شد.');
    } catch (error) {
      _notify('ذخیره‌سازی محلی انجام نشد: $error', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deleteLocalRecord(int id) async {
    final records = await _readRecords();
    final removed = records.where((item) => item['id'].toString() == id.toString()).toList();
    records.removeWhere((item) => item['id'].toString() == id.toString());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(records));
    for (final item in removed) {
      final path = item['imagePath']?.toString();
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _openRecord(Map<String, dynamic> data, {bool viewOnly = false}) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PriceAssessmentScreen(initialData: {...data, 'viewOnly': viewOnly})),
    );
  }

  Future<void> _showLocalRecords() async {
    final records = await _readRecords();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .78,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Expanded(child: Text('بایگانی محلی ارزیابی قیمت', style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w800))),
                Text('${records.length} فرم', style: const TextStyle(fontFamily: 'Peyda')),
              ]),
            ),
            const Divider(height: 1),
            Expanded(
              child: records.isEmpty
                ? const Center(child: Text('هنوز فرمی در گوشی ذخیره نشده است', style: TextStyle(fontFamily: 'Peyda')))
                : ListView.separated(
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final record = records[index];
                      return ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.price_check_outlined)),
                        title: Text('پرونده ${record['caseNumber']?.toString().isNotEmpty == true ? record['caseNumber'] : 'بدون شماره'}', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
                        subtitle: Text('${record['date'] ?? ''} • ذخیره در گوشی', style: const TextStyle(fontFamily: 'Peyda')),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _openRecord(record, viewOnly: true);
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) async {
                            Navigator.pop(sheetContext);
                            if (value == 'edit') {
                              await _openRecord(record);
                            } else if (value == 'delete') {
                              await _deleteLocalRecord(record['id'] as int);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('ویرایش')),
                            PopupMenuItem(value: 'delete', child: Text('حذف')),
                          ],
                        ),
                      );
                    },
                  ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<pw.Font> _loadFont(String asset) async {
    try {
      return pw.Font.ttf(await rootBundle.load(asset));
    } catch (_) {
      return pw.Font.helvetica();
    }
  }

  Future<void> _exportPdf() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final peyda = await _loadFont('assets/fonts/Peyda-Regular.ttf');
      final titr = await _loadFont('assets/fonts/B-Titr.ttf');
      Uint8List? signatureBytes;
      if (_showElectronicSignature) {
        if (!_electronicSignatureController.isEmpty) {
          signatureBytes = await _electronicSignatureController.toPngBytes();
          if (signatureBytes != null && signatureBytes.isNotEmpty) {
            _savedElectronicSignatureBase64 = base64Encode(signatureBytes);
          }
        }
        if ((signatureBytes == null || signatureBytes.isEmpty) &&
            (_savedElectronicSignatureBase64?.isNotEmpty ?? false)) {
          signatureBytes = base64Decode(_savedElectronicSignatureBase64!);
        }
      }

      final header = await ExpertLetterheadPreferences.pdfHeader(
        documentNumber: _caseNumber.text.isEmpty ? '---' : _caseNumber.text,
        attachment: _attachment.text,
        reportTitle: 'ارزیابی قیمت',
        logoSelection: _logo,
        expertTitle: _expertTitle,
        expertName: _expertName.text,
        expertField: _expertField.text,
        expertLicense: _expertLicense.text,
        textFont: peyda,
        titleFont: titr,
      );
      final signatureWidget = await ExpertLetterheadPreferences.pdfSignature(
        textFont: peyda,
        titleFont: titr,
        typedSignature: _expertName.text,
        expertField: _expertField.text,
        electronicSignatureBytes: signatureBytes,
        showElectronicSignature: _showElectronicSignature,
      );

      final pdf = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica()));
      final now = Jalali.now();
      final dateStr = '${now.year}/${now.month}/${now.day}';

      final vehicleRows = <List<String>>[
        ['نوع وسیله', _vehicleType.text],
        ['سیستم', _system.text],
        ['تیپ', _tip.text],
        ['شماره انتظامی', _policeNumber.text],
        ['شماره موتور', _engineNo.text],
        ['شماره شاسی', _chassisNo.text],
        ['رنگ', _color.text],
        ['تعداد محور', _axles.text],
        ['مدل', _model.text],
      ];
      final evaluationRows = <List<String>>[
        ['وضعیت اتاق', _bodyStatus.text],
        ['داشبورد', _dashboard.text],
        ['صندلی و تودوزی', _seats.text],
        ['تجهیزات', _equipment.text],
        ['نقایص ظاهری', _appearanceDefects.text],
        ['درصد استهلاک', _depreciation.text],
        ['قابلیت شماره‌گذاری', _registration.text],
        ['موتور', _engine.text],
        ['گیربکس', _gearbox.text],
        ['دیفرانسیل', _differential.text],
        ['لاستیک‌ها', _tires.text],
        ['ارزش پایه (به تومان)', _baseValue.text],
      ];

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(34, 30, 34, 30),
          textDirection: pw.TextDirection.rtl,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          footer: (pw.Context context) => pw.Container(
            width: double.infinity,
            alignment: pw.Alignment.centerRight,
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Text(
                'تاریخ چاپ: $dateStr',
                style: pw.TextStyle(font: peyda, fontSize: 8, color: PdfColors.grey600),
              ),
            ),
          ),
          pageTheme: pw.PageTheme(
            margin: const pw.EdgeInsets.all(56.7),
            buildBackground: (context) => pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 2),
                borderRadius: pw.BorderRadius.circular(6),
              ),
            ),
          ),
          build: (pw.Context context) => [
            ...header,
            pw.SizedBox(height: 4),
            pw.Text(
              'سلام علیکم:',
              textDirection: pw.TextDirection.rtl,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(font: titr, fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                _reportText.text.isEmpty ? '--------------------' : _reportText.text,
                textDirection: pw.TextDirection.rtl,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(font: peyda, fontSize: 10),
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'مشخصات وسیله نقلیه:',
              style: pw.TextStyle(font: titr, fontSize: 12, fontWeight: pw.FontWeight.bold),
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
                children: vehicleRows.map((row) => _buildPdfRow(peyda, row[0], row[1])).toList(),
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'ارزیابی وضعیت و فنی خودرو',
              style: pw.TextStyle(font: titr, fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.32),
                  1: pw.FlexColumnWidth(0.18),
                  2: pw.FlexColumnWidth(0.32),
                  3: pw.FlexColumnWidth(0.18),
                },
                children: List.generate(
                  (evaluationRows.length / 2).ceil(),
                  (index) {
                    final left = evaluationRows[index * 2];
                    final rightIndex = index * 2 + 1;
                    final right = rightIndex < evaluationRows.length
                        ? evaluationRows[rightIndex]
                        : ['', ''];
                    return _buildPdfEvaluationRow(peyda, left, right);
                  },
                ),
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'نظریه کارشناسی:',
              style: pw.TextStyle(font: titr, fontSize: 12, fontWeight: pw.FontWeight.bold),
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
                textDirection: pw.TextDirection.rtl,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(font: peyda, fontSize: 10),
              ),
            ),
            pw.SizedBox(height: 16),
            signatureWidget,
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey400, thickness: 0.5),
          ].map((widget) => pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 16),
            alignment: pw.Alignment.centerRight,
            child: pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: widget,
            ),
          )).toList(),
        ),
      );
      await Printing.sharePdf(bytes: await pdf.save(), filename: 'price_assessment.pdf');
    } catch (error) {
      _notify('ساخت PDF انجام نشد: $error', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  pw.TableRow _buildPdfEvaluationRow(
    pw.Font font,
    List<String> first,
    List<String> second,
  ) {
    pw.Widget cell(String value, {bool isLabel = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          value.isEmpty ? '' : value,
          textDirection: pw.TextDirection.rtl,
          textAlign: pw.TextAlign.right,
          style: pw.TextStyle(
            font: font,
            fontSize: 8,
            fontWeight: isLabel ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ),
    );

    // PDF table columns are laid out left-to-right; reverse cell order
    // so the visual reading order is label/value from right to left.
    return pw.TableRow(children: [
      cell(second[1]),
      cell(second[0], isLabel: true),
      cell(first[1]),
      cell(first[0], isLabel: true),
    ]);
  }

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

  Widget _field(TextEditingController controller, String label, {int lines = 1, TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: TextFormField(
        controller: controller,
        readOnly: _viewOnly,
        maxLines: lines,
        keyboardType: keyboardType,
        textDirection: TextDirection.rtl,
        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2D3748) : const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        ),
        validator: (value) => value == null || value.trim().isEmpty ? 'لطفاً $label را وارد کنید' : null,
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: Padding(
      padding: const EdgeInsets.all(13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontFamily: 'Peyda', fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        ...children,
      ]),
    ),
  );

  Future<void> _saveAndClose() async {
    await _saveLocalRecord();
    if (!mounted || _recordId == null) return;
    await _exportPdf();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(_viewOnly ? 'مشاهده ارزیابی قیمت' : 'ارزیابی قیمت', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 16)),
        centerTitle: true,
        actions: [
          IconButton(tooltip: 'بایگانی محلی', onPressed: _showLocalRecords, icon: const Icon(Icons.folder_open_outlined)),
          IconButton(tooltip: 'خروجی PDF', onPressed: _loading ? null : _exportPdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
        ],
      ),
      body: Stack(children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
          child: Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Center(child: Text('بسمه تعالی', style: TextStyle(fontFamily: 'B Titr', fontSize: 16, color: AppColors.primary, fontWeight: FontWeight.bold))),
              const SizedBox(height: 8),
              const Center(child: Text('کارشناسی ارزیابی قیمت', style: TextStyle(fontFamily: 'B Titr', fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.bold))),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: Colors.blue.withOpacity(.10), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.blue.withOpacity(.25))),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.phone_android, size: 15, color: Colors.blue),
                    SizedBox(width: 5),
                    Text('ذخیره در گوشی', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: Colors.blue, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              ExpertLetterheadLogoSelector(value: _logo, onChanged: _viewOnly ? null : (value) => setState(() => _logo = value)),
              _card('اطلاعات پرونده', [
                _field(_caseNumber, 'شماره پرونده'),
                _field(_expertName, 'نام کارشناس'),
                _field(_expertField, 'رشته کارشناس'),
                _field(_expertLicense, 'شماره پروانه'),
                DropdownButtonFormField<String>(
                  value: _expertTitle,
                  decoration: const InputDecoration(labelText: 'عنوان کارشناس', border: OutlineInputBorder(), labelStyle: TextStyle(fontFamily: 'Peyda')),
                  items: _expertTitles.map((title) => DropdownMenuItem(value: title, child: Text(title, style: const TextStyle(fontFamily: 'Peyda')))).toList(),
                  onChanged: _viewOnly ? null : (value) => setState(() => _expertTitle = value ?? _expertTitle),
                ),
                _field(_attachment, 'پیوست'),
                Align(alignment: Alignment.centerRight, child: Text('تاریخ: $_recordDate', style: const TextStyle(fontFamily: 'Peyda', fontSize: 12))),
                _field(_reportText, 'گزارش', lines: 3),
              ]),
              _card('مشخصات وسیله نقلیه', [
                _field(_vehicleType, 'نوع وسیله'),
                _field(_system, 'سیستم'),
                _field(_tip, 'تیپ'),
                _field(_policeNumber, 'شماره انتظامی'),
                _field(_engineNo, 'شماره موتور'),
                _field(_chassisNo, 'شماره شاسی'),
                _field(_color, 'رنگ'),
                _field(_axles, 'تعداد محور'),
                _field(_model, 'مدل'),
              ]),
              _card('ارزیابی وضعیت و قیمت خودرو', [
                _field(_bodyStatus, 'وضعیت اتاق', lines: 2),
                _field(_dashboard, 'داشبورد'),
                _field(_seats, 'صندلی و تودوزی'),
                _field(_equipment, 'تجهیزات', lines: 2),
                _field(_appearanceDefects, 'نقایص ظاهری', lines: 3),
                _field(_depreciation, 'درصد استهلاک', keyboardType: TextInputType.number),
                _field(_registration, 'قابلیت شماره‌گذاری'),
                _field(_engine, 'موتور'),
                _field(_gearbox, 'گیربکس'),
                _field(_differential, 'دیفرانسیل'),
                _field(_tires, 'لاستیک‌ها'),
                _field(_baseValue, 'ارزش پایه (به تومان)', keyboardType: TextInputType.number),
              ]),
              _card('نظریه کارشناسی', [
                _field(_opinion, 'نظریه کارشناسی', lines: 4),
              ]),
              _card('امضای الکترونیکی کارشناس', [
                if (_viewOnly && (_savedElectronicSignatureBase64?.isNotEmpty ?? false))
                  Container(
                    height: 125,
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.blueGrey.shade200),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Image.memory(
                      base64Decode(_savedElectronicSignatureBase64!),
                      fit: BoxFit.contain,
                    ),
                  ),
                if (!_viewOnly && (_savedElectronicSignatureBase64?.isNotEmpty ?? false))
                  const Text('امضای قبلی ذخیره شده است؛ در صورت نیاز می‌توانید امضای جدید ثبت کنید.', style: TextStyle(fontFamily: 'Peyda', fontSize: 11)),
                if (!_viewOnly)
                  ExpertElectronicSignatureField(
                    controller: _electronicSignatureController,
                    enabled: _showElectronicSignature,
                    readOnly: _viewOnly,
                    onChanged: (value) => setState(() {
                      _showElectronicSignature = value;
                      if (!value) {
                        _electronicSignatureController.clear();
                        _savedElectronicSignatureBase64 = null;
                      }
                    }),
                  ),
                if (_viewOnly && !(_savedElectronicSignatureBase64?.isNotEmpty ?? false))
                  const Text('امضای الکترونیکی برای این گزارش ثبت نشده است.', style: TextStyle(fontFamily: 'Peyda', color: Colors.grey)),
              ]),
              _card('بایگانی محلی', [
                const Text('اطلاعات این فرم فقط در فضای داخلی همین دستگاه نگهداری می‌شود و به سرور ارسال نمی‌گردد.', style: TextStyle(fontFamily: 'Peyda', fontSize: 12)),
                TextButton.icon(onPressed: _showLocalRecords, icon: const Icon(Icons.folder_open_outlined), label: const Text('مشاهده فرم‌های ذخیره‌شده', style: TextStyle(fontFamily: 'Peyda'))),
              ]),
            ]),
          ),
        ),
        if (_loading) const Positioned.fill(child: ColoredBox(color: Color(0x33000000), child: Center(child: CircularProgressIndicator()))),
        if (!_viewOnly)
          Positioned(left: 14, right: 14, bottom: 12, child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _saveAndClose,
              icon: const Icon(Icons.save_outlined),
              label: const Text('ذخیره در گوشی', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 15)),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
            ),
          )),
      ]),
    );
  }
}
