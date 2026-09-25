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
      // همان ترتیب و داده‌های فرم فعلی حفظ شده است؛ فقط رندر PDF تغییر کرده.
      final rows = <List<String>>[];
      for (final group in _groups) {
        rows.add([group.$1, '']);
        for (final (id, label, _) in group.$2) {
          rows.add([label, row[id]?.toString() ?? '']);
        }
      }

      final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
      final fontBytes = fontData.buffer.asUint8List();

      final signatures = _safeSignatures(row);
      final sigBytes = <String, Uint8List>{};
      for (final key in ['seller', 'buyer', 'witness1', 'witness2']) {
        final bytes = _decodeBase64((signatures[key] ?? '').toString());
        if (_isValidImage(bytes)) {
          sigBytes[key] = bytes!;
        }
      }

      // تصاویر اسناد همچنان در رکورد ذخیره می‌شوند و هیچ بخش دیگری از
      // برنامه تغییر نمی‌کند. مطابق @media print فایل HTML، upload-section
      // در خروجی چاپ فرم نمایش داده نمی‌شود.
      final contractNumber = (row['contractNumber'] ?? '').toString();
      final contractTime = (row['contractTime'] ?? '').toString();

      final dateText = _formatPersianDate(DateTime.now());

      final pdfBytes = await compute(
        _buildContractPdf,
        _PdfInput(
          rows: rows,
          fontBytes: fontBytes,
          signatures: sigBytes,
          contractNumber: contractNumber,
          contractTime: contractTime,
          dateText: dateText,
        ),
      );

      _log('PDF built: ${pdfBytes.length} bytes');

      if (share) {
        await Printing.sharePdf(
          bytes: pdfBytes,
          filename: 'sale_contract_${contractNumber.isEmpty ? row['id'] : contractNumber}.pdf',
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

  /// تاریخ شمسی بدون نیاز به پکیج جدید؛ برای هدر چاپ PDF.
  String _formatPersianDate(DateTime date) {
    final gYear = date.year;
    final gMonth = date.month;
    final gDay = date.day;

    final gy = gYear - 1600;
    final gm = gMonth - 1;
    final gd = gDay - 1;

    final gDayNo = 365 * gy +
        ((gy + 3) ~/ 4) -
        ((gy + 99) ~/ 100) +
        ((gy + 399) ~/ 400);

    const gdm = <int>[
      0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334
    ];

    var dayNo = gDayNo + gdm[gm] + gd;
    if (gm > 1 && ((gYear % 4 == 0 && gYear % 100 != 0) || gYear % 400 == 0)) {
      dayNo++;
    }

    var jy = 979 + 33 * (dayNo ~/ 12053);
    dayNo %= 12053;

    jy += 4 * (dayNo ~/ 1461);
    dayNo %= 1461;

    if (dayNo >= 366) {
      jy += (dayNo - 1) ~/ 365;
      dayNo = (dayNo - 1) % 365;
    }

    final jm = dayNo < 186 ? 1 + (dayNo ~/ 31) : 7 + ((dayNo - 186) ~/ 30);
    final jd = 1 + (dayNo < 186 ? dayNo % 31 : (dayNo - 186) % 30);

    final fa = <String>[
      '۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'
    ];

    String faNumber(int value) {
      return value
          .toString()
          .split('')
          .map((d) => fa[int.parse(d)])
          .join();
    }

    return '${faNumber(jy)}/${faNumber(jm).padLeft(2, '۰')}/${faNumber(jd).padLeft(2, '۰')}';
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
// کد ساخت PDF — مشابه خروجی چاپ HTML
// ═══════════════════════════════════════════════════════════════

class _PdfInput {
  final List<List<String>> rows;
  final Uint8List fontBytes;
  final Map<String, Uint8List> signatures;
  final String contractNumber;
  final String contractTime;
  final String dateText;

  const _PdfInput({
    required this.rows,
    required this.fontBytes,
    required this.signatures,
    required this.contractNumber,
    required this.contractTime,
    required this.dateText,
  });
}

/// ساخت PDF با همان منطق و ظاهر کلی بخش @media print فایل HTML:
/// - A4 عمودی
/// - حاشیه کم
/// - هدر چاپ با کادر قرمز
/// - تیترهای قرمز برای ماده‌ها
/// - چیدمان 4 ستونه فشرده
/// - نمایش فیلدها با کادر ظریف
/// - نمایش 4 امضا در یک ردیف
/// - متن‌های چندخطی با حفظ line break
Future<Uint8List> _buildContractPdf(_PdfInput input) async {
  final font = pw.Font.ttf(ByteData.sublistView(input.fontBytes));
  final doc = pw.Document();

  final textStyle = pw.TextStyle(
    font: font,
    fontSize: 8.5,
    lineSpacing: 1.1,
  );

  final labelStyle = pw.TextStyle(
    font: font,
    fontSize: 7.4,
    fontWeight: pw.FontWeight.bold,
  );

  final sectionStyle = pw.TextStyle(
    font: font,
    fontSize: 9,
    fontWeight: pw.FontWeight.bold,
    color: PdfColors.white,
  );

  final subTitleStyle = pw.TextStyle(
    font: font,
    fontSize: 8.2,
    fontWeight: pw.FontWeight.bold,
  );

  final signatureImages = <String, pw.MemoryImage>{};
  for (final entry in input.signatures.entries) {
    signatureImages[entry.key] = pw.MemoryImage(entry.value);
  }

  // rows همان داده‌های فرم Flutter هستند، اما در اینجا به شکل
  // ساختار چاپ HTML گروه‌بندی می‌شوند.
  final sections = <_PdfSection>[];
  _PdfSection? current;

  for (final row in input.rows) {
    if (row.length == 2 && row[1].isEmpty) {
      current = _PdfSection(title: row[0]);
      sections.add(current);
    } else if (current != null && row.length >= 2) {
      current.items.add(_PdfField(label: row[0], value: row[1]));
    }
  }

  // در HTML دو متن ثابت داخل ماده 5 به عنوان بندهای 5 و 6 چاپ می‌شوند.
  final extraClauses = <String>[
    '• تا زمان تسویه کامل ثمن معامله، خریدار حق واگذاری، انتقال و فروش و یا رهن و اجاره خودرو به شخص حقیقی یا حقوقی دیگری را ندارد.',
    '• زمان و مکان تحویل خودرو طبق قرارداد باید صورت پذیرد و فروشنده موظف به تحویل خودرو به خریدار می‌باشد.',
  ];

  final content = <pw.Widget>[
    _buildPrintHeader(
      font: font,
      contractNumber: input.contractNumber,
      contractTime: input.contractTime,
      dateText: input.dateText,
    ),
    pw.SizedBox(height: 4),
  ];

  for (final section in sections) {
    content.add(_buildPdfSection(
      section,
      font: font,
      textStyle: textStyle,
      labelStyle: labelStyle,
      sectionStyle: sectionStyle,
      subTitleStyle: subTitleStyle,
      extraClauses: section.title.contains('ماده پنج') ? extraClauses : null,
    ));
    content.add(pw.SizedBox(height: 3));
  }

  content.add(_buildSignatures(
    font: font,
    signatures: signatureImages,
  ));

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(17, 11, 17, 11),
      theme: pw.ThemeData.withFont(base: font),
      build: (_) => [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.red, width: 0.85),
          ),
          padding: const pw.EdgeInsets.fromLTRB(7, 5, 7, 5),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: content,
            ),
          ),
        ),
      ],
    ),
  );

  return doc.save();
}

class _PdfSection {
  final String title;
  final List<_PdfField> items = [];

  _PdfSection({required this.title});
}

class _PdfField {
  final String label;
  final String value;

  const _PdfField({
    required this.label,
    required this.value,
  });
}

pw.Widget _buildPrintHeader({
  required pw.Font font,
  required String contractNumber,
  required String contractTime,
  required String dateText,
}) {
  final small = pw.TextStyle(
    font: font,
    fontSize: 8,
    fontWeight: pw.FontWeight.bold,
  );

  pw.Widget box(String text, {bool bold = true}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.red, width: 0.75),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Text(
        text,
        textDirection: pw.TextDirection.rtl,
        style: pw.TextStyle(
          font: font,
          fontSize: 8,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  return pw.Container(
    height: 42,
    child: pw.Stack(
      children: [
        pw.Positioned(
          top: 0,
          right: 0,
          child: box('بسمه تعالی'),
        ),
        pw.Positioned(
          top: 20,
          right: 0,
          child: box(
            'شماره قرارداد: ${contractNumber.trim().isEmpty ? '—' : contractNumber.trim()}',
          ),
        ),
        pw.Positioned(
          top: 0,
          left: 0,
          child: box(
            'تاریخ: ${dateText.trim().isEmpty ? '—' : dateText.trim()}',
            bold: false,
          ),
        ),
        pw.Positioned(
          top: 20,
          left: 0,
          child: box(
            'ساعت تنظیم: ${contractTime.trim().isEmpty ? '—' : contractTime.trim()}',
          ),
        ),
        pw.Center(
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 18),
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 2,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.red, width: 0.75),
                borderRadius: pw.BorderRadius.circular(2),
              ),
              child: pw.Text(
                'مبایعه‌نامه خودرو',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  font: font,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildPdfSection(
  _PdfSection section, {
  required pw.Font font,
  required pw.TextStyle textStyle,
  required pw.TextStyle labelStyle,
  required pw.TextStyle sectionStyle,
  required pw.TextStyle subTitleStyle,
  List<String>? extraClauses,
}) {
  final title = section.title;

  final widgets = <pw.Widget>[
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(
        horizontal: 6,
        vertical: 2.5,
      ),
      decoration: pw.BoxDecoration(
        color: PdfColors.red,
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Text(
        title,
        textDirection: pw.TextDirection.rtl,
        style: sectionStyle,
      ),
    ),
    pw.SizedBox(height: 2),
  ];

  // فیلدهای این ماده بر اساس رفتار grid-3 / grid-2 نسخه HTML
  // در چهار ستون فشرده چاپ می‌شوند.
  final columns = <List<_PdfField>>[];
  for (var i = 0; i < 4; i++) {
    columns.add([]);
  }

  for (var i = 0; i < section.items.length; i++) {
    columns[i % 4].add(section.items[i]);
  }

  // برای متن‌های بلند، به جای یک سلول بسیار باریک، کل عرض صفحه را می‌گیرد.
  final longIds = <String>{
    'نحوه و زمان پرداخت ثمن',
    'اسقاط خیارات',
    'هزینه‌ها و مسئولیت‌های نقل و انتقال',
    'توضیحات و شروط تکمیلی',
  };

  var hasLong = false;
  for (final field in section.items) {
    if (longIds.contains(field.label)) {
      hasLong = true;
      widgets.add(
        _buildLongField(
          field,
          font: font,
          labelStyle: labelStyle,
          textStyle: textStyle,
        ),
      );
      widgets.add(pw.SizedBox(height: 2));
    }
  }

  // اگر این ماده فیلد بلند دارد، آن‌ها از grid حذف می‌شوند.
  final gridItems = section.items
      .where((f) => !longIds.contains(f.label))
      .where((f) => !(section.title.contains('ماده پنج') && f.label == 'سایر شرایط و تعهدات'))
      .toList();

  if (gridItems.isNotEmpty) {
    widgets.add(
      _buildFourColumnGrid(
        gridItems,
        font: font,
        labelStyle: labelStyle,
        textStyle: textStyle,
      ),
    );
  }

  if (extraClauses != null) {
    widgets.add(pw.SizedBox(height: 2));
    widgets.add(
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(
          horizontal: 6,
          vertical: 3,
        ),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          border: pw.Border(
            right: pw.BorderSide(color: PdfColors.red, width: 2),
          ),
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            for (final clause in extraClauses)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 1),
                child: pw.Text(
                  clause,
                  textDirection: pw.TextDirection.rtl,
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 7.7,
                    lineSpacing: 1.1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // HTML نسخه چاپی متن بندهای ثابت ماده 5 را نیز دارد.
  if (title.contains('ماده پنج') && section.items.isNotEmpty && !hasLong) {
    // بدون تغییر در داده اصلی؛ فقط برای حفظ ساختار چاپ HTML.
  }

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: widgets,
  );
}

pw.Widget _buildFourColumnGrid(
  List<_PdfField> fields, {
  required pw.Font font,
  required pw.TextStyle labelStyle,
  required pw.TextStyle textStyle,
}) {
  return pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(1),
      1: pw.FlexColumnWidth(1),
      2: pw.FlexColumnWidth(1),
      3: pw.FlexColumnWidth(1),
    },
    border: pw.TableBorder.symmetric(
      inside: pw.BorderSide(
        color: PdfColors.grey600,
        width: 0.35,
      ),
    ),
    children: [
      for (var start = 0; start < fields.length; start += 4)
        pw.TableRow(
          children: [
            for (var col = 0; col < 4; col++)
              _buildFieldCell(
                start + col < fields.length ? fields[start + col] : null,
                font: font,
                labelStyle: labelStyle,
                textStyle: textStyle,
              ),
          ],
        ),
    ],
  );
}

pw.Widget _buildFieldCell(
  _PdfField? field, {
  required pw.Font font,
  required pw.TextStyle labelStyle,
  required pw.TextStyle textStyle,
}) {
  if (field == null) {
    return pw.Container(
      height: 25,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
          color: PdfColors.grey500,
          width: 0.35,
        ),
      ),
    );
  }

  return pw.Container(
    padding: const pw.EdgeInsets.all(2),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(
        color: PdfColors.grey500,
        width: 0.35,
      ),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(
          field.label,
          textDirection: pw.TextDirection.rtl,
          textAlign: pw.TextAlign.right,
          maxLines: 2,
          style: labelStyle,
        ),
        pw.SizedBox(height: 1),
        pw.Container(
          width: double.infinity,
          constraints: const pw.BoxConstraints(minHeight: 13),
          padding: const pw.EdgeInsets.symmetric(
            horizontal: 2,
            vertical: 1,
          ),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: PdfColors.grey500,
              width: 0.35,
            ),
            borderRadius: pw.BorderRadius.circular(1),
          ),
          child: pw.Text(
            field.value.trim().isEmpty ? ' ' : field.value.trim(),
            textDirection: pw.TextDirection.rtl,
            textAlign: pw.TextAlign.right,
            softWrap: true,
            style: textStyle,
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildLongField(
  _PdfField field, {
  required pw.Font font,
  required pw.TextStyle labelStyle,
  required pw.TextStyle textStyle,
}) {
  final value = field.value.trim();

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Text(
        field.label,
        textDirection: pw.TextDirection.rtl,
        textAlign: pw.TextAlign.right,
        style: labelStyle,
      ),
      pw.SizedBox(height: 1),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(
          horizontal: 3,
          vertical: 2,
        ),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: PdfColors.grey500,
            width: 0.4,
          ),
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Text(
          value.isEmpty ? ' ' : value,
          textDirection: pw.TextDirection.rtl,
          textAlign: pw.TextAlign.right,
          softWrap: true,
          style: pw.TextStyle(
            font: font,
            fontSize: 7.8,
            lineSpacing: 1.2,
          ),
        ),
      ),
    ],
  );
}

pw.Widget _buildSignatures({
  required pw.Font font,
  required Map<String, pw.MemoryImage> signatures,
}) {
  const labels = <String, String>{
    'seller': 'فروشنده',
    'buyer': 'خریدار',
    'witness1': 'شاهد ۱',
    'witness2': 'شاهد ۲',
  };

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(
          horizontal: 6,
          vertical: 2.5,
        ),
        decoration: pw.BoxDecoration(
          color: PdfColors.red,
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Text(
          'امضای الکترونیکی',
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(
            font: font,
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      ),
      pw.SizedBox(height: 3),
      pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(1),
          1: pw.FlexColumnWidth(1),
          2: pw.FlexColumnWidth(1),
          3: pw.FlexColumnWidth(1),
        },
        children: [
          pw.TableRow(
            children: [
              for (final key in labels.keys)
                pw.Container(
                  margin: const pw.EdgeInsets.symmetric(horizontal: 1),
                  padding: const pw.EdgeInsets.all(2),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    border: pw.Border.all(
                      color: PdfColors.grey500,
                      width: 0.45,
                    ),
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        labels[key]!,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          font: font,
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Container(
                        height: 48,
                        width: double.infinity,
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          border: pw.Border.all(
                            color: PdfColors.grey600,
                            width: 0.4,
                          ),
                        ),
                        alignment: pw.Alignment.center,
                        child: signatures.containsKey(key)
                            ? pw.Image(
                                signatures[key]!,
                                fit: pw.BoxFit.contain,
                                width: 92,
                                height: 44,
                              )
                            : pw.SizedBox(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    ],
  );
}
