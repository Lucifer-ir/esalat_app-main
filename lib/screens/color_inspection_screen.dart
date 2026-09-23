import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ColorInspectionScreen extends StatefulWidget {
  const ColorInspectionScreen({super.key});
  @override
  State<ColorInspectionScreen> createState() => _ColorInspectionScreenState();
}

class _ColorInspectionScreenState extends State<ColorInspectionScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, String> _parts = {};
  final _groups = <String, List<String>>{
    'بدنه': [
      'سقف',
      'کاپوت',
      'درب موتور',
      'گلگیر جلو راست',
      'گلگیر جلو چپ',
      'درب جلو راست',
      'درب جلو چپ',
      'درب عقب راست',
      'درب عقب چپ',
      'گلگیر عقب راست',
      'گلگیر عقب چپ',
      'صندوق عقب',
      'رکاب راست',
      'رکاب چپ',
    ],
    'سایر قطعات': [
      'سپر جلو',
      'سپر عقب',
      'چراغ‌ها',
      'شیشه‌ها',
      'ستون‌ها',
      'شاسی جلو راست',
      'شاسی جلو چپ',
      'شاسی عقب راست',
      'شاسی عقب چپ',
    ],
  };
  static const _statuses = [
    'سالم و بی‌رنگ',
    'رنگ‌شده',
    'تعویض‌شده',
    'بتونه‌کاری',
    'آسیب‌دیده',
    'بررسی نشد',
  ];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final label in [
      'نام کارشناس',
      'تاریخ بازدید',
      'ساعت بازدید',
      'کیلومتر خودرو',
      'نام مشتری',
      'شماره تماس مشتری',
      'نوع خودرو',
      'مدل خودرو',
      'شماره پلاک',
      'شماره شاسی',
      'شماره موتور',
      'رنگ خودرو',
      'یادداشت‌های فنی و توضیحات',
    ]) {
      _fields[label] = TextEditingController();
    }
    for (final part in _groups.values.expand((e) => e)) {
      _parts[part] = _statuses.last;
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final rows = (jsonDecode(
        prefs.getString('native_color_inspection_archive') ?? '[]',
      ) as List).cast<Map<String, dynamic>>();
      rows.add({
        'id': DateTime.now().millisecondsSinceEpoch,
        'created_at': DateTime.now().toIso8601String(),
        'fields': _fields.map((k, v) => MapEntry(k, v.text.trim())),
        'parts': _parts,
      });
      await prefs.setString(
        'native_color_inspection_archive',
        jsonEncode(rows),
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('گزارش تشخیص رنگ در بایگانی دستگاه ذخیره شد.'),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ذخیره گزارش انجام نشد.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _textField(
    String label, {
    bool required = false,
    TextInputType keyboard = TextInputType.text,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: _fields[label],
      textDirection: TextDirection.rtl,
      keyboardType: keyboard,
      maxLines: lines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: required
          ? (v) =>
                (v == null || v.trim().isEmpty) ? 'این فیلد الزامی است' : null
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تشخیص رنگ خودرو')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'فرم کارشناسی وضعیت رنگ و بدنه خودرو',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'مشخصات بازدید و خودرو',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _textField('نام کارشناس', required: true),
                  _textField('تاریخ بازدید'),
                  _textField('ساعت بازدید'),
                  _textField('نام مشتری', required: true),
                  _textField('شماره تماس مشتری', keyboard: TextInputType.phone),
                  _textField('نوع خودرو', required: true),
                  _textField('مدل خودرو'),
                  _textField('شماره پلاک'),
                  _textField('شماره شاسی'),
                  _textField('شماره موتور'),
                  _textField('کیلومتر خودرو', keyboard: TextInputType.number),
                  _textField('رنگ خودرو'),
                ],
              ),
            ),
          ),
          for (final group in _groups.entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'وضعیت ${group.key}',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    for (final part in group.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(child: Text(part)),
                            DropdownButton<String>(
                              value: _parts[part],
                              items: _statuses
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _parts[part] = v);
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'نظر کارشناس',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _textField('یادداشت‌های فنی و توضیحات', lines: 5),
                ],
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'در حال ذخیره...' : 'ثبت و ذخیره گزارش'),
          ),
          const SizedBox(height: 20),
        ],
      ),
    ),
  );
}
