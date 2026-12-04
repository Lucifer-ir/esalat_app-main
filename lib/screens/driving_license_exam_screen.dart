import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class DrivingLicenseExamScreen extends StatefulWidget {
  const DrivingLicenseExamScreen({super.key});
  @override
  State<DrivingLicenseExamScreen> createState() => _DrivingLicenseExamScreenState();
}

class _DrivingLicenseExamScreenState extends State<DrivingLicenseExamScreen> {
  static const primary = Color(0xFF1976D2);
  static const bank = <List<dynamic>>[
    ['تابلوی «ایست» چه شکلی دارد؟',['مثلث','دایره','هشت‌ضلعی','مستطیل'],2],
    ['تابلوهای مثلثی با حاشیه قرمز معمولاً بیانگر چه مفهومی هستند؟',['هشدار خطر','معرفی مسیر','محل پارک','پایان محدودیت'],0],
    ['تابلوهای دایره‌ای آبی معمولاً چه مفهومی دارند؟',['هشدار','دستور الزامی','ممنوعیت توقف','پایان راه'],1],
    ['تابلوی «ورود ممنوع» چه مفهومی دارد؟',['توقف آزاد است','عبور با سرعت کم مجاز است','عبور خودروهای سبک مجاز است','ورود از مسیر مشخص‌شده ممنوع است'],3],
    ['رنگ زرد یا نارنجی در علائم موقت کارگاهی نشان‌دهنده چیست؟',['عملیات راهسازی یا تغییرات موقت مسیر','محل استراحت','پایان آزادراه','پارکینگ عمومی'],0],
    ['تابلوی «دور زدن ممنوع» چه مفهومی دارد؟',['انجام گردش U یا دور زدن ممنوع است','فقط دور زدن مجاز است','گردش به راست ممنوع است','سبقت ممنوع است'],0],
    ['تابلوی «سبقت ممنوع» چه مفهومی دارد؟',['سبقت‌گرفتن از وسایل نقلیه ممنوع است','سبقت فقط برای کامیون مجاز است','پایان ممنوعیت سبقت است','عبور خودرو سواری ممنوع است'],0],
    ['تابلوی محل پارک چگونه شناخته می‌شود؟',['مربع آبی با حرف P سفید','دایره قرمز با حرف P','مثلث قرمز با حرف H','دایره سفید با دو خط قرمز'],0],
    ['تابلوی بیمارستان چه شکلی دارد؟',['مربع یا مستطیل آبی با حرف H سفید','دایره قرمز با حرف H','مثلث قرمز با حرف P','دایره آبی با عدد ۳۰'],0],
    ['دایره سفید با چند خط مورب سیاه چه مفهومی دارد؟',['پایان تمام محدودیت‌های قبلی','شروع محدودیت سرعت','سبقت ممنوع','توقف مطلقاً ممنوع'],0],
    ['در تقاطع هم‌عرض بدون علامت، حق تقدم با کدام خودرو است؟',['خودروی سمت چپ','خودروی سمت راست','خودروی سنگین‌تر','خودروی سریع‌تر'],1],
    ['هنگام ورود از راه فرعی به راه اصلی، حق تقدم با کدام خودرو است؟',['خودروی راه فرعی','خودروی بزرگتر','خودروی در حال حرکت در راه اصلی','خودرویی که بوق می‌زند'],2],
    ['در میدان فاقد علائم تعیین‌کننده متفاوت، حق تقدم با کدام خودرو است؟',['خودروی در حال حرکت داخل میدان','خودروی در حال ورود','خودروی دارای سرعت بیشتر','خودروی دارای ابعاد بزرگتر'],0],
    ['در صورت مغایرت دستور پلیس با چراغ راهنمایی، از کدام باید پیروی کرد؟',['چراغ راهنمایی','خط‌کشی خیابان','تصمیم سایر رانندگان','دستور پلیس'],3],
    ['هنگام خروج خودرو از پارک، حق تقدم با چه کسی است؟',['خودروی خارج‌شونده از پارک','وسایل نقلیه در حال حرکت در مسیر','خودروی گران‌تر','خودروی دارای چراغ روشن'],1],
    ['هنگام نزدیک شدن آمبولانس در مأموریت با علائم هشدار فعال چه باید کرد؟',['با رعایت ایمنی مسیر عبور را باز کرد','سرعت را افزایش داد','پشت آمبولانس حرکت کرد','مسیر را مسدود کرد'],0],
    ['در راه‌های کوهستانی حق تقدم با کدام راننده است؟',['راننده‌ای که در جهت سرازیری حرکت می‌کند','راننده‌ای که در جهت سربالایی حرکت می‌کند','راننده‌ای که وسیله نقلیه سنگین‌تری دارد','راننده‌ای که سرعت بیشتری دارد'],1],
    ['چراغ قرمز چشمک‌زن به چه معناست؟',['افزایش سرعت','توقف کامل و ادامه حرکت پس از اطمینان از ایمنی','عبور بدون توقف','گردش اجباری'],1],
    ['چراغ زرد چشمک‌زن چه دستوری می‌دهد؟',['توقف و خاموش کردن خودرو','افزایش سرعت','عبور با احتیاط و کاهش سرعت','توقف دائمی'],2],
    ['اگر چراغ سبز باشد اما مسیر خروجی تقاطع مسدود باشد، چه باید کرد؟',['منتظر باز شدن مسیر ماند','وارد تقاطع شد','بوق ممتد زد','از مسیر مخالف عبور کرد'],0],
    ['در هوای بارانی چه تغییری در فاصله طولی لازم است؟',['کاهش فاصله','افزایش فاصله','حذف فاصله','بدون تغییر'],1],
    ['سرعت مطمئنه چگونه تعیین می‌شود؟',['بر اساس قدرت موتور','بر اساس سرعت خودروی جلویی','متناسب با شرایط راه، دید و ترافیک','بر اساس عجله راننده'],2],
    ['افزایش سرعت معمولاً چه تأثیری بر مسافت توقف خودرو دارد؟',['آن را افزایش می‌دهد','آن را کاهش می‌دهد','تأثیری ندارد','آن را به صفر می‌رساند'],0],
    ['هنگام رانندگی در مه غلیظ استفاده از کدام نور مناسب‌تر است؟',['نور بالا','چراغ خاموش','چراغ داخل خودرو','نور پایین و چراغ مه‌شکن در صورت نیاز'],3],
    ['پیش از تغییر خط عبور چه اقدامی ضروری است؟',['افزایش ناگهانی سرعت','بررسی آینه‌ها، نقطه کور و استفاده از راهنما','ترمز شدید','خاموش کردن چراغ‌ها'],1],
    ['آیا عبور از خط ممتد برای سبقت گرفتن مجاز است؟',['همیشه مجاز است','فقط در شب مجاز است','ممنوع است','برای خودروهای سبک مجاز است'],2],
    ['سبقت گرفتن در پیچ‌هایی که دید کافی ندارند چه حکمی دارد؟',['ممنوع است','با بوق زدن مجاز است','با افزایش سرعت مجاز است','فقط برای موتورسیکلت مجاز است'],0],
    ['وقتی خودروی دیگری از شما سبقت می‌گیرد چه اقدامی صحیح است؟',['افزایش سرعت','حرکت به سمت چپ','جلوگیری از سبقت','خودداری از افزایش سرعت و فراهم کردن شرایط عبور ایمن'],3],
    ['وظیفه اصلی رادیاتور خودرو چیست؟',['افزایش فشار باد لاستیک‌ها','شارژ باتری','کمک به دفع گرمای موتور','کاهش مصرف روغن ترمز'],2],
    ['کاهش بیش از حد فشار باد لاستیک‌ها چه پیامدی دارد؟',['افزایش مصرف سوخت و فرسایش لاستیک','افزایش عمر لاستیک','افزایش توان موتور','کاهش دمای موتور'],0],
    ['هنگام رانندگی در جاده لغزنده چه اقدامی مناسب است؟',['افزایش سرعت','کاهش فاصله با خودروی جلویی','ترمزگیری ناگهانی','کاهش سرعت و افزایش فاصله طولی'],3],
    ['هدف اصلی رعایت فاصله طولی چیست؟',['افزایش سرعت متوسط','ایجاد فرصت کافی برای واکنش و توقف','تسهیل استفاده از تلفن همراه','کاهش صدای موتور'],1],
    ['هنگام نزدیک شدن به محل عبور دانش‌آموزان چه باید کرد؟',['افزایش سرعت برای عبور سریع','کاهش سرعت و آمادگی برای توقف','استفاده مداوم از بوق','سبقت از خودروهای جلویی'],1],
    ['هنگام احساس خواب‌آلودگی در رانندگی، بهترین اقدام چیست؟',['افزایش صدای موسیقی','افزایش سرعت','توقف در محل امن و استراحت کافی','ادامه رانندگی با شیشه باز'],2],
    ['در خیابان‌هایی که نور کافی وجود دارد، از کدام چراغ باید استفاده کرد؟',['نور بالا','تنها چراغ‌های جانبی جلو و عقب','تنها نور پایین','تمام چراغ‌های ماشین را باید خاموش نمود'],2],
    ['ورود و عبور عابرین پیاده در آزادراه‌ها چگونه است؟',['با رعایت ضوابط و مقررات مجاز است','ممنوع است','در مواقع اضطراری مجاز است','با رعایت نکات ایمنی مجاز است'],1],
    ['محدودیت‌های حرکت و سرعت در جاده‌ها به وسیله .......... تعیین می‌گردد.',['رانندگان','علایم و تابلوها','استفاده‌کنندگان از راه','افراد صلاحیت‌دار'],1],
    ['کدام مورد زیر صحیح نمی‌باشد؟',['کنترل دوره‌ای تایر زاپاس الزامی می‌باشد','عدم تنظیم چرخ‌ها در ساییدگی نامتوازن تایرها مؤثر است','یکی از نکات در خصوص سیستم ترمز کنترل روغن ترمز است','در صورتی که باد تایر بیش از حد مجاز باشد سطح اتصال تایر با زمین در بیشترین حد خود قرار می‌گیرد'],3],
    ['منظور از توقف چیست؟',['ایست وسیله نقلیه در زمان طولانی بدون حضور راننده','ایست وسیله نقلیه در زمان کوتاه','ایست وسیله نقلیه در زمان طولانی با حضور راننده','ایست وسیله نقلیه برای هر مدت ممنوع'],2],
  ];

  late List<_Run> runs;
  int selected = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    runs = List.generate(10, (_) => _newRun());
  }

  _Run _newRun() {
    final ids = List<int>.generate(bank.length, (i) => i)..shuffle(Random());
    while (ids.length < 30) {
      final extra = List<int>.generate(bank.length, (i) => i)..shuffle(Random());
      ids.addAll(extra);
    }
    return _Run(ids.take(30).toList());
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  void _startTimer() {
    timer?.cancel();
    final run = runs[selected];
    if (!run.started || run.finished) return;
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || run.finished) { t.cancel(); return; }
      setState(() {
        run.left--;
        if (run.left <= 0) { run.left = 0; run.finished = true; t.cancel(); }
      });
    });
  }

  void _switch(int i) {
    timer?.cancel();
    setState(() => selected = i);
    _startTimer();
  }

  void _start() {
    final r = runs[selected];
    setState(() { r.started = true; r.finished = false; r.left = 1200; r.index = 0; r.answers = List<int?>.filled(30, null); });
    _startTimer();
  }

  void _answer(int i) {
    final r = runs[selected];
    if (r.started && !r.finished && r.answers[r.index] == null) setState(() => r.answers[r.index] = i);
  }

  void _next() {
    final r = runs[selected];
    if (r.answers[r.index] == null) return;
    setState(() { if (r.index == 29) { r.finished = true; timer?.cancel(); } else { r.index++; } });
  }

  int _correct(_Run r) {
    var count = 0;
    for (var i = 0; i < r.ids.length; i++) {
      if (r.answers[i] == bank[r.ids[i]][2]) count++;
    }
    return count;
  }

  String _clock(int n) => (n ~/ 60).toString().padLeft(2, '0') + ':' + (n % 60).toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final run = runs[selected];
    final fg = dark ? Colors.white : const Color(0xFF17263C);
    final card = dark ? const Color(0xFF17263A) : Colors.white;
    final q = bank[run.ids[run.index]];
    final answer = run.answers[run.index];
    final correct = q[2] as int;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0D1726) : const Color(0xFFF4F7FA),
      appBar: AppBar(title: const Text('آزمون آیین‌نامه رانندگی', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)), centerTitle: true, backgroundColor: card, foregroundColor: fg, elevation: 0),
      body: SafeArea(child: Column(children: [
        SizedBox(height: 58, child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), scrollDirection: Axis.horizontal, itemCount: 10,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (_, i) => ChoiceChip(label: Text('آزمون ' + (i + 1).toString(), style: const TextStyle(fontFamily: 'Peyda', fontSize: 11)), selected: selected == i, onSelected: (_) => _switch(i), selectedColor: primary, labelStyle: TextStyle(color: selected == i ? Colors.white : fg, fontWeight: FontWeight.w700)),
        )),
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 14), child: Container(
          width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
          child: !run.started ? _intro(fg) : run.finished ? _result(run) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(_clock(run.left), style: TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.w900, color: run.left <= 120 ? Colors.red : fg)),
              Text('سؤال ' + (run.index + 1).toString() + ' از ۳۰', style: TextStyle(fontFamily: 'Peyda', color: fg, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (run.index + 1) / 30, minHeight: 6, color: primary, backgroundColor: dark ? Colors.white12 : const Color(0xFFE7ECF2))),
            const SizedBox(height: 18),
            Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(q[0] as String, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Peyda', fontSize: 17, height: 1.8, fontWeight: FontWeight.w800, color: fg)),
              const SizedBox(height: 18),
              ...List.generate(4, (i) {
                final isCorrect = i == correct;
                final isWrong = answer == i && !isCorrect;
                final color = answer == null ? (dark ? const Color(0xFF24364C) : const Color(0xFFF1F5F9)) : isCorrect ? const Color(0xFF2E7D32) : isWrong ? const Color(0xFFC62828) : (dark ? const Color(0xFF24364C) : const Color(0xFFF1F5F9));
                return Padding(padding: const EdgeInsets.only(bottom: 9), child: Material(color: color, borderRadius: BorderRadius.circular(13), child: InkWell(
                  borderRadius: BorderRadius.circular(13), onTap: answer == null ? () => _answer(i) : null,
                  child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
                    CircleAvatar(radius: 14, backgroundColor: answer != null && (isCorrect || isWrong) ? Colors.white24 : (dark ? Colors.white12 : const Color(0xFFDCE3EB)), child: Text(['الف','ب','ج','د'][i], style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: answer != null && (isCorrect || isWrong) ? Colors.white : fg))),
                    const SizedBox(width: 10), Expanded(child: Text(q[1][i] as String, style: TextStyle(fontFamily: 'Peyda', color: answer != null && (isCorrect || isWrong) ? Colors.white : fg, fontWeight: FontWeight.w600))),
                    if (answer != null && isCorrect) const Icon(Icons.check_circle, color: Colors.white),
                    if (answer != null && isWrong) const Icon(Icons.cancel, color: Colors.white),
                  ])),
                )));
              }),
            ]))),
            if (answer != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(answer == correct ? 'پاسخ شما صحیح است' : 'پاسخ صحیح با رنگ سبز مشخص شده است', style: TextStyle(fontFamily: 'Peyda', color: answer == correct ? Colors.green : Colors.red, fontWeight: FontWeight.w700))),
            SizedBox(height: 48, child: ElevatedButton(onPressed: answer == null ? null : _next, style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white), child: Text(run.index == 29 ? 'پایان آزمون' : 'سؤال بعدی', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)))),
          ]),
        ))),
      ])),
    );
  }

  Widget _intro(Color fg) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const Icon(Icons.directions_car_filled_rounded, size: 64, color: primary),
    const SizedBox(height: 14),
    Text('آزمون ' + (selected + 1).toString(), style: TextStyle(fontFamily: 'Peyda', fontSize: 22, fontWeight: FontWeight.w900, color: fg)),
    const SizedBox(height: 10),
    Text('۳۰ سؤال چهارگزینه‌ای • ۲۰ دقیقه زمان • حداکثر ۴ پاسخ اشتباه برای قبولی', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', height: 1.8, color: fg)),
    const SizedBox(height: 22),
    SizedBox(width: double.infinity, height: 50, child: ElevatedButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow_rounded), label: const Text('شروع آزمون', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white))),
  ]);

  Widget _result(_Run r) {
    final right = _correct(r);
    final wrong = 30 - right;
    final pass = wrong < 5;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(pass ? Icons.emoji_events_rounded : Icons.assignment_late_outlined, size: 64, color: pass ? Colors.green : Colors.red),
      const SizedBox(height: 12),
      Text(pass ? 'تبریک! شما قبول شدید' : 'متأسفانه مردود شدید', style: TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.w900, color: pass ? Colors.green : Colors.red)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _stat('پاسخ صحیح', right, Colors.green)),
        const SizedBox(width: 10),
        Expanded(child: _stat('پاسخ غلط', wrong, Colors.red)),
      ]),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 48, child: ElevatedButton.icon(onPressed: () { timer?.cancel(); setState(() => runs[selected] = _newRun()); }, icon: const Icon(Icons.refresh), label: const Text('شروع مجدد', style: TextStyle(fontFamily: 'Peyda')), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white))),
    ]);
  }

  Widget _stat(String label, int value, Color color) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: color.withOpacity(.10), border: Border.all(color: color.withOpacity(.35)), borderRadius: BorderRadius.circular(14)),
    child: Column(children: [Text(value.toString(), style: TextStyle(fontFamily: 'Peyda', fontSize: 28, fontWeight: FontWeight.w900, color: color)), Text(label, style: TextStyle(fontFamily: 'Peyda', color: color, fontWeight: FontWeight.w700))]),
  );
}

class _Run {
  _Run(this.ids);
  final List<int> ids;
  bool started = false;
  bool finished = false;
  int left = 1200;
  int index = 0;
  List<int?> answers = List<int?>.filled(30, null);
}
