import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AdministrativeLettersScreen extends StatefulWidget {
  const AdministrativeLettersScreen({super.key});
  @override State<AdministrativeLettersScreen> createState() => _AdministrativeLettersScreenState();
}

class _AdministrativeLettersScreenState extends State<AdministrativeLettersScreen> {
  static const _api = 'https://esalatcar.ir/api.php';
  List<Map<String, dynamic>> organizations = [];
  final search = TextEditingController();
  String query = '';
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final html = await rootBundle.loadString('assets/administrative_letters.html');
    final m = RegExp(r'<script type="application/json" id="lettersData">([\s\S]*?)</script>').firstMatch(html);
    if (m != null) setState(() => organizations = List<Map<String, dynamic>>.from((jsonDecode(m.group(1)!)['organizations'] as List).map((e) => Map<String, dynamic>.from(e))));
  }
  List<Map<String, dynamic>> get filtered => organizations.map((o) {
    final letters = (o['letters'] as List? ?? []).where((l) {
      final q = query.trim();
      return q.isEmpty || l['title'].toString().contains(q) || l['subject'].toString().contains(q);
    }).toList();
    return {...o, 'letters': letters};
  }).where((o) => (o['letters'] as List).isNotEmpty).toList();
  Future<void> _print(Map<String, dynamic> l) async {
    final f = pw.Font.ttf(await rootBundle.load('assets/fonts/Peyda-Regular.ttf')); final d = pw.Document();
    d.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: f),
        margin: const pw.EdgeInsets.fromLTRB(48, 42, 48, 42),
        build: (_) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(padding: const pw.EdgeInsets.only(bottom: 14), decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1.2))), child: pw.Center(child: pw.Text('بسمه تعالی', style: pw.TextStyle(font: f, fontSize: 18)))),
              pw.SizedBox(height: 28),
              pw.Text(l['receiver'] ?? '', style: pw.TextStyle(font: f, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 20),
              pw.Text('موضوع: ${l['subject'] ?? ''}', style: pw.TextStyle(font: f, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 24),
              pw.Container(padding: const pw.EdgeInsets.symmetric(vertical: 12), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(5)), child: pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text(l['body'] ?? '', style: pw.TextStyle(font: f, fontSize: 12, lineSpacing: 1.7)))),
              pw.SizedBox(height: 24),
              pw.Text(l['closing'] ?? '', style: pw.TextStyle(font: f)),
              pw.Spacer(),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'نام و نام خانوادگی: ____________________\nسمت: ____________________\nمحل مهر و امضا',
                  style: pw.TextStyle(font: f),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.sharePdf(bytes: await d.save(), filename: 'administrative_letter.pdf');
  }

  Future<void> _saveLetter(Map<String, dynamic> l) async {
    final prefs = await SharedPreferences.getInstance();
    final sid = prefs.getString('PHPSESSID');
    await http.post(Uri.parse('$_api?action=save_administrative_letter'), headers: {'Content-Type': 'application/json', if (sid != null) 'Cookie': 'PHPSESSID=$sid'}, body: jsonEncode(l));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نامه در بایگانی ذخیره شد')));
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مکاتبات اداری'), centerTitle: true),
    body: ListView(padding: const EdgeInsets.all(12), children: [
      TextField(controller: search, textDirection: TextDirection.rtl, onChanged: (v) => setState(() => query = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'جستجو در عنوان نامه‌ها', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      for (final o in filtered) Card(child: ExpansionTile(title: Text(o['name'] ?? '', textDirection: TextDirection.rtl), subtitle: Text('${(o['letters'] as List).length} نامه', textDirection: TextDirection.rtl), children: [
        for (final l in (o['letters'] as List)) ListTile(title: Text(l['title'] ?? '', textDirection: TextDirection.rtl), onTap: () => _showLetter(Map<String, dynamic>.from(l))),
      ])),
    ]),
  );

  void _showLetter(Map<String, dynamic> l) {
    final receiver = TextEditingController(text: l['receiver']?.toString());
    final subject = TextEditingController(text: l['subject']?.toString());
    final body = TextEditingController(text: l['body']?.toString());
    final closing = TextEditingController(text: l['closing']?.toString());
    showDialog(context: context, builder: (context) => AlertDialog(
    title: Text(l['title'] ?? '', textDirection: TextDirection.rtl),
    content: SingleChildScrollView(child: Column(children: [
      TextField(controller: receiver, maxLines: 2, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'گیرنده')),
      TextField(controller: subject, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'موضوع')),
      TextField(controller: body, maxLines: 8, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'متن نامه')),
      TextField(controller: closing, maxLines: 3, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'عبارت پایانی')),
    ])),
    actions: [TextButton(onPressed: () { l['receiver'] = receiver.text; l['subject'] = subject.text; l['body'] = body.text; l['closing'] = closing.text; _print(l); }, child: const Text('چاپ / PDF')), TextButton(onPressed: () { Clipboard.setData(ClipboardData(text: '${receiver.text}\n\n${subject.text}\n\n${body.text}\n\n${closing.text}')); }, child: const Text('کپی متن')), TextButton(onPressed: () { l['receiver'] = receiver.text; l['subject'] = subject.text; l['body'] = body.text; l['closing'] = closing.text; _saveLetter(l); Navigator.pop(context); }, child: const Text('ذخیره در بایگانی')), TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))],
  ));
  }
}
