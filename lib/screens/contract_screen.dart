import 'dart:convert';
import 'dart:typed_data';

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

  /// لاگ‌گیری امن — هرگز throw نمی‌کنه
  void _log(String message) {
    // ignore: avoid_print
    print('$_tag $message');
  }

  void _logError(String message, Object error, [StackTrace? stack]) {
    // ignore: avoid_print
    print('$_tag ❌ $message');
    // ignore: avoid_print
    print('$_tag ❌ ERROR TYPE: ${error.runtimeType}');
    // ignore: avoid_print
    print('$_tag ❌ ERROR: $error');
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
    _log('═══ initState START ═══');
    try {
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
      _log('Controllers created: ${_fields.length} fields, ${_signatures.length} signatures');

      if (widget.initialData != null) {
        _log('initialData present. Keys: ${widget.initialData!.keys.toList()}');
        for (final entry in _fields.entries) {
          entry.value.text = widget.initialData![entry.key]?.toString() ?? '';
        }
        _serverId = widget.serverId;
        _editingId = widget.initialData!['id']?.toString();
        _log('serverId=$_serverId, editingId=$_editingId');

        final imagesList = widget.initialData!['images'] as List? ?? [];
        _log('images from server: ${imagesList.length}');
        for (var i = 0; i < imagesList.length; i++) {
          final imgStr = imagesList[i].toString();
          _log('  image[$i] length=${imgStr.length} prefix=${imgStr.substring(0, imgStr.length > 30 ? 30 : imgStr.length)}');
          final decoded = _decodeBase64(imgStr);
          if (decoded != null) {
            _log('  image[$i] decoded: ${decoded.length} bytes, header=${_bytesHeader(decoded)}');
            _images.add(decoded);
          } else {
            _log('  image[$i] decode FAILED');
          }
        }

        // بررسی signatures
        final sigs = widget.initialData!['signatures'];
        _log('signatures type: ${sigs.runtimeType}');
        if (sigs is Map) {
          for (final key in ['seller', 'buyer', 'witness1', 'witness2']) {
            final val = sigs[key]?.toString() ?? '';
            _log('  signature[$key] length=${val.length} isEmpty=${val.isEmpty}');
            if (val.isNotEmpty) {
              final decoded = _decodeBase64(val);
              if (decoded != null) {
                _log('    signature[$key] decoded: ${decoded.length} bytes, header=${_bytesHeader(decoded)}');
              } else {
                _log('    signature[$key] decode FAILED');
              }
            }
          }
        } else {
          _log('signatures is NOT a Map, it is ${sigs.runtimeType}');
        }
      } else {
        _log('initialData is null (new contract)');
      }
      _log('═══ initState END ═══');
    } catch (e, st) {
      _logError('initState FAILED', e, st);
    }
  }

  @override
  void dispose() {
    _log('dispose called');
    try {
      for (final c in _fields.values) { c.dispose(); }
      for (final c in _signatures.values) { c.dispose(); }
    } catch (e, st) {
      _logError('dispose FAILED', e, st);
    }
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

  Map<String, dynamic> _record({required String id, required String createdAt}) {
    _log('_record() START id=$id');
    final result = <String, dynamic>{
      'id': id, 'created_at': createdAt,
      for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
      'signatures': Map<String, dynamic>.from(widget.initialData?['signatures'] as Map? ?? {}),
      'images': _images.map(base64Encode).toList(),
    };
    _log('_record() END. keys=${result.keys.length}');
    return result;
  }

  /// بررسی header بایت‌ها برای تشخیص نوع تصویر
  String _bytesHeader(Uint8List? bytes) {
    if (bytes == null) return 'null';
    if (bytes.isEmpty) return 'empty';
    final n = bytes.length < 8 ? bytes.length : 8;
    final hex = bytes.sublist(0, n).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
    return 'len=${bytes.length} firstBytes=[$hex]';
  }

  Future<bool> _save() async {
    _log('═══ _save() START ═══');
    if (widget.viewOnly) { _log('viewOnly=true → return false'); return false; }

    try {
      _log('validating form...');
      final valid = _formKey.currentState?.validate() ?? false;
      _log('form valid=$valid');
      if (!valid) return false;

      _log('checking signatures...');
      _log('seller signature isEmpty=${_signatures['seller']?.isEmpty}');
      _log('buyer signature isEmpty=${_signatures['buyer']?.isEmpty}');
      if (_signatures['seller']!.isEmpty || _signatures['buyer']!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امضای فروشنده و خریدار الزامی است.')));
        return false;
      }

      setState(() => _saving = true);
      _log('saving=true');

      _log('getting SharedPreferences...');
      final prefs = await SharedPreferences.getInstance();
      final sessionId = prefs.getString('PHPSESSID');
      _log('sessionId=$sessionId');

      final id = _editingId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final now = DateTime.now().toIso8601String();
      _log('id=$id, now=$now');

      final record = _record(id: id, createdAt: now);

      _log('encoding signatures...');
      for (final entry in _signatures.entries) {
        _log('  signature[${entry.key}] isEmpty=${entry.value.isEmpty}');
        if (entry.value.isEmpty) continue;
        try {
          final image = await _signaturePng(entry.value);
          if (image != null) {
            _log('  signature[${entry.key}] PNG bytes=${image.length} header=${_bytesHeader(image)}');
            (record['signatures'] as Map<String, dynamic>)[entry.key] = 'data:image/png;base64,${base64Encode(image)}';
          } else {
            _log('  signature[${entry.key}] _signaturePng returned null');
          }
        } catch (e, st) {
          _logError('signature[${entry.key}] FAILED', e, st);
        }
      }

      _log('images count=${_images.length}');
      final payload = Map<String, dynamic>.from(record)..['id'] = _serverId ?? 0;
      _log('payload id=${payload['id']}');

      final bodyJson = jsonEncode(payload);
      _log('body JSON length=${bodyJson.length}');

      _log('POST to $_apiUrl?action=save_sale_contract ...');
      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_sale_contract'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: bodyJson,
      ).timeout(const Duration(seconds: 30));
      _log('response status=${response.statusCode} bodyLength=${response.body.length}');
      _log('response body (first 300): ${response.body.substring(0, response.body.length > 300 ? 300 : response.body.length)}');

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      _log('parsed result: success=${result['success']} message=${result['message']}');

      if (response.statusCode != 200 || result['success'] != true) {
        throw Exception(result['message'] ?? 'ذخیره مبایعه‌نامه انجام نشد');
      }

      _serverId = int.tryParse(result['contract_id'].toString());
      _editingId = _serverId?.toString() ?? id;
      _log('saved. serverId=$_serverId, editingId=$_editingId');

      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مبایعه‌نامه در سرور ذخیره شد.')));
      _log('═══ _save() SUCCESS ═══');
      return true;
    } catch (e, st) {
      _logError('_save() FAILED', e, st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال مبایعه‌نامه به سرور انجام نشد: $e')));
      return false;
    } finally {
      _log('_save() finally');
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Uint8List?> _signaturePng(SignatureController controller) async {
    if (controller.isEmpty) return null;
    try {
      return await controller.toPngBytes();
    } catch (e, st) {
      _logError('_signaturePng FAILED', e, st);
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
    } catch (e) {
      _log('_decodeBase64 error: $e (input length=${value.length})');
      return null;
    }
  }

  bool _isValidImage(Uint8List? bytes) {
    if (bytes == null || bytes.length < 8) return false;
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true;
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    return false;
  }

  pw.MemoryImage? _safeMemoryImage(Uint8List? bytes) {
    if (!_isValidImage(bytes)) return null;
    try {
      return pw.MemoryImage(bytes!);
    } catch (e, st) {
      _logError('_safeMemoryImage FAILED', e, st);
      return null;
    }
  }

  Map<String, dynamic> _safeSignatures(Map<String, dynamic> row) {
    try {
      final s = row['signatures'];
      if (s is Map) return Map<String, dynamic>.from(s);
    } catch (e, st) {
      _logError('_safeSignatures FAILED', e, st);
    }
    return <String, dynamic>{};
  }

  Future<void> _print(Map<String, dynamic> row, {bool share = true}) async {
    _log('═══ _print() START share=$share ═══');
    try {
      // Step 1: build rows
      _log('Step 1: building table rows...');
      final rows = <List<String>>[];
      for (final group in _groups) {
        rows.add([group.$1, '']);
        for (final (id, label, _) in group.$2) {
          rows.add([label, row[id]?.toString() ?? '']);
        }
      }
      _log('  rows count=${rows.length}');

      // Step 2: load font
      _log('Step 2: loading font from assets/fonts/Peyda-Regular.ttf ...');
      pw.Font font;
      try {
        final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
        _log('  font data loaded: ${fontData.lengthInBytes} bytes');
        font = pw.Font.ttf(fontData);
        _log('  font created OK');
      } catch (e, st) {
        _logError('FONT LOAD FAILED', e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('خطا در بارگذاری فونت: $e')),
          );
        }
        return;
      }

      // Step 3: create document
      _log('Step 3: creating pw.Document...');
      final doc = pw.Document();
      final signatures = _safeSignatures(row);
      _log('  signatures keys=${signatures.keys.toList()}');

      // Step 4: decode images
      _log('Step 4: decoding images...');
      final decodedImages = <pw.MemoryImage>[];
      final imagesList = row['images'] as List? ?? [];
      _log('  imagesList count=${imagesList.length}');
      for (var i = 0; i < imagesList.length; i++) {
        final imgStr = imagesList[i].toString();
        _log('  image[$i] length=${imgStr.length}');
        final bytes = _decodeBase64(imgStr);
        _log('  image[$i] decoded header=${_bytesHeader(bytes)}');
        final memImage = _safeMemoryImage(bytes);
        if (memImage != null) {
          decodedImages.add(memImage);
          _log('  image[$i] added to PDF ✓');
        } else {
          _log('  image[$i] SKIPPED (invalid)');
        }
      }
      _log('  decodedImages count=${decodedImages.length}');

      // Step 5: decode signatures
      _log('Step 5: decoding signatures...');
      final signatureWidgets = <String, pw.MemoryImage>{};
      for (final key in ['seller', 'buyer', 'witness1', 'witness2']) {
        final sigStr = (signatures[key] ?? '').toString();
        _log('  signature[$key] length=${sigStr.length}');
        if (sigStr.isEmpty) {
          _log('  signature[$key] SKIPPED (empty)');
          continue;
        }
        final bytes = _decodeBase64(sigStr);
        _log('  signature[$key] decoded header=${_bytesHeader(bytes)}');
        final memImage = _safeMemoryImage(bytes);
        if (memImage != null) {
          signatureWidgets[key] = memImage;
          _log('  signature[$key] added to PDF ✓');
        } else {
          _log('  signature[$key] SKIPPED (invalid)');
        }
      }
      _log('  signatureWidgets keys=${signatureWidgets.keys.toList()}');

      // Step 6: build PDF page
      _log('Step 6: building PDF page...');
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) {
          _log('  MultiPage build() called');
          return [
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 2),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              padding: const pw.EdgeInsets.all(18),
              child: pw.Directionality(
                textDirection: pw.TextDirection.rtl,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Text('بسمه تعالی', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font)),
                    pw.SizedBox(height: 8),
                    pw.Text('مبایعه‌نامه خودرو', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 18)),
                    pw.Text('شماره قرارداد: ${row['contractNumber'] ?? '—'}', style: pw.TextStyle(font: font)),
                    pw.SizedBox(height: 8),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColor(0.6, 0.6, 0.6)),
                      children: [
                        for (final item in rows)
                          pw.TableRow(children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(item[0], style: pw.TextStyle(font: font)),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(item[1], style: pw.TextStyle(font: font)),
                            ),
                          ]),
                      ],
                    ),
                    for (final img in decodedImages) ...[
                      pw.SizedBox(height: 8),
                      pw.Image(img, height: 100, fit: pw.BoxFit.contain),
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
                              style: pw.TextStyle(font: font),
                            ),
                            if (signatureWidgets.containsKey(key))
                              pw.Image(signatureWidgets[key]!, width: 90, height: 42)
                            else
                              pw.SizedBox(width: 90, height: 42),
                          ]),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ];
        },
      ));
      _log('  page added OK');

      // Step 7: save PDF
      _log('Step 7: doc.save()...');
      final bytes = await doc.save();
      _log('  PDF bytes=${bytes.length}');

      // Step 8: output
      if (share) {
        _log('Step 8a: Printing.sharePdf...');
        await Printing.sharePdf(
          bytes: bytes,
          filename: 'sale_contract_${row['contractNumber'] ?? row['id']}.pdf',
        );
        _log('  sharePdf OK');
      } else {
        _log('Step 8b: Printing.layoutPdf...');
        await Printing.layoutPdf(onLayout: (_) async => bytes);
        _log('  layoutPdf OK');
      }

      _log('═══ _print() SUCCESS ═══');
    } catch (e, st) {
      _logError('_print() FAILED', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطا در تولید PDF: $e')),
        );
      }
    }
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
    _log('═══ _saveAndGeneratePdf() START ═══');
    try {
      if (widget.viewOnly) {
        _log('viewOnly=true');
        if (widget.initialData != null) {
          _log('calling _print with initialData...');
          await _print(widget.initialData!, share: false);
        }
        return;
      }
      _log('validating form...');
      if (!_formKey.currentState!.validate()) {
        _log('form invalid → abort');
        return;
      }
      _log('form valid. calling _save()...');
      final saved = await _save();
      _log('_save() returned $saved');
      if (!saved) {
        _log('save failed → abort');
        return;
      }
      if (!mounted) {
        _log('not mounted → abort');
        return;
      }

      _log('building record for PDF...');
      final record = _record(id: _editingId ?? '', createdAt: DateTime.now().toIso8601String());
      for (final entry in _signatures.entries) {
        final image = await _signaturePng(entry.value);
        if (image != null) {
          (record['signatures'] as Map<String, dynamic>)[entry.key] = 'data:image/png;base64,${base64Encode(image)}';
        }
      }
      _log('record ready. calling _print(share=false)...');
      await _print(record, share: false);
      _log('_print returned');

      if (mounted) {
        _log('navigating to ArchiveScreen...');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ArchiveScreen()),
        );
      }
      _log('═══ _saveAndGeneratePdf() END ═══');
    } catch (e, st) {
      _logError('_saveAndGeneratePdf FAILED', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطای غیرمنتظره: $e')));
      }
    }
  }
}