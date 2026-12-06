import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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
      'logo': prefs.getString(_logoKey) ?? 'vokala',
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
    String? logoSelection,
    String expertTitle = 'کارشناس رسمی قوه قضائیه',
    String? expertName,
    String? expertField,
    String? expertLicense,
    required pw.Font textFont,
    required pw.Font titleFont,
  }) async {
    final settings = await load();
    final logo = await pdfLogo(selection: logoSelection);
    final j = Jalali.now();
    final headerName = (expertName ?? '').trim().isNotEmpty
        ? expertName!.trim()
        : settings['name']!.trim();
    final headerLicense = (expertLicense ?? '').trim().isNotEmpty
        ? expertLicense!.trim()
        : settings['license']!.trim();
    final headerField = (expertField ?? '').trim();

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
                  if (headerName.isNotEmpty)
                    pw.Text(
                      headerName,
                      style: pw.TextStyle(font: textFont, fontSize: 9),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      maxLines: 2,
                    ),
                  pw.Text(expertTitle,
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(font: textFont, fontSize: 8.5)),
                  if (headerField.isNotEmpty)
                    pw.Text(
                      'رشته: ' + headerField,
                      style: pw.TextStyle(font: textFont, fontSize: 9),
                      textDirection: pw.TextDirection.rtl,
                      textAlign: pw.TextAlign.right,
                      maxLines: 2,
                    ),
                  if (headerLicense.isNotEmpty)
                    pw.Text(
                      'شماره پروانه: ' + headerLicense,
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
        child: pw.Text(reportTitle.trim().startsWith('کارشناسی ') ? reportTitle.trim() : 'کارشناسی ${reportTitle.trim()}',
            textDirection: pw.TextDirection.rtl,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(font: titleFont, fontSize: 12)),
      ),
      pw.SizedBox(height: 8),
    ];
  }

  static Future<pw.MemoryImage> pdfLogo({String? selection}) async {
    final settings = await load();
    final selectedLogo = selection ?? settings['logo'] ?? 'vokala';
    if (selectedLogo.startsWith('custom:')) {
      try {
        final file = File(selectedLogo.substring('custom:'.length));
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) return pw.MemoryImage(bytes);
        }
      } catch (_) {
        // If a previously selected image is unavailable, use the built-in logo.
      }
    }
    final logoPath = selectedLogo == 'vokala'
        ? 'assets/vokala.png'
        : 'assets/kj-logo.png';
    final logoData = await rootBundle.load(logoPath);
    return pw.MemoryImage(logoData.buffer.asUint8List());
  }

  static Future<pw.Widget> pdfSignature({
    required pw.Font textFont,
    required pw.Font titleFont,
    String? typedSignature,
    String? expertField,
    String? electronicSignature,
    Uint8List? electronicSignatureBytes,
    bool showElectronicSignature = false,
  }) async {
    if (!showElectronicSignature) {
      return pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Text(
          'امضای کارشناس',
          style: pw.TextStyle(font: titleFont, fontSize: 9),
        ),
      );
    }

    final hasSignature = electronicSignatureBytes != null &&
        electronicSignatureBytes.isNotEmpty;

    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.Container(
        width: 160,
        padding: const pw.EdgeInsets.all(5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey500, width: .8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              'امضای کارشناس',
              style: pw.TextStyle(font: titleFont, fontSize: 9),
            ),
            pw.SizedBox(height: 3),
            pw.SizedBox(
              width: 148,
              height: 42,
              child: hasSignature
                  ? pw.Image(
                      pw.MemoryImage(electronicSignatureBytes),
                      fit: pw.BoxFit.contain,
                    )
                  : pw.SizedBox(),
            ),
          ],
        ),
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

class ExpertLetterheadLogoSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String>? onChanged;
  const ExpertLetterheadLogoSelector({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF172235) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('لوگوی سربرگ خروجی PDF', textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('لوگوی موردنظر را برای همین فرم انتخاب کنید. پیش‌نمایش زیر در سربرگ PDF چاپ می‌شود.',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Peyda', fontSize: 10,
              color: dark ? Colors.white70 : Colors.black54, height: 1.7)),
          const SizedBox(height: 12),
          Row(textDirection: TextDirection.rtl, children: [
            Expanded(child: _option(context, 'vokala', 'مرکز وکلا', 'assets/vokala.png')),
            const SizedBox(width: 10),
            Expanded(child: _option(context, 'kj', 'کانون کارشناسان', 'assets/kj-logo.png')),
          ]),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, String key, String label, String asset) {
    final selected = value == key;
    final primary = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(key),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? primary.withOpacity(.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? primary : Theme.of(context).dividerColor, width: selected ? 2 : 1),
        ),
        child: Column(children: [
          SizedBox(height: 76, child: Image.asset(asset, fit: BoxFit.contain)),
          const SizedBox(height: 7),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16, color: selected ? primary : Colors.grey),
            const SizedBox(width: 5),
            Flexible(child: Text(label, textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          if (selected) Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('انتخاب شده برای PDF', textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Peyda', fontSize: 9, color: primary)),
          ),
        ]),
      ),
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
  String _logo = 'vokala';
  bool _loaded = false;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await ExpertLetterheadPreferences.load();
    if (!mounted) return;
    setState(() {
      _logo = values['logo'] ?? 'vokala';
      _loaded = true;
    });
  }

  Future<void> _pickCustomLogo() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null) return;
      final directory = await getApplicationDocumentsDirectory();
      final extension = p.extension(picked.path).isEmpty
          ? '.png'
          : p.extension(picked.path);
      final destination = File(
        p.join(directory.path, 'expert_letterhead_logo$extension'),
      );
      await File(picked.path).copy(destination.path);
      final value = 'custom:${destination.path}';
      await ExpertLetterheadPreferences.saveLogo(value);
      if (mounted) setState(() => _logo = value);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('بارگذاری لوگو انجام نشد: $error')),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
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
            const Text(
              'انتخاب لوگوی فرم‌های کارشناسی',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (_loaded)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _logoOption('kj', 'کانون کارشناسان', 'assets/kj-logo.png'),
                  _logoOption('vokala', 'مرکز وکلا', 'assets/vokala.png'),
                  _customLogoOption(),
                ],
              )
            else
              const Center(child: CircularProgressIndicator()),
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
        width: 102,
        height: 104,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(asset, height: 52, fit: BoxFit.contain),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Peyda', fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _customLogoOption() {
    final selected = _logo.startsWith('custom:');
    final path = selected ? _logo.substring('custom:'.length) : '';
    return InkWell(
      onTap: _pickCustomLogo,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 102,
        height: 104,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected)
              Image.file(
                File(path),
                height: 52,
                width: 72,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined, size: 32),
              )
            else if (_picking)
              const SizedBox(
                height: 52,
                width: 52,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.add_photo_alternate_outlined, size: 32),
            const SizedBox(height: 6),
            Text(
              selected ? 'لوگوی دلخواه' : 'بارگذاری لوگو',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Peyda', fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
