import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shamsi_date/shamsi_date.dart';
import 'package:signature/signature.dart';

class ExpertLetterheadPreferences {
  static const _nameKey = 'expert_letterhead_name';
  static const _licenseKey = 'expert_letterhead_license';
  static const _logoKey = 'expert_letterhead_logo';

  static Future<Map<String, String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'name': prefs.getString(_nameKey) ?? '',
      'license': prefs.getString(_licenseKey) ?? '',
      'logo': prefs.getString(_logoKey) ?? 'kj',
      'signatureEnabled': (prefs.getBool('expert_electronic_signature_enabled') ?? false).toString(),
    };
  }

  static Future<void> saveName(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, value.trim());
  }

  static Future<void> saveLicense(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_licenseKey, value.trim());
  }

  static Future<void> saveLogo(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_logoKey, value);
  }

  static Future<void> saveSignatureEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('expert_electronic_signature_enabled', value);
  }

  static Future<bool> isSignatureEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('expert_electronic_signature_enabled') ?? false;
  }

  static Future<List<pw.Widget>> pdfHeader({
    required String documentNumber,
    required String attachment,
    required String reportTitle,
    String expertTitle = 'کارشناس رسمی قوه قضائیه',
    required pw.Font textFont,
    required pw.Font titleFont,
  }) async {
    final settings = await load();
    final logo = await pdfLogo();
    final j = Jalali.now();

    return [
      pw.Directionality(
        // جهت فیزیکی سربرگ مستقل از RTL بودن متن فارسی تنظیم می‌شود.
        textDirection: pw.TextDirection.ltr,
        child: pw.Row(
        // اطلاعات پرونده در چپ، لوگو در مرکز و مشخصات کارشناس در راست.
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // اطلاعات پرونده در لبه چپ سربرگ
          pw.Expanded(
            child: pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text('شماره: ' + documentNumber,
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(font: textFont, fontSize: 9)),
                  pw.SizedBox(height: 3),
                  pw.Text('تاریخ: ' + j.year.toString() + '/' + j.month.toString() + '/' + j.day.toString(),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.left,
                      style: pw.TextStyle(font: textFont, fontSize: 9)),
                  pw.Text('پیوست: ' + (attachment.trim().isEmpty ? 'ندارد' : attachment),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.left,
                      style: pw.TextStyle(font: textFont, fontSize: 9)),
                ],
              ),
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Image(logo, width: 58, height: 58, fit: pw.BoxFit.contain),
          pw.SizedBox(width: 12),
          // مشخصات کارشناس در لبه راست سربرگ
          pw.Expanded(
            child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  if (settings['name']!.trim().isNotEmpty)
                    pw.Text(
                      settings['name']!.trim(),
                      style: pw.TextStyle(font: textFont, fontSize: 10),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      maxLines: 2,
                    ),
                  if (settings['name']!.trim().isNotEmpty)
                    pw.SizedBox(height: 3),
                  pw.Text(expertTitle,
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(font: textFont, fontSize: 9)),
                  if (settings['license']!.trim().isNotEmpty)
                    pw.Text(
                      'شماره پروانه: ' + settings['license']!.trim(),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(font: textFont, fontSize: 9),
                    ),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
      pw.SizedBox(height: 9),
      pw.Container(
        height: 10,
        color: PdfColors.black,
        child: pw.Container(
          margin: const pw.EdgeInsets.symmetric(vertical: 2),
          color: PdfColor.fromInt(0xFFFFD21F),
        ),
      ),
      pw.SizedBox(height: 8),
      pw.Center(child: pw.Text('بسمه تعالی',
          style: pw.TextStyle(font: titleFont, fontSize: 15))),
      pw.SizedBox(height: 8),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(reportTitle,
            textDirection: pw.TextDirection.rtl,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: titleFont, fontSize: 12)),
      ),
      pw.SizedBox(height: 8),
    ];
  }

  static Future<pw.MemoryImage> pdfLogo() async {
    final settings = await load();
    final logoPath = settings['logo'] == 'vokala'
        ? 'assets/vokala.png'
        : 'assets/kj-logo.png';
    final logoData = await rootBundle.load(logoPath);
    return pw.MemoryImage(logoData.buffer.asUint8List());
  }

  static Future<pw.Widget> pdfSignature({
    required pw.Font textFont,
    required pw.Font titleFont,
    String? typedSignature,
    String? electronicSignature,
    Uint8List? electronicSignatureBytes,
    bool showElectronicSignature = false,
  }) async {
    final hasSignature = showElectronicSignature &&
        electronicSignatureBytes != null &&
        electronicSignatureBytes.isNotEmpty;
    if (!hasSignature) return pw.SizedBox();

    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text('امضای الکترونیکی کارشناس',
              style: pw.TextStyle(font: titleFont, fontSize: 10)),
          pw.SizedBox(height: 4),
          pw.Container(
            width: 140,
            height: 62,
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey500, width: .8),
            ),
            child: pw.Image(
              pw.MemoryImage(electronicSignatureBytes!),
              fit: pw.BoxFit.contain,
            ),
          ),
          if (typedSignature != null && typedSignature.trim().isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Text(typedSignature.trim(),
                style: pw.TextStyle(font: textFont, fontSize: 9)),
          ],
        ],
      ),
    );
  }
}

class ExpertElectronicSignatureField extends StatelessWidget {
  final SignatureController controller;
  final bool enabled;
  final bool readOnly;
  final ValueChanged<bool> onChanged;

  const ExpertElectronicSignatureField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onChanged,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: enabled,
          onChanged: readOnly ? null : onChanged,
          title: const Text(
            'امضای الکترونیکی کارشناس (اختیاری)',
            style: TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'در صورت نیاز امضای خود را در کادر زیر ثبت کنید.',
            style: TextStyle(fontFamily: 'Peyda', fontSize: 10),
          ),
        ),
        if (enabled && (!readOnly || !controller.isEmpty)) ...[
          Container(
            height: 125,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: dark ? Colors.white24 : Colors.blueGrey.shade200),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IgnorePointer(
              ignoring: readOnly,
              child: Signature(controller: controller, backgroundColor: Colors.white),
            ),
          ),
          if (!readOnly)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: controller.clear,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('پاک‌کردن امضا', style: TextStyle(fontFamily: 'Peyda')),
              ),
            ),
        ],
      ],
    );
  }
}

class ExpertLetterheadSettingsCard extends StatefulWidget {
  const ExpertLetterheadSettingsCard({super.key});

  @override
  State<ExpertLetterheadSettingsCard> createState() =>
      _ExpertLetterheadSettingsCardState();
}

class _ExpertLetterheadSettingsCardState extends State<ExpertLetterheadSettingsCard> {
  final _name = TextEditingController();
  final _license = TextEditingController();
  String _logo = 'kj';
  bool _loaded = false;
  bool _signatureEnabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await ExpertLetterheadPreferences.load();
    if (!mounted) return;
    _name.text = values['name']!;
    _license.text = values['license']!;
    setState(() {
      _logo = values['logo']!;
      _signatureEnabled = values['signatureEnabled'] == 'true';
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _license.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('مشخصات سربرگ کارشناس',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'نام و نام خانوادگی کارشناس'),
              onChanged: ExpertLetterheadPreferences.saveName,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _license,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'شماره پروانه کارشناسی'),
              onChanged: ExpertLetterheadPreferences.saveLicense,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('فعال‌بودن پیش‌فرض امضای الکترونیکی در فرم‌های جدید',
                style: TextStyle(fontFamily: 'Peyda', fontSize: 12, fontWeight: FontWeight.w700)),
              subtitle: const Text('در هر فرم می‌توانید این گزینه را جداگانه خاموش یا روشن کنید.',
                style: TextStyle(fontFamily: 'Peyda', fontSize: 10)),
              value: _signatureEnabled,
              activeColor: Theme.of(context).colorScheme.primary,
              onChanged: (value) async {
                setState(() => _signatureEnabled = value);
                await ExpertLetterheadPreferences.saveSignatureEnabled(value);
              },
            ),
            const SizedBox(height: 12),
            const Text('لوگوی سربرگ', textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_loaded)
              Row(children: [
                Expanded(
                  child: _logoOption('kj', 'کانون کارشناسان', 'assets/kj-logo.png'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _logoOption('vokala', 'مرکز وکلا', 'assets/vokala.png'),
                ),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _logoOption(String value, String label, String asset) {
    final selected = _logo == value;
    return InkWell(
      onTap: () async {
        setState(() => _logo = value);
        await ExpertLetterheadPreferences.saveLogo(value);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(children: [
          Image.asset(asset, height: 48, fit: BoxFit.contain),
          const SizedBox(height: 5),
          Text(label, textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Peyda', fontSize: 11)),
          if (selected) const Icon(Icons.check_circle, size: 18),
        ]),
      ),
    );
  }
}
