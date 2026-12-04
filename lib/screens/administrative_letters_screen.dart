import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AdministrativeLettersScreen extends StatefulWidget {
  final Map<String, dynamic>? initialLetter;
  const AdministrativeLettersScreen({super.key, this.initialLetter});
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
    if (widget.initialLetter != null && mounted) WidgetsBinding.instance.addPostFrameCallback((_) => _showLetter({...widget.initialLetter!, 'db_id': widget.initialLetter!['id']}));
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
        build: (_) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.2),
          ),
          padding: const pw.EdgeInsets.all(24),
          child: pw.Directionality(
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
              pw.Align(alignment: pw.Alignment.centerLeft, child: pw.Text(l['closing'] ?? '', textAlign: pw.TextAlign.left, style: pw.TextStyle(font: f))),
            ],
          ),
        ),
      ),
      ),
    );
    await Printing.sharePdf(bytes: await d.save(), filename: 'administrative_letter.pdf');
  }

  Future<bool> _saveLetter(Map<String, dynamic> l, {required bool isEditing}) async {
    final prefs = await SharedPreferences.getInstance();
    final sid = prefs.getString('PHPSESSID');
    final payload = Map<String, dynamic>.from(l);
    if (isEditing) {
      payload['id'] = payload['db_id'];
    }
    final response = await http.post(
      Uri.parse('$_api?action=${isEditing ? 'update_administrative_letter' : 'save_administrative_letter'}'),
      headers: {'Content-Type': 'application/json', if (sid != null) 'Cookie': 'PHPSESSID=$sid'},
      body: jsonEncode(payload),
    );
    final result = jsonDecode(response.body);
    final success = response.statusCode == 200 && result['success'] == true;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(success
            ? (isEditing ? 'تغییرات با موفقیت ذخیره شد' : 'نامه با موفقیت ذخیره شد')
            : (result['message'] ?? 'ذخیره‌سازی انجام نشد')),
        backgroundColor: success ? null : Colors.red,
      ));
    }
    return success;
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مکاتبات اداری'), centerTitle: true),
    body: ListView(padding: const EdgeInsets.all(12), children: [
      TextField(controller: search, textDirection: TextDirection.rtl, onChanged: (v) => setState(() => query = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'جستجو در عنوان نامه‌ها', border: OutlineInputBorder())),
      const SizedBox(height: 12),
for (final o in filtered) Card(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E3A5F) : const Color(0xFFEAF4FF), margin: const EdgeInsets.only(bottom: 12), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(.35))), child: ExpansionTile(tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), childrenPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12), shape: const Border(), collapsedShape: const Border(), title: Text(o['name'] ?? '', textDirection: TextDirection.rtl), subtitle: Text('${(o['letters'] as List).length} نامه', textDirection: TextDirection.rtl), children: [
for (final l in (o['letters'] as List)) Padding(padding: const EdgeInsets.only(bottom: 8), child: Card(color: Theme.of(context).cardColor, margin: EdgeInsets.zero, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(.3))), child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5), title: Text(l['title'] ?? '', textDirection: TextDirection.rtl), onTap: () => _showLetter(Map<String, dynamic>.from(l))))),
      ])),
    ]),
  );

  void _showLetter(Map<String, dynamic> l) {
    final isEditing = int.tryParse(l['db_id']?.toString() ?? '') != null &&
        int.tryParse(l['db_id']?.toString() ?? '')! > 0;
    final receiver = TextEditingController(text: l['receiver']?.toString());
    final subject = TextEditingController(text: l['subject']?.toString());
    final body = TextEditingController(text: l['body']?.toString());
    final closing = TextEditingController(text: l['closing']?.toString());
    showModalBottomSheet(context: context, isScrollControlled: true, enableDrag: true, backgroundColor: Theme.of(context).scaffoldBackgroundColor, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (context) => DraggableScrollableSheet(initialChildSize: .78, minChildSize: .55, maxChildSize: .96, expand: false, builder: (_, controller) => SingleChildScrollView(controller: controller, padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Container(width: 42, height: 5, decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(8)))), const SizedBox(height: 18),
      Text(l['title'] ?? '', textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), const SizedBox(height: 20),
      _formField(receiver, 'گیرنده', 2), const SizedBox(height: 14), _formField(subject, 'موضوع', 1), const SizedBox(height: 14), _formField(body, 'متن نامه', 9), const SizedBox(height: 14), _formField(closing, 'عبارت پایانی', 3), const SizedBox(height: 22),
      Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () { l['receiver'] = receiver.text; l['subject'] = subject.text; l['body'] = body.text; l['closing'] = closing.text; _print(l); }, icon: const Icon(Icons.print), label: const Text('چاپ / PDF')),
        OutlinedButton.icon(onPressed: () => Clipboard.setData(ClipboardData(text: '${receiver.text}\n\n${subject.text}\n\n${body.text}\n\n${closing.text}')), icon: const Icon(Icons.copy), label: const Text('کپی')),
        ElevatedButton.icon(onPressed: () async { l['receiver'] = receiver.text; l['subject'] = subject.text; l['body'] = body.text; l['closing'] = closing.text; if (await _saveLetter(l, isEditing: isEditing) && context.mounted) Navigator.pop(context); }, icon: const Icon(Icons.save), label: Text(isEditing ? 'ذخیره تغییرات' : 'ذخیره در بایگانی')),
      ]),
    ]))));
  }

  Widget _formField(TextEditingController controller, String label, int lines) => TextField(controller: controller, maxLines: lines, textDirection: TextDirection.rtl, textAlign: TextAlign.right, decoration: InputDecoration(labelText: label, alignLabelWithHint: true, filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))));
}
