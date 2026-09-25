import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';
import 'archive_screen.dart';

/// Native sale contract form with server storage and electronic signatures.
class ContractScreen extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final int? serverId;
  final bool viewOnly;
  const ContractScreen({super.key, this.initialData, this.serverId, this.viewOnly = false});

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  static const _apiUrl = 'https://esalatcar.ir/api.php';
  static const _tag = '🔵 [CONTRACT]';

  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, SignatureController> _signatures = {};
  final List<Uint8List> _images = [];
  bool _saving = false;
  String? _editingId;
  int? _serverId;

  void _log(String message) {
    // ignore: avoid_print
    print('$_tag $message');
  }

  void _logError(String message, Object error, [StackTrace? stack]) {
    // ignore: avoid_print
    print('$_tag ❌ $message | ${error.runtimeType}: $error');
    if (stack != null) {
      // ignore: avoid_print
      print('$_tag ❌ STACK: $stack');
    }
  }

  static const _groups = <(String, List<(String, String, bool)>)>[
    ('مشخصات قرارداد', [
      ('contractTime', 'ساعت تنظیم قرارداد', false),
      ('contractNumber', 'شماره قرارداد', false),
    ]),
    ('ماده یک: مشخصات طرفین — فروشنده', [
      ('sellerName', 'نام و نام خانوادگی', true), ('sellerFather', 'فرزند', true),
      ('sellerNationalId', 'شماره ملی (۱۰ رقم)', true), ('sellerBirthCert', 'شماره شناسنامه', true),
      ('sellerIssuePlace', 'صادره', true), ('sellerBirthDate', 'تاریخ تولد', true),
      ('sellerAddress', 'آدرس', true), ('sellerPhone', 'شماره تلفن', true),
    ]),
    ('ماده یک: مشخصات طرفین — خریدار', [
      ('buyerName', 'نام و نام خانوادگی', true), ('buyerFather', 'فرزند', true),
      ('buyerNationalId', 'شماره ملی (۱۰ رقم)', true), ('buyerBirthCert', 'شماره شناسنامه', true),
      ('buyerIssuePlace', 'صادره', true), ('buyerBirthDate', 'تاریخ تولد', true),
      ('buyerAddress', 'آدرس', true), ('buyerPhone', 'تلفن تماس', true),
    ]),
    ('ماده دو: موضوع و مشخصات مورد معامله', [
      ('carDang', 'تعداد دانگ', true), ('carType', 'نوع وسیله نقلیه', true),
      ('carPlate', 'شماره انتظامی خودرو', true), ('carColor', 'نوع رنگ', true),
      ('carModel', 'مدل خودرو (سال شمسی)', true), ('carChassis', 'شماره شاسی', true),
      ('carEngine', 'شماره موتور', true),
    ]),
    ('ماده سه: ثمن مورد معامله', [
      ('totalPriceNum', 'مبلغ کل به عدد (تومان)', true), ('totalPriceWord', 'مبلغ کل به حروف', true),
      ('depositNum', 'مبلغ بیعانه به عدد (تومان)', true), ('depositWord', 'مبلغ بیعانه به حروف', true),
      ('remainNum', 'مبلغ باقیمانده به عدد (تومان)', true), ('remainWord', 'مبلغ باقیمانده به حروف', true),
      ('ownerBankCard', 'شماره کارت بانکی مالک (۱۶ رقم)', true),
    ]),
    ('مدارک و مستندات خودرو', [
      ('carDocuments', 'مدارک خودرو', false),
    ]),
    ('ماده چهار: نحوه پرداخت ثمن', [
      ('paymentMethod', 'نحوه و زمان پرداخت ثمن', false),
    ]),
    ('ماده پنج: شرایط مورد توافق طرفین', [
      ('notaryNumber', 'شماره دفترخانه', false), ('notaryDate', 'تاریخ مراجعه به دفترخانه', false),
      ('notaryTime', 'ساعت مراجعه به دفترخانه', false), ('deliveryTime', 'ساعت تحویل خودرو', false),
      ('deliveryDate', 'تاریخ تحویل خودرو', false),
      ('penaltyDelay', 'وجه التزام تأخیر روزانه (تومان)', false),
      ('penaltyCancel', 'وجه التزام فسخ غیرقانونی (تومان)', false),
      ('waiveOptions', 'اسقاط خیارات', false),
      ('additionalTerms', 'سایر شرایط و تعهدات', false),
    ]),
    ('ماده شش: هزینه‌های نقل و انتقال', [
      ('costsText', 'هزینه‌ها و مسئولیت‌های نقل و انتقال', false),
    ]),
    ('ماده هفت: مشخصات شهود', [
      ('witness1Name', 'نام شاهد اول', false), ('witness1NationalId', 'کد ملی شاهد اول', false),
      ('witness1Phone', 'تلفن شاهد اول', false), ('witness2Name', 'نام شاهد دوم', false),
      ('witness2NationalId', 'کد ملی شاهد دوم', false), ('witness2Phone', 'تلفن شاهد دوم', false),
    ]),
    ('ماده هشت: سایر توضیحات', [
      ('otherNotes', 'توضیحات و شروط تکمیلی', false),
    ]),
  ];

  @override
  void initState() {
    super.initState();
    for (final group in _groups) {
      for (final (id, label, _) in group.$2) {
        _fields[id] = TextEditingController();
      }
    }
    _fields['waiveOptions']!.text =
        'کلیه خیارات قانونی به استثنای خیار تدلیس و تقلب از سوی طرفین اسقاط گردید';
    _fields['costsText']!.text =
        '۱- هزینه نقل و انتقال دارایی و مالیات برعهده فروشنده است\n'
        '۲- هزینه عوارض شهرداری، آزادراهی و طرح ترافیک بر عهده فروشنده است\n'
        '۳- هزینه تنظیم وکالت تعویض پلاک برعهده فروشنده است\n'
        '۴- جرایم راهنمایی و رانندگی تا زمان تحویل برعهده فروشنده است\n'
        '۵- هزینه اخذ و تعویض پلاک برعهده خریدار است';
    _fields['otherNotes']!.text =
        'مورد معامله به رویت خریدار رسیده و از کم و کیف آن آگاه گردیده است. این قرارداد در هشت ماده تنظیم و در صحت و سلامت روحی و روانی طرفین امضا گردید.';
    _fields['additionalTerms']!.text =
        'تا زمان تسویه کامل ثمن، خریدار حق واگذاری، انتقال، فروش، رهن یا اجاره خودرو را ندارد. فروشنده موظف است خودرو را در زمان توافق‌شده تحویل دهد.';
    for (final key in ['seller', 'buyer', 'witness1', 'witness2']) {
      _signatures[key] = SignatureController(penStrokeWidth: 2, penColor: const Color(0xff1a237e));
    }
    if (widget.initialData != null) {
      for (final entry in _fields.entries) {
        entry.value.text = widget.initialData![entry.key]?.toString() ?? '';
      }
      _serverId = widget.serverId;
      _editingId = widget.initialData!['id']?.toString();
      final imagesList = widget.initialData!['images'] as List? ?? [];
      for (final img in imagesList) {
        final decoded = _decodeBase64(img.toString());
        if (decoded != null) _images.add(decoded);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) { c.dispose(); }
    for (final c in _signatures.values) { c.dispose(); }
    super.dispose();
  }

  bool _isLong(String id) => const {'sellerAddress','buyerAddress','paymentMethod','waiveOptions','additionalTerms','costsText','otherNotes'}.contains(id);
  bool _isNumeric(String id) => const {'sellerNationalId','buyerNationalId','sellerPhone','buyerPhone','witness1NationalId','witness2NationalId','witness1Phone','witness2Phone','totalPriceNum','depositNum','remainNum','ownerBankCard','penaltyDelay','penaltyCancel'}.contains(id);

  String? _validate(String id, String? value, bool required) {
    final v = (value ?? '').trim();
    if (required && v.isEmpty) return 'این فیلد الزامی است';
    if (v.isEmpty) return null;
    final digits = v.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '').replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      const fa = '۰۱۲۳۴۵۶۷۸۹'; const ar = '٠١٢٣٤٥٦٧٨٩';
      final ch = m[0]!; final idx = fa.indexOf(ch);
      return (idx >= 0 ? idx : ar.indexOf(ch)).toString();
    });
    if (id.endsWith('NationalId') && digits.length != 10) return 'کد ملی باید ۱۰ رقم باشد';
    if ((id == 'sellerPhone' || id == 'buyerPhone' || id.endsWith('Phone')) && (digits.length != 11 || !digits.startsWith('09'))) return 'شماره تماس باید ۱۱ رقم و با ۰۹ شروع شود';
    if (id == 'ownerBankCard' && digits.length != 16) return 'شماره کارت باید ۱۶ رقم باشد';
    return null;
  }

  Map<String, dynamic> _record({required String id, required String createdAt}) => {
    'id': id, 'created_at': createdAt,
    for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
    'signatures': Map<String, dynamic>.from(widget.initialData?['signatures'] as Map? ?? {}),
    'images': _images.map(base64Encode).toList(),
  };

  Future<bool> _save() async {
    if (widget.viewOnly) return false;
    if (!_formKey.currentState!.validate()) return false;
    if (_signatures['seller']!.isEmpty || _signatures['buyer']!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امضای فروشنده و خریدار الزامی است.')));
      return false;
    }
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionId = prefs.getString('PHPSESSID');
      final id = _editingId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final now = DateTime.now().toIso8601String();
      final record = _record(id: id, createdAt: now);
      for (final entry in _signatures.entries) {
        final image = await _signaturePng(entry.value);
        if (image != null) {
          (record['signatures'] as Map<String, dynamic>)[entry.key] = 'data:image/png;base64,${base64Encode(image)}';
        }
      }
      final payload = Map<String, dynamic>.from(record)..['id'] = _serverId ?? 0;
      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_sale_contract'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || result['success'] != true) {
        throw Exception(result['message'] ?? 'ذخیره مبایعه‌نامه انجام نشد');
      }
      _serverId = int.tryParse(result['contract_id'].toString());
      _editingId = _serverId?.toString() ?? id;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مبایعه‌نامه در سرور ذخیره شد.')));
      return true;
    } catch (e, st) {
      _logError('_save failed', e, st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال مبایعه‌نامه به سرور انجام نشد: $e')));
      return false;
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<Uint8List?> _signaturePng(SignatureController controller) async {
    if (controller.isEmpty) return null;
    try {
      return await controller.toPngBytes();
    } catch (_) {
      return null;
    }
  }

  Uint8List? _decodeBase64(String value) {
    try {
      if (value.isEmpty) return null;
      final clean = value
          .replaceFirst(RegExp(r'^data:[^;]+;base64,'), '')
          .replaceAll(RegExp(r'\s+'), '');
      if (clean.isEmpty) return null;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  bool _isValidImage(Uint8List? bytes) {
    if (bytes == null || bytes.length < 8) return false;
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true;
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    return false;
  }

  /// ساخت PDF در Isolate جداگانه تا UI هنگ نکنه
  Future<void> _print(Map<String, dynamic> row, {bool share = true}) async {
    _log('_print START share=$share');
    try {
      // 1) آماده‌سازی داده‌ها در ترد اصلی (سبک)
      final rows = <List<String>>[];
      for (final group in _groups) {
        rows.add([group.$1, '']);
        for (final (id, label, _) in group.$2) {
          rows.add([label, row[id]?.toString() ?? '']);
        }
      }

      // 2) لود فونت به صورت bytes (قابل انتقال به Isolate)
      final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
      final fontBytes = fontData.buffer.asUint8List();

      // 3) آماده‌سازی امضاها به صورت bytes
      final signatures = _safeSignatures(row);
      final sigBytes = <String, Uint8List>{};
      for (final key in ['seller', 'buyer', 'witness1', 'witness2']) {
        final bytes = _decodeBase64((signatures[key] ?? '').toString());
        if (_isValidImage(bytes)) sigBytes[key] = bytes!;
      }

      // 4) آماده‌سازی تصاویر به صورت bytes
      final imageBytesList = <Uint8List>[];
      final imagesList = row['images'] as List? ?? [];
      for (final imgStr in imagesList) {
        final bytes = _decodeBase64(imgStr.toString());
        if (_isValidImage(bytes)) imageBytesList.add(bytes!);
      }

      // 5) ساخت PDF در Isolate جداگانه
      final pdfBytes = await compute(
        _buildContractPdf,
        _PdfInput(
          rows: rows,
          fontBytes: fontBytes,
          signatures: sigBytes,
          images: imageBytesList,
          contractNumber: (row['contractNumber'] ?? '').toString(),
        ),
      );

      _log('PDF built: ${pdfBytes.length} bytes');

      // 6) نمایش یا اشتراک‌گذاری
      if (share) {
        await Printing.sharePdf(
          bytes: pdfBytes,
          filename: 'sale_contract_${row['contractNumber'] ?? row['id']}.pdf',
        );
      } else {
        await Printing.layoutPdf(onLayout: (_) async => pdfBytes);
      }
      _log('_print SUCCESS');
    } catch (e, st) {
      _logError('_print failed', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطا در تولید PDF: $e')),
        );
      }
    }
  }

  Map<String, dynamic> _safeSignatures(Map<String, dynamic> row) {
    try {
      final s = row['signatures'];
      if (s is Map) return Map<String, dynamic>.from(s);
    } catch (_) {}
    return <String, dynamic>{};
  }

  Future<void> _addImages() async {
    if (_images.length >= 5) return;
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 70, maxWidth: 1200, maxHeight: 1200);
    if (picked.isEmpty) return;
    for (final file in picked.take(5 - _images.length)) {
      final bytes = await file.readAsBytes();
      if (bytes.length <= 250 * 1024) {
        _images.add(bytes);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حجم هر تصویر باید حداکثر ۲۵۰ کیلوبایت باشد.')));
      }
    }
    if (mounted) setState(() {});
  }

  Widget _section(String title, List<Widget> children) => Card(
    color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'مبایعه‌نامه خودرو',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _saving ? null : _saveAndGeneratePdf,
            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
            tooltip: widget.viewOnly ? 'مشاهده PDF' : 'ذخیره و خروجی PDF',
          ),
        ],
      ),
      body: Stack(children: [
        Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Text(
                'بسمه تعالی\nفرم مبایعه‌نامه خودرو',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              for (final group in _groups)
                _section(group.$1, [
                  for (final (id, label, required) in group.$2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: TextFormField(
                        readOnly: widget.viewOnly,
                        controller: _fields[id],
                        textDirection: TextDirection.rtl,
                        keyboardType: _isNumeric(id) ? TextInputType.number : TextInputType.text,
                        maxLines: _isLong(id) ? 3 : 1,
                        decoration: InputDecoration(
                          labelText: required ? '$label *' : label,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                        ),
                        validator: (value) => _validate(id, value, required),
                      ),
                    ),
                ]),
              if (!widget.viewOnly)
                _section('پیوست تصاویر اسناد خودرو (حداکثر ۵ تصویر، هرکدام ۲۵۰ کیلوبایت)', [
                  OutlinedButton.icon(
                    onPressed: _images.length >= 5 ? null : _addImages,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text('افزودن تصویر (${_images.length}/۵)'),
                  ),
                  if (_images.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (var i = 0; i < _images.length; i++)
                          InputChip(
                            label: Text('تصویر ${i + 1} (${(_images[i].length / 1024).round()}KB)'),
                            onDeleted: () => setState(() => _images.removeAt(i)),
                          ),
                      ],
                    ),
                ]),
              _section('امضای الکترونیکی', [
                for (final entry in _signatures.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          const {
                            'seller': 'فروشنده',
                            'buyer': 'خریدار',
                            'witness1': 'شاهد اول',
                            'witness2': 'شاهد دوم',
                          }[entry.key]!,
                        ),
                        const SizedBox(height: 5),
                        if (!widget.viewOnly)
                          Container(
                            height: 130,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: Colors.blueGrey),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Signature(
                              controller: entry.value,
                              backgroundColor: Colors.white,
                            ),
                          ),
                        if (widget.initialData?['signatures'] is Map)
                          Builder(builder: (_) {
                            final sigMap = widget.initialData!['signatures'] as Map;
                            final sigVal = sigMap[entry.key]?.toString() ?? '';
                            if (sigVal.isEmpty) return const SizedBox.shrink();
                            final decoded = _decodeBase64(sigVal);
                            if (!_isValidImage(decoded)) return const SizedBox.shrink();
                            return Container(
                              height: 90,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.all(8),
                              color: Colors.white,
                              child: Image.memory(decoded!, height: 72, fit: BoxFit.contain),
                            );
                          }),
                        if (!widget.viewOnly)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: entry.value.clear,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('پاک کردن امضا'),
                            ),
                          ),
                      ],
                    ),
                  ),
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
                onPressed: _saving ? null : _saveAndGeneratePdf,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 4,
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
          ),
      ]),
    );
  }

  Future<void> _saveAndGeneratePdf() async {
    if (widget.viewOnly) {
      if (widget.initialData != null) {
        await _print(widget.initialData!, share: false);
      }
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final saved = await _save();
    if (!saved) return;
    if (!mounted) return;

    final record = _record(id: _editingId ?? '', createdAt: DateTime.now().toIso8601String());
    for (final entry in _signatures.entries) {
      final image = await _signaturePng(entry.value);
      if (image != null) {
        (record['signatures'] as Map<String, dynamic>)[entry.key] = 'data:image/png;base64,${base64Encode(image)}';
      }
    }
    await _print(record, share: false);

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ArchiveScreen()),
      );
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// کد ساخت PDF — این تابع در Isolate جداگانه اجرا می‌شه
// ═══════════════════════════════════════════════════════════════

class _PdfInput {
  final List<List<String>> rows;
  final Uint8List fontBytes;
  final Map<String, Uint8List> signatures;
  final List<Uint8List> images;
  final String contractNumber;
  const _PdfInput({
    required this.rows,
    required this.fontBytes,
    required this.signatures,
    required this.images,
    required this.contractNumber,
  });
}

/// این تابع در Isolate جدا اجرا می‌شه و UI رو هنگ نمی‌کنه.
Future<Uint8List> _buildContractPdf(_PdfInput input) async {
  // فونت رو از bytes می‌سازیم (چون pw.Font قابل انتقال بین Isolate نیست)
  final font = pw.Font.ttf(ByteData.sublistView(input.fontBytes));
  final doc = pw.Document();

  // امضاها رو decode می‌کنیم
  final sigImages = <String, pw.MemoryImage>{};
  for (final entry in input.signatures.entries) {
    sigImages[entry.key] = pw.MemoryImage(entry.value);
  }

  // تصاویر رو decode می‌کنیم
  final docImages = input.images.map(pw.MemoryImage.new).toList();

  // جدول اصلی رو به چند جدول کوچیک‌تر تقسیم می‌کنیم تا سریع‌تر رندر شه
  // هر گروه یه جدول جدا می‌شه
  final groupTables = <pw.Widget>[];
  List<List<String>> currentGroup = [];
  for (final row in input.rows) {
    if (row.length == 2 && row[1].isEmpty) {
      // این یه سرگروهه — گروه قبلی رو ببند
      if (currentGroup.isNotEmpty) {
        groupTables.add(_buildTable(currentGroup, font));
        groupTables.add(pw.SizedBox(height: 8));
        currentGroup = [];
      }
      // تیتر گروه
      groupTables.add(pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        color: PdfColors.grey300,
        child: pw.Text(row[0], style: pw.TextStyle(font: font, fontWeight: pw.FontWeight.bold, fontSize: 10)),
      ));
    } else {
      currentGroup.add(row);
    }
  }
  if (currentGroup.isNotEmpty) {
    groupTables.add(_buildTable(currentGroup, font));
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(14),
    build: (_) => [
      pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.black, width: 1.5),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        padding: const pw.EdgeInsets.all(12),
        child: pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text('بسمه تعالی', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 11)),
              pw.SizedBox(height: 4),
              pw.Text('مبایعه‌نامه خودرو', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Text('شماره قرارداد: ${input.contractNumber.isEmpty ? "—" : input.contractNumber}', style: pw.TextStyle(font: font, fontSize: 10)),
              pw.SizedBox(height: 8),
              ...groupTables,
              if (docImages.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text('تصاویر پیوست:', style: pw.TextStyle(font: font, fontWeight: pw.FontWeight.bold, fontSize: 11)),
                pw.SizedBox(height: 6),
                for (final img in docImages) ...[
                  pw.SizedBox(height: 4),
                  pw.Image(img, height: 120, fit: pw.BoxFit.contain),
                ],
              ],
              pw.SizedBox(height: 16),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  for (final key in ['seller', 'buyer', 'witness1', 'witness2'])
                    pw.Column(children: [
                      pw.Text(
                        const {
                          'seller': 'امضای فروشنده',
                          'buyer': 'امضای خریدار',
                          'witness1': 'امضای شاهد اول',
                          'witness2': 'امضای شاهد دوم',
                        }[key]!,
                        style: pw.TextStyle(font: font, fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      if (sigImages.containsKey(key))
                        pw.Image(sigImages[key]!, width: 100, height: 50)
                      else
                        pw.SizedBox(width: 100, height: 50),
                    ]),
                ],
              ),
            ],
          ),
        ),
      ),
    ],
  ));

  return doc.save();
}

pw.Widget _buildTable(List<List<String>> rows, pw.Font font) {
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColor(0.7, 0.7, 0.7), width: 0.5),
    columnWidths: const {
      0: pw.FlexColumnWidth(3),
      1: pw.FlexColumnWidth(2),
    },
    children: [
      for (final item in rows)
        pw.TableRow(children: [
          pw.Padding(
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(item[1], textAlign: pw.TextAlign.right, style: pw.TextStyle(font: font, fontSize: 9)),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(4),
            child: pw.Text(item[0], textAlign: pw.TextAlign.right, style: pw.TextStyle(font: font, fontSize: 9)),
          ),
        ]),
    ],
  );
}
