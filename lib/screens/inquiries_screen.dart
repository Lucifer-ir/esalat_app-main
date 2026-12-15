import 'dart:convert';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'driving_license_exam_screen.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';

class InquiriesScreen extends StatefulWidget {
 const InquiriesScreen({super.key});
 @override State<InquiriesScreen> createState()=>_InquiriesScreenState();
}
class _InquiriesScreenState extends State<InquiriesScreen>{
 static const api='https://esalatcar.ir/api.php',teal=Color(0xFF126B66),ink=Color(0xFF17263C);
 final Map<String,TextEditingController> fields={};
 final labels={'plate_number':'شماره انتظامی','national_code':'کد ملی','license_number':'شماره گواهینامه','vehicle':'مدل خودرو','model_year':'سال ساخت','vehicle_type':'نوع خودرو','current_km':'کیلومتر فعلی','next_km':'کیلومتر بعدی','replaced_parts':'قطعات تعویض‌شده','card_number':'شماره کارت بانکی','iban':'شماره شبا','sayad_id':'شناسه صیادی','birth_date':'تاریخ تولد','mobile':'شماره موبایل'};
 List<Map<String,dynamic>> services=[],archive=[]; String category='خودرویی'; int balance=0; bool loading=true,busy=false,providerMock=true; String providerMessage=''; String plateLetter='الف'; final Set<String> selectedParts={}; Map<String,dynamic>? selected,result; String? error;
 @override void initState(){super.initState();load();}
 @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
 static const Map<String, String> bankBins = {
  "207177": "توسعه صادرات",
  "502229": "پاسارگاد",
  "502806": "شهر",
  "502908": "توسعه تعاون",
  "502910": "کارآفرین",
  "502938": "دی",
  "504172": "رسالت",
  "505416": "گردشگری",
  "505785": "ایران زمین",
  "505801": "مؤسسه اعتباری کوثر",
  "589210": "سپه",
  "589463": "رفاه کارگران",
  "603769": "صادرات",
  "603770": "کشاورزی",
  "603799": "ملی",
  "606373": "مهر",
  "610433": "ملت",
  "621986": "سامان",
  "622106": "پارسیان",
  "627353": "تجارت",
  "627381": "انصار",
  "627412": "اقتصاد نوین",
  "627488": "کارآفرین",
  "627648": "توسعه صادرات",
  "627760": "پست بانک",
  "627884": "پارسیان",
  "627961": "صنعت و معدن",
  "628023": "مسکن",
  "636214": "تات",
  "639194": "پارسیان",
  "639217": "کشاورزی",
  "639346": "سینا",
  "639347": "پاسارگاد",
  "639370": "مهر اقتصاد",
  "639607": "سرمایه",
  "991975": "ملت"
};
 String _englishDigits(String value) {
  const fa='۰۱۲۳۴۵۶۷۸۹', ar='٠١٢٣٤٥٦٧٨٩';
  for(var n=0;n<10;n++){value=value.replaceAll(fa[n], '$n').replaceAll(ar[n], '$n');}
  return value;
 }
 String? _bankName(String raw) {
  final digits=_englishDigits(raw).replaceAll(RegExp(r'\D'), '');
  if(digits.length < 6) return null;
  return bankBins[digits.substring(0,6)];
 }
 String money(int n)=>n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');

 bool _isBankField(String key) => const {'card_number','iban','sayad_id','account_number','depositNumber','shaba','card'}.contains(key);

 Future<void> _copyValue(String value) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (mounted) toast('اطلاعات کپی شد');
 }

 Future<void> _pickJalaliBirthDate(String key) async {
  final controller = fields.putIfAbsent(key, () => TextEditingController());
  final parts = _englishDigits(controller.text).replaceAll('-', '/').split('/');
  final now = Jalali.now();
  var year = parts.length == 3 ? int.tryParse(parts[0]) ?? now.year - 25 : now.year - 25;
  var month = parts.length == 3 ? int.tryParse(parts[1]) ?? 1 : 1;
  var day = parts.length == 3 ? int.tryParse(parts[2]) ?? 1 : 1;
  year = year.clamp(1300, 1425).toInt();
  month = month.clamp(1, 12).toInt();
  day = day.clamp(1, Jalali(year, month, 1).monthLength).toInt();
  final years = List<int>.generate(1425 - 1300 + 1, (i) => 1425 - i);
  const monthNames = ['فروردین','اردیبهشت','خرداد','تیر','مرداد','شهریور','مهر','آبان','آذر','دی','بهمن','اسفند'];
  await showModalBottomSheet<void>(
    context: context, isScrollControlled: false, useSafeArea: true, backgroundColor: Colors.transparent,
    builder: (sheetContext) => StatefulBuilder(builder: (ctx, setSheetState) {
      final dayCount = Jalali(year, month, 1).monthLength;
      if (day > dayCount) day = dayCount;
      final dark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = dark ? const Color(0xFF17263A) : Colors.white;
      final textColor = dark ? Colors.white : ink;
      final fieldFill = dark ? const Color(0xFF0F1D2D) : const Color(0xFFF6F8FB);
      InputDecoration selectorDecoration(String label) => InputDecoration(
        labelText: label, labelStyle: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: dark ? Colors.white60 : const Color(0xFF64748B)),
        filled: true, fillColor: fieldFill, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE2E8F0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE2E8F0))),
      );
      Widget selector<T>({required String label, required T value, required List<DropdownMenuItem<T>> items, required ValueChanged<T?> onChanged}) => DropdownButtonFormField<T>(
        value: value, isExpanded: true, menuMaxHeight: 260, decoration: selectorDecoration(label), dropdownColor: surface,
        style: TextStyle(fontFamily: 'Peyda', color: textColor, fontSize: 13, fontWeight: FontWeight.w800),
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: teal), items: items, onChanged: onChanged,
      );
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: dark ? Colors.white24 : Colors.black12, borderRadius: BorderRadius.circular(8)))),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.calendar_month_rounded, color: teal, size: 20), const SizedBox(width: 8),
            const Expanded(child: Text('انتخاب تاریخ تولد', style: TextStyle(fontFamily: 'Peyda', fontSize: 14, fontWeight: FontWeight.w900))),
            TextButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('انصراف', style: TextStyle(fontFamily: 'Peyda'))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: selector<int>(label: 'روز', value: day,
              items: List.generate(dayCount, (i) => DropdownMenuItem(value: i + 1, child: Text((i + 1).toString().padLeft(2, '0')))),
              onChanged: (v) { if (v != null) setSheetState(() => day = v); })),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: selector<int>(label: 'ماه', value: month,
              items: List.generate(12, (i) => DropdownMenuItem(value: i + 1, child: Text(monthNames[i], overflow: TextOverflow.ellipsis))),
              onChanged: (v) { if (v != null) setSheetState(() {
                month = v; day = day.clamp(1, Jalali(year, month, 1).monthLength).toInt();
              }); })),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: selector<int>(label: 'سال', value: year,
              items: years.map((v) => DropdownMenuItem(value: v, child: Text(v.toString()))).toList(),
              onChanged: (v) { if (v != null) setSheetState(() {
                year = v; day = day.clamp(1, Jalali(year, month, 1).monthLength).toInt();
              }); })),
          ]),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () {
              controller.text = '${year.toString().padLeft(4, '0')}/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
              if (mounted) setState(() {});
              Navigator.pop(sheetContext);
            },
            style: FilledButton.styleFrom(backgroundColor: teal, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
            child: const Text('ثبت تاریخ', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
          )),
        ]),
      );
    }),
  );
 }
 Future<void> load()async{setState(()=>loading=true);try{final r=await Future.wait([authService.authenticatedGet('$api?action=get_inquiry_catalog'),authService.authenticatedGet('$api?action=get_wallet'),authService.authenticatedGet('$api?action=get_inquiry_archive')]);final a=jsonDecode(r[0].body),w=jsonDecode(r[1].body),h=jsonDecode(r[2].body);if(a['success']==true){services=List<Map<String,dynamic>>.from(a['services']);
  for (final service in services) {
    final serviceTitle = (service['title'] ?? '').toString();
    if (serviceTitle.contains('نوبت') && serviceTitle.contains('پلاک')) {
      service['url'] = 'https://sakha.epolice.ir';
      service['fields'] = <String>[];
    }
  }
  providerMock=a['provider_mode']!='live';providerMessage=(a['provider_message']??'').toString();}if(w['success']==true)balance=int.tryParse('${w['balance']}')??0;if(h['success']==true)archive=List<Map<String,dynamic>>.from(h['data']);error=null;}catch(_){error='دریافت اطلاعات از سرور انجام نشد.';}if(mounted)setState(()=>loading=false);}
 List<Map<String,dynamic>> get visible=>[...services.where((e)=>e['category']==category && !(category=='خودرویی' && (e['title']??'').toString().contains('جامع وضعیت خودرو'))), if(category=='خودرویی' && !services.any((e)=>(e['title']??'').toString().contains('نوبت') && (e['title']??'').toString().contains('پلاک'))) {'id':'__sakha_plate_appointment__','title':'نوبت‌دهی تعویض پلاک','price':0,'url':'https://sakha.epolice.ir','fields':<String>[],'category':'خودرویی'}, if(category=='رایگان') {'id':'__driving_license_exam__','title':'آزمون آیین نامه رانندگی','price':0,'fields':<String>[],'category':'رایگان'}];
 void openService(Map<String,dynamic> s)async{if(s['id']=='__driving_license_exam__'){await Navigator.push(context,MaterialPageRoute(fullscreenDialog:true,builder:(_)=>const DrivingLicenseExamScreen()));return;}if((s['url']??'').toString().isNotEmpty){final u=Uri.parse(s['url']);if(await canLaunchUrl(u))await launchUrl(u,mode:LaunchMode.externalApplication);return;}if(s['provider_available']==false){toast('این استعلام هنوز به سرویس‌دهنده رسمی متصل نشده است؛ پرداخت غیرفعال است.');return;}for(final f in List<String>.from(s['fields']??[])){fields.putIfAbsent(f,()=>TextEditingController());}setState(() { selected=s; providerMock=s['provider_available']!=true; result=null; selectedParts.clear(); });}
 static const Map<String, String> _serviceGuides = {
  'چک صیادی': 'استعلام چک صیادی یعنی وارد کردن شناسه ۱۶ رقمی صیاد و دیدن اطلاعات ثبت‌شده چک در سامانه صیاد بانک مرکزی. با این استعلام پیش از پذیرش چک، مشخصات برگه، نام دارنده دسته‌چک، شماره شبا و وضعیت چک‌های برگشتی را می‌بینید. فقط شناسه صیاد لازم است و کد ملی نمی‌خواهد.',
  'چک برگشتی': 'برای بررسی سابقه چک برگشتی، کد ملی شخص موردنظر را وارد کنید. در این آیتم تعداد و جزئیات مبلغی چک‌های برگشتی ثبت‌شده برای کد ملی واردشده نمایش داده می‌شود. برای این بررسی به شماره چک، شناسه صیادی یا کد رهگیری نیاز ندارید.',
  'جامع وضعیت خودرو': 'استعلام جامع وضعیت خودرو، چهار بررسی کاربردی پیش از خرید و فروش را در یک گزارش جمع می‌کند: خلافی با جزئیات، بدهی عوارض آزادراهی، بیمه شخص ثالث و وضعیت کارت و سند. با پلاک و کد ملی مالک، مبلغ بدهی‌های گزارش‌شده و اعتبار باقی‌مانده بیمه را بررسی کنید. مشخصات خودرو مانند مدل نیز در صورت وجود در پاسخ نمایش داده می‌شود.',
  'سوابق بیمه شخص ثالث': 'با سرویس استعلام بیمه شخص ثالث می‌توانید تنها با وارد کردن کد ملی مالک خودرو و شماره پلاک، اطلاعات بیمه‌نامه را بررسی کنید. نتیجه استعلام شامل اطلاعاتی مانند نام شرکت بیمه‌گر، تاریخ صدور و پایان بیمه‌نامه، کد یکتا، تعداد خسارت‌های ثبت‌شده، VIN و برخی مشخصات خودرو است.',
  'پلاک فعال': 'امکان استعلام پلاک فعال خودرو را به‌صورت آنلاین و با استفاده از کد ملی فراهم می‌کند. این سرویس به شما کمک می‌کند تا از پلاک‌های ثبت‌شده به نام خود مطلع شوید و از مشکلات قانونی مانند جریمه‌های ناخواسته جلوگیری کنید. با وارد کردن کد ملی و شماره موبایل می‌توانید به‌سرعت اطلاعات پلاک‌های فعال خود را دریافت کنید.',
  'نمره منفی گواهینامه': 'کافی است شماره گواهینامه و کد ملی خود را وارد کنید تا در چند دقیقه گزارش کامل تخلفات را دریافت کنید. با رعایت نکات ایمنی رانندگی و بررسی منظم نمره منفی، از مشکلات قانونی دور بمانید.',
  'خلافی خودرو': 'بدون نیاز به مراجعه حضوری به پلیس +۱۰ انجام می‌شود. با دریافت گزارش خلافی، مبلغ کل بدهی و ریز جرایم رانندگی شامل نوع تخلف، تاریخ و محل ثبت جریمه را مشاهده کنید. همچنین می‌توانید هر جریمه را جداگانه یا تمام خلافی خودرو را یکجا از طریق درگاه بانکی سداد پرداخت کنید.',
  'هویت ثبت احوال': 'این سرویس اطلاعات دقیقی مانند نام، نام خانوادگی، نام پدر، جنسیت، سریال شناسنامه، محل و تاریخ تولد و وضعیت حیات فرد را در اختیار قرار می‌دهد. با استفاده از این ابزار، می‌توانید برای امور بانکی، حقوقی، دولتی و حتی استعلام خودروها از صحت اطلاعات اطمینان حاصل کنید.',
  'کارت به حساب': 'چنانچه نیازمند تبدیل شماره کارت به حساب هستید و از شماره حساب بانکی خود اطلاعی ندارید، کافی است با وارد نمودن شماره کارت خود در این صفحه اقدام به استعلام و دریافت شماره حساب خود نمایید.',
  'کارت به شبا': 'با وارد کردن شماره ۱۶ رقمی کارت بانکی، شماره شبای متصل به آن را آنلاین دریافت کنید. نتیجه سرویس علاوه بر شماره شبا، نام صاحب حساب و وضعیت قابل‌استعلام حساب را نیز نمایش می‌دهد.',
  'شماره شبا': 'استعلام شماره شبا زمانی کاربرد دارد که شماره شبای یک حساب را در اختیار دارید و می‌خواهید پیش از انتقال وجه، اطلاعات مرتبط با آن را بررسی کنید. با وارد کردن شماره شبا می‌توانید اطلاعاتی مانند نام صاحب حساب، بانک مربوطه و وضعیت حساب را مشاهده کنید.',
  'کارت بانکی': 'این سرویس امکان استعلام وضعیت‌های مختلف حساب از جمله فعال یا غیرفعال بودن، مسدودی احتمالی، اطلاع از منقضی شدن کارت و اعتبارسنجی صحت کارت را فراهم می‌کند. بدون نیاز به مراجعه حضوری به شعب بانک و در کمتر از چند ثانیه، می‌توانید از وضعیت دقیق کارت بانکی خود مطلع شوید.',
 };

 String? _guideForService(Map<String, dynamic> service) {
  final title = (service['title'] ?? '').toString().trim();
  for (final entry in _serviceGuides.entries) {
    if (title.contains(entry.key)) return entry.value;
  }
  return null;
 }

 Widget _serviceGuideCard(String guide, bool dark) {
  return Container(
    margin: const EdgeInsets.only(bottom: 15),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: dark ? const Color(0xFF1B3448) : const Color(0xFFEFF8F7),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: dark ? const Color(0xFF285A58) : const Color(0xFFCDE7E3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, color: teal, size: 19),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            guide,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.justify,
            style: TextStyle(
              fontFamily: 'Peyda',
              fontSize: 11,
              height: 1.9,
              color: dark ? Colors.white70 : const Color(0xFF36545A),
            ),
          ),
        ),
      ],
    ),
  );
 }

 void toast(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s,style:const TextStyle(fontFamily:'Peyda')),behavior:SnackBarBehavior.floating));
 Future<void> runInquiry()async{
  if(selected==null||busy)return;
  final serviceId = selected!['id'].toString();
  final keys=List<String>.from(selected!['fields']??[]);
  final input={for(final k in keys)k:(k=='replaced_parts'
    ? selectedParts.toList()
    : k=='birth_date'
      ? _englishDigits(fields[k]!.text.trim()).replaceAll('/', '')
      : k=='iban'
        ? (() {
            final digits = _englishDigits(fields[k]!.text.trim())
                .toUpperCase()
                .replaceFirst(RegExp(r'^IR'), '')
                .replaceAll(RegExp(r'\D'), '');
            return digits.isEmpty ? '' : 'IR$digits';
          })()
        : fields[k]!.text.trim())};
  if(keys.contains('plate_number')){
    final left=fields['plate_left']?.text.trim()??'';
    final mid=fields['plate_mid']?.text.trim()??'';
    final iran=fields['plate_iran']?.text.trim()??'';
    if(left.length!=2||mid.length!=3||iran.length!=2){toast('شماره پلاک را کامل و صحیح وارد کنید');return;}
    input['plate_number']='$left-$plateLetter-$mid-$iran';
  }
  if(input.values.any((v)=>v is List ? v.isEmpty : v.toString().trim().isEmpty)){toast('همه فیلدها را تکمیل کنید و حداقل یک قطعه تعویض‌شده را انتخاب کنید');return;}
  if (keys.contains('iban')) {
    final ibanDigits = _englishDigits(fields['iban']!.text.trim());
    if (ibanDigits.length != 24 || !RegExp(r'^\d{24}$').hasMatch(ibanDigits)) {
      toast('شماره شبا باید شامل ۲۴ رقم پس از IR باشد');
      return;
    }
  }
  setState(()=>busy=true);
  try{
    final r=await authService.authenticatedPostJson('$api?action=run_inquiry',body:{'service_id':serviceId,'input':input,'request_key':'inq-${DateTime.now().microsecondsSinceEpoch}'});
    final d=jsonDecode(r.body);
    if(d['success']==true){
      if(serviceId=='periodic_service'){
        setState(()=>result=null);
        toast('اطلاعات سرویس دوره‌ای با موفقیت در بایگانی ثبت شد');
      }else{
        setState(()=>result=Map<String,dynamic>.from(d));
      }
      await load();
    }else{
      toast(d['message']??'استعلام ناموفق بود');
      if(d['refunded']==true)await load();
    }
  }catch(_){toast('خطا در ارتباط با سرور');}
  finally{if(mounted)setState(()=>busy=false);}
 }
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
                      if (price > 0) ...[
                        const SizedBox(height: 5),
                        Text('${money(price)} تومان',
                          style: const TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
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
                style: TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 15, fontWeight: FontWeight.w900)),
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
        if (providerMock)
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF3A2C18) : const Color(0xFFFFF7E8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: dark ? const Color(0xFF795B2B) : const Color(0xFFF2D7A6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: Color(0xFFB7791F), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    providerMessage.isEmpty
                        ? 'اتصال سرویس‌دهنده تأیید نشده است؛ استعلام‌های پولی تا برقراری اتصال غیرفعال می‌مانند.'
                        : '$providerMessage استعلام‌های پولی تا برقراری اتصال غیرفعال می‌مانند.',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 10,
                      height: 1.7,
                      color: dark ? Colors.white70 : const Color(0xFF795B2B),
                    ),
                  ),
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
  final surface = dark ? const Color(0xFF17263A) : const Color(0xFFFFFEFA);
  final border = dark ? const Color(0xFF526477) : const Color(0xFFCBD2D8);
  const textColor = Color(0xFF17263C);
  InputDecoration dec(String hint) => InputDecoration(
    hintText: hint, counterText: '', isDense: true,
    hintStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 9, color: Color(0xFF718096)),
    filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: BorderSide(color: border)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: const BorderSide(color: teal, width: 1.5)),
  );
  Widget numberField(String key, String hint, int length) => Expanded(child: TextField(
    controller: fields.putIfAbsent(key, () => TextEditingController()), keyboardType: TextInputType.number,
    maxLength: length, textAlign: TextAlign.center, textDirection: TextDirection.ltr,
    style: const TextStyle(fontFamily: 'Peyda', fontSize: 18, fontWeight: FontWeight.w900, color: textColor),
    decoration: dec(hint),
  ));
  return Container(
    margin: const EdgeInsets.only(bottom: 15), padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16),
      border: Border.all(color: dark ? Colors.white12 : const Color(0xFFE0E6EC)),
      boxShadow: dark ? const [] : [BoxShadow(color: Colors.black.withOpacity(.035), blurRadius: 10, offset: const Offset(0, 3))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.directions_car_filled_rounded, color: dark ? Colors.white70 : teal, size: 17),
        const SizedBox(width: 7),
        Text('شماره پلاک خودرو', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w900, color: dark ? Colors.white : ink)),
        const Spacer(),
        Text('پلاک ملی ایران', style: TextStyle(fontFamily: 'Peyda', fontSize: 9, color: dark ? Colors.white54 : const Color(0xFF718096))),
      ]),
      const SizedBox(height: 10),
      Container(padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: const Color(0xFFFDFDFB), borderRadius: BorderRadius.circular(11), border: Border.all(color: border, width: 1.2)),
        child: SizedBox(height: 56, child: Row(textDirection: TextDirection.ltr, children: [
          numberField('plate_left', 'دو رقم', 2), const SizedBox(width: 5),
          Expanded(flex: 2, child: DropdownButtonFormField<String>(
            value: plateLetter, isExpanded: true, menuMaxHeight: 280, decoration: dec('حرف'),
            style: const TextStyle(fontFamily: 'Peyda', color: textColor, fontWeight: FontWeight.w900, fontSize: 16),
            items: const ['الف','ب','پ','ت','ث','ج','د','ر','ز','س','ش','ص','ط','ع','ف','ق','ک','گ','ل','م','ن','و','ه','ی','ژ']
              .map((v) => DropdownMenuItem(value: v, child: Center(child: Text(v)))).toList(),
            onChanged: (v) => setState(() => plateLetter = v ?? 'الف'),
          )),
          const SizedBox(width: 5), numberField('plate_mid', 'سه رقم', 3), const SizedBox(width: 5),
          Container(width: 31, height: 56, decoration: BoxDecoration(color: const Color(0xFF174A8B), borderRadius: BorderRadius.circular(7)),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('IR', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
              SizedBox(height: 2), Text('IRAN', style: TextStyle(color: Colors.white70, fontSize: 6, fontWeight: FontWeight.w800)),
            ])),
          const SizedBox(width: 5),
          SizedBox(width: 39, child: TextField(controller: fields.putIfAbsent('plate_iran', () => TextEditingController()),
            keyboardType: TextInputType.number, maxLength: 2, textAlign: TextAlign.center, textDirection: TextDirection.ltr,
            style: const TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w900, color: textColor), decoration: dec('ایران'))),
        ]))),
      const SizedBox(height: 7),
      Text('هر بخش را مطابق کارت خودرو وارد کنید', textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Peyda', fontSize: 9, color: dark ? Colors.white54 : const Color(0xFF8290A2))),
    ]),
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
    if (f == 'replaced_parts') {
      const partOptions = ['روغن موتور','فیلتر روغن','فیلتر هوا','فیلتر اتاق','روغن گیربکس','صافی بنزین','شمع ها'];
      formFields.add(Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Card(
          color: bgCard,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE2E8F0)),
          ),
          child: ExpansionTile(
            initiallyExpanded: true,
            title: Text('قطعات تعویض‌شده (${selectedParts.length} مورد انتخاب‌شده)',
              style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, color: dark ? Colors.white : ink)),
            subtitle: const Text('امکان انتخاب چند مورد وجود دارد', style: TextStyle(fontFamily: 'Peyda', fontSize: 10)),
            children: partOptions.map((part) => CheckboxListTile(
              dense: true,
              activeColor: teal,
              value: selectedParts.contains(part),
              title: Text(part, style: const TextStyle(fontFamily: 'Peyda', fontSize: 12)),
              onChanged: (value) => setState(() {
                if (value == true) { selectedParts.add(part); } else { selectedParts.remove(part); }
              }),
            )).toList(),
          ),
        ),
      ));
      continue;
    }
    formFields.add(Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: fields.putIfAbsent(f, () => TextEditingController()),
            readOnly: f == 'birth_date',
            onTap: f == 'birth_date' ? () => _pickJalaliBirthDate(f) : null,
            keyboardType: ['national_code','mobile','card_number','iban','sayad_id','license_number','current_km','next_km'].contains(f) ? TextInputType.number : TextInputType.text,
            inputFormatters: f == 'iban'
                ? [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                    LengthLimitingTextInputFormatter(24),
                  ]
                : null,
            textDirection: TextDirection.ltr,
            onChanged: _isBankField(f) ? (_) => setState(() {}) : null,
            decoration: InputDecoration(
              labelText: labels[f] ?? f,
              labelStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
              prefixText: f == 'iban' ? 'IR ' : null,
              prefixStyle: const TextStyle(
                fontFamily: 'Peyda',
                color: teal,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
              prefixIcon: Icon(f == 'national_code' ? Icons.badge_outlined : f == 'mobile' ? Icons.phone_iphone_rounded : f == 'birth_date' ? Icons.calendar_month_rounded : Icons.edit_note_rounded, color: teal),
              suffixIcon: _isBankField(f) && (fields[f]?.text ?? '').isNotEmpty
                  ? IconButton(
                      tooltip: 'کپی',
                      onPressed: () => _copyValue(
                        f == 'iban' ? 'IR${_englishDigits(fields[f]!.text)}' : fields[f]!.text,
                      ),
                      icon: const Icon(Icons.copy_rounded, color: teal, size: 18),
                    )
                  : f == 'birth_date' ? const Icon(Icons.keyboard_arrow_down_rounded, color: teal) : null,
              filled: true, fillColor: dark ? const Color(0xFF0F1D2D) : const Color(0xFFF6F8FB),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          if (f == 'card_number' && (fields[f]?.text ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.account_balance_rounded, size: 16, color: teal),
              const SizedBox(width: 6),
              Text(
                _bankName(fields[f]!.text) == null
                  ? (_englishDigits(fields[f]!.text).replaceAll(RegExp(r'\\D'), '').length >= 6 ? 'بانک شناسایی نشد' : 'برای تشخیص بانک، ۶ رقم اول کارت را وارد کنید')
                  : 'بانک ${_bankName(fields[f]!.text)}',
                style: TextStyle(fontFamily: 'Peyda', fontSize: 10,
                  color: _bankName(fields[f]!.text) == null ? Colors.orange.shade700 : teal,
                  fontWeight: FontWeight.w700),
              ),
            ]),
          ],
        ],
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
          const SizedBox(height: 12),
          if (_guideForService(s) case final guide?)
            _serviceGuideCard(guide, dark),
          ...formFields,
          if ((int.tryParse('${s['price']}') ?? 0) > 0)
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
                  : Text(selected!['id'] == 'periodic_service' ? 'ثبت سرویس دوره‌ای' : (providerMock ? 'در انتظار فعال‌سازی سرویس' : 'پرداخت و دریافت نتیجه'), style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
      ),
      if (result != null && selected!['id'] != 'periodic_service')
        Container(
          margin: const EdgeInsets.only(top: 15), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: bgCard, borderRadius: BorderRadius.circular(17), border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE7ECF2))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.verified_rounded, color: teal, size: 21),
              const SizedBox(width: 8),
              const Expanded(child: Text('گزارش استعلام', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900))),
              IconButton(tooltip: 'خروجی PDF', onPressed: () => _exportVehiclePdf(Map<String, dynamic>.from(result!['result'] ?? {}), selected!['id'].toString(), selected!['title'].toString()), icon: const Icon(Icons.picture_as_pdf_rounded, color: teal)),
            ]),
            const SizedBox(height: 8),
            ..._vehicleResultEntries(Map<String, dynamic>.from(result!['result'] ?? {}), selected!['id'].toString(), dark),
          ]),
        ),
    ],
  );
 }


 Map<String, dynamic> _vehiclePayload(Map<String, dynamic> raw) {
  dynamic p = raw['response'] is Map ? raw['response'] : raw;
  if (p is Map && p['data'] is Map) p = p['data'];
  return p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
 }

 Map<String, dynamic> _vehicleBody(Map<String, dynamic> raw) {
  final p = _vehiclePayload(raw);
  if (p['body'] is Map) return Map<String, dynamic>.from(p['body']);
  if (p['Result'] is Map) return Map<String, dynamic>.from(p['Result']);
  return p;
 }

 List<Widget> _vehicleResultEntries(Map<String, dynamic> raw, String serviceId, bool dark) {
  final p = _vehiclePayload(raw), body = _vehicleBody(raw);
  final bg = dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA);
  final fg = dark ? Colors.white : ink;
  Widget row(String label, String value) => Container(
    margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: dark ? Colors.white60 : Colors.blueGrey))),
      const SizedBox(width: 8),
      Flexible(child: Text(value, textAlign: TextAlign.left, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w800, color: fg))),
    ]),
  );
  final structured = _structuredLookupEntries(body, dark, serviceId);
  if (structured != null) return structured;
  if (serviceId == 'vehicle_fines') {
    final list = body['warningDTOs'] is List ? (body['warningDTOs'] as List).whereType<Map>().toList() : <Map>[];
    final total = list.fold<int>(0, (v, e) => v + (int.tryParse('${e['finalPrice'] ?? 0}') ?? 0));
    return [
      Container(padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: teal.withOpacity(.10), borderRadius: BorderRadius.circular(13)),
        child: Row(children: [
          const Icon(Icons.receipt_long_rounded, color: teal, size: 24), const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('مجموع خلافی', style: TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 11)),
            Text('${money(total)} ریال', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontWeight: FontWeight.w900, fontSize: 18)),
          ])),
          Text('${list.length} جریمه', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontWeight: FontWeight.w800, fontSize: 11)),
        ])),
      if (list.isEmpty) const Text('برای این پلاک خلافی ثبت‌شده‌ای گزارش نشده است.', style: TextStyle(fontFamily: 'Peyda', fontSize: 12))
      else ...list.asMap().entries.map((entry) {
        final e = entry.value;
        final type = e['violationTypeDTO'] is Map ? (e['violationTypeDTO']['violationType'] ?? 'عنوان نامشخص').toString().trim() : 'عنوان تخلف نامشخص';
        final delivery = e['violationDeliveryType'] is Map ? (e['violationDeliveryType']['violationDeliveryType'] ?? '—').toString() : '—';
        return Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE5EAF0))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 25, height: 25, alignment: Alignment.center, decoration: BoxDecoration(color: teal.withOpacity(.12), borderRadius: BorderRadius.circular(7)),
                child: Text('${entry.key + 1}', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontWeight: FontWeight.w900, fontSize: 10))),
              const SizedBox(width: 7),
              Expanded(child: Text(type, style: TextStyle(fontFamily: 'Peyda', color: fg, fontWeight: FontWeight.w900, fontSize: 11))),
              Text('${money(int.tryParse('${e['finalPrice'] ?? 0}') ?? 0)} ریال', style: const TextStyle(fontFamily: 'Peyda', color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 10)),
            ]),
            const SizedBox(height: 8),
            row('تاریخ و ساعت', (e['violationOccureDate'] ?? '—').toString()),
            row('محل تخلف', (e['violatoinAddress'] ?? '—').toString()),
            row('روش ثبت', delivery),
            row('شناسه قبض', (e['paperId'] ?? '—').toString()),
            row('شناسه پرداخت', (e['paymentId'] ?? '—').toString()),
            if ('${e['hasImage']}' == '1') const Text('تصویر تخلف موجود است', style: TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 10)),
          ]));
      }),
    ];
  }
  if (serviceId == 'active_plate') {
    final list = p['data'] is List ? (p['data'] as List).whereType<Map>().toList() : <Map>[];
    return [
      Container(padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: teal.withOpacity(.10), borderRadius: BorderRadius.circular(12)),
        child: Text('${list.length} پلاک فعال به نام شما ثبت شده', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontWeight: FontWeight.w900, fontSize: 12))),
      if (list.isEmpty) const Text('پلاک فعالی گزارش نشد.', style: TextStyle(fontFamily: 'Peyda', fontSize: 12))
      else ...list.map((e) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _activeIranianPlateCard(
            (e['convertedPlateNum'] ?? '').toString(),
            (e['plateStatus'] is Map ? e['plateStatus']['description'] : 'نامشخص').toString(),
            dark,
          ),
        ]),
      )),
    ];
  }
  if (serviceId == 'license_negative_score') {
    return [
      Container(padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: teal.withOpacity(.10), borderRadius: BorderRadius.circular(13)),
        child: Row(children: [
          const Icon(Icons.speed_rounded, color: teal, size: 25), const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('نمره منفی گواهینامه', style: TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 11)),
            Text('${body['negativePoint'] ?? '—'} امتیاز', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontWeight: FontWeight.w900, fontSize: 19)),
          ])),
        ])),
      row('نام و نام خانوادگی', (body['fullName'] ?? '—').toString()),
      row('شماره گواهینامه', (body['licenseNumber'] ?? '—').toString()),
      row('وضعیت گواهینامه', (body['status'] ?? '—').toString()),
    ];
  }
  if (serviceId == 'third_party_history') {
    final d = body['Result'] is Map ? Map<String, dynamic>.from(body['Result']) : body;
    const labels = {'companyName':'شرکت بیمه‌گر','issueDate':'تاریخ شروع بیمه‌نامه','endDate':'تاریخ پایان بیمه‌نامه','mapUsageName':'کاربری خودرو','mapVehicleSystemName':'مدل خودرو','modelCii':'سال ساخت','countLossAmount':'تعداد خسارت','disFnYrPrcnt':'درصد تخفیف','thirdPolicyCode':'شناسه بیمه‌نامه'};
    return labels.entries.where((e) => d[e.key] != null).map((e) => row(e.value, d[e.key].toString())).toList();
  }
  return _resultEntries(_visibleResultPayload(raw), dark);
 }


 List<Widget>? _structuredLookupEntries(Map<String, dynamic> data, bool dark, String serviceId) {
  final identity = data.containsKey('nationalCode') && (data.containsKey('firstName') || data.containsKey('lastName'));
  // Classify banking results by the requested service, not by overlapping response fields.
  // IBAN inquiry and bank-card inquiry can return the same account details as conversion APIs.
  final ibanInquiry = serviceId == 'iban';
  final cardToIban = serviceId == 'card_to_iban';
  final cardToAccount = serviceId == 'card_to_account';
  final mobileMatch = data.containsKey('matched') && data.length == 1;
  final returnedChecks = data.containsKey('count') && data.length == 1;
  final bankCard = serviceId == 'bank_card' || (data.containsKey('ownerName') && data.containsKey('bankName'));
  if (!(identity || ibanInquiry || cardToIban || cardToAccount || mobileMatch || returnedChecks || bankCard)) return null;
  final fg = dark ? Colors.white : ink, muted = dark ? Colors.white60 : const Color(0xFF718096);
  final panel = dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA);
  final out = <Widget>[];
  Widget banner(IconData icon, String title, String subtitle, {Color color = teal}) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(dark ? .17 : .09), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(.2))),
    child: Row(children: [Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withOpacity(.13), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
      const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontFamily: 'Peyda', color: color, fontSize: 13, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3), Text(subtitle, style: TextStyle(fontFamily: 'Peyda', color: muted, fontSize: 10)),
      ]))]),
  );
  Widget tile(String label, dynamic value, {bool copy = false, Color? color}) {
    final text = value == null || value.toString().isEmpty ? '—' : _resultScalar(value);
    return Container(margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(11)),
      child: Row(children: [Expanded(child: Text(label, style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: muted))),
        const SizedBox(width: 8), Flexible(child: Text(text, textAlign: TextAlign.left, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w800, color: color ?? fg))),
        if (copy && text != '—') IconButton(tooltip: 'کپی', visualDensity: VisualDensity.compact, constraints: const BoxConstraints.tightFor(width: 30, height: 30), padding: EdgeInsets.zero,
          onPressed: () => _copyValue(text), icon: const Icon(Icons.copy_rounded, size: 15, color: teal)),
      ]),
    );
  }
  if (identity) {
    final matched = data['matched'] == true, alive = data['alive'] == true;
    out.add(banner(Icons.fingerprint_rounded, 'نتیجه استعلام ثبت احوال', '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim()));
    out.add(Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: (matched ? Colors.green : Colors.orange).withOpacity(.10), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [Icon(matched ? Icons.verified_rounded : Icons.warning_amber_rounded, color: matched ? Colors.green : Colors.orange), const SizedBox(width: 8),
        Expanded(child: Text(matched ? 'اطلاعات هویتی تطابق دارد' : 'اطلاعات هویتی تطابق ندارد', style: TextStyle(fontFamily: 'Peyda', fontSize: 10, fontWeight: FontWeight.w800, color: fg))),
        Text(alive ? 'در قید حیات' : 'فوت‌شده', style: TextStyle(fontFamily: 'Peyda', fontSize: 9, color: alive ? Colors.green : Colors.orange)),
      ])));
    out.addAll([tile('نام',data['firstName']),tile('نام خانوادگی',data['lastName']),tile('نام پدر',data['fatherName']),
      tile('کد ملی',data['nationalCode'],copy:true),tile('تاریخ تولد',data['birthDate'],copy:true),tile('جنسیت',data['gender']),
      tile('محل تولد',data['birthPlace']),tile('کد محل تولد',data['birthPlaceCode']),tile('شماره شناسنامه',data['identificationNumber']),
      tile('سریال شناسنامه',data['identificationSerialCode']),tile('شماره سریال شناسنامه',data['identificationSerialNumber'])]);
  } else if (ibanInquiry) {
    final bank=(data['bankName'] ?? data['bank'] ?? 'اطلاعات بانکی').toString();
    out.add(banner(Icons.account_balance_rounded, 'استعلام شماره شبا', bank));
    out.addAll([
      tile('شماره شبا', data['iban'] ?? data['value'], copy:true),
      tile('بانک', bank),
      if (data['depositNumber'] != null) tile('شماره حساب', data['depositNumber'], copy:true),
      if (data['statusName'] != null) tile('وضعیت حساب', data['statusName'], color:Colors.green),
      if (data['typeName'] != null) tile('نوع حساب', data['typeName']),
    ]);
    if (data['owners'] is List) for(final owner in data['owners']) { if(owner is Map) out.add(tile('صاحب حساب','${owner['firstName'] ?? ''} ${owner['lastName'] ?? ''}'.trim())); }
  } else if (cardToIban || cardToAccount) {
    final bank=(data['bankName'] ?? data['bank'] ?? 'اطلاعات بانکی').toString();
    out.add(banner(Icons.account_balance_rounded,cardToIban?'تبدیل کارت به شبا':'تبدیل کارت به حساب',bank));
    if(cardToIban && data['iban']!=null) out.add(Container(margin: const EdgeInsets.only(bottom: 10),padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: teal.withOpacity(.09),borderRadius: BorderRadius.circular(13),border: Border.all(color: teal.withOpacity(.2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start,children:[
        const Text('شماره شبای بانکی',style:TextStyle(fontFamily:'Peyda',color:teal,fontSize:10,fontWeight:FontWeight.w800)),
        const SizedBox(height:6),SelectableText(data['iban'].toString(),textDirection:TextDirection.ltr,style:TextStyle(fontFamily:'Peyda',color:fg,fontSize:13,fontWeight:FontWeight.w900)),
        Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>_copyValue(data['iban'].toString()),icon:const Icon(Icons.copy_rounded,size:15),label:const Text('کپی شبا',style:TextStyle(fontFamily:'Peyda',fontSize:10)))),
      ])));
    out.addAll([tile('بانک',bank),tile('شماره حساب',data['depositNumber'],copy:true),
      if(data['statusName']!=null) tile('وضعیت حساب',data['statusName'],color:Colors.green),if(data['typeName']!=null) tile('نوع حساب',data['typeName'])]);
    if(data['owners'] is List) for(final owner in data['owners']) { if(owner is Map) out.add(tile('صاحب حساب','${owner['firstName'] ?? ''} ${owner['lastName'] ?? ''}'.trim())); }
  } else if (bankCard) {
    out.add(banner(Icons.credit_card_rounded,'استعلام کارت بانکی',data['bankName'].toString()));
    out.addAll([tile('نام صاحب کارت',data['ownerName']),tile('بانک',data['bankName']),tile('شماره حساب',data['depositNumber'],copy:true),tile('نوع کارت',data['typeName'] ?? data['type'])]);
  } else if (mobileMatch) {
    final matched=data['matched']==true;
    out.add(banner(matched?Icons.verified_user_rounded:Icons.error_outline_rounded,'نتیجه تطابق شماره موبایل',
      matched?'شماره موبایل و کد ملی متعلق به یک شخص هستند':'تطابقی یافت نشد',color:matched?Colors.green:Colors.orange));
    out.add(tile('وضعیت تطابق',matched?'تأیید شد':'تأیید نشد',color:matched?Colors.green:Colors.orange));
  } else if (returnedChecks) {
    final count=int.tryParse('${data['count']}')??0;
    out.add(banner(Icons.receipt_long_rounded,'استعلام چک برگشتی',count==0?'چک برگشتی ثبت‌شده‌ای یافت نشد':'$count مورد چک برگشتی گزارش شده',color:count==0?Colors.green:Colors.orange));
    out.add(Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(13)),
      child:Row(children:[Expanded(child:Text('تعداد چک‌های برگشتی',style:TextStyle(fontFamily:'Peyda',color:muted,fontSize:11))),
        Text('$count',style:TextStyle(fontFamily:'Peyda',color:count==0?Colors.green:Colors.orange,fontSize:22,fontWeight:FontWeight.w900))])));
  }
  return out;
 }

 Future<void> _exportVehiclePdf(Map<String, dynamic> raw, String serviceId, String title) async {
  try {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Peyda-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Peyda-Bold.ttf'));
    final p = _vehiclePayload(raw), body = _vehicleBody(raw);
    final rows = <List<String>>[];
    if (serviceId == 'vehicle_fines') {
      final list = body['warningDTOs'] is List ? (body['warningDTOs'] as List).whereType<Map>().toList() : <Map>[];
      final total = list.fold<int>(0, (v,e) => v + (int.tryParse('${e['finalPrice'] ?? 0}') ?? 0));
      rows.add(['مجموع خلافی', '${money(total)} ریال']);
      rows.add(['تعداد جرایم', '${list.length}']);
      for (var i=0; i<list.length; i++) {
        final e = list[i];
        final type = e['violationTypeDTO'] is Map ? e['violationTypeDTO']['violationType'] : '—';
        rows.add(['جریمه ${i+1}', '$type | ${e['violationOccureDate'] ?? '—'} | ${e['violatoinAddress'] ?? '—'} | ${money(int.tryParse('${e['finalPrice'] ?? 0}') ?? 0)} ریال']);
      }
    } else if (serviceId == 'active_plate') {
      final list = p['data'] is List ? p['data'] as List : <dynamic>[];
      rows.add(['تعداد پلاک فعال', '${list.length}']);
      for (var i=0; i<list.length; i++) {
        final e = list[i] is Map ? list[i] as Map : {};
        rows.add(['پلاک ${i+1}', '${e['convertedPlateNum'] ?? '—'} | ${e['plateStatus'] is Map ? e['plateStatus']['description'] : '—'}']);
      }
    } else if (serviceId == 'license_negative_score') {
      const labels = {'licenseNumber':'شماره گواهینامه','fullName':'نام و نام خانوادگی','negativePoint':'نمره منفی','status':'وضعیت گواهینامه'};
      for (final e in labels.entries) { if (body[e.key] != null) rows.add([e.value, body[e.key].toString()]); }
    } else {
      final d = body['Result'] is Map ? body['Result'] as Map : body;
      const labels = {'companyName':'شرکت بیمه‌گر','issueDate':'تاریخ شروع بیمه‌نامه','endDate':'تاریخ پایان بیمه‌نامه','mapUsageName':'کاربری خودرو','mapVehicleSystemName':'مدل خودرو','modelCii':'سال ساخت','countLossAmount':'تعداد خسارت','disFnYrPrcnt':'درصد تخفیف','thirdPolicyCode':'شناسه بیمه‌نامه'};
      for (final e in labels.entries) { if (d[e.key] != null) rows.add([e.value, d[e.key].toString()]); }
      if (rows.isEmpty) { for (final e in body.entries) { if (e.value is! Map && e.value is! List) rows.add([_resultLabels[e.key] ?? e.key, _resultScalar(e.value)]); } }
    }
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: pdf.PdfPageFormat.a4, theme: pw.ThemeData.withFont(base: font, bold: bold), textDirection: pw.TextDirection.rtl,
      build: (_) => [
        pw.Container(padding: const pw.EdgeInsets.all(14), decoration: pw.BoxDecoration(color: const pdf.PdfColor(.07,.42,.40), borderRadius: pw.BorderRadius.circular(9)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('گزارش استعلام خودرو', style: pw.TextStyle(font: bold, fontSize: 18, color: pdf.PdfColors.white)),
            pw.SizedBox(height: 5), pw.Text(title, style: pw.TextStyle(font: font, fontSize: 12, color: pdf.PdfColors.white)),
          ])),
        pw.SizedBox(height: 14),
        pw.TableHelper.fromTextArray(headers: ['عنوان','جزئیات'], data: rows,
          headerStyle: pw.TextStyle(font: bold, fontSize: 10, color: pdf.PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: pdf.PdfColor(.07,.42,.40)),
          cellStyle: pw.TextStyle(font: font, fontSize: 9), cellAlignment: pw.Alignment.centerRight,
          cellPadding: const pw.EdgeInsets.all(7), border: pw.TableBorder.all(color: pdf.PdfColors.grey300, width: .5)),
        pw.SizedBox(height: 12),
        pw.Text('این گزارش بر اساس پاسخ دریافتی از سرویس استعلام تهیه شده است.', style: pw.TextStyle(font: font, fontSize: 8)),
      ],
    ));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'vehicle-inquiry.pdf');
  } catch (_) { toast('ساخت فایل PDF انجام نشد.'); }
 }

 Widget _activeIranianPlateCard(String raw, String status, bool dark) {
  final normalized = _englishDigits(raw);
  final letterMatch = RegExp(r'[آ-ی]').firstMatch(normalized);
  final digitGroups = RegExp(r'\d+').allMatches(normalized).map((m) => m.group(0)!).toList();
  final valid = letterMatch != null && digitGroups.length >= 3;
  final left = valid ? digitGroups[0] : '—';
  final middle = valid ? digitGroups[1] : '—';
  final region = valid ? digitGroups[2] : '—';
  final letter = valid ? letterMatch.group(0)! : '—';
  String persianDigits(String value) {
    const latin = '0123456789', persian = '۰۱۲۳۴۵۶۷۸۹';
    for (var i = 0; i < 10; i++) { value = value.replaceAll(latin[i], persian[i]); }
    return value;
  }
  const plateText = Color(0xFF17263C);
  Widget numberCell(String value) => Expanded(child: Center(child: Text(persianDigits(value), maxLines: 1,
    style: const TextStyle(fontFamily: 'Peyda', fontSize: 17, fontWeight: FontWeight.w900, color: plateText))));
  return Container(
    margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(color: dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: 76,
        decoration: BoxDecoration(color: const Color(0xFFFDFDFB), border: Border.all(color: const Color(0xFFCBD2D8), width: 1.2),
          borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 5, offset: Offset(0, 2))]),
        clipBehavior: Clip.antiAlias,
        child: Row(textDirection: TextDirection.ltr, children: [
          numberCell(left),
          Container(width: 1, height: 48, color: const Color(0xFFE2E5E8)),
          Expanded(child: Center(child: Text(letter, style: const TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.w900, color: plateText)))),
          Container(width: 1, height: 48, color: const Color(0xFFE2E5E8)),
          numberCell(middle),
          Container(width: 48, height: double.infinity, color: const Color(0xFF174A8B), padding: const EdgeInsets.symmetric(vertical: 7),
            child: const Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('IR', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
              Text('IRAN', style: TextStyle(color: Colors.white70, fontSize: 7, fontWeight: FontWeight.w800)),
            ])),
          SizedBox(width: 42, child: Center(child: Text(persianDigits(region), maxLines: 1,
            style: const TextStyle(fontFamily: 'Peyda', fontSize: 15, fontWeight: FontWeight.w900, color: plateText)))),
        ]),
      ),
      if (status.trim().isNotEmpty) ...[
        const SizedBox(height: 9),
        Row(children: [
          const Icon(Icons.verified_rounded, color: teal, size: 16), const SizedBox(width: 6),
          Expanded(child: Text('وضعیت پلاک: $status', style: TextStyle(fontFamily: 'Peyda', fontSize: 11,
            fontWeight: FontWeight.w700, color: dark ? Colors.white70 : const Color(0xFF526174)))),
        ]),
      ],
    ]),
  );
 }

 String _jalaliDate(dynamic raw) {
  if (raw == null || raw.toString().trim().isEmpty) return 'تاریخ نامشخص';
  try {
    final value = raw.toString().trim().replaceFirst(' ', 'T');
    final date = DateTime.parse(value);
    final jalali = Jalali.fromDateTime(date);
    final y = jalali.year.toString().padLeft(4, '0');
    final m = jalali.month.toString().padLeft(2, '0');
    final d = jalali.day.toString().padLeft(2, '0');
    final h = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$y/$m/$d  $h:$minute';
  } catch (_) {
    return raw.toString();
  }
 }

 String _archiveStatus(dynamic raw) {
  switch ((raw ?? '').toString().toLowerCase()) {
    case 'success': return 'موفق';
    case 'empty': return 'بدون نتیجه';
    case 'processing': return 'در حال پردازش';
    case 'failed': return 'ناموفق';
    case 'refunded': return 'مبلغ بازگشت داده شد';
    default: return (raw ?? 'نامشخص').toString();
  }
 }

 Future<void> _openArchiveDetails(Map<String, dynamic> item) async {
  final id = item['id'];
  if (id == null) return;
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator(color: teal)),
  );
  try {
    final response = await authService.authenticatedGet('$api?action=get_inquiry_details&id=$id');
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    final decoded = jsonDecode(response.body);
    if (decoded['success'] != true || decoded['data'] is! Map) {
      toast(decoded['message'] ?? 'جزئیات این استعلام دریافت نشد');
      return;
    }
    final data = Map<String, dynamic>.from(decoded['data']);
    final input = data['input_data'] is Map
        ? Map<String, dynamic>.from(data['input_data'])
        : <String, dynamic>{};
    final resultData = data['result_data'] is Map
        ? Map<String, dynamic>.from(data['result_data'])
        : <String, dynamic>{};
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: .78,
        maxChildSize: .94,
        minChildSize: .55,
        builder: (ctx, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF17263A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(8)))),
              const SizedBox(height: 18),
              Row(children: [
                const Icon(Icons.receipt_long_rounded, color: teal, size: 25),
                const SizedBox(width: 9),
                Expanded(child: Text(data['service_title'] ?? item['service_title'] ?? 'جزئیات استعلام',
                  style: const TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w900))),
                if ((data['service_id'] ?? item['service_id']).toString().startsWith('vehicle_') ||
                    const {'active_plate','license_negative_score','third_party_history'}.contains((data['service_id'] ?? item['service_id']).toString()))
                  IconButton(tooltip: 'خروجی PDF', onPressed: () => _exportVehiclePdf(resultData, (data['service_id'] ?? item['service_id']).toString(), (data['service_title'] ?? item['service_title'] ?? 'استعلام خودرو').toString()), icon: const Icon(Icons.picture_as_pdf_rounded, color: teal)),
              ]),
              const SizedBox(height: 10),
              _archiveInfoRow('تاریخ ثبت', _jalaliDate(data['created_at'])),
              _archiveInfoRow('وضعیت', _archiveStatus(data['status'])),
              _archiveInfoRow('هزینه', '${money(int.tryParse('${data['amount']}') ?? 0)} تومان'),

              if (input.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('اطلاعات ثبت‌شده', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, fontSize: 13)),
                const SizedBox(height: 8),
                ...input.entries.map((e) => e.key == 'plate_number' ? _archivePlateRow(e.value.toString()) : _archiveInfoRow(labels[e.key] ?? e.key, e.value.toString())),
              ],
              if ((data['service_id'] ?? item['service_id']).toString() != 'periodic_service' && resultData.isNotEmpty && _resultEntries(_visibleResultPayload(resultData), Theme.of(context).brightness == Brightness.dark).isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('پاسخ سرویس', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, fontSize: 13)),
                const SizedBox(height: 8),
                if (resultData.isEmpty)
                  const Text('پاسخی برای این درخواست ذخیره نشده است.', style: TextStyle(fontFamily: 'Peyda', color: Colors.black54, fontSize: 12))
                else
                  ..._vehicleResultEntries(resultData, (data['service_id'] ?? item['service_id'] ?? '').toString(), Theme.of(context).brightness == Brightness.dark),
              ],
            ],
          ),
        ),
      ),
    );
  } catch (_) {
    if (mounted) {
      Navigator.of(context, rootNavigator: true).maybePop();
      toast('خطا در دریافت جزئیات استعلام');
    }
  }
 }


 Future<void> _deleteArchiveItem(Map<String, dynamic> item) async {
  final id = item['id'];
  if (id == null) return;
  final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
    title: const Text('حذف از بایگانی', style: TextStyle(fontFamily: 'Peyda')),
    content: const Text('این سابقه از بایگانی شما حذف شود؟', style: TextStyle(fontFamily: 'Peyda')),
    actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
      TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف', style: TextStyle(color: Colors.red))),
    ],
  ));
  if (confirmed != true) return;
  try {
    final response = await authService.authenticatedGet('$api?action=delete_inquiry_archive&id=$id');
    final decoded = jsonDecode(response.body);
    if (decoded['success'] == true) {
      if (mounted) setState(() => archive.removeWhere((entry) => entry['id'].toString() == id.toString()));
      toast('سابقه از بایگانی حذف شد');
    } else { toast(decoded['message'] ?? 'حذف سابقه انجام نشد'); }
  } catch (_) { toast('خطا در حذف سابقه'); }
 }

 Widget _archivePlateRow(String raw) {
  return _activeIranianPlateCard(raw, '', Theme.of(context).brightness == Brightness.dark);
 }

 static const Map<String, String> _resultLabels = {
  'reference_id':'شناسه پیگیری','provider':'سرویس‌دهنده','response':'نتیجه دریافتی','bank_name':'نام بانک','bankName':'نام بانک','bank':'بانک',
  'card_status':'وضعیت کارت','masked_card':'شماره کارت','account_status':'وضعیت حساب','iban':'شماره شبا','check_status':'وضعیت چک',
  'owner_match':'تطابق مالکیت','transfer_status':'وضعیت انتقال','returned_check_count':'تعداد چک برگشتی','case_status':'وضعیت پرونده',
  'account_number':'شماره حساب','identity':'اطلاعات هویتی','first_name':'نام','last_name':'نام خانوادگی','firstName':'نام','lastName':'نام خانوادگی',
  'fatherName':'نام پدر','nationalCode':'کد ملی','birthDate':'تاریخ تولد','gender':'جنسیت','alive':'وضعیت حیات','isDead':'وضعیت حیات',
  'matched':'نتیجه تطابق','ownership_match':'تطابق مالکیت شماره موبایل','mobile':'شماره موبایل','number':'شماره کارت/شناسه','type':'نوع',
  'typeName':'نوع کارت','status':'وضعیت','statusName':'شرح وضعیت','depositNumber':'شماره حساب','owners':'صاحبان حساب','ownerName':'نام صاحب کارت',
  'items':'موارد','active_plates':'پلاک‌های فعال','plate':'شماره پلاک','vehicle':'خودرو','brand':'سازنده','model':'مدل','year':'سال ساخت',
  'color':'رنگ','insurance_valid':'اعتبار بیمه','technical_inspection_valid':'اعتبار معاینه فنی','negative_score':'نمره منفی',
  'license_status':'وضعیت گواهینامه','insurance':'اطلاعات بیمه','company':'شرکت بیمه','policy_status':'وضعیت بیمه‌نامه',
  'start_date':'تاریخ شروع','end_date':'تاریخ پایان','claims_count':'تعداد خسارت','total_amount':'مبلغ کل','title':'عنوان',
  'amount':'مبلغ','city':'شهر','date':'تاریخ','interval_km':'دوره تعویض (کیلومتر)','due_km':'کیلومتر موعد','next_km':'کیلومتر بعدی',
  'current_km':'کیلومتر فعلی','replaced_parts':'قطعات تعویض‌شده','vehicle_type':'نوع خودرو','service':'نوع سرویس','saved_at':'زمان ثبت','url':'نشانی'
 };
 String _resultScalar(dynamic value) {
  if (value == null) return '—';
  if (value is bool) return value ? 'بله' : 'خیر';
  const map = {'active':'فعال','Active':'فعال','inactive':'غیرفعال','valid':'معتبر','invalid':'نامعتبر','success':'موفق','failed':'ناموفق','local':'ثبت داخلی','NovinOne':'نوین‌وان','external_link':'پیوند خارجی','DEBIT':'نقدی','CREDIT':'اعتباری','UNKNOWN':'نامشخص','MALE':'مرد','FEMALE':'زن'};
  final raw = value.toString();
  return map[raw] ?? raw;
 }
 Map<String, dynamic> _visibleResultPayload(Map<String, dynamic> raw) {
  dynamic payload = raw;
  if (payload['response'] is Map) payload = payload['response'];
  if (payload is Map && payload['data'] is Map) payload = payload['data'];
  if (payload is Map && payload['result'] is Map) payload = payload['result'];
  if (payload is Map && payload['data'] is List) return {'items': payload['data']};
  if (payload is List) return {'items': payload};
  return payload is Map ? Map<String, dynamic>.from(payload) : <String, dynamic>{};
 }
 List<Widget> _resultEntries(Map<String, dynamic> values, bool dark, {int depth = 0}) {
  final widgets = <Widget>[];
  for (final entry in values.entries) {
    if (const {'reference_id','reference','trackId','track_id','provider','provider_reference','provider_name','service_provider','response','success','code'}.contains(entry.key)) continue;
    if (entry.key == 'message' && const {'success','yes','ok','true','1'}.contains((entry.value ?? '').toString().trim().toLowerCase())) continue;
    final label = _resultLabels[entry.key] ?? entry.key.replaceAll('_', ' ');
    final value = entry.value;
    if (const {'plate','plate_number','plateNumber','convertedPlateNum','licensePlate','plateNo'}.contains(entry.key) && value != null && value.toString().trim().isNotEmpty) {
      widgets.add(_activeIranianPlateCard(value.toString(), '', dark));
      continue;
    }
    if (value is Map) {
      final nested = Map<String, dynamic>.from(value);
      if (nested.isNotEmpty) {
        widgets.add(Padding(padding: const EdgeInsets.only(top: 10, bottom: 5), child: Text(label, style: TextStyle(fontFamily: 'Peyda', fontSize: depth == 0 ? 13 : 11, fontWeight: FontWeight.w900, color: dark ? Colors.white : ink))));
        widgets.addAll(_resultEntries(nested, dark, depth: depth + 1));
      }
    } else if (value is List) {
      widgets.add(Padding(padding: const EdgeInsets.only(top: 10, bottom: 6), child: Text(label, style: TextStyle(fontFamily: 'Peyda', fontSize: 12, fontWeight: FontWeight.w900, color: dark ? Colors.white : ink))));
      for (final item in value) {
        widgets.add(Container(margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA), borderRadius: BorderRadius.circular(11)),
          child: item is Map ? Column(children: _resultEntries(Map<String, dynamic>.from(item), dark, depth: depth + 1))
            : Align(alignment: Alignment.centerRight, child: Text(_resultScalar(item), style: TextStyle(fontFamily: 'Peyda', color: dark ? Colors.white : ink, fontSize: 11)))));
      }
    } else { widgets.add(_archiveInfoRow(label, _resultScalar(value))); }
  }
  return widgets;
 }

 Widget _archiveInfoRow(String title, String value) {
  return Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA), borderRadius: BorderRadius.circular(11)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(child: Text(title, textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : const Color(0xFF68778A)))),
      const SizedBox(width: 8),
      Flexible(child: Text(value, textAlign: TextAlign.left, textDirection: TextDirection.ltr,
        style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF17263C)))),
      const SizedBox(width: 4),
      IconButton(tooltip: 'کپی', visualDensity: VisualDensity.compact, constraints: const BoxConstraints.tightFor(width: 32, height: 32), padding: EdgeInsets.zero, onPressed: value.trim().isEmpty ? null : () => _copyValue(value), icon: const Icon(Icons.copy_rounded, size: 16, color: teal)),
    ]),
  );
 }

 void showArchive() {
  var archiveQuery = '';
  final archiveSearchController = TextEditingController();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: .78,
      maxChildSize: .94,
      minChildSize: .55,
      builder: (ctx, sc) => StatefulBuilder(
        builder: (sheetContext, setArchiveState) {
          final query = _englishDigits(archiveQuery.trim().toLowerCase());
          final filteredArchive = archive.where((item) {
            if (query.isEmpty) return true;
            final searchable = [
              item['service_title'],
              item['service_id'],
              item['created_at'],
              _jalaliDate(item['created_at']),
              item['status'],
              _archiveStatus(item['status']),
              item['amount'],
              money(int.tryParse('${item['amount']}') ?? 0),
              item['id'],
            ].where((value) => value != null).join(' ').toLowerCase();
            return _englishDigits(searchable).contains(query);
          }).toList();

          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF17263A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 10),
                child: Row(children: [
                  const Icon(Icons.history_rounded, color: teal, size: 24),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('بایگانی استعلام‌ها', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, fontSize: 16))),
                  Text('${filteredArchive.length} از ${archive.length} مورد', style: const TextStyle(fontFamily: 'Peyda', color: teal, fontSize: 11)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: TextField(
                  controller: archiveSearchController,
                  onChanged: (value) => setArchiveState(() => archiveQuery = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'جست‌وجوی سریع عنوان، تاریخ، وضعیت یا مبلغ...',
                    prefixIcon: const Icon(Icons.search_rounded, color: teal),
                    suffixIcon: archiveQuery.isEmpty ? null : IconButton(
                      tooltip: 'پاک کردن جست‌وجو',
                      onPressed: () {
                        archiveSearchController.clear();
                        setArchiveState(() => archiveQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF22344B) : const Color(0xFFF4F7FA),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  ),
                  style: const TextStyle(fontFamily: 'Peyda', fontSize: 12),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: archive.isEmpty
                  ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.inventory_2_outlined, size: 44, color: Colors.black26),
                      SizedBox(height: 10),
                      Text('هنوز استعلامی در بایگانی ثبت نشده است', style: TextStyle(fontFamily: 'Peyda', color: Colors.black54, fontSize: 12)),
                    ]))
                  : filteredArchive.isEmpty
                    ? const Center(child: Text('موردی با این عبارت پیدا نشد', style: TextStyle(fontFamily: 'Peyda', color: Colors.black54, fontSize: 12)))
                    : ListView.separated(
                        controller: sc,
                        padding: const EdgeInsets.all(14),
                        itemCount: filteredArchive.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (c, i) {
                          final item = filteredArchive[i];
                          final status = (item['status'] ?? '').toString();
                          final ok = status == 'success' || status == 'empty';
                          return Material(
                            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF22344B) : const Color(0xFFF6F8FB),
                            borderRadius: BorderRadius.circular(15),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: () => _openArchiveDetails(item),
                              child: Padding(
                                padding: const EdgeInsets.all(13),
                                child: Row(children: [
                                  Container(width: 42, height: 42, decoration: BoxDecoration(
                                    color: (ok ? Colors.green : Colors.orange).withOpacity(.10),
                                    borderRadius: BorderRadius.circular(13)),
                                    child: Icon(ok ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
                                      color: ok ? Colors.green : Colors.orange)),
                                  const SizedBox(width: 11),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(item['service_title'] ?? 'استعلام', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 12, color: Theme.of(context).brightness == Brightness.dark ? Colors.white : ink)),
                                    const SizedBox(height: 5),
                                    Text(_jalaliDate(item['created_at']), style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: Theme.of(context).brightness == Brightness.dark ? Colors.white60 : Colors.black54)),
                                    const SizedBox(height: 3),
                                    Text(_archiveStatus(status), style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: ok ? Colors.green : Colors.orange)),
                                  ])),
                                  const SizedBox(width: 8),
                                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                    Text('${money(int.tryParse('${item['amount']}') ?? 0)}', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w900, color: teal, fontSize: 12)),
                                    Text('تومان', style: TextStyle(fontFamily: 'Peyda', fontSize: 9, color: Theme.of(context).brightness == Brightness.dark ? Colors.white54 : Colors.black45)),
                                    const SizedBox(height: 5),
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      IconButton(tooltip: 'حذف از بایگانی', visualDensity: VisualDensity.compact, padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                        onPressed: () => _deleteArchiveItem(item),
                                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 19)),
                                      const Icon(Icons.chevron_right_rounded, color: teal, size: 20),
                                    ]),
                                  ]),
                                ]),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          );
        },
      ),
    ),
  ).whenComplete(archiveSearchController.dispose);
 }
}
