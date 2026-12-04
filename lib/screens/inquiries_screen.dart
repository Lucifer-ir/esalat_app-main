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
 List<Map<String,dynamic>> services=[],archive=[]; String category='خودرویی',scenario='success'; int balance=0; bool loading=true,busy=false; Map<String,dynamic>? selected,result; String? error;
 @override void initState(){super.initState();load();}
 @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
 String money(int n)=>n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');
 Future<void> load()async{setState(()=>loading=true);try{final r=await Future.wait([authService.authenticatedGet('$api?action=get_inquiry_catalog'),authService.authenticatedGet('$api?action=get_wallet'),authService.authenticatedGet('$api?action=get_inquiry_archive')]);final a=jsonDecode(r[0].body),w=jsonDecode(r[1].body),h=jsonDecode(r[2].body);if(a['success']==true)services=List<Map<String,dynamic>>.from(a['services']);if(w['success']==true)balance=int.tryParse('${w['balance']}')??0;if(h['success']==true)archive=List<Map<String,dynamic>>.from(h['data']);error=null;}catch(_){error='دریافت اطلاعات از سرور انجام نشد.';}if(mounted)setState(()=>loading=false);}
 List<Map<String,dynamic>> get visible=>services.where((e)=>e['category']==category).toList();
 void openService(Map<String,dynamic> s)async{if((s['url']??'').toString().isNotEmpty){final u=Uri.parse(s['url']);if(await canLaunchUrl(u))await launchUrl(u,mode:LaunchMode.externalApplication);return;}for(final f in List<String>.from(s['fields']??[])){fields.putIfAbsent(f,()=>TextEditingController());}setState(() { selected=s; result=null; });}
 void toast(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s,style:const TextStyle(fontFamily:'Peyda')),behavior:SnackBarBehavior.floating));
 Future<void> runInquiry()async{if(selected==null||busy)return;final keys=List<String>.from(selected!['fields']??[]);final input={for(final k in keys)k:fields[k]!.text.trim()};if(input.values.any((v)=>v.isEmpty)){toast('همه فیلدها را تکمیل کنید');return;}setState(()=>busy=true);try{final r=await authService.authenticatedPostJson('$api?action=run_inquiry',body:{'service_id':selected!['id'],'input':input,'request_key':'inq-${DateTime.now().microsecondsSinceEpoch}','test_scenario':scenario});final d=jsonDecode(r.body);if(d['success']==true){setState(()=>result=Map<String,dynamic>.from(d));await load();}else{toast(d['message']??'استعلام ناموفق بود');if(d['refunded']==true)await load();}}catch(_){toast('خطا در ارتباط با سرور');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context){final dark=Theme.of(context).brightness==Brightness.dark;return Scaffold(backgroundColor:dark?const Color(0xFF0D1726):const Color(0xFFF4F7FA),appBar:AppBar(backgroundColor:dark?const Color(0xFF111E30):Colors.white,foregroundColor:dark?Colors.white:ink,elevation:0,title:const Text('استعلامات رسمی',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800)),actions:[IconButton(onPressed:showArchive,icon:const Icon(Icons.history_rounded)),IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),body:loading?const Center(child:CircularProgressIndicator(color:teal)):error!=null?Center(child:Text(error!,style:const TextStyle(fontFamily:'Peyda'))):selected==null?catalog(dark):formView(dark));}
 Widget catalog(bool dark) {
  final categories = <String>['خودرویی', 'بانکی', 'هویتی', 'رایگان'];

  final categoryChips = categories.map<Widget>((c) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(
          c,
          style: TextStyle(
            fontFamily: 'Peyda',
            color: category == c
                ? Colors.white
                : (dark ? Colors.white : ink),
          ),
        ),
        selected: category == c,
        selectedColor: teal,
        onSelected: (_) => setState(() => category = c),
      ),
    );
  }).toList();

  final serviceCards = visible.map<Widget>((s) {
    final price = int.tryParse('${s['price']}') ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF18283B) : Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: dark ? Colors.white10 : const Color(0xFFE7ECF2),
        ),
      ),
      child: ListTile(
        onTap: () => openService(s),
        leading: const CircleAvatar(
          backgroundColor: Color(0x14126B66),
          child: Icon(Icons.fact_check_outlined, color: teal),
        ),
        title: Text(
          s['title'] ?? '',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w800,
            color: dark ? Colors.white : ink,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          price == 0 ? 'رایگان' : '${money(price)} تومان',
          style: const TextStyle(
            fontFamily: 'Peyda',
            color: teal,
            fontSize: 11,
          ),
        ),
        trailing: const Icon(Icons.chevron_left),
      ),
    );
  }).toList();

  return RefreshIndicator(
    onRefresh: load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF153451), Color(0xFF14746D)],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'خدمات استعلام و بررسی',
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'Peyda',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'خدمات خودرویی، بانکی و هویتی در یک مسیر',
                style: TextStyle(
                  color: Colors.white70,
                  fontFamily: 'Peyda',
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.account_balance_wallet,
                      color: Colors.white70),
                  const SizedBox(width: 8),
                  const Text(
                    'موجودی کیف پول',
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'Peyda',
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${money(balance)} تومان',
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: categoryChips),
        ),
        const SizedBox(height: 14),
        ...serviceCards,
        const SizedBox(height: 10),
        const Text(
          'نسخه فعلی از پاسخ‌گوی آزمایشی استفاده می‌کند؛ نتیجه‌ها ساختگی‌اند و اعتبار رسمی ندارند.',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 11,
            color: Colors.orange,
            height: 1.8,
          ),
        ),
      ],
    ),
  );
 }

 Widget formView(bool dark){final s=selected!;final fs=List<String>.from(s['fields']??[]);return ListView(padding:const EdgeInsets.all(18),children:[TextButton.icon(onPressed:()=>setState(()=>selected=null),icon:const Icon(Icons.arrow_forward),label:const Text('بازگشت',style:TextStyle(fontFamily:'Peyda'))),Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:dark?const Color(0xFF18283B):Colors.white,borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(s['title']??'',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w900,fontSize:18,color:dark?Colors.white:ink)),const SizedBox(height:8),const Text('اطلاعات را وارد کنید؛ هزینه بر اساس قیمت ثبت‌شده در سرور محاسبه می‌شود.',style:TextStyle(fontFamily:'Peyda',fontSize:12,height:1.8)),const SizedBox(height:16),...fs.map((f)=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:fields[f],keyboardType:['national_code','mobile','card_number','iban','sayad_id','license_number','current_km'].contains(f)?TextInputType.number:TextInputType.text,textDirection:TextDirection.ltr,decoration:InputDecoration(labelText:labels[f]??f,labelStyle:const TextStyle(fontFamily:'Peyda'),filled:true,fillColor:dark?const Color(0xFF101D2D):const Color(0xFFF7F9FC),border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none))))),Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0x14126B66),borderRadius:BorderRadius.circular(12)),child:Row(children:[const Text('هزینه خدمت',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),const Spacer(),Text('${money(int.tryParse('${s['price']}')??0)} تومان',style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w900,color:teal))])),const SizedBox(height:12),DropdownButtonFormField<String>(value:scenario,decoration:const InputDecoration(labelText:'سناریوی تست',border:OutlineInputBorder()),items:const [DropdownMenuItem(value:'success',child:Text('پاسخ موفق')),DropdownMenuItem(value:'provider_empty',child:Text('بدون نتیجه')),DropdownMenuItem(value:'provider_error',child:Text('خطای سرویس‌دهنده')),DropdownMenuItem(value:'timeout',child:Text('پایان مهلت پاسخ'))],onChanged:(v)=>setState(()=>scenario=v??'success')),const SizedBox(height:16),SizedBox(height:50,width:double.infinity,child:ElevatedButton(style:ElevatedButton.styleFrom(backgroundColor:teal,foregroundColor:Colors.white),onPressed:busy?null:runInquiry,child:busy?const CircularProgressIndicator(color:Colors.white):const Text('پرداخت از کیف پول و دریافت نتیجه',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800))))])),if(result!=null)Container(margin:const EdgeInsets.only(top:16),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:dark?const Color(0xFF18283B):Colors.white,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('نتیجه آزمایشی',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w900)),const Text('داده‌های زیر ساختگی هستند.',style:TextStyle(fontFamily:'Peyda',color:Colors.orange,fontSize:11)),...(Map<String,dynamic>.from(result!['result']??{})).entries.map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Text('${e.key}: ${e.value}',style:const TextStyle(fontFamily:'Peyda',fontSize:12)))),Text('شناسه بایگانی: ${result!['archive_id']}',style:const TextStyle(fontFamily:'Peyda',color:teal))]))]);}
 void showArchive(){showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx)=>DraggableScrollableSheet(initialChildSize:.75,builder:(ctx,sc)=>Container(decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),child:Column(children:[const Padding(padding:EdgeInsets.all(18),child:Text('بایگانی استعلام‌ها',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w900,fontSize:17))),Expanded(child:ListView.builder(controller:sc,itemCount:archive.length,itemBuilder:(c,i){final a=archive[i];final ok=a['status']=='success'||a['status']=='empty';return ListTile(leading:Icon(ok?Icons.check_circle:Icons.error_outline,color:ok?Colors.green:Colors.red),title:Text(a['service_title']??'',style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),subtitle:Text('${a['created_at']??''} • ${a['status']??''}',style:const TextStyle(fontFamily:'Peyda',fontSize:11)),trailing:Text('${money(int.tryParse('${a['amount']}')??0)} تومان',style:const TextStyle(fontFamily:'Peyda',fontSize:10)));}))]))));}
}
