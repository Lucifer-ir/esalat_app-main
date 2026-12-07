import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_theme.dart';
import '../services/auth_service.dart';

class ExpertCalculationsScreen extends StatefulWidget {
  final String? section;
  const ExpertCalculationsScreen({Key? key, this.section}) : super(key: key);
  @override State<ExpertCalculationsScreen> createState() => _ExpertCalculationsScreenState();
}

class _ExpertCalculationsScreenState extends State<ExpertCalculationsScreen> {
  final carValue = TextEditingController(), days = TextEditingController(), price = TextEditingController(), skid = TextEditingController(), slope = TextEditingController(), reaction = TextEditingController(), launchDistance = TextEditingController(), launchHeight = TextEditingController(), baseValue = TextEditingController();
  String? rate, part, severity, age, surface, tire, slopeType, abs, feeStatus;
  double? ratePercent;
  bool originality = false, accident = false, tonnage = false, panel = false, roomReplacement = false;
  double ejrat = 0, depreciation = 0, speed = 0, baseFee = 0, vehicleFee = 0, feeBeforeDiscount = 0, finalFee = 0, discount = 0;
  bool isEjratLoading = false;
  String ejratError = '';
  String speedError = '';
  final factors = <String, List<int>>{'1':[3,5,7],'2':[2,3,4],'3':[2,3,4],'4':[2,3,4],'5':[1,2,3],'6':[3,5,7],'7':[1,2,3],'8':[1,2,3],'9':[1,2,3],'10':[1,2,3],'11':[2,3,5],'12':[1,3,5],'13':[2,3,5],'14':[2,4,5],'15':[2,4,6],'16':[4,6,8],'17':[0,0,3]};
  String money(double n) => n.round().toString().replaceAllMapped(RegExp(r'(?<!^)(?=(\d{3})+$)'), (_) => ',');
  double val(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '').replaceAll('٬', '')) ?? 0;
  Widget input(String label, TextEditingController c, {String hint = '', bool number = true}) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextField(controller: c, keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, onChanged: (_) { if ([carValue, price, baseValue].contains(c)) { final raw = c.text.replaceAll(',', '').replaceAll('٬', ''); final formatted = int.tryParse(raw)?.toString().replaceAllMapped(RegExp(r'(?<!^)(?=(\d{3})+$)'), (_) => ','); if (formatted != null && formatted != c.text) { c.value = TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: formatted.length)); } } setState(() {}); }, decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), labelStyle: const TextStyle(fontFamily: 'Peyda'), hintStyle: const TextStyle(fontFamily: 'Peyda', fontSize: 12))));
  Widget select(String label, String? value, List<DropdownMenuItem<String>> items, ValueChanged<String?> change) => Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(value: value, isExpanded: true, decoration: InputDecoration(labelText: label, filled: true, fillColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF172235) : const Color(0xFFF5F7FB), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(.25))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(.25))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary, width: 1.6)), labelStyle: const TextStyle(fontFamily: 'Peyda')), items: items, onChanged: (v) { change(v); setState(() {}); }));
  DropdownMenuItem<String> item(String value, String text) => DropdownMenuItem(value: value, child: Text(text, style: const TextStyle(fontFamily: 'Peyda', fontSize: 13)));
  Widget result(String title, String value) => Container(margin: const EdgeInsets.only(top: 7), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: AppColors.primary.withOpacity(.07), borderRadius: BorderRadius.circular(13), border: Border.all(color: AppColors.primary.withOpacity(.12))), child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontFamily: 'Peyda', fontSize: 12, fontWeight: FontWeight.w600))), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.left, style: const TextStyle(fontFamily: 'Peyda', fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primary))) ]));

  Future<void> calcEjrat() async {
    final vehicleValue = val(carValue).round();
    final stoppedDays = val(days).round();
    final selectedRate = ratePercent;
    if (vehicleValue <= 0 || stoppedDays <= 0 || rate == null || selectedRate == null) {
      setState(() {
        ejratError = 'ارزش خودرو، تعداد روز توقف، نوع خودرو و نرخ روزانه را کامل انتخاب کنید.';
        ejrat = 0;
      });
      return;
    }

    setState(() {
      isEjratLoading = true;
      ejratError = '';
    });
    try {
      final response = await authService.authenticatedPostJson(
        'https://esalatcar.ir/api.php?action=calculate_ejrat',
        body: {
          'vehicle_value': vehicleValue,
          'vehicle_category': rate,
          'stopped_days': stoppedDays,
          'rate_percent': selectedRate * 10,
        },
      );
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode != 200 || decoded is! Map || decoded['success'] != true) {
        final message = decoded is Map ? (decoded['message'] ?? 'محاسبه از سمت سرور انجام نشد') : 'پاسخ سرور نامعتبر است';
        throw Exception(message);
      }
      final amount = num.tryParse(decoded['total_amount'].toString());
      if (amount == null) throw Exception('مبلغ محاسبه‌شده از سرور معتبر نیست');
      if (!mounted) return;
      setState(() {
        ejrat = amount.toDouble();
        ejratError = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        ejratError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => isEjratLoading = false);
    }
  }
  void calcDep() { final c=val(price), f=double.tryParse(age ?? '') ?? 0, s=int.tryParse(severity ?? '') ?? -1, p=factors[part]; if (c <= 0 || f <= 0) { depreciation = 0; return; } if (roomReplacement) { depreciation = math.min(c * .20 * (f / 3), c * .20).toDouble(); return; } if(s>=0 && p!=null) depreciation=math.min(c*p[s]*f/400,c*.2).toDouble(); else depreciation=0; }
  void calcSpeed() { final mu=double.tryParse(surface ?? '') ?? 0, d=val(skid), sl=val(slope), t=val(reaction), tf=double.tryParse(tire ?? '') ?? 0, ab=abs=='1'?1.1:1.0; if(mu==0 || d<0 || tire==null || abs==null || slopeType==null){speed=0; speedError=''; return;} final percent=slopeType=='flat'?0:(slopeType=='downhill'?-sl.abs():sl.abs()), theta=math.atan(percent/100), effective=9.81*(mu*tf*ab*math.cos(theta)-math.sin(theta)); if(effective<=0){speed=0; speedError='با این شرایط جاده و شیب، خودرو قادر به توقف کامل نیست (اصطکاک کافی نیست).'; return;} speed=math.sqrt(2*effective*d); speedError=''; }
  void calcFee() {
    // All values are entered and displayed in Toman. The source tariff is in Rial,
    // so its brackets and fixed amounts are converted to Toman here.
    const upper = [
      50000000.0,
      100000000.0,
      500000000.0,
      3000000000.0,
      15000000000.0,
      50000000000.0,
      100000000000.0,
      200000000000.0,
      400000000000.0,
      double.infinity,
    ];
    const rates = [0.0, .0045, .004, .002, .0012, .0009, .00031, .00023, .000185, .00015];

    final value = math.max(0, val(baseValue)).toDouble();
    final count = [originality, accident, tonnage].where((selected) => selected).length;

    // One selected subject: 2,000,000 Toman.
    // Two or three selected subjects: 3,000,000 Toman.
    final startingFee = count >= 2 ? 3000000.0 : 2000000.0;
    var calculatedFee = startingFee;

    // Apply each percentage only to the portion exceeding the previous bracket.
    if (value > upper.first) {
      var previousUpper = upper.first;
      var remaining = value - upper.first;
      for (var i = 1; i < upper.length && remaining > 0; i++) {
        final bracketWidth = upper[i] - previousUpper;
        final portion = math.min(remaining, bracketWidth);
        calculatedFee += portion * rates[i];
        remaining -= portion;
        previousUpper = upper[i];
      }
    }

    baseFee = math.min(calculatedFee.roundToDouble(), 135000000.0).toDouble();
    vehicleFee = 0;
    feeBeforeDiscount = baseFee;
    discount = panel ? (feeBeforeDiscount * .30).roundToDouble() : 0;
    finalFee = feeBeforeDiscount - discount;
    feeStatus = count >= 2
        ? 'دو یا سه موضوع (۳ میلیون تومان)'
        : 'یک موضوع (۲ میلیون تومان)';
  }

  @override Widget build(BuildContext context) {
    if (widget.section != null) {
      return Scaffold(appBar: AppBar(title: Text(_title(widget.section!), style: const TextStyle(fontFamily:'Peyda')), centerTitle:true, backgroundColor:AppColors.primary, foregroundColor:Colors.white), body: ListView(padding: const EdgeInsets.fromLTRB(18, 20, 18, 32), children: [_sectionBody(widget.section!)]));
    }
    return Scaffold(appBar: AppBar(title: const Text('اصول و فرمول‌های محاسبات کارشناسی', style: TextStyle(fontFamily:'Peyda')), centerTitle:true, backgroundColor:AppColors.primary, foregroundColor:Colors.white), body: ListView(padding: const EdgeInsets.fromLTRB(18, 22, 18, 32), children: [_header(), _menuCard('ejrat','محاسبه اجرت‌المثل خودرو','محاسبه بر اساس ارزش خودرو، نوع خودرو و مدت توقف',Icons.account_balance_outlined,const Color(0xFF6D28D9)), _menuCard('dep','محاسبه افت قیمت وسیله نقلیه','محاسبه افت قیمت بر اساس قطعه، شدت خسارت و سن خودرو',Icons.trending_down, const Color(0xFF0F766E)), _menuCard('speed','محاسبه سرعت در کارشناسی تصادفات','خط ترمز، شیب جاده، ترمز، لاستیک و پرتاب شیشه',Icons.speed, const Color(0xFF23468C)), _menuCard('fee','محاسبه دستمزد کارشناسی','تعرفه ارزش موضوع، موضوعات تخصصی و تخفیف هیات',Icons.payments_outlined, const Color(0xFFB45309)), _menuCard('guides','دستورالعمل‌های کارشناسی','دستورالعمل‌ها، مواد ۳۱ و ۳۲ و راهنمای بیمه',Icons.menu_book_outlined, const Color(0xFF7C3AED))]));
  }
  Widget _calculatorHero(String section) {
    final data = <String, dynamic>{
      'ejrat': ['محاسبه اجرت‌المثل خودرو', 'برآورد اجرت‌المثل بر اساس ارزش روز و مدت توقف خودرو', Icons.account_balance_wallet_outlined, const Color(0xFF7C3AED)],
      'dep': ['محاسبه افت قیمت وسیله نقلیه', 'ارزیابی افت قیمت با توجه به قطعه آسیب‌دیده، شدت خسارت و سن خودرو', Icons.trending_down_rounded, const Color(0xFF0F766E)],
      'speed': ['محاسبه سرعت در کارشناسی تصادفات', 'تحلیل سرعت خودرو بر پایه آثار ترمز، وضعیت مسیر و شرایط فنی', Icons.speed_rounded, const Color(0xFF2563EB)],
      'fee': ['محاسبه دستمزد کارشناسی', 'محاسبه تعرفه کارشناسی و هزینه موضوعات تخصصی خودرو', Icons.receipt_long_rounded, const Color(0xFFB45309)],
    }[section] ?? ['محاسبات کارشناسی', 'ابزار تخصصی محاسبات خودرو', Icons.calculate_outlined, AppColors.primary];
    final color = data[3] as Color;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [color, color.withOpacity(.78)]),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: color.withOpacity(.20), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Container(width: 54, height: 54, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(17)), child: Icon(data[2] as IconData, color: Colors.white, size: 29)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(data[0] as String, style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(data[1] as String, style: TextStyle(fontFamily: 'Peyda', color: Colors.white.withOpacity(.9), fontSize: 11, height: 1.7)),
        ])),
      ]),
    );
  }
  String _title(String s) => {'ejrat':'محاسبه اجرت‌المثل خودرو','dep':'محاسبه افت قیمت وسیله نقلیه','speed':'محاسبه سرعت خودرو','fee':'محاسبه دستمزد کارشناسی','guides':'دستورالعمل‌های کارشناسی'}[s] ?? 'محاسبات کارشناسی';
  Widget _sectionBody(String s) {
    if (s == 'guides') return _guidesCompact();
    final Widget calculator;
    switch (s) {
      case 'ejrat': calculator = _ejrat(); break;
      case 'dep': calculator = _dep(); break;
      case 'speed': calculator = _speed(); break;
      case 'fee': calculator = _fee(); break;
      default: calculator = _guidesCompact();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_formulaGuide(s), const SizedBox(height: 12), calculator],
    );
  }

  Widget _formulaGuide(String section) {
    final guidance = <String, List<String>>{
      'ejrat': [
        'مبنای برآورد، ارزش روز خودرو و تعداد روزهایی است که خودرو از چرخه استفاده خارج بوده است.',
        'فرمول محاسبه: ارزش روز خودرو × نرخ روزانه انتخاب‌شده × تعداد روزهای توقف.',
        'نرخ را متناسب با نوع خودرو انتخاب کنید؛ نتیجه صرفاً برآورد اولیه است و با مدارک پرونده و نظر کارشناس قابل بررسی خواهد بود.',
      ],
      'dep': [
        'ابتدا ارزش روز خودرو را وارد کنید؛ سپس قطعه آسیب‌دیده، شدت خسارت و سن خودرو را مشخص کنید.',
        'در حالت عادی، ضریب قطعه و شدت خسارت در ضریب سن خودرو اعمال می‌شود: ارزش روز × ضریب قطعه × ضریب شدت × ضریب سن ÷ ۴۰۰.',
        'سقف محاسبه معمول، ۲۰ درصد ارزش روز خودرو است. در صورت انتخاب «تعویض اتاق»، ضریب ۲۰ درصد با ضریب سن خودرو تعدیل می‌شود و برای خودروی مدل سال، سقف ۲۰ درصد ارزش روز اعمال می‌شود.',
      ],
      'speed': [
        'سرعت از روی مسافت خط ترمز، ضریب اصطکاک سطح، وضعیت لاستیک، نوع ترمز و شیب مسیر برآورد می‌شود.',
        'مبنای فیزیکی محاسبه، رابطه انرژی ترمز است: سرعت اولیه = ریشه دومِ (۲ × شتاب مؤثر ترمز × مسافت خط ترمز).',
        'برای تبدیل متر بر ثانیه به کیلومتر بر ساعت، عدد در ۳٫۶ ضرب می‌شود. زمان واکنش برای برآورد مسافت واکنش و فاصله کل توقف جداگانه نمایش داده می‌شود.',
        'ورودی‌های صحنه تصادف و شرایط واقعی خودرو می‌توانند نتیجه را تغییر دهند؛ عدد خروجی به‌تنهایی اثبات قطعی سرعت نیست.',
      ],
      'fee': [
        'مبنای دستمزد تا ارزش موضوع ۵۰ میلیون تومان، برای یک موضوع ۲ میلیون تومان و برای انتخاب دو یا سه موضوع ۳ میلیون تومان است.',
        'برای ارزش بیش از ۵۰ میلیون تومان، درصد هر بازه فقط روی مازاد همان بازه و به‌صورت پلکانی اعمال می‌شود؛ سقف دستمزد ۱۳۵ میلیون تومان است.',
        'در صورت انتخاب هیأت کارشناسی، ۳۰ درصد از مبلغ محاسبه‌شده کسر می‌شود.',
      ],
    };
    final lines = guidance[section] ?? const <String>[];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('راهنمای فرمول و نحوه محاسبه', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          ...lines.map((line) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('• $line', textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Peyda', fontSize: 12, height: 1.8)),
          )),
        ],
      ),
    );
  }
  Widget _guidesCompact()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[_guideCardCompact('کلیه دستورالعمل‌های کارشناسی (PDF)','مرجع کامل دستورالعمل‌های کارشناسی خودرو',_openPdf),const SizedBox(height:12),_guideCardCompact('دستورالعمل حوزه وسایل نقلیه (مواد ۳۱ و ۳۲)','تعرفه و موضوعات تخصصی خودرو',_openArticles),const SizedBox(height:12),_guideCardCompact('دستورالعمل بیمه در حوزه محاسبه افت قیمت','راهنمای بیمه و محاسبه افت قیمت',_openInsurance)]);
  Widget _guideCardCompact(String title,String subtitle,VoidCallback onTap)=>Material(color:Theme.of(context).cardColor,borderRadius:BorderRadius.circular(16),child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(16),child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontFamily:'Peyda',fontSize:15,fontWeight:FontWeight.w700)),const SizedBox(height:7),Text(subtitle,style:TextStyle(fontFamily:'Peyda',fontSize:12,color:Theme.of(context).textTheme.bodySmall?.color)),const SizedBox(height:8),const Text('برای مشاهده کلیک کنید',style:TextStyle(fontFamily:'Peyda',fontSize:11,color:AppColors.primary))]))));
  Widget _menuCard(String section, String title, String subtitle, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExpertCalculationsScreen(section: section))),
          child: Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: color.withOpacity(.13), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: Row(
              children: [
                Container(width: 58, height: 58, decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: color, size: 30)),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 7),
                  Text(subtitle, style: TextStyle(fontFamily: 'Peyda', fontSize: 12, height: 1.6, color: Theme.of(context).textTheme.bodySmall?.color)),
                ])),
                Icon(Icons.arrow_forward_ios_rounded, color: color, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Widget _header()=>Container(padding:const EdgeInsets.all(18),margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF23468C),Color(0xFF3566B5)]),borderRadius:BorderRadius.circular(18)),child:const Text('پنل جامع محاسبات کارشناسی\nتمام محاسبه‌گرها و فرمول‌های تخصصی خودرو',style:TextStyle(fontFamily:'Peyda',color:Colors.white,fontSize:18,height:1.8,fontWeight:FontWeight.w700)));
  Widget _ejrat()=>Card(
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(.35))),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Container(width: 42,height: 42,decoration: BoxDecoration(color: const Color(0xFF6D28D9).withOpacity(.10),borderRadius: BorderRadius.circular(13)),child: const Icon(Icons.calculate_outlined,color: Color(0xFF6D28D9))), const SizedBox(width: 12), const Expanded(child: Text('محاسبه اجرت‌المثل خودرو',style: TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:16)))]),
        const SizedBox(height: 18),
        input('ارزش روز خودرو (تومان)',carValue,hint:'مثلاً 500,000,000'),
        select('نوع خودرو',rate,[item('passenger','سواری و پیکاپ'),item('taxi','تاکسی، وانت، ون'),item('heavy','سنگین و نیمه‌سنگین، اتوبوس')],(v)=>rate=v),
        input('تعداد روزهای توقف',days,hint:'مثلاً 30'),
        const SizedBox(height: 4),
        const Text('درصد محاسبه',textAlign:TextAlign.right,style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700,fontSize:14)),
        const SizedBox(height: 6),
        ...[
          (0.003,'۰٫۰۳٪','سه‌صدم درصد'),
          (0.005,'۰٫۰۵٪','پنج‌صدم درصد'),
          (0.007,'۰٫۰۷٪','هفت‌صدم درصد'),
        ].map((option)=>Container(
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: ratePercent==option.$1 ? const Color(0xFF6D28D9).withOpacity(.07) : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ratePercent==option.$1 ? const Color(0xFF6D28D9) : Theme.of(context).dividerColor.withOpacity(.4)),
          ),
          child: CheckboxListTile(
            dense:true, contentPadding: const EdgeInsets.symmetric(horizontal:10),
            value: ratePercent==option.$1,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(option.$2,style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),
            subtitle: Text(option.$3,style:const TextStyle(fontFamily:'Peyda',fontSize:11)),
            onChanged:(v)=>setState(()=>ratePercent=v==true?option.$1:null),
          ),
        )),
        const SizedBox(height: 10),
        SizedBox(height:50,child:ElevatedButton.icon(
          onPressed: isEjratLoading ? null : calcEjrat,
          icon:const Icon(Icons.calculate_outlined),
          label: Text(isEjratLoading ? 'در حال محاسبه...' : 'محاسبه اجرت‌المثل',style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),
          style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFF6D28D9),foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),
        )),
        if (ejratError.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(ejratError, style: const TextStyle(fontFamily: 'Peyda', color: Colors.red, fontSize: 12))),
        const SizedBox(height: 14),
        Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF6D28D9).withOpacity(.08),borderRadius:BorderRadius.circular(14)),child:Column(children:[
          const Text('مبلغ برآوردی اجرت‌المثل',style:TextStyle(fontFamily:'Peyda',fontSize:13)),
          const SizedBox(height:6),
          Text('${money(ejrat)} تومان',style:const TextStyle(fontFamily:'Peyda',fontSize:22,fontWeight:FontWeight.w900,color:Color(0xFF6D28D9))),
          const SizedBox(height:4),
          const Text('ارزش روز خودرو × نرخ روزانه × تعداد روز توقف',textAlign:TextAlign.center,style:TextStyle(fontFamily:'Peyda',fontSize:11)),
        ])),
        const SizedBox(height:16),
        Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.55),borderRadius:BorderRadius.circular(14)),child:const Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text('راهنمای محاسبه',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:14)),
          SizedBox(height:8),
          Text('اجرت‌المثل بر اساس ارزش روز خودرو، سن یا مدل، سالم یا فرسوده بودن، میزان کیلومتر کارکرد، تجاری یا شخصی بودن و آماده‌به‌کار بودن یا توقف در پارکینگ برآورد می‌شود.',style:TextStyle(fontFamily:'Peyda',height:1.8,fontSize:12)),
          SizedBox(height:8),
          Text('نرخ‌های متداول پیشنهادی در نمونه:',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700,fontSize:12)),
          SizedBox(height:5),
          Text('• خودروهای شخصی و پیکاپ: ۰٫۳ تا ۰٫۵ درصد\n• تاکسی، ون و وانت: ۰٫۵ تا ۰٫۷ درصد\n• خودروهای سنگین و نیمه‌سنگین، اتوبوس و مینی‌بوس: ۰٫۵ تا ۰٫۷ درصد',style:TextStyle(fontFamily:'Peyda',height:1.9,fontSize:12)),
          SizedBox(height:6),
          Text('این خروجی برآورد اولیه است و جایگزین نظر کارشناس رسمی با بررسی وضعیت واقعی خودرو نیست.',style:TextStyle(fontFamily:'Peyda',fontSize:11,height:1.7,fontWeight:FontWeight.w600)),
        ])),
      ]),
    ),
  );
Widget _dep()=>Card(child:ExpansionTile(title:const Text('محاسبه افت قیمت وسیله نقلیه',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),children:[Padding(padding:const EdgeInsets.all(14),child:Column(children:[input('ارزش روز خودرو (تومان)',price),CheckboxListTile(contentPadding:EdgeInsets.zero,dense:true,value:roomReplacement,controlAffinity:ListTileControlAffinity.leading,title:const Text('تعویض اتاق (ضریب ۲۰٪ ارزش روز خودرو)',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),subtitle:const Text('در صورت انتخاب، ضریب ۲۰ درصد با توجه به سن خودرو تعدیل می‌شود.',style:TextStyle(fontFamily:'Peyda',fontSize:11)),onChanged:(v)=>setState(()=>roomReplacement=v??false)),if (!roomReplacement) select('قطعه آسیب‌دیده',part,factors.keys.map((k)=>item(k,{'1':'سقف','2':'کلاف','3':'ستون','4':'درب موتور','5':'سینی جلو','6':'شاسی جلو','7':'گلگیر جلو','8':'درب جلو','9':'درب عقب','10':'رکاب','11':'گلگیر عقب','12':'درب صندوق','13':'سینی عقب','14':'سینی کف صندوق','15':'شاسی عقب','16':'کف اتاق','17':'بلوک سیلندر'}[k]!)).toList(),(v)=>part=v),select('شدت خسارت',severity,[item('0','جزئی'),item('1','متوسط'),item('2','شدید')],(v)=>severity=v),select('سن خودرو (مدل)',age,[item('3','مدل سال (۰ سال)'),...['2.9','2.8','2.7','2.6','2.5','2.4','2.3','2.2','2.1','2.05'].asMap().entries.map((e)=>item(e.value,'تا ${e.key+1} سال پایین‌تر')),item('2.03','بیش از ۱۰ سال پایین‌تر')],(v)=>age=v),ElevatedButton(onPressed:(){setState(calcDep);},child:const Text('محاسبه',style:TextStyle(fontFamily:'Peyda'))),result('مبلغ افت قیمت', '${money(depreciation)} تومان')]))]));
  Widget _speed()=>Card(child:ExpansionTile(title:const Text('محاسبه سرعت در کارشناسی تصادفات',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),children:[Padding(padding:const EdgeInsets.all(14),child:Column(children:[select('نوع جاده و شرایط سطح',surface,[item('.8','آسفالت خشک (ضریب ۰.۸)'),item('.5','آسفالت خیس (ضریب ۰.۵)'),item('.3','برفی (ضریب ۰.۳)'),item('.15','یخی (ضریب ۰.۱۵)')],(v)=>surface=v),input('مسافت خط ترمز (متر)',skid),input('درصد شیب جاده (٪)',slope),select('نوع شیب',slopeType,[item('uphill','سربالایی'),item('downhill','سرپایینی'),item('flat','مسطح')],(v)=>slopeType=v),select('سیستم ترمز',abs,[item('1','مجهز به ABS'),item('0','فاقد ABS')],(v)=>abs=v),select('وضعیت لاستیک',tire,[item('1','سالم (ضریب ۱.۰)'),item('.85','فرسوده (ضریب ۰.۸۵)'),item('.7','لاستیک زمستانی (ضریب ۰.۷۰)')],(v)=>tire=v),input('زمان واکنش راننده (ثانیه)',reaction),input('مسافت پرتاب افقی (اختیاری)',launchDistance),input('ارتفاع پرتاب (اختیاری)',launchHeight),ElevatedButton(onPressed:(){setState(calcSpeed);},child:const Text('محاسبه',style:TextStyle(fontFamily:'Peyda'))),if(speedError.isNotEmpty)Text(speedError,style:const TextStyle(fontFamily:'Peyda',color:Colors.red)),result('سرعت خودرو در لحظه شروع ترمز','${money(speed*3.6)} کیلومتر بر ساعت'),result('سرعت بر حسب متر بر ثانیه','${speed.toStringAsFixed(1)} m/s'),result('ضریب اصطکاک موثر',((double.tryParse(surface??'0')??0)*(double.tryParse(tire??'0')??0)*(abs=='1'?1.1:1)).toStringAsFixed(2)),result('مسافت واکنش','${(speed*val(reaction)).toStringAsFixed(1)} متر'),result('مسافت کل توقف','${(speed*val(reaction)+val(skid)).toStringAsFixed(1)} متر'),if(val(launchDistance)>0)result('سرعت تخمینی از پرتابه','${(val(launchDistance)*math.sqrt(9.81/(2*(val(launchHeight)>0?val(launchHeight):1)))*3.6).toStringAsFixed(1)} km/h')]))]));
  Widget _fee()=>Card(child:ExpansionTile(title:const Text('محاسبه دستمزد کارشناسی',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),children:[Padding(padding:const EdgeInsets.all(14),child:Column(children:[input('ارزش موضوع کارشناسی (تومان)',baseValue),CheckboxListTile(value:panel,onChanged:(v){setState((){panel=v??false;});},title:const Text('هیات کارشناسی (۳۰٪ تخفیف)',style:TextStyle(fontFamily:'Peyda',fontSize:12))),CheckboxListTile(value:originality,onChanged:(v){setState((){originality=v??false;});},title:const Text('تعیین اصالت خودرو',style:TextStyle(fontFamily:'Peyda')),),CheckboxListTile(value:accident,onChanged:(v){setState((){accident=v??false;});},title:const Text('تعیین علت تصادف و مقصر',style:TextStyle(fontFamily:'Peyda'))),CheckboxListTile(value:tonnage,onChanged:(v){setState((){tonnage=v??false;});},title:const Text('تعیین تناژ و مدل',style:TextStyle(fontFamily:'Peyda'))),ElevatedButton(onPressed:(){setState(calcFee);},child:const Text('محاسبه',style:TextStyle(fontFamily:'Peyda'))),result('دستمزد ارزش موضوع','${money(baseFee)} تومان'),result('تخفیف هیات','-${money(discount)} تومان'),result('مبلغ نهایی','${money(finalFee)} تومان'),]))]));
  Widget _guides()=>Card(child:ExpansionTile(title:const Text('دستورالعمل‌های کارشناسی و مواد قانونی',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w700)),children:[ListTile(onTap:_openPdf, leading:Text('📥'),title:Text('کلیه دستورالعمل‌های کارشناسی (PDF)',style:TextStyle(fontFamily:'Peyda')),subtitle:Text('مرجع دستورالعمل‌های کارشناسی خودرو',style:TextStyle(fontFamily:'Peyda'))),ListTile(onTap:_openArticles, leading:Text('📖'),title:Text('دستورالعمل حوزه وسایل نقلیه (مواد ۳۱ و ۳۲)',style:TextStyle(fontFamily:'Peyda')),subtitle:Text('تعرفه و موضوعات تخصصی خودرو',style:TextStyle(fontFamily:'Peyda'))),ListTile(onTap:_openInsurance, leading:Text('🛡️'),title:Text('دستورالعمل بیمه در حوزه محاسبه افت قیمت',style:TextStyle(fontFamily:'Peyda')))]));
  Future<void> _openPdf() async { final uri = Uri.parse('https://static.accpress.com/file/@ACCPress574.pdf'); if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication); }
  Future<void> _openArticles() async { if (!mounted) return; Navigator.push(context, MaterialPageRoute(builder: (_) => const _VehicleArticlesPage())); }
  Future<void> _openInsurance() async { final uri = Uri.parse('https://B2n.ir/bz6268'); if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication); }
  @override void dispose(){for(final c in [carValue,days,price,skid,slope,reaction,launchDistance,launchHeight,baseValue]){c.dispose();}super.dispose();}
}

// فرم‌های این صفحه عمداً به‌صورت ثابت باز هستند؛ هر ابزار در صفحه مستقل خود نمایش داده می‌شود.
class ExpansionTile extends StatelessWidget {
  final Widget title;
  final List<Widget> children;
  final bool initiallyExpanded;
  const ExpansionTile({Key? key, required this.title, required this.children, this.initiallyExpanded = true}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.06), blurRadius: 14, offset: const Offset(0, 5))],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Peyda', fontSize: 17), child: title),
            const SizedBox(height: 18),
            ...children,
          ]),
        ),
      ),
    );
  }
}

class _VehicleArticlesPage extends StatelessWidget {
  const _VehicleArticlesPage();

  Widget section(BuildContext context, String title, String badge, List<String> items, List<String> notes) {
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.20), blurRadius: 12)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 6),
        Text(badge, style: TextStyle(fontFamily: 'Peyda', color: Theme.of(context).textTheme.bodySmall?.color)),
        const SizedBox(height: 16),
        ...items.asMap().entries.map((e) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${e.key + 1}. ${e.value}', textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Peyda', height: 1.8)))),
        ...notes.map((n) => Container(width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF263449) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)), child: Text(n, style: TextStyle(fontFamily: 'Peyda', height: 1.8, color: Theme.of(context).textTheme.bodyMedium?.color)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دستورالعمل حوزه وسایل نقلیه (مواد ۳۱ و ۳۲)', style: TextStyle(fontFamily: 'Peyda', fontSize: 15)), backgroundColor: AppColors.primary, foregroundColor: Colors.white),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        section(context, 'ماده ۳۱', 'وسایل نقلیه موتوری زمینی',
          ['رسیدگی به اصالت خودرو ۲۰,۰۰۰,۰۰۰ ریال، در صورتی که موضوع کارشناسی صرفاً همین موضوع باشد؛ در غیر این صورت تعرفه این بند مستهلک در سایر بندها بوده و دستمزد جداگانه پرداخت نمی‌شود.', 'رسیدگی و تعیین علت تصادف و مقصر یا مقصران، ۲۰,۰۰۰,۰۰۰ ریال.', 'اظهارنظر فنی تعیین تناژ و مدل، ۲۰,۰۰۰,۰۰۰ ریال.'],
          ['تبصره ۱: در صورتی که تعیین اصالت، تناژ، مدل، علت تصادف و مقصر یا مقصران مربوط به یک خودرو باشد، حداکثر دستمزد ۳۰,۰۰۰,۰۰۰ ریال است.', 'تبصره ۲: ارزیابی و تعیین خسارت وسایل نقلیه موتوری زمینی طبق ماده ۱۱ تعرفه است.', 'تبصره ۳: دستمزد هر خودرو جداگانه محاسبه و حداکثر دستمزد مجموع بندها ۷۰,۰۰۰,۰۰۰ ریال است.']),
        section(context, 'ماده ۳۲', 'وسایل نقلیه دریایی، غواصی و حمل و نقل',
          ['برای دعاوی مربوط به حمل و نقل، با توجه به مبلغ خواسته مطابق ماده ۱۱ است.', 'تعیین ارزش وسایل نقلیه آبی بر اساس ماده ۱۱ این تعرفه است.', 'در تصادم بین قایق‌های تفریحی و مسافربری در آب‌های داخلی، در هر مورد ۲۰,۰۰۰,۰۰۰ ریال.', 'در تصادم بین شناورها، برای ظرفیت کمتر از ۵۰۰ تن مبلغ ۳۵,۰۰۰,۰۰۰ ریال و برای ظرفیت بالاتر از ۵۰۰ تن مبلغ ۷۰,۰۰۰,۰۰۰ ریال است.', 'در مورد غواصی و عملیات زیرآبی، ماده ۹ تعرفه ملاک عمل است.'],
          ['تبصره ۱: هزینه تهیه و اجاره لوازم خاص جداگانه پرداخت می‌شود.', 'تبصره ۲: دستمزد تعیین خسارت وسایل نقلیه هوایی، ریلی و زمینی برابر ماده ۱۱ است.', 'تبصره ۳: هزینه لوازم خاص جداگانه محاسبه می‌شود.']),
      ]),
    );
  }
}
