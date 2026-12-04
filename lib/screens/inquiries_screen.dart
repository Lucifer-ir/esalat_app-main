import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';

class InquiriesScreen extends StatefulWidget {
 const InquiriesScreen({super.key});
 @override State<InquiriesScreen> createState()=>_InquiriesScreenState();
}
class _InquiriesScreenState extends State<InquiriesScreen>{
 static const api='https://esalatcar.ir/api.php',teal=Color(0xFF126B66),ink=Color(0xFF17263C);
 final Map<String,TextEditingController> fields={};
 final labels={'plate_number':'شماره پلاک خودرو','national_code':'کد ملی','license_number':'شماره گواهینامه','vehicle':'مدل خودرو','model_year':'سال ساخت','current_km':'کارکرد فعلی','card_number':'شماره کارت بانکی','iban':'شماره شبا','sayad_id':'شناسه صیادی','birth_date':'تاریخ تولد','mobile':'شماره موبایل'};
 List<Map<String,dynamic>> services=[],archive=[]; String category='خودرویی'; int balance=0; bool loading=true,busy=false,providerMock=true; String plateLetter='الف'; Map<String,dynamic>? selected,result; String? error;
 @override void initState(){super.initState();load();}
 @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
 String money(int n)=>n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');
 Future<void> load()async{setState(()=>loading=true);try{final r=await Future.wait([authService.authenticatedGet('$api?action=get_inquiry_catalog'),authService.authenticatedGet('$api?action=get_wallet'),authService.authenticatedGet('$api?action=get_inquiry_archive')]);final a=jsonDecode(r[0].body),w=jsonDecode(r[1].body),h=jsonDecode(r[2].body);if(a['success']==true){services=List<Map<String,dynamic>>.from(a['services']);providerMock=a['provider_mode']=='mock';}if(w['success']==true)balance=int.tryParse('${w['balance']}')??0;if(h['success']==true)archive=List<Map<String,dynamic>>.from(h['data']);error=null;}catch(_){error='دریافت اطلاعات از سرور انجام نشد.';}if(mounted)setState(()=>loading=false);}
 List<Map<String,dynamic>> get visible=>services.where((e)=>e['category']==category).toList();
 void openService(Map<String,dynamic> s)async{if((s['url']??'').toString().isNotEmpty){final u=Uri.parse(s['url']);if(await canLaunchUrl(u))await launchUrl(u,mode:LaunchMode.externalApplication);return;}for(final f in List<String>.from(s['fields']??[])){fields.putIfAbsent(f,()=>TextEditingController());}setState(() { selected=s; result=null; });}
 void toast(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s,style:const TextStyle(fontFamily:'Peyda')),behavior:SnackBarBehavior.floating));
 Future<void> runInquiry()async{if(selected==null||busy)return;final keys=List<String>.from(selected!['fields']??[]);final input={for(final k in keys)k:fields[k]!.text.trim()};if(keys.contains('plate_number')){final left=fields['plate_left']?.text.trim()??'';final mid=fields['plate_mid']?.text.trim()??'';final iran=fields['plate_iran']?.text.trim()??'';if(left.length!=2||mid.length!=3||iran.length!=2){toast('شماره پلاک را کامل و صحیح وارد کنید');return;}input['plate_number']='$left-$plateLetter-$mid-$iran';}if(input.values.any((v)=>v.isEmpty)){toast('همه فیلدها را تکمیل کنید');return;}setState(()=>busy=true);try{final r=await authService.authenticatedPostJson('$api?action=run_inquiry',body:{'service_id':selected!['id'],'input':input,'request_key':'inq-${DateTime.now().microsecondsSinceEpoch}',});final d=jsonDecode(r.body);if(d['success']==true){setState(()=>result=Map<String,dynamic>.from(d));await load();}else{toast(d['message']??'استعلام ناموفق بود');if(d['refunded']==true)await load();}}catch(_){toast('خطا در ارتباط با سرور');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context){final dark=Theme.of(context).brightness==Brightness.dark;return Scaffold(backgroundColor:dark?const Color(0xFF0D1726):const Color(0xFFF4F7FA),appBar:AppBar(backgroundColor:dark?const Color(0xFF111E30):Colors.white,foregroundColor:dark?Colors.white:ink,elevation:0,title:const Text('استعلامات رسمی',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800)),actions:[IconButton(onPressed:showArchive,icon:const Icon(Icons.history_rounded)),IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),body:loading?const Center(child:CircularProgressIndicator(color:teal)):error!=null?Center(child:Text(error!,style:const TextStyle(fontFamily:'Peyda'))):selected==null?catalog(dark):formView(dark));}
 Widget catalog(bool dark) {
  final bg = dark ? const Color(0xFF0D1726) : const Color(0xFFF3F6FA);
  final card = dark ? const Color(0xFF17263A) : Colors.white;
  final groups = <String, IconData>{
    'خودرویی': Icons.directions_car_filled_rounded,
    'بانکی': Icons.account_balance_rounded,
    'هویتی': Icons.verified_user_rounded,
    'رایگان': Icons.volunteer_activism_rounded,
  };
  final cards = visible.map<Widget>((s) {
    final price = int.tryParse('${s['price']}') ?? 0;
    final icon = category == 'خودرویی'
        ? Icons.directions_car_filled_rounded
        : category == 'بانکی'
            ? Icons.credit_card_rounded
            : category == 'هویتی'
                ? Icons.fingerprint_rounded
                : Icons.build_circle_outlined;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: () => openService(s),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE7ECF2)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: teal.withOpacity(.10),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, color: teal, size: 23),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['title'] ?? '', style: TextStyle(
                        fontFamily: 'Peyda', fontWeight: FontWeight.w800,
                        fontSize: 13, color: dark ? Colors.white : ink,
                      )),
                      const SizedBox(height: 5),
                      Text(price == 0 ? 'بدون هزینه' : '${money(price)} تومان',
                        style: const TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 11, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: dark ? Colors.white54 : const Color(0xFF8794A5), size: 25),
              ],
            ),
          ),
        ),
      ),
    );
  }).toList();

  return RefreshIndicator(
    onRefresh: load,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xFF102C49), Color(0xFF126B66), Color(0xFF16877D)],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [BoxShadow(color: teal.withOpacity(.18), blurRadius: 22, offset: const Offset(0, 9))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(width: 43, height: 43,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(.13), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.manage_search_rounded, color: Colors.white, size: 25)),
                const Spacer(),
                Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(.13), borderRadius: BorderRadius.circular(30)),
                  child: const Text('خدمات آنلاین', style: TextStyle(fontFamily: 'Peyda', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 17),
              const Text('استعلامات و خدمات هوشمند',
                style: TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              const Text('خدمات خودرویی، بانکی و هویتی؛ سریع و یکپارچه',
                style: TextStyle(color: Colors.white70, fontFamily: 'Peyda', fontSize: 11, height: 1.8)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: Colors.white.withOpacity(.12), borderRadius: BorderRadius.circular(15)),
                child: Row(children: [
                  const Icon(Icons.account_balance_wallet_rounded, color: Colors.white70, size: 20),
                  const SizedBox(width: 9),
                  const Text('موجودی کیف پول', style: TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 12)),
                  const Spacer(),
                  Text('${money(balance)} تومان', style: const TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w900)),
                ]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(children: [
          Text('دسته‌بندی خدمات', style: TextStyle(fontFamily: 'Peyda', fontSize: 15, fontWeight: FontWeight.w900, color: dark ? Colors.white : ink)),
          const Spacer(),
          Text('${visible.length} خدمت', style: const TextStyle(fontFamily: 'Peyda', fontSize: 11, color: teal)),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: groups.entries.map((entry) {
              final active = category == entry.key;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  avatar: Icon(entry.value, size: 17, color: active ? Colors.white : teal),
                  label: Text(entry.key, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w700, color: active ? Colors.white : (dark ? Colors.white : ink))),
                  selected: active, showCheckmark: false,
                  selectedColor: teal,
                  backgroundColor: card,
                  side: BorderSide(color: active ? teal : (dark ? Colors.white12 : const Color(0xFFE4EAF0))),
                  onSelected: (_) => setState(() => category = entry.key),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (cards.isEmpty)
          Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
            child: const Center(child: Text('در این دسته خدمتی ثبت نشده است', style: TextStyle(fontFamily: 'Peyda'))))
        else ...cards,
      ],
    ),
  );
 }

 Widget plateNumberField(bool dark) {
  InputDecoration dec(String label) => InputDecoration(
    labelText: label, counterText: '', isDense: true,
    labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 10),
    filled: true, fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 7, vertical: 13),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
  );
  return Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFFDFDFD),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFD8DEE5), width: 1.2),
      boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Row(
      textDirection: TextDirection.ltr,
      children: [
        Expanded(flex: 2, child: TextField(
          controller: fields.putIfAbsent('plate_left', () => TextEditingController()),
          keyboardType: TextInputType.number, maxLength: 2, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF17263C)),
          decoration: dec('دو رقم'),
        )),
        const SizedBox(width: 5),
        Expanded(flex: 2, child: DropdownButtonFormField<String>(
          value: plateLetter, isExpanded: true,
          decoration: dec('حرف'),
          style: const TextStyle(fontFamily: 'Peyda', color: Color(0xFF17263C), fontWeight: FontWeight.w900, fontSize: 16),
          items: const ['الف','ب','پ','ت','ث','ج','د','ر','ز','س','ش','ص','ط','ع','ف','ق','ک','گ','ل','م','ن','و','ه','ی','ژ']
              .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
          onChanged: (v) => setState(() => plateLetter = v ?? 'الف'),
        )),
        const SizedBox(width: 5),
        Expanded(flex: 3, child: TextField(
          controller: fields.putIfAbsent('plate_mid', () => TextEditingController()),
          keyboardType: TextInputType.number, maxLength: 3, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF17263C)),
          decoration: dec('سه رقم'),
        )),
        const SizedBox(width: 5),
        Container(
          width: 43, height: 62,
          decoration: BoxDecoration(color: const Color(0xFF174A8B), borderRadius: BorderRadius.circular(8)),
          child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('IR', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
            Text('ایران', style: TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 9, fontWeight: FontWeight.w800)),
            Text('ایران', style: TextStyle(color: Colors.white70, fontFamily: 'Peyda', fontSize: 7)),
          ]),
        ),
        const SizedBox(width: 5),
        SizedBox(width: 42, child: TextField(
          controller: fields.putIfAbsent('plate_iran', () => TextEditingController()),
          keyboardType: TextInputType.number, maxLength: 2, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF17263C)),
          decoration: dec('ایران'),
        )),
      ],
    ),
  );
 }

 Widget formView(bool dark) {
  final s = selected!;
  final fs = List<String>.from(s['fields'] ?? []);
  final plate = fs.contains('plate_number');
  final otherFields = fs.where((f) => f != 'plate_number').toList();
  final bgCard = dark ? const Color(0xFF17263A) : Colors.white;
  final formFields = <Widget>[];
  if (plate) {
    formFields.add(const Text('شماره پلاک خودرو', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 12)));
    formFields.add(const SizedBox(height: 10));
    formFields.add(plateNumberField(dark));
  }
  for (final f in otherFields) {
    formFields.add(Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextField(
        controller: fields.putIfAbsent(f, () => TextEditingController()),
        keyboardType: ['national_code','mobile','card_number','iban','sayad_id','license_number','current_km','birth_date'].contains(f) ? TextInputType.number : TextInputType.text,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(
          labelText: labels[f] ?? f,
          labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
          prefixIcon: Icon(f == 'national_code' ? Icons.badge_outlined : f == 'mobile' ? Icons.phone_iphone_rounded : Icons.edit_note_rounded, color: teal),
          filled: true, fillColor: dark ? const Color(0xFF0F1D2D) : const Color(0xFFF6F8FB),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        ),
      ),
    ));
  }
  return ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
    children: [
      Align(alignment: Alignment.centerRight, child: TextButton.icon(
        onPressed: () => setState(() { selected = null; result = null; }),
        icon: const Icon(Icons.chevron_right_rounded),
        label: const Text('بازگشت به خدمات', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
      )),
      Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(color: bgCard, borderRadius: BorderRadius.circular(23),
          border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE7ECF2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 45, height: 45, decoration: BoxDecoration(color: teal.withOpacity(.11), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.fact_check_rounded, color: teal, size: 24)),
            const SizedBox(width: 11),
            Expanded(child: Text(s['title'] ?? '', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, fontSize: 16, color: dark ? Colors.white : ink))),
          ]),
          const SizedBox(height: 17),
          Text('اطلاعات موردنیاز را وارد کنید', style: TextStyle(fontFamily: 'Peyda', color: dark ? Colors.white70 : const Color(0xFF66758A), fontSize: 11)),
          const SizedBox(height: 14),
          ...formFields,
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: teal.withOpacity(.08), borderRadius: BorderRadius.circular(15)),
            child: Row(children: [
              const Icon(Icons.payments_outlined, color: teal),
              const SizedBox(width: 8),
              const Text('هزینه خدمت', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 12)),
              const Spacer(),
              Text('${money(int.tryParse('${s['price']}') ?? 0)} تومان', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, color: teal)),
            ]),
          ),
          if (providerMock) ...[
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(13)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF9A5A00), size: 19),
                SizedBox(width: 8),
                Expanded(child: Text('اتصال به سرویس‌دهنده رسمی هنوز روی سرور فعال نشده است؛ برای جلوگیری از نمایش نتیجه غیرواقعی، ثبت و پرداخت این استعلام فعلاً غیرفعال است.', style: TextStyle(fontFamily: 'Peyda', color: Color(0xFF754600), fontSize: 10, height: 1.8))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 52, width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: teal, foregroundColor: Colors.white, disabledBackgroundColor: teal.withOpacity(.35), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              onPressed: busy || providerMock ? null : runInquiry,
              child: busy
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(providerMock ? 'در انتظار فعال‌سازی سرویس' : 'پرداخت و دریافت نتیجه', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
      ),
      if (result != null)
        Container(
          margin: const EdgeInsets.only(top: 15), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: bgCard, borderRadius: BorderRadius.circular(17)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('نتیجه استعلام', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900)),
            ...(Map<String,dynamic>.from(result!['result'] ?? {}).entries.map((e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text('${e.key}: ${e.value}', style: const TextStyle(fontFamily: 'Peyda', fontSize: 12)),
            ))),
          ]),
        ),
    ],
  );
 }

 void showArchive(){showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx)=>DraggableScrollableSheet(initialChildSize:.75,builder:(ctx,sc)=>Container(decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),child:Column(children:[const Padding(padding:EdgeInsets.all(18),child:Text('بایگانی استعلام‌ها',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w900,fontSize:17))),Expanded(child:ListView.builder(controller:sc,itemCount:archive.length,itemBuilder:(c,i){final a=archive[i];final ok=a['status']=='success'||a['status']=='empty';return ListTile(leading:Icon(ok?Icons.check_circle:Icons.error_outline,color:ok?Colors.green:Colors.red),title:Text(a['service_title']??'',style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),subtitle:Text('${a['created_at']??''} • ${a['status']??''}',style:const TextStyle(fontFamily:'Peyda',fontSize:11)),trailing:Text('${money(int.tryParse('${a['amount']}')??0)} تومان',style:const TextStyle(fontFamily:'Peyda',fontSize:10)));}))]))));}
}
