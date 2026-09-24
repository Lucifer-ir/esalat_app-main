import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signature/signature.dart';
import 'archive_screen.dart';

class ColorInspectionScreen extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final int? serverId;
  final bool viewOnly;
  const ColorInspectionScreen({super.key, this.initialData, this.serverId, this.viewOnly = false});

  @override
  State<ColorInspectionScreen> createState() => _ColorInspectionScreenState();
}

class _ColorInspectionScreenState extends State<ColorInspectionScreen> {
  static const _apiUrl = 'https://esalatcar.ir/api.php';
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, SignatureController> _signatures = {};
  final Map<String, String> _colors = {};
  final List<String> _parts = const ['شاسی و سینی','سقف خودرو','کاپوت جلو','صندوق عقب','گلگیر جلو سمت راننده','گلگیر جلو سمت شاگرد','درب جلو سمت راننده','درب جلو سمت شاگرد','درب عقب سمت راننده','درب عقب سمت شاگرد','گلگیر عقب سمت راننده','گلگیر عقب سمت شاگرد'];
  final List<String> _statuses = const ['سالم','رنگ‌شده','تعویض‌شده','بررسی نشد'];
  bool _saving = false;
  int? _serverId;

  @override
  void initState() {
    super.initState();
    _serverId = widget.serverId;
    for (final id in ['expertName','tarikh','visitTime','kilometer','name','phone','vehicleType','model','pelak','shasi','motorNumber','notes','inspection','contactInfo']) {
      _fields[id] = TextEditingController(text: widget.initialData?[id]?.toString() ?? '');
    }
    _signatures['customer'] = SignatureController(penStrokeWidth: 2, penColor: const Color(0xff1a237e));
    _signatures['expert'] = SignatureController(penStrokeWidth: 2, penColor: const Color(0xff1a237e));
    final colors = Map<String, dynamic>.from(widget.initialData?['colors'] as Map? ?? {});
    for (final part in _parts) { _colors[part] = colors[part]?.toString() ?? 'بررسی نشد'; }
  }

  @override
  void dispose() {
    for (final field in _fields.values) { field.dispose(); }
    for (final signature in _signatures.values) { signature.dispose(); }
    super.dispose();
  }

  Future<Uint8List?> _signaturePng(SignatureController controller) async {
    if (controller.isEmpty) return null;
    return controller.toPngBytes();
  }

  Map<String, dynamic> _data() => {
    for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
    'colors': _colors,
    'signatures': Map<String, dynamic>.from(widget.initialData?['signatures'] as Map? ?? {}),
    'id': _serverId ?? 0,
  };

  Future<void> _save() async {
    if (widget.viewOnly || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final record = _data();
      for (final entry in _signatures.entries) {
        final png = await _signaturePng(entry.value);
        if (png != null) (record['signatures'] as Map<String, dynamic>)[entry.key] = 'data:image/png;base64,${base64Encode(png)}';
      }
      if ((record['signatures'] as Map).length < 2) throw Exception('امضای مشتری و کارشناس هر دو لازم است.');
      final prefs = await SharedPreferences.getInstance();
      final sid = prefs.getString('PHPSESSID');
      final response = await http.post(Uri.parse('$_apiUrl?action=save_color_inspection'), headers: {'Content-Type':'application/json', if (sid != null) 'Cookie':'PHPSESSID=$sid'}, body: jsonEncode(record));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || result['success'] != true) throw Exception(result['message'] ?? 'ارسال گزارش انجام نشد');
      _serverId = int.tryParse(result['report_id'].toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('گزارش تشخیص رنگ در سرور ثبت شد.')));
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ArchiveScreen()));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _pdf() async {
    final fontData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    final font = pw.Font.ttf(fontData);
    final record = Map<String, dynamic>.from(widget.viewOnly ? (widget.initialData ?? _data()) : _data());
    final signatureData = Map<String, dynamic>.from(record['signatures'] as Map? ?? {});
    for (final entry in _signatures.entries) {
      final png = await _signaturePng(entry.value);
      if (png != null) signatureData[entry.key] = 'data:image/png;base64,${base64Encode(png)}';
    }
    final colors = Map<String, dynamic>.from(record['colors'] as Map? ?? _colors);
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font));
    doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(16), build: (_) => [
      pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 2), borderRadius: pw.BorderRadius.circular(6)),
        padding: const pw.EdgeInsets.all(18),
        child: pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('بسمه تعالی', style: pw.TextStyle(font: font), textAlign: pw.TextAlign.center),
        pw.Text('گزارش کارشناسی رنگ خودرو', style: pw.TextStyle(font: font, fontSize: 17), textAlign: pw.TextAlign.center),
        for (final group in [
          ['expertName','کارشناس'], ['tarikh','تاریخ مراجعه'], ['visitTime','ساعت بازدید'], ['kilometer','کیلومتر'], ['name','مراجعه کننده'], ['phone','تلفن'], ['vehicleType','نوع وسیله'], ['model','مدل'], ['pelak','پلاک'], ['shasi','شماره شاسی'], ['motorNumber','شماره موتور'], ['notes','توضیحات رنگ'], ['inspection','بازدید فنی'], ['contactInfo','نشانی و تلفن کارشناسی']
        ]) pw.Text('${group[1]}: ${record[group[0]] ?? ''}', style: pw.TextStyle(font: font)),
        pw.SizedBox(height: 12),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey), children: [
          pw.TableRow(children: [pw.Text('قطعه',style: pw.TextStyle(font:font)),pw.Text('وضعیت',style: pw.TextStyle(font:font))]),
          for (final part in _parts) pw.TableRow(children: [pw.Text(part,style: pw.TextStyle(font:font)),pw.Text(colors[part]?.toString() ?? '',style: pw.TextStyle(font:font))]),
        ]),
        pw.SizedBox(height: 20),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
          for (final entry in [('customer','امضای مشتری'),('expert','مهر و امضای کارشناس')])
            pw.Column(children:[pw.Text(entry.$2,style:pw.TextStyle(font:font)),if((signatureData[entry.$1] ?? '').toString().isNotEmpty) pw.Image(pw.MemoryImage(base64Decode(signatureData[entry.$1].toString().replaceFirst(RegExp(r'^data:image/[^;]+;base64,'),''))),width:100,height:50) else pw.SizedBox(height:50)]),
        ]),
      ])),
      ),
    ]));
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  Widget _card(String title, List<Widget> children) => Card(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xff1e293b) : Colors.white, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: TextStyle(fontFamily:'Peyda',fontSize:16,fontWeight:FontWeight.bold,color:Theme.of(context).colorScheme.primary)),const SizedBox(height:10),...children])));

  Widget _field(String id, String label, {bool required = false, int lines = 1, TextInputType keyboard = TextInputType.text}) => Padding(padding: const EdgeInsets.only(bottom: 9), child: TextFormField(controller: _fields[id], readOnly: widget.viewOnly, textDirection: TextDirection.rtl, maxLines: lines, keyboardType: keyboard, decoration: InputDecoration(labelText: required ? '$label *' : label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true), validator: required ? (v) => v == null || v.trim().isEmpty ? 'این فیلد الزامی است' : null : null));

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(backgroundColor: dark ? const Color(0xff0f172a) : const Color(0xfff5f7fa), appBar: AppBar(title: const Text('تشخیص رنگ خودرو'), centerTitle: true, backgroundColor: dark ? const Color(0xff1e1e1e) : Colors.white, actions: [IconButton(onPressed: _pdf, icon: const Icon(Icons.picture_as_pdf,color:Colors.red))]), body: Stack(children: [Form(key:_formKey, child: ListView(padding:const EdgeInsets.all(14), children: [
      const Text('بسمه تعالی\nکارشناس و تشخیص رنگ خودرو',textAlign:TextAlign.center,style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.bold,fontSize:20)),
      _card('مشخصات بازدید و خودرو',[_field('expertName','نام کارشناس',required:true),_field('tarikh','تاریخ مراجعه'),_field('visitTime','ساعت بازدید'),_field('kilometer','کیلومتر',keyboard:TextInputType.number),_field('name','مراجعه کننده / مشتری',required:true),_field('phone','تلفن همراه',keyboard:TextInputType.phone),_field('vehicleType','نوع وسیله نقلیه'),_field('model','مدل ماشین'),_field('pelak','شماره پلاک'),_field('shasi','شماره شاسی'),_field('motorNumber','شماره موتور')]),
      _card('نتایج بررسی رنگ',[_cardParts()]),
      _card('توضیحات کارشناسی',[_field('notes','توضیحات رنگ',lines:4),_field('inspection','بازدید فنی خودرو',lines:4),_field('contactInfo','آدرس و شماره تلفن کارشناسی',lines:2)]),
      _card('امضاها',[_signatureBox('customer','امضای مشتری'),_signatureBox('expert','مهر و امضای کارشناس')]),const SizedBox(height:84),
    ])), if (_saving) const Positioned.fill(child:ColoredBox(color:Color(0x33000000),child:Center(child:CircularProgressIndicator()))), if (!widget.viewOnly) Positioned(bottom:16,left:16,right:16,child:SizedBox(height:50,child:ElevatedButton.icon(onPressed:_saving?null:_save,icon:const Icon(Icons.save,color:Colors.white),label:const Text('ثبت در سرور و بازگشت به بایگانی',style:TextStyle(fontFamily:'Peyda',color:Colors.white,fontWeight:FontWeight.bold)),style:ElevatedButton.styleFrom(backgroundColor:Theme.of(context).colorScheme.primary,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))))))]));
  }

  Widget _cardParts() => Column(children: [for (final part in _parts) Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[Expanded(child:Text(part)),DropdownButton<String>(value:_colors[part],items:_statuses.map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:widget.viewOnly?null:(v){if(v!=null)setState(()=>_colors[part]=v);})]))]);
  Widget _signatureBox(String key, String label) {
    final saved = (widget.initialData?['signatures'] as Map?)?[key]?.toString() ?? '';
    return Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(label),const SizedBox(height:5),if(!widget.viewOnly)Container(height:120,decoration:BoxDecoration(color:Colors.white,border:Border.all(color:Colors.blueGrey),borderRadius:BorderRadius.circular(8)),child:Signature(controller:_signatures[key]!,backgroundColor:Colors.white)),if(widget.viewOnly && saved.isNotEmpty) Container(height:90,alignment:Alignment.centerRight,padding:const EdgeInsets.all(8),color:Colors.white,child:Image.memory(base64Decode(saved.replaceFirst(RegExp(r'^data:image/[^;]+;base64,'),'')),height:72,fit:BoxFit.contain)),if(!widget.viewOnly)TextButton(onPressed:_signatures[key]!.clear,child:const Text('پاک‌کردن امضا'))]));
  }
}
