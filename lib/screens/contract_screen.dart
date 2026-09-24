import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';

/// Native sale contract form with electronic signatures and local archive.
class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key});

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  static const _archiveKey = 'native_contract_archive';
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, SignatureController> _signatures = {};
  final List<Uint8List> _images = [];
  bool _saving = false;
  bool _loadingArchive = true;
  String? _editingId;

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
    _openArchive();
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
    'signatures': <String, String>{},
    'images': _images.map(base64Encode).toList(),
  };

  Future<List<Map<String, dynamic>>> _readArchive() async {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonDecode(prefs.getString(_archiveKey) ?? '[]') as List;
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_signatures['seller']!.isEmpty || _signatures['buyer']!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امضای فروشنده و خریدار الزامی است.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final rows = await _readArchive();
      final id = _editingId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final now = DateTime.now().toIso8601String();
      final record = _record(id: id, createdAt: now);
      for (final entry in _signatures.entries) {
        final image = await _signaturePng(entry.value);
        if (image != null) (record['signatures'] as Map<String, String>)[entry.key] = base64Encode(image);
      }
      final existingIndex = rows.indexWhere((r) => r['id'].toString() == id);
      if (existingIndex >= 0) {
        record['server_id'] = rows[existingIndex]['server_id'];
      }
      final index = existingIndex;
      if (index < 0) { rows.insert(0, record); } else { rows[index] = record; }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_archiveKey, jsonEncode(rows));
      _editingId = id;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مبایعه‌نامه در بایگانی دستگاه ذخیره شد.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ذخیره مبایعه‌نامه انجام نشد.')));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<Uint8List?> _signaturePng(SignatureController controller) async {
    if (controller.isEmpty) return null;
    final png = await controller.toPngBytes();
    return png;
  }

  Future<void> _openArchive() async {
    final rows = await _readArchive();
    if (mounted) setState(() => _loadingArchive = false);
    if (!mounted) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (sheetContext) => SafeArea(
      child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * .8,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(16), child: Text('بایگانی مبایعه‌نامه‌ها (${rows.length})', style: Theme.of(context).textTheme.titleLarge)),
      Expanded(child: rows.isEmpty ? const Center(child: Text('بایگانی خالی است')) : ListView.builder(itemCount: rows.length, itemBuilder: (_, i) {
            final row = rows[i];
            return ListTile(title: Text('${row['contractNumber'] ?? 'بدون شماره'} — ${row['sellerName'] ?? ''}'), subtitle: Text('خریدار: ${row['buyerName'] ?? ''} | خودرو: ${row['carType'] ?? ''}'),
              trailing: PopupMenuButton<String>(onSelected: (action) async {
                if (action == 'edit') { _load(row); Navigator.pop(sheetContext); }
                if (action == 'delete') {
                  final approved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('حذف مبایعه‌نامه'), content: const Text('این مورد از بایگانی دستگاه حذف شود؟'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف'))]));
                  if (approved == true) { rows.removeAt(i); final p = await SharedPreferences.getInstance(); await p.setString(_archiveKey, jsonEncode(rows)); if (mounted) { Navigator.pop(sheetContext); _openArchive(); } }
                }
                if (action == 'print') await _print(row);
              }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('ویرایش')), PopupMenuItem(value: 'print', child: Text('چاپ / PDF')), PopupMenuItem(value: 'delete', child: Text('حذف'))]),
            );
          })),
        ]),
      ),
    ));
  }

  void _load(Map<String, dynamic> row) {
    setState(() {
      _editingId = row['id'].toString();
      for (final entry in _fields.entries) { entry.value.text = row[entry.key]?.toString() ?? ''; }
      for (final entry in _signatures.entries) {
        entry.value.clear();
      }
      _images.clear();
      _images.addAll((row['images'] as List? ?? []).map((e) => base64Decode(e.toString())));
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فرم برای ویرایش بارگذاری شد. امضاها را دوباره ثبت کنید.')));
  }

  Future<void> _print(Map<String, dynamic> row, {bool share = true}) async {
    final rows = <List<String>>[];
    for (final group in _groups) {
      rows.add([group.$1, '']);
      for (final (id, label, _) in group.$2) { rows.add([label, row[id]?.toString() ?? '']); }
    }
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica()));
    final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    final font = pw.Font.ttf(fontData);
    final signatures = Map<String, dynamic>.from(row['signatures'] as Map? ?? {});
    doc.addPage(pw.MultiPage(build: (_) => [
      pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('بسمه تعالی', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font)),
        pw.SizedBox(height: 8),
        pw.Text('مبایعه‌نامه خودرو', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 18)),
        pw.Text('شماره قرارداد: ${row['contractNumber'] ?? '—'}', style: pw.TextStyle(font: font)),
        pw.SizedBox(height: 8),
        pw.Table(border: pw.TableBorder.all(color: PdfColor(0.6, 0.6, 0.6)), children: [
          for (final item in rows) pw.TableRow(children: [
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(item[0], style: pw.TextStyle(font: font))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(item[1], style: pw.TextStyle(font: font))),
          ]),
        ]),
        for (final imageData in (row['images'] as List? ?? [])) ...[
          pw.SizedBox(height: 8),
          pw.Image(pw.MemoryImage(base64Decode(imageData.toString())), height: 100, fit: pw.BoxFit.contain),
        ],
        pw.SizedBox(height: 16),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
          for (final key in ['seller', 'buyer', 'witness1', 'witness2'])
            pw.Column(children: [
              pw.Text(const {'seller':'امضای فروشنده','buyer':'امضای خریدار','witness1':'امضای شاهد اول','witness2':'امضای شاهد دوم'}[key]!, style: pw.TextStyle(font: font)),
              if ((signatures[key] ?? '').toString().isNotEmpty)
                pw.Image(pw.MemoryImage(base64Decode(signatures[key].toString())), width: 90, height: 42)
              else pw.SizedBox(width: 90, height: 42),
            ]),
        ]),
      ])),
    ]));
    final bytes = await doc.save();
    if (share) {
      await Printing.sharePdf(bytes: bytes, filename: 'sale_contract_${row['contractNumber'] ?? row['id']}.pdf');
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  }

  Future<void> _addImages() async {
    if (_images.length >= 5) return;
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 70, maxWidth: 1200, maxHeight: 1200, limit: 5 - _images.length);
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
    child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
      const SizedBox(height: 10), ...children,
    ])),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
    backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
    appBar: AppBar(backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white, elevation: 0, centerTitle: true, title: const Text('مبایعه‌نامه خودرو', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)), actions: [IconButton(onPressed: _openArchive, icon: const Icon(Icons.archive_outlined), tooltip: 'بایگانی'), IconButton(onPressed: _saving ? null : _saveAndGeneratePdf, icon: const Icon(Icons.picture_as_pdf, color: Colors.red), tooltip: 'ذخیره و خروجی PDF')]),
    body: Stack(children: [Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(14), children: [
      const Text('بسمه تعالی\nفرم مبایعه‌نامه خودرو', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      for (final group in _groups) _section(group.$1, [for (final (id, label, required) in group.$2)
        Padding(padding: const EdgeInsets.only(bottom: 9), child: TextFormField(controller: _fields[id], textDirection: TextDirection.rtl,
          keyboardType: _isNumeric(id) ? TextInputType.number : TextInputType.text, maxLines: _isLong(id) ? 3 : 1,
          decoration: InputDecoration(labelText: required ? '$label *' : label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
          validator: (value) => _validate(id, value, required),
        ))]),
      if (_loadingArchive) const LinearProgressIndicator(),
      _section('پیوست تصاویر اسناد خودرو (حداکثر ۵ تصویر، هرکدام ۲۵۰ کیلوبایت)', [
        OutlinedButton.icon(onPressed: _images.length >= 5 ? null : _addImages, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text('افزودن تصویر (${_images.length}/۵)')),
        if (_images.isNotEmpty) Wrap(spacing: 6, children: [for (var i = 0; i < _images.length; i++) InputChip(label: Text('تصویر ${i + 1} (${(_images[i].length / 1024).round()}KB)'), onDeleted: () => setState(() => _images.removeAt(i)))])
      ]),
      _section('امضای الکترونیکی', [for (final entry in _signatures.entries) Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(const {'seller':'فروشنده','buyer':'خریدار','witness1':'شاهد اول','witness2':'شاهد دوم'}[entry.key]!),
        const SizedBox(height: 5), Container(height: 130, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.blueGrey), borderRadius: BorderRadius.circular(8)), child: Signature(controller: entry.value, backgroundColor: Colors.white)),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: entry.value.clear, icon: const Icon(Icons.delete_outline), label: const Text('پاک کردن امضا'))),
      ]))]),
      const SizedBox(height: 84),
    ])), if (_saving) const Positioned.fill(child: ColoredBox(color: Color(0x33000000), child: Center(child: CircularProgressIndicator()))),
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
              style: TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
        ),
      ),
    ]));
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!_formKey.currentState!.validate()) return;
    await _save();
    if (!mounted) return;
    final rows = await _readArchive();
    if (rows.isNotEmpty) {
      final record = rows.firstWhere((item) => item['id'].toString() == _editingId, orElse: () => rows.first);
      await _print(record, share: false);
    }
  }
}
