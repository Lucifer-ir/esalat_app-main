import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Native Flutter electronic vehicle sale contract.
class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key});

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final List<(String, List<String>)> _sections = [
    (
      'مشخصات فروشنده',
      [
        'نام و نام خانوادگی فروشنده',
        'نام پدر فروشنده',
        'کد ملی فروشنده',
        'شماره شناسنامه فروشنده',
        'محل صدور شناسنامه فروشنده',
        'تاریخ تولد فروشنده',
        'نشانی فروشنده',
        'تلفن فروشنده',
      ],
    ),
    (
      'مشخصات خریدار',
      [
        'نام و نام خانوادگی خریدار',
        'نام پدر خریدار',
        'کد ملی خریدار',
        'شماره شناسنامه خریدار',
        'محل صدور شناسنامه خریدار',
        'تاریخ تولد خریدار',
        'نشانی خریدار',
        'تلفن خریدار',
      ],
    ),
    (
      'مشخصات خودرو',
      [
        'نوع خودرو',
        'تیپ و مدل',
        'شماره پلاک',
        'رنگ',
        'سال ساخت',
        'شماره شاسی',
        'شماره موتور',
        'شماره سند/برگ سبز',
      ],
    ),
    (
      'مبلغ و شرایط پرداخت',
      [
        'مبلغ کل (تومان)',
        'مبلغ پیش‌پرداخت (تومان)',
        'مانده مبلغ (تومان)',
        'روش و زمان پرداخت',
        'شماره کارت/حساب فروشنده',
        'مهلت و زمان تحویل خودرو',
        'وجه التزام تأخیر (تومان در روز)',
        'شرایط فسخ و انصراف',
        'هزینه‌های نقل و انتقال',
      ],
    ),
    (
      'شاهدان و توضیحات',
      [
        'نام و نام خانوادگی شاهد اول',
        'کد ملی شاهد اول',
        'تلفن شاهد اول',
        'نام و نام خانوادگی شاهد دوم',
        'کد ملی شاهد دوم',
        'تلفن شاهد دوم',
        'توضیحات و شروط تکمیلی',
      ],
    ),
  ];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final section in _sections) {
      for (final label in section.$2) {
        _fields[label] = TextEditingController();
      }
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
        prefs.getString('native_contract_archive') ?? '[]',
      ) as List).cast<Map<String, dynamic>>();
      rows.add({
        'id': DateTime.now().millisecondsSinceEpoch,
        'created_at': DateTime.now().toIso8601String(),
        'fields': _fields.map((k, v) => MapEntry(k, v.text.trim())),
      });
      await prefs.setString('native_contract_archive', jsonEncode(rows));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('مبایعه‌نامه در بایگانی دستگاه ذخیره شد.'),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ذخیره مبایعه‌نامه انجام نشد.')),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مبایعه‌نامه خودرو')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'فرم الکترونیکی مبایعه‌نامه خودرو',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'اطلاعات طرفین، خودرو و شرایط معامله را تکمیل کنید. نسخه ثبت‌شده در بایگانی همین دستگاه نگهداری می‌شود.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          for (final section in _sections) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      section.$1,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    for (final label in section.$2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextFormField(
                          controller: _fields[label],
                          textDirection: TextDirection.rtl,
                          maxLines:
                              label.contains('توضیحات') ||
                                  label.contains('نشانی') ||
                                  label.contains('شرایط')
                              ? 3
                              : 1,
                          keyboardType:
                              label.contains('تومان') ||
                                  label.contains('تلفن') ||
                                  label.contains('کد ملی') ||
                                  label.contains('پلاک') ||
                                  label.contains('شماره')
                              ? TextInputType.number
                              : TextInputType.text,
                          decoration: InputDecoration(
                            labelText: label,
                            border: const OutlineInputBorder(),
                          ),
                          validator:
                              label == 'نام و نام خانوادگی فروشنده' ||
                                  label == 'نام و نام خانوادگی خریدار' ||
                                  label == 'نوع خودرو' ||
                                  label == 'مبلغ کل (تومان)'
                              ? (v) => (v == null || v.trim().isEmpty)
                                    ? 'این فیلد الزامی است'
                                    : null
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              _saving ? 'در حال ذخیره...' : 'ثبت و ذخیره مبایعه‌نامه',
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    ),
  );
}
