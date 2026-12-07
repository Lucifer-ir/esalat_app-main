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
import 'package:shamsi_date/shamsi_date.dart';
import 'package:signature/signature.dart';
import 'archive_screen.dart';
import 'wallet_screen.dart';
import '../widgets/expert_letterhead.dart';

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
  final _plateLeft = TextEditingController();
  final _plateMiddle = TextEditingController();
  final _plateRight = TextEditingController();
  String _plateLetter = '';
  bool _saving = false;
  bool _contractPaid = false;
  int _walletBalance = 0;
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
      ('contractDate', 'تاریخ تنظیم قرارداد', true),
      ('contractTime', 'ساعت تنظیم قرارداد', true),
      ('contractNumber', 'شماره قرارداد', true),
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
      ('carDocuments', 'مدارک خودرو', true),
    ]),
    ('ماده چهار: نحوه پرداخت ثمن', [
      ('paymentMethod', 'نحوه و زمان پرداخت ثمن', true),
    ]),
    ('ماده پنج: شرایط مورد توافق طرفین', [
      ('notaryNumber', 'شماره دفترخانه', true), ('notaryDate', 'تاریخ مراجعه به دفترخانه', true),
      ('notaryTime', 'ساعت مراجعه به دفترخانه', true), ('deliveryTime', 'ساعت تحویل خودرو', true),
      ('deliveryDate', 'تاریخ تحویل خودرو', true),
      ('penaltyDelay', 'وجه التزام تأخیر روزانه (تومان)', true),
      ('penaltyCancel', 'وجه التزام فسخ غیرقانونی (تومان)', true),
      ('waiveOptions', 'اسقاط خیارات', true),
      ('additionalTerms', 'سایر شرایط و تعهدات', true),
    ]),
    ('ماده شش: هزینه‌های نقل و انتقال', [
      ('costsText', 'هزینه‌ها و مسئولیت‌های نقل و انتقال', true),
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
    _contractPaid = false;
    _fetchWalletBalance().then((_) { if (mounted) setState(() {}); });
    for (final group in _groups) {
      for (final (id, label, _) in group.$2) {
        _fields[id] = TextEditingController();
      }
    }
    _fields['contractDate']!.text = _formatPersianDate(DateTime.now());
    _plateLeft.addListener(_syncCarPlate);
    _plateMiddle.addListener(_syncCarPlate);
    _plateRight.addListener(_syncCarPlate);

    _fields['waiveOptions']!.text =
        'کلیه خیارات قانونی به استثنای خیار تدلیس و تقلب از سوی طرفین اسقاط گردید';
    _fields['costsText']!.text =
        '۱- هزینه نقل و انتقال دارایی و مالیات برعهده فروشنده است\n'
        '۲- هزینه عوارض شهرداری، آزادراهی و طرح ترافیک بر عهده فروشنده است\n'
        '۳- هزینه تنظیم وکالت تعویض پلاک برعهده فروشنده است\n'
        '۴- جرایم راهنمایی و رانندگی تا زمان تحویل برعهده فروشنده است\n'
        '۵- هزینه اخذ و تعویض پلاک برعهده خریدار است\n'
        '۶- هرگونه موارد سوء قانون و کشف فساد که زمان آن قبل از تحویل وسیله نقلیه به خریدار بوده بر عهده فروشنده است و می بایست در مرجع اعلام کننده موضوع حاضر و پاسخگو باشد';
    _fields['otherNotes']!.text =
        'در صورتیکه هر کدام از طرفین معامله به تعهدات مورد توافق در موعد مقرر و تعیین شده عمل ننمایند قرارداد مذکور بصورت یک طرفه از جانب شخص زیان‌دیده فسخ و وجه التزام مورد توافق از طرف مقابل دریافت می گردد.\n'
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
      _restorePlate(widget.initialData!['carPlate']?.toString() ?? '');
      _editingId = widget.initialData!['id']?.toString();
      if ((_fields['contractDate']!.text).trim().isEmpty) {
        _fields['contractDate']!.text = _formatPersianDate(DateTime.now());
      }
      final imagesList = _readImageList(widget.initialData!['images']);
      for (final img in imagesList) {
        final decoded = _decodeBase64(img);
        if (_isValidImage(decoded)) _images.add(decoded!);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) { c.dispose(); }
    _plateLeft.dispose();
    _plateMiddle.dispose();
    _plateRight.dispose();
    for (final c in _signatures.values) { c.dispose(); }
    super.dispose();
  }

  void _restorePlate(String raw) {
    final parts = raw.split(RegExp(r'[-|/ ]+')).where((e) => e.trim().isNotEmpty).toList();
    if (parts.length >= 4) {
      _plateLeft.text = parts[0];
      _plateLetter = parts[1];
      _plateMiddle.text = parts[2];
      _plateRight.text = parts[3];
    } else {
      final match = RegExp(r'([0-9۰-۹]{2})\\s*([آ-ی])\\s*([0-9۰-۹]{3}).*?([0-9۰-۹]{2})').firstMatch(raw);
      if (match != null) {
        _plateLeft.text = match.group(1)!;
        _plateLetter = match.group(2)!;
        _plateMiddle.text = match.group(3)!;
        _plateRight.text = match.group(4)!;
      }
    }
  }

  void _syncCarPlate() {
    final value = [
      _plateLeft.text.trim(), _plateLetter,
      _plateMiddle.text.trim(), _plateRight.text.trim(),
    ].join(' ');
    if (_fields.containsKey('carPlate')) _fields['carPlate']!.text = value;
  }

  static const _plateLetters = <String>[
    'الف','ب','پ','ت','ث','ج','چ','ح','خ','د','ذ','ر','ز','ژ',
    'س','ش','ص','ض','ط','ظ','ع','غ','ف','ق','ک','گ','ل','م','ن','و','ه','ی',
  ];

  bool _isLong(String id) => const {'sellerAddress','buyerAddress','paymentMethod','waiveOptions','additionalTerms','costsText','otherNotes'}.contains(id);
  bool _isMoneyField(String id) => const {'totalPriceNum','depositNum','remainNum','penaltyDelay','penaltyCancel'}.contains(id);
  void _formatMoneyField(String id) {
    final controller = _fields[id]!;
    final raw = controller.text.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '');
    final ascii = raw.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      const fa = '۰۱۲۳۴۵۶۷۸۹'; const ar = '٠١٢٣٤٥٦٧٨٩';
      final ch = m[0]!; final index = fa.indexOf(ch);
      return (index >= 0 ? index : ar.indexOf(ch)).toString();
    });
    if (ascii.isEmpty) return;
    final formatted = int.parse(ascii).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    if (formatted != controller.text) {
      controller.value = TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: formatted.length));
    }
  }
  bool _isJalaliDateField(String id) => const {'contractDate','sellerBirthDate','buyerBirthDate','notaryDate','deliveryDate'}.contains(id);

  static const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  String _toPersianDigits(String value) {
    return value.split('').map((ch) {
      final faIndex = _persianDigits.indexOf(ch);
      if (faIndex >= 0) return ch;
      final arIndex = _arabicDigits.indexOf(ch);
      return arIndex >= 0 ? _persianDigits[arIndex] : ch;
    }).join();
  }

  String _formatPersianDate(DateTime date) {
    final j = Jalali.fromDateTime(date);
    String two(int n) => n.toString().padLeft(2, '0');
    return _toPersianDigits('${j.year}/${two(j.month)}/${two(j.day)}');
  }

  String _normalizeJalaliDate(String value) {
    final normalized = value.trim().replaceAll('\\', '/').replaceAll('-', '/');
    final parts = normalized.split('/').where((e) => e.trim().isNotEmpty).toList();
    if (parts.length != 3) return _toPersianDigits(value.trim());
    final y = int.tryParse(parts[0].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      final ch = m[0]!;
      final i = _persianDigits.indexOf(ch);
      return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
    }));
    final m = int.tryParse(parts[1].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      final ch = m[0]!;
      final i = _persianDigits.indexOf(ch);
      return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
    }));
    final d = int.tryParse(parts[2].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      final ch = m[0]!;
      final i = _persianDigits.indexOf(ch);
      return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
    }));
    if (y == null || m == null || d == null) return _toPersianDigits(value.trim());
    try {
      final j = Jalali(y, m, d);
      String two(int n) => n.toString().padLeft(2, '0');
      return _toPersianDigits('${j.year}/${two(j.month)}/${two(j.day)}');
    } catch (_) {
      return _toPersianDigits(value.trim());
    }
  }

  Future<void> _pickJalaliDate(String id) async {
    if (widget.viewOnly) return;
    final controller = _fields[id]!;
    final current = controller.text.trim();
    Jalali initial = Jalali.now();
    final parts = current.split('/');
    if (parts.length == 3) {
      try {
        final y = int.parse(parts[0].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
          final ch = m[0]!;
          final i = _persianDigits.indexOf(ch);
          return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
        }));
        final m = int.parse(parts[1].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
          final ch = m[0]!;
          final i = _persianDigits.indexOf(ch);
          return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
        }));
        final d = int.parse(parts[2].replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
          final ch = m[0]!;
          final i = _persianDigits.indexOf(ch);
          return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
        }));
        initial = Jalali(y, m, d);
      } catch (_) {}
    }

    var year = initial.year;
    var month = initial.month;
    var day = initial.day;
    final maxYear = Jalali.now().year + 20;

    final selected = await showModalBottomSheet<Jalali>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(builder: (context, setModalState) {
          final maxDay = Jalali(year, month).monthLength;
          if (day > maxDay) day = maxDay;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('انتخاب تاریخ شمسی', style: TextStyle(fontFamily: 'Peyda', fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Expanded(child: DropdownButtonFormField<int>(
                        value: year, isExpanded: true, decoration: const InputDecoration(labelText: 'سال', border: OutlineInputBorder()),
                        items: [for (var y = 1300; y <= maxYear; y++) DropdownMenuItem(value: y, child: Text(_toPersianDigits('$y')))],
                        onChanged: (v) => setModalState(() { year = v!; }),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: DropdownButtonFormField<int>(
                        value: month, isExpanded: true, decoration: const InputDecoration(labelText: 'ماه', border: OutlineInputBorder()),
                        items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(_toPersianDigits('$m')))],
                        onChanged: (v) => setModalState(() { month = v!; }),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: DropdownButtonFormField<int>(
                        value: day, isExpanded: true, decoration: const InputDecoration(labelText: 'روز', border: OutlineInputBorder()),
                        items: [for (var d = 1; d <= maxDay; d++) DropdownMenuItem(value: d, child: Text(_toPersianDigits('$d')))],
                        onChanged: (v) => setModalState(() { day = v!; }),
                      )),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(width: double.infinity, child: FilledButton(
                    onPressed: () => Navigator.pop(context, Jalali(year, month, day)),
                    child: const Text('ثبت تاریخ', style: TextStyle(fontFamily: 'Peyda')),
                  )),
                ],
              ),
            ),
          );
        });
      },
    );
    if (selected != null && mounted) {
      final two = (int n) => n.toString().padLeft(2, '0');
      controller.text = _toPersianDigits('${selected.year}/${two(selected.month)}/${two(selected.day)}');
      setState(() {});
    }
  }

  bool _isNumeric(String id) => const {'sellerNationalId','buyerNationalId','sellerPhone','buyerPhone','witness1NationalId','witness2NationalId','witness1Phone','witness2Phone','totalPriceNum','depositNum','remainNum','ownerBankCard','penaltyDelay','penaltyCancel'}.contains(id);

  String? _validateJalaliDate(String id, String? value, bool required) {
    final v = (value ?? '').trim();
    if (required && v.isEmpty) return 'این تاریخ الزامی است';
    if (v.isEmpty) return null;
    final parts = v.split('/');
    if (parts.length != 3) return 'تاریخ را به صورت ۱۴۰۵/۰۱/۰۱ انتخاب کنید';
    try {
      int parsePart(String part) {
        final ascii = part.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
          final ch = m[0]!;
          final i = _persianDigits.indexOf(ch);
          return (i >= 0 ? i : _arabicDigits.indexOf(ch)).toString();
        });
        return int.parse(ascii);
      }
      Jalali(parsePart(parts[0]), parsePart(parts[1]), parsePart(parts[2]));
      return null;
    } catch (_) {
      return 'تاریخ شمسی معتبر نیست';
    }
  }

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
    'signatures': _safeSignatures(widget.initialData ?? <String, dynamic>{}),
    'images': _images.map(base64Encode).toList(),
  };

  Future<bool> _save({bool draft = false}) async {
    if (widget.viewOnly) return false;
    if (!draft && _formKey.currentState?.validate() != true) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لطفاً فیلدهای الزامی و اطلاعات واردشده را بررسی کنید.')));
      return false;
    }
    if (!draft && ['seller', 'buyer'].any((key) => _signatures[key]?.isEmpty ?? true)) {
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
      if (_serverId == null) throw Exception('شناسه قرارداد از سرور دریافت نشد');

      if (mounted && !draft) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات مبایعه‌نامه ذخیره شد.')));
      return true;
    } catch (e, st) {
      _logError('_save failed', e, st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال مبایعه‌نامه به سرور انجام نشد: $e')));
      return false;
    } finally { if (mounted) setState(() => _saving = false); }
  }


  Future<int> _fetchWalletBalance() async {
    if (mounted) setState(() {
      _walletLoading = true;
      _walletLoadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionId = prefs.getString('PHPSESSID');
      final response = await http.get(
        Uri.parse('$_apiUrl?action=get_wallet'),
        headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(response.body);
      if (response.statusCode != 200 || data is! Map || data['success'] != true) {
        final message = data is Map ? (data['message']?.toString() ?? 'پاسخ کیف پول نامعتبر است') : 'پاسخ کیف پول نامعتبر است';
        throw Exception(message);
      }
      _walletBalance = int.tryParse(data['balance']?.toString() ?? '0') ?? 0;
      _contractFee = int.tryParse(data['sale_contract_price']?.toString() ?? '0') ?? 0;
    } catch (e) {
      _walletLoadError = e.toString().replaceFirst('Exception: ', '');
      _logError('_fetchWalletBalance failed', e, StackTrace.current);
    } finally {
      if (mounted) setState(() => _walletLoading = false);
    }
    return _walletBalance;
  }

  Future<bool> _settleContractPayment() async {
    final prefs = await SharedPreferences.getInstance();
    final sessionId = prefs.getString('PHPSESSID');

    Future<Map<String, dynamic>> pay() async {
      final response = await http.post(
        Uri.parse('$_apiUrl?action=pay_sale_contract'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: jsonEncode({'id': _serverId}),
      ).timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) throw Exception('پاسخ نامعتبر از سرور دریافت شد');
      return decoded;
    }

    try {
      var result = await pay();
      if (result['success'] == true) return true;
      if (result['code'] == 'PRICE_NOT_CONFIGURED') {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message']?.toString() ?? 'هزینه قرارداد در تنظیمات تعیین نشده است')),
        );
        return false;
      }
      if (result['code'] != 'INSUFFICIENT_BALANCE') {
        throw Exception(result['message'] ?? 'پرداخت قرارداد انجام نشد');
      }

      final requiredAmount = int.tryParse('${result['required'] ?? 0}') ?? 0;
      final balance = int.tryParse('${result['balance'] ?? 0}') ?? 0;
      final shortage = int.tryParse('${result['shortage'] ?? (requiredAmount - balance)}') ?? 0;
      if (!mounted) return false;

      final openWallet = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: BoxDecoration(
              color: Theme.of(sheetContext).colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(8)))),
                const SizedBox(height: 18),
                const Text('موجودی کیف پول کافی نیست', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text('موجودی فعلی: ${_formatContractAmount(balance)} تومان', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda')),
                Text('هزینه قرارداد: ${_formatContractAmount(requiredAmount)} تومان', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda')),
                const SizedBox(height: 6),
                Text('مبلغ موردنیاز برای شارژ: ${_formatContractAmount(shortage)} تومان', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.bold)),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(sheetContext, true),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('رفتن به کیف پول و شارژ'),
                ),
                TextButton(onPressed: () => Navigator.pop(sheetContext, false), child: const Text('فعلاً نه')),
              ],
            ),
          ),
        ),
      );

      if (openWallet != true || !mounted) return false;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
      if (!mounted) return false;
      result = await pay();
      if (result['success'] == true) return true;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message']?.toString() ?? 'پس از شارژ، پرداخت قرارداد انجام نشد')),
      );
      return false;
    } catch (e, st) {
      _logError('_settleContractPayment failed', e, st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('پرداخت قرارداد انجام نشد: $e')));
      return false;
    }
  }

  String _formatContractAmount(int amount) => amount.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => ',',
  );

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
      final hasWitness2 = ['witness2Name', 'witness2NationalId', 'witness2Phone']
          .any((id) => (row[id] ?? '').toString().trim().isNotEmpty);
      for (final group in _groups) {
        if (group.$1 == 'مشخصات قرارداد') continue;
        rows.add([group.$1, '']);
        for (final (id, label, _) in group.$2) {
          if (!hasWitness2 && id.startsWith('witness2')) continue;
          final rawValue = row[id]?.toString() ?? '';
          final value = _isJalaliDateField(id) && rawValue.trim().isNotEmpty
              ? _normalizeJalaliDate(rawValue)
              : rawValue;
          rows.add([label, value]);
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

      final dateText = _normalizeJalaliDate((row['contractDate'] ?? '').toString().trim().isEmpty ? _formatPersianDate(DateTime.now()) : (row['contractDate'] ?? '').toString());

      final imageBytes = <Uint8List>[];
      for (final value in _readImageList(row['images'])) {
        final bytes = _decodeBase64(value);
        if (_isValidImage(bytes)) imageBytes.add(bytes!);
      }

      final pdfBytes = await compute(
        _buildContractPdf,
        _PdfInput(
          rows: rows,
          fontBytes: fontBytes,
          signatures: sigBytes,
          contractNumber: contractNumber,
          contractTime: contractTime,
          dateText: dateText,
          images: imageBytes,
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

  Map<String, dynamic> _safeSignatures(Map<String, dynamic> row) {
    try {
      final raw = row['signatures'];
      if (raw is Map) return Map<String, dynamic>.from(raw);
      if (raw is String && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
    } catch (e, st) {
      _logError('Unable to decode saved signatures', e, st);
    }
    return <String, dynamic>{};
  }

  List<String> _readImageList(dynamic raw) {
    if (raw is List) return raw.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();
      } catch (_) {}
    }
    return const [];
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

  Widget _section(String title, List<Widget> children) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 13),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant.withOpacity(.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? .12 : .035),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 4, height: 23,
                decoration: BoxDecoration(
                  color: const Color(0xFF0E6B68),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(title, style: TextStyle(
                  fontFamily: 'Peyda', fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.onSurface,
                )),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }


  int _currentStep = 0;
  int _contractFee = 0;
  bool _walletLoading = false;
  String? _walletLoadError;
  static const _stepTitles = <String>[
    'فروشنده','خریدار','وسیله نقلیه','ثمن معامله','اسناد و توافقات',
    'قوانین','شهود','توضیحات','پرداخت هزینه','پیش‌نمایش','امضا',
  ];

  List<int> _stepGroups(int step) {
    switch (step) {
      case 0: return [1];
      case 1: return [2];
      case 2: return [3];
      case 3: return [4];
      case 4: return [0, 5, 6, 7, 8];
      case 7: return [9];
      case 8: return [10];
      default: return [];
    }
  }

  Widget _groupFields(int index) {
    final group = _groups[index];
    return _section(group.$1, [
      for (final (id, label, required) in group.$2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _isJalaliDateField(id)
              ? TextFormField(
                  readOnly: true, controller: _fields[id],
                  style: const TextStyle(fontFamily: 'Peyda'),
                  decoration: InputDecoration(labelText: required ? '$label *' : label,
                    hintText: '۱۴۰۵/۰۱/۰۱', suffixIcon: const Icon(Icons.calendar_month_rounded)),
                  onTap: widget.viewOnly ? null : () => _pickJalaliDate(id),
                  validator: (v) => _validateJalaliDate(id, v, required),
                )
              : TextFormField(
                  readOnly: widget.viewOnly, controller: _fields[id],
                  keyboardType: _isNumeric(id) ? TextInputType.number : TextInputType.text,
                  onChanged: _isMoneyField(id) ? (_) => _formatMoneyField(id) : null,
                  maxLines: _isLong(id) ? 4 : 1,
                  style: const TextStyle(fontFamily: 'Peyda'),
                  decoration: InputDecoration(
                    labelText: required ? '$label *' : label,
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF111C2B)
                        : const Color(0xFFF6F8FA),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(.45))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0E6B68), width: 1.6)),
                  ),
                  validator: (v) => _validate(id, v, required),
                ),
        ),
    ]);
  }

  bool _validateStep(int step) {
    if (step == 2 && (_plateLeft.text.length != 2 || _plateLetter.isEmpty ||
        _plateMiddle.text.length != 3 || _plateRight.text.length != 2)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پلاک ایرانی را کامل وارد کنید: دو رقم، حرف، سه رقم و کد دو رقمی ایران.')),
      );
      return false;
    }
    for (final gi in _stepGroups(step)) {
      for (final field in _groups[gi].$2) {
        final id = field.$1;
        final error = _isJalaliDateField(id)
            ? _validateJalaliDate(id, _fields[id]!.text, field.$3)
            : _validate(id, _fields[id]!.text, field.$3);
        if (error != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(field.$2 + ': ' + error)));
          return false;
        }
      }
    }
    return true;
  }

  Widget _stepContent(int step) {
    switch (step) {
      case 0: case 1: case 2: case 3: case 4: case 7: case 8:
        return Column(children: [
          for (final i in _stepGroups(step))
            if (i == 3)
              _section('مشخصات وسیله نقلیه و پلاک', [
                for (final field in _groups[i].$2)
                  if (field.$1 != 'carPlate')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _isJalaliDateField(field.$1)
                        ? TextFormField(controller: _fields[field.$1], readOnly: true,
                            decoration: InputDecoration(labelText: field.$2),
                            onTap: () => _pickJalaliDate(field.$1))
                        : TextFormField(controller: _fields[field.$1],
                            keyboardType: _isNumeric(field.$1) ? TextInputType.number : TextInputType.text,
                            onChanged: _isMoneyField(field.$1) ? (_) => _formatMoneyField(field.$1) : null,
                            maxLines: _isLong(field.$1) ? 3 : 1,
                            decoration: InputDecoration(labelText: field.$3 ? '${field.$2} *' : field.$2),
                            validator: (v) => _validate(field.$1, v, field.$3)),
                    ),
                _iranianPlateField(),
              ])
            else
              _groupFields(i),
        ]);
      case 5:
        return _section('تصاویر و مدارک خودرو', [
          const Text('تصاویر کارت خودرو، برگ سبز و مدارک مرتبط را اضافه کنید.',
            style: TextStyle(fontFamily: 'Peyda', height: 1.8)),
          OutlinedButton.icon(
            onPressed: widget.viewOnly || _images.length >= 5 ? null : _addImages,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text('افزودن تصویر (' + _images.length.toString() + '/۵)'),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < _images.length; i++)
              Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12),
                  child: Image.memory(_images[i], width: 92, height: 92, fit: BoxFit.cover)),
                if (!widget.viewOnly)
                  Positioned(left: 0, top: 0, child: IconButton(
                    onPressed: () => setState(() => _images.removeAt(i)),
                    icon: const Icon(Icons.cancel, color: Colors.red))),
              ]),
          ]),
        ]);
      case 6:
        return _section('قوانین و الزامات', [
          const Text(
            '(قبل از شروع معامله و تأیید قرارداد، مواد قانونی زیر را مطالعه فرمایید)',
            textAlign: TextAlign.justify,
            style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, height: 2),
          ),
          const SizedBox(height: 12),
          for (final item in const <(String, String)>[
            ('ماده ۱ — مبلغ معامله و پرداخت', 'ثمن معامله مبلغی است که خریدار در قبال خرید خودرو به فروشنده پرداخت می‌نماید. مبلغ، نحوه پرداخت (نقدی، چکی یا اقساطی) و زمان‌بندی پرداخت در مشخصات معامله درج و به تأیید طرفین رسیده است. کلیه اطلاعات مالی ثبت‌شده، جزء لاینفک این قرارداد محسوب می‌گردد.'),
            ('ماده ۲ — ضمانت پرداخت و عدم انتقال', 'در صورت عدم پرداخت وجه یا پاس نشدن هر یک از چک‌ها، فروشنده حق فسخ یک‌طرفه قرارداد را خواهد داشت. تا زمان تسویه کامل ثمن معامله، خریدار حق هیچ‌گونه فروش، نقل‌و‌انتقال، رهن، واگذاری یا ایجاد تعهد نسبت به خودرو را ندارد و صرفاً مجاز به نگهداری و استفاده متعارف از خودرو می‌باشد. هرگونه اقدام ناقل، بلاثر بوده و موجب مسئولیت مدنی و کیفری خریدار است. فروشنده مجاز است هزینه‌های قانونی و خسارات وارده را از محل وجوه پرداختی کسر نماید. در صورت فسخ قرارداد توسط فروشنده، خریدار موظف به پرداخت مبلغ ۲۰٪ (بیست درصد) ثمن معامله به‌عنوان وجه‌التزام می‌باشد.'),
            ('ماده ۳ — تعویض پلاک و انتقال سند', 'در صورت پرداخت کل ثمن معامله و عدم تنظیم وکالت تعویض پلاک توسط فروشنده، خریدار حق مراجعه به مراجع قانونی جهت الزام به تنظیم سند را خواهد داشت و علاوه بر آن خریدار حق فسخ قرارداد را داشته و فروشنده مکلف به پرداخت ۲۰٪ از کل ثمن معامله به‌عنوان وجه‌التزام می‌باشد. بابت هر روز تأخیر فروشنده در انتقال سند، مبلغ ۰.۵٪ (نیم درصد) از ثمن معامله به‌عنوان خسارت تأخیر تعلق می‌گیرد. در صورت عدم حضور یا عدم همکاری خریدار جهت تعویض پلاک، خریدار موظف است بابت هر روز تأخیر مبلغ ۰.۵٪ ثمن معامله را به‌عنوان خسارت به فروشنده پرداخت نماید. این امر برای فروشنده حق فسخ ایجاد می‌کند.\n\nتبصره — فروشنده موظف است همزمان با تسویه کامل ثمن معامله، نسبت به تنظیم وکالت‌نامه تعویض پلاک به نام خریدار اقدام نماید.'),
            ('ماده ۴ — مالیات و هزینه‌های قانونی', 'هزینه‌های مربوط به وکالت تعویض پلاک، عوارض شهرداری، عوارض آزادراهی، جرایم و تخلفات رانندگی و مالیات نقل و انتقال بر عهده فروشنده است و هزینه اخذ و تعویض پلاک بر عهده خریدار است.'),
            ('ماده ۵ — مسئولیت تخلفات', 'کلیه جرایم، بدهی‌ها و تخلفات مرتبط با خودرو که تا پیش از تاریخ این قرارداد ایجاد شده باشد، بر عهده فروشنده است. در صورت کشف بدهی یا تخلف معوق، خریدار حق مطالبه خسارت یا فسخ قرارداد را خواهد داشت.'),
            ('ماده ۶ — وضعیت خودرو', 'وضعیت فنی، بدنه، شاسی، موتور، گیربکس و سایر مشخصات خودرو مطابق اطلاعات ارائه‌شده، مورد قبول طرفین بوده و معامله با علم و اطلاع کامل انجام شده است.'),
            ('ماده ۷ — اسقاط خیارات', 'کلیه خیارات قانونی، به‌جز خیار تدلیس و تقلب، از سوی طرفین اسقاط گردید. در صورت اثبات تدلیس یا تقلب، ذی‌نفع حق فسخ قرارداد و مطالبه خسارت را خواهد داشت.'),
            ('ماده ۸ — تحویل خودرو و مسئولیت‌ها', 'عدم تحویل صحیح یا ناقص مدارک شامل سند سبز و وکالت‌نامه بدون هیچ عذر موجه از سوی فروشنده، برای خریدار حق فسخ ایجاد می‌نماید. زمان و مکان تحویل خودرو و دفترخانه اسناد رسمی، توسط طرفین تعیین و در قرارداد درج می‌گردد. فروشنده موظف است خودرو را در زمان مقرر تحویل دهد و خریدار نیز متعهد به حضور در زمان و مکان تعیین‌شده می‌باشد. عدم حضور هر یک از طرفین موجب تعلق خسارت طبق ماده ۹ خواهد بود.'),
            ('ماده ۹ — خسارات و استرداد خودرو', 'در صورت تخلف هر یک از طرفین از مفاد قرارداد، خسارت روزانه معادل ۰.۵٪ ثمن معامله به طرف مقابل تعلق می‌گیرد. در صورت فسخ قرارداد به نفع فروشنده و استفاده خریدار از خودرو، خریدار موظف به پرداخت ۰.۵٪ ثمن معامله بابت هر روز استفاده می‌باشد. در صورت فسخ قانونی قرارداد، فروشنده حق استرداد فوری خودرو را داشته و خریدار مکلف است حداکثر ظرف ۲۴ ساعت خودرو را با لحاظ استهلاک متعارف تحویل دهد. امتناع، موجب تعلق خسارت روزانه خواهد بود.'),
            ('ماده ۱۰ — معاملات معارض، موانع قانونی و تصرف ثالث', 'در صورتی که خودرو مستحق‌الغیر، در رهن، توقیف، دارای منع قانونی انتقال یا هرگونه مانع حقوقی یا قضایی باشد، فروشنده مکلف است حداکثر ظرف مهلت ۱۵ روز نسبت به رفع کامل مانع اقدام نماید. چنانچه فروشنده علی‌رغم مطالبه خریدار، ظرف مهلت مقرر موفق به رفع مانع نگردد، خریدار حق فسخ یک‌طرفه قرارداد را داشته و فروشنده موظف است علاوه بر استرداد کلیه وجوه دریافتی، مبلغ ۲۰٪ (بیست درصد) ثمن معامله را به‌عنوان وجه‌التزام به خریدار پرداخت نماید. اعمال حق فسخ مانع از مطالبه خسارات مازاد نخواهد بود. هرگونه معامله معارض و تصرف ثالث که پس از تنظیم این قرارداد صورت گیرد، غیرقانونی و غیرمعتبر بوده و قابل استناد علیه ذی‌حق نمی‌باشد.\n\nتبصره: هرگونه توافق خارج از این بند می‌بایست در قرارداد مرقوم و ثبت گردد.'),
            ('ماده ۱۱ — امضای الکترونیکی', 'این قرارداد پس از احراز هویت طرفین، استعلام مشخصات و ثبت تأیید پیامکی ارسال‌شده به شماره تلفن اعلامی آنان، به‌منزله قبول و امضای الکترونیکی قرارداد تلقی شده و از تاریخ ثبت لازم‌الاجرا می‌باشد. این امضا مطابق قانون تجارت الکترونیک معتبر و قابل استناد است.'),
            ('ماده ۱۲ — قوانین حاکم، قاعده لاضرر و رویه قضایی', 'این قرارداد به استناد ماده ۱۰ قانون مدنی، مواد ۶، ۱۰ و ۱۲ قانون تجارت الکترونیک، اصول حاکم بر آزادی قراردادها، قاعده فقهی و حقوقی لاضرر و لاضرار و در چارچوب قوانین لازم‌الاجرا، آراء وحدت رویه و رویه قضایی حاکم بر قراردادهای الکترونیکی تنظیم گردیده است. تفسیر و اجرای مفاد قرارداد باید به‌گونه‌ای باشد که مانع ورود ضرر ناروا و سوءاستفاده از حق گردد.'),
          ])
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF111C2B)
                    : const Color(0xFFF6F8FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(item.$1, textAlign: TextAlign.right,
                    style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, height: 1.8)),
                  const SizedBox(height: 7),
                  Text(item.$2, textAlign: TextAlign.justify,
                    style: const TextStyle(fontFamily: 'Peyda', height: 2, fontSize: 13)),
                ],
              ),
            ),
        ]);
      case 9:
        return _section('تسویه هزینه ثبت مبایعه‌نامه', [
          _paymentCard(
            'مبلغ قابل پرداخت',
            _walletLoading
                ? 'در حال دریافت...'
                : (_walletLoadError != null
                    ? 'خطا در دریافت'
                    : (_contractFee > 0 ? '${_formatContractAmount(_contractFee)} تومان' : 'تعریف نشده')),
            _contractPaid ? 'پرداخت با موفقیت انجام شده است.' : 'با انتخاب «پرداخت و مشاهده»، موجودی کیف پول نمایش داده شده و پرداخت انجام می‌شود.',
            !_contractPaid,
          ),
        ]);
      case 10:
        return _section('پیش‌نمایش اطلاعات قرارداد', [
          const Text('اطلاعات ثبت‌شده را پیش از امضا بررسی کنید.',
            style: TextStyle(fontFamily: 'Peyda')),
          for (final group in _groups)
            ExpansionTile(
              title: Text(group.$1, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
              children: [
                for (final field in group.$2)
                  if (_fields[field.$1]!.text.trim().isNotEmpty)
                    ListTile(
                      dense: true,
                      title: Text(field.$2, style: const TextStyle(fontFamily: 'Peyda', fontSize: 12)),
                      subtitle: Text(_fields[field.$1]!.text, style: const TextStyle(fontFamily: 'Peyda')),
                    ),
              ],
            ),
        ]);
      case 11:
        return _section('امضا و تأیید طرفین', [
          for (final entry in _signatures.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${const {'seller':'فروشنده *','buyer':'خریدار *','witness1':'شاهد اول','witness2':'شاهد دوم'}[entry.key]!}',
                  style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
                const SizedBox(height: 7),
                Container(height: 125, decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                  child: widget.viewOnly
                    ? _showSavedSignature(entry.key)
                    : Signature(controller: entry.value, backgroundColor: Colors.white)),
                if (!widget.viewOnly)
                  Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                    onPressed: entry.value.clear, icon: const Icon(Icons.delete_outline),
                    label: const Text('پاک کردن امضا', style: TextStyle(fontFamily: 'Peyda')))),
              ]),
            ),
        ]);
      default: return const SizedBox.shrink();
    }
  }


  Widget _iranianPlateField() {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final errorColor = Theme.of(context).colorScheme.error;
    final outline = theme.colorScheme.outlineVariant;

    Widget plateDigits(TextEditingController controller, int length, String hint) {
      return Expanded(
        flex: length,
        child: TextField(
          controller: controller,
          readOnly: widget.viewOnly,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          maxLength: length,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
          ],
          style: const TextStyle(
            fontFamily: 'Peyda',
            color: Color(0xFF101820),
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFFB7C0C8),
              fontFamily: 'Peyda',
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 1),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF1769AA), width: 2),
            ),
          ),
          onChanged: (_) {
            _syncCarPlate();
            if (mounted) setState(() {});
          },
        ),
      );
    }

    return FormField<String>(
      validator: (_) {
        if (_plateLeft.text.length != 2 || _plateLetter.isEmpty ||
            _plateMiddle.text.length != 3 || _plateRight.text.length != 2) {
          return 'تمام بخش‌های پلاک را مطابق کارت خودرو تکمیل کنید';
        }
        return null;
      },
      builder: (state) {
        final plateBorder = state.hasError ? errorColor : const Color(0xFF263746);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.directions_car_filled_rounded, size: 19),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'شماره انتظامی خودرو',
                    style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16845B).withOpacity(.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 13, color: Color(0xFF16845B)),
                      SizedBox(width: 4),
                      Text('پلاک ملی ایران',
                        style: TextStyle(fontFamily: 'Peyda', fontSize: 10,
                          color: Color(0xFF16845B), fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: plateBorder, width: state.hasError ? 2 : 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(dark ? .20 : .09),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: 2.42,
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      // نوار آبی سمت چپ پلاک ایران
                      Container(
                        width: 43,
                        color: const Color(0xFF07539A),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 20,
                              height: 13,
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Color(0xFF239B56), width: 4),
                                  bottom: BorderSide(color: Color(0xFFDA3434), width: 4),
                                ),
                                color: Colors.white,
                              ),
                              child: const Center(
                                child: Icon(Icons.circle, size: 4, color: Color(0xFFDA3434)),
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text('I.R.',
                              style: TextStyle(color: Colors.white, fontSize: 9,
                                fontWeight: FontWeight.w900, letterSpacing: .5)),
                            const Text('IRAN',
                              style: TextStyle(color: Colors.white, fontSize: 8,
                                fontWeight: FontWeight.w800, letterSpacing: .7)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              plateDigits(_plateLeft, 2, '۱۲'),
                              const SizedBox(width: 3),
                              Container(width: 1, color: const Color(0xFFE0E4E8)),
                              const SizedBox(width: 3),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _plateLetters.contains(_plateLetter) ? _plateLetter : null,
                                    isExpanded: true,
                                    alignment: Alignment.center,
                                    icon: const SizedBox.shrink(),
                                    hint: const Center(
                                      child: Text('حرف',
                                        style: TextStyle(fontFamily: 'Peyda',
                                          color: Color(0xFF9AA5AE), fontSize: 13)),
                                    ),
                                    items: _plateLetters.map((letter) =>
                                      DropdownMenuItem<String>(
                                        value: letter,
                                        child: Center(
                                          child: Text(letter,
                                            style: const TextStyle(fontFamily: 'Peyda',
                                              fontSize: 22, color: Color(0xFF101820),
                                              fontWeight: FontWeight.w900)),
                                        ),
                                      ),
                                    ).toList(),
                                    onChanged: widget.viewOnly ? null : (value) {
                                      setState(() {
                                        _plateLetter = value ?? '';
                                        _syncCarPlate();
                                      });
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Container(width: 1, color: const Color(0xFFE0E4E8)),
                              const SizedBox(width: 3),
                              plateDigits(_plateMiddle, 3, '۳۴۵'),
                            ],
                          ),
                        ),
                      ),
                      // کد دو رقمی حوزه شماره گذاری در سمت راست
                      Container(
                        width: 48,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF7F9FB),
                          border: Border(left: BorderSide(color: Color(0xFFD8DEE5))),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('ایران',
                              style: TextStyle(fontFamily: 'Peyda', fontSize: 10,
                                color: Color(0xFF263746), fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Container(height: 1, width: 24, color: const Color(0xFFCCD4DC)),
                            const SizedBox(height: 3),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: TextField(
                                controller: _plateRight,
                                readOnly: widget.viewOnly,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                keyboardType: TextInputType.number,
                                maxLength: 2,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                                ],
                                style: const TextStyle(fontFamily: 'Peyda', fontSize: 19,
                                  fontWeight: FontWeight.w900, color: Color(0xFF101820)),
                                decoration: const InputDecoration(
                                  counterText: '', hintText: '۶۷',
                                  hintStyle: TextStyle(color: Color(0xFFB7C0C8), fontSize: 17),
                                  isDense: true, contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none, enabledBorder: InputBorder.none,
                                  focusedBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(color: Color(0xFF1769AA), width: 2)),
                                ),
                                onChanged: (_) {
                                  _syncCarPlate();
                                  if (mounted) setState(() {});
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 15,
                  color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'اعداد، حرف و کد دو رقمی را دقیقاً مطابق کارت خودرو وارد کنید.',
                    style: TextStyle(fontFamily: 'Peyda', fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(state.errorText!,
                  style: TextStyle(fontFamily: 'Peyda', color: errorColor, fontSize: 11)),
              ),
          ],
        );
      },
    );
  }

  Widget _showSavedSignature(String key) {
    final raw = _safeSignatures(widget.initialData ?? <String, dynamic>{})[key]?.toString() ?? '';
    final bytes = _decodeBase64(raw);
    if (!_isValidImage(bytes)) return const Center(child: Text('امضایی ثبت نشده است'));
    return Image.memory(bytes!, fit: BoxFit.contain);
  }

  Widget _paymentCard(String title, String amount, String note, bool enabled) => Card(
    child: ListTile(
      leading: Icon(enabled ? Icons.radio_button_unchecked : Icons.lock_outline,
        color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
      subtitle: Text(note, style: const TextStyle(fontFamily: 'Peyda')),
      trailing: Text(amount, style: TextStyle(fontFamily: 'Peyda',
        color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800)),
    ),
  );

  Future<void> _goNext() async {
    if (!_validateStep(_currentStep)) return;
    if (_currentStep == 9) {
      // Always refresh the configured fee before checking it; the initial
      // wallet request may still be pending when the user reaches this step.
      final balance = await _fetchWalletBalance();
      if (!mounted) return;
      if (_walletLoadError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('دریافت مبلغ مبایعه‌نامه از سرور ناموفق بود: $_walletLoadError')),
        );
        return;
      }
      if (_contractFee <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هزینه مبایعه‌نامه در پنل مدیریت تنظیم نشده است. ابتدا از بخش قیمت استعلام‌ها و مبایعه‌نامه مبلغ را ثبت کنید.')),
        );
        return;
      }
      if (_contractPaid) { setState(() => _currentStep++); return; }
      final approved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: BoxDecoration(color: Theme.of(sheetContext).colorScheme.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(8)))),
              const SizedBox(height: 18),
              const Text('تأیید پرداخت مبایعه‌نامه', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text('مبلغ قابل پرداخت: ${_formatContractAmount(_contractFee)} تومان', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text('موجودی کیف پول: ${_formatContractAmount(balance)} تومان', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda')),
              const SizedBox(height: 18),
              FilledButton.icon(onPressed: () => Navigator.pop(sheetContext, true), icon: const Icon(Icons.visibility_outlined), label: const Text('پرداخت و مشاهده')),
              TextButton(onPressed: () => Navigator.pop(sheetContext, false), child: const Text('انصراف')),
            ]),
          ),
        ),
      );
      if (approved != true || !mounted) return;
      final saved = await _save(draft: true);
      if (!saved || !mounted) return;
      final paid = await _settleContractPayment();
      if (!paid || !mounted) return;
      setState(() { _contractPaid = true; _currentStep = 10; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${_formatContractAmount(_contractFee)} تومان با موفقیت از کیف پول کسر شد.')));
      return;
    }
    if (_currentStep == 11) {
      await _saveAndGeneratePdf();
    } else {
      final nextStep = _currentStep == 4 ? 6 : _currentStep + 1;
      setState(() => _currentStep = nextStep);
      if (nextStep == 9) {
        await _fetchWalletBalance();
        if (mounted) setState(() {});
      }
    }
  }

  Widget _buildArchivedContractView(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('مشاهده مبایعه‌نامه',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'چاپ مبایعه‌نامه',
            onPressed: () => _print(widget.initialData ?? <String, dynamic>{}, share: false),
            icon: const Icon(Icons.print_rounded),
          ),
          IconButton(
            tooltip: 'اشتراک‌گذاری PDF',
            onPressed: () => _print(widget.initialData ?? <String, dynamic>{}, share: true),
            icon: const Icon(Icons.share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: dark
                  ? const [Color(0xFF173A35), Color(0xFF17283A)]
                  : const [Color(0xFFE7F4F1), Color(0xFFEAF0FF)],
                begin: Alignment.topRight, end: Alignment.bottomLeft,
              ),
            ),
            child: Row(children: [
              const Icon(Icons.lock_outline_rounded, color: Color(0xFF0E6B68), size: 30),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('نسخه بایگانی‌شده مبایعه‌نامه',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('این سند فقط قابل مشاهده و چاپ است و امکان ویرایش ندارد.',
                    style: theme.textTheme.bodySmall),
                ],
              )),
            ]),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < _groups.length; index++)
            _groupFields(index),
          _stepContent(6),
          _stepContent(11),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _print(widget.initialData ?? <String, dynamic>{}, share: false),
            icon: const Icon(Icons.print_rounded),
            label: const Text('چاپ مبایعه‌نامه',
              style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    if (widget.viewOnly) return _buildArchivedContractView(theme);

    final visibleStep = _currentStep < 5 ? _currentStep : _currentStep - 1;
    final progress = (visibleStep + 1) / _stepTitles.length;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('مبایعه‌نامه الکترونیکی',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'پیش‌نیازها',
            onPressed: () => showModalBottomSheet(
              context: context, showDragHandle: true,
              builder: (ctx) => SafeArea(child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: const [
                  Text('مدارک موردنیاز', style: TextStyle(fontFamily: 'Peyda', fontSize: 18, fontWeight: FontWeight.w800)),
                  ListTile(leading: Icon(Icons.check_circle_outline), title: Text('کارت یا برگ سبز خودرو')),
                  ListTile(leading: Icon(Icons.check_circle_outline), title: Text('کارت ملی خریدار و فروشنده')),
                  ListTile(leading: Icon(Icons.check_circle_outline), title: Text('مشخصات کارت بانکی فروشنده')),
                ]),
              )),
            ),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: Form(key: _formKey, child: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: dark
                ? const [Color(0xFF173A35), Color(0xFF17283A)]
                : const [Color(0xFFE7F4F1), Color(0xFFEAF0FF)],
              begin: Alignment.topRight, end: Alignment.bottomLeft,
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.description_outlined, size: 32, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('تنظیم قرارداد خودرو', style: theme.textTheme.titleMedium),
                Text('مرحله ' + _toPersianDigits((visibleStep + 1).toString()) + ' از ۱۱',
                  style: theme.textTheme.bodySmall),
              ])),
              Text((progress * 100).round().toString() + '٪',
                style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary)),
            ]),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(value: progress, minHeight: 7)),
          ]),
        ),
        SizedBox(
          height: 54,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _stepTitles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (ctx, index) {
              final stepIndex = index < 5 ? index : index + 1;
              final active = stepIndex == _currentStep;
              final done = stepIndex < _currentStep;
              return InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () {
                  if (stepIndex > 9 && !_contractPaid) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا هزینه ۲۰۰٬۰۰۰ تومانی مبایعه‌نامه را پرداخت کنید.')));
                    return;
                  }
                  if (stepIndex <= _currentStep || _validateStep(_currentStep)) {
                    setState(() => _currentStep = stepIndex);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    color: active ? theme.colorScheme.primary :
                      done ? theme.colorScheme.primary.withOpacity(.10) : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: active ? theme.colorScheme.primary : theme.colorScheme.outlineVariant),
                  ),
                  child: Row(children: [
                    Icon(done ? Icons.check_circle : Icons.circle_outlined, size: 15,
                      color: active ? Colors.white : theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Text(_stepTitles[index], style: TextStyle(fontFamily: 'Peyda', fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : theme.colorScheme.onSurface)),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            Text(_stepTitles[_currentStep],
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            _stepContent(_currentStep),
          ],
        )),
        SafeArea(top: false, child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant.withOpacity(.5))),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(dark ? .12 : .04),
              blurRadius: 16, offset: const Offset(0, -4))],
          ),
          child: Row(children: [
            if (_currentStep > 0)
              Expanded(flex: 2, child: OutlinedButton.icon(
                onPressed: _saving ? null : () => setState(() => _currentStep--),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('قبلی', style: TextStyle(fontFamily: 'Peyda')),
              )),
            if (_currentStep > 0) const SizedBox(width: 10),
            Expanded(flex: 5, child: FilledButton.icon(
              onPressed: _saving ? null : _goNext,
              icon: Icon(_currentStep == 11 ? Icons.verified_outlined : Icons.arrow_back_rounded),
              label: Text(_currentStep == 9 ? 'پرداخت و مشاهده' : _currentStep == 11 ? 'ثبت و دریافت PDF' : 'ادامه',
                style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
            )),
          ]),
        )),
        if (_saving) const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: LinearProgressIndicator(minHeight: 3),
        ),
      ])),
    );
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!_contractPaid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا هزینه مبایعه‌نامه را پرداخت کنید.')));
      return;
    }
    if (widget.viewOnly) {
      if (widget.initialData != null) {
        await _print(widget.initialData!, share: false);
      }
      return;
    }
    if (_formKey.currentState?.validate() != true) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اطلاعات قرارداد ناقص است؛ فیلدهای مشخص‌شده را تکمیل کنید.')));
      return;
    }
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

class _ContractPaymentStepHint extends StatelessWidget {
  const _ContractPaymentStepHint();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal:12,vertical:10),
    decoration: BoxDecoration(color:const Color(0xFF0E6B68).withOpacity(.10),borderRadius:BorderRadius.circular(12)),
    child: const Row(children:[
      Icon(Icons.verified_user_outlined,color:Color(0xFF0E6B68),size:18),
      SizedBox(width:8),
      Expanded(child:Text('پرداخت فقط پس از ثبت اطلاعات و تأیید نهایی انجام می‌شود.',style:TextStyle(fontFamily:'Peyda',fontSize:11,fontWeight:FontWeight.w700))),
    ]),
  );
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
  final List<Uint8List> images;
  const _PdfInput({
    required this.rows,
    required this.fontBytes,
    required this.signatures,
    required this.contractNumber,
    required this.contractTime,
    required this.dateText,
    required this.images,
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

  final documentImages = input.images.map((bytes) => pw.MemoryImage(bytes)).toList();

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

  final hasWitness2 = input.rows.any((row) =>
      row.length >= 2 &&
      const {'نام شاهد دوم', 'کد ملی شاهد دوم', 'تلفن شاهد دوم'}.contains(row[0]) &&
      row[1].trim().isNotEmpty);

  content.add(_buildSignatures(
    font: font,
    signatures: signatureImages,
    hasWitness2: hasWitness2,
  ));

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(17, 11, 17, 11),
      theme: pw.ThemeData.withFont(base: font),
      build: (_) => [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.teal, width: 0.85),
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
    height: 58,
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
            padding: const pw.EdgeInsets.only(top: 34),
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
                'مبایعه نامه خودرو',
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
            // pw.Table ترتیب سلول‌ها را چپ به راست می‌چیند؛ برای فرم RTL
            // باید اولین فیلد را در ستون سمت راست قرار دهیم.
            for (var col = 3; col >= 0; col--)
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

pw.Widget _buildDocumentImages({
  required pw.Font font,
  required List<pw.MemoryImage> images,
}) {
  final cells = <pw.Widget>[];
  for (var i = 0; i < images.length; i++) {
    cells.add(
      pw.Container(
        height: 145,
        margin: const pw.EdgeInsets.all(2),
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey500, width: 0.45),
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              'تصویر ${i + 1}',
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(font: font, fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Expanded(
              child: pw.Image(images[i], fit: pw.BoxFit.contain),
            ),
          ],
        ),
      ),
    );
  }

  while (cells.length % 2 != 0) {
    cells.add(pw.SizedBox());
  }

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
        decoration: pw.BoxDecoration(
          color: PdfColors.red,
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Text(
          'مستندات تصویری خودرو',
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(font: font, fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        ),
      ),
      pw.SizedBox(height: 2),
      pw.Table(
        columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1)},
        children: [
          for (var i = 0; i < cells.length; i += 2)
            pw.TableRow(children: [cells[i + 1], cells[i]]),
        ],
      ),
    ],
  );
}

pw.Widget _buildSignatures({
  required pw.Font font,
  required Map<String, pw.MemoryImage> signatures,
  required bool hasWitness2,
}) {
  const labels = <String, String>{
    'witness2': 'شاهد ۲',
    'witness1': 'شاهد ۱',
    'buyer': 'خریدار',
    'seller': 'فروشنده',
  };
  final signatureKeys = labels.keys.where(
    (key) => hasWitness2 || key != 'witness2',
  ).toList();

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
        columnWidths: {
          for (var i = 0; i < signatureKeys.length; i++)
            i: const pw.FlexColumnWidth(1),
        },
        children: [
          pw.TableRow(
            children: [
              for (final key in signatureKeys)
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