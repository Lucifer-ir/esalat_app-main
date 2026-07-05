// lib/screens/info_pages.dart
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_theme.dart';

// یک کلاس پایه برای ساخت صفحات اطلاعاتی
class InfoPage extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<InfoSection> sections;

  const InfoPage({Key? key, required this.title, required this.icon, required this.sections}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: isDark ? Colors.white : AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sections.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          return _buildSectionCard(sections[index], isDark, theme);
        },
      ),
    );
  }

  Widget _buildSectionCard(InfoSection section, bool isDark, ThemeData theme) {
    // استخراج شماره تلفن از محتوا
    String? extractedPhone = _extractPhoneNumber(section.content);
    bool isPhoneNumber = extractedPhone != null;
    bool isLink = section.content.contains('www.') || section.content.contains('http');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withOpacity(0.3) : Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(section.icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  section.heading,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (section.isClickable && section.onTap != null)
            GestureDetector(
              onTap: section.onTap,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        section.content,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 14,
                          height: 1.8,
                          color: Colors.blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: Colors.blue.withOpacity(0.6),
                    ),
                  ],
                ),
              ),
            )
          else if (isPhoneNumber)
            // نمایش شماره تلفن به صورت قابل کلیک
            GestureDetector(
              onTap: () {
                _launchPhone(extractedPhone!);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        section.content,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 14,
                          height: 1.8,
                          color: Colors.green[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.call,
                      size: 16,
                      color: Colors.green.withOpacity(0.6),
                    ),
                  ],
                ),
              ),
            )
          else
            Text(
              section.content,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                height: 1.8,
                color: isDark ? Colors.white70 : AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  // تابع استخراج شماره تلفن از متن
  String? _extractPhoneNumber(String text) {
    // پشتیبانی از فرمت‌های مختلف شماره تلفن
    final patterns = [
      r'(0|\+98|0098)?9[0-9]{9}', // شماره موبایل با فرمت های مختلف
      r'(0|\+98|0098)[1-8][0-9]{9}', // شماره ثابت
      r'0[1-8][0-9]{9}', // شماره ثابت با صفر
    ];
    
    for (var pattern in patterns) {
      final regex = RegExp(pattern);
      final match = regex.firstMatch(text);
      if (match != null) {
        String phone = match.group(0)!;
        // اگر شماره با 0 شروع نشده و با +98 یا 0098 شروع شده، آن را به فرمت مناسب تبدیل کنید
        if (phone.startsWith('+98')) {
          phone = '0' + phone.substring(3);
        } else if (phone.startsWith('0098')) {
          phone = '0' + phone.substring(4);
        }
        return phone;
      }
    }
    return null;
  }

  void _launchPhone(String phone) async {
    // حذف کاراکترهای غیرعددی از شماره (فقط اعداد و +)
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    
    // اگر شماره با 0 شروع می‌شود و + ندارد، +98 را اضافه کنید
    String finalPhone = cleanPhone;
    if (cleanPhone.startsWith('0') && !cleanPhone.startsWith('+')) {
      finalPhone = '+98' + cleanPhone.substring(1);
    }
    
    final Uri uri = Uri.parse('tel:$finalPhone');
    
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('Cannot launch phone: $uri');
        // تلاش با فرمت ساده تر
        final simpleUri = Uri.parse('tel:$cleanPhone');
        if (await canLaunchUrl(simpleUri)) {
          await launchUrl(simpleUri, mode: LaunchMode.externalApplication);
        }
      }
    } catch (e) {
      debugPrint('Error launching phone: $e');
    }
  }
}

// مدل داده‌ای برای بخش‌های متنی صفحات
class InfoSection {
  final String heading;
  final String content;
  final IconData icon;
  final bool isClickable;
  final VoidCallback? onTap;

  InfoSection({
    required this.heading, 
    required this.content,
    this.icon = Icons.info_outline,
    this.isClickable = false,
    this.onTap,
  });
}

// --------------------------------- صفحات مجزا ---------------------------------

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({Key? key}) : super(key: key);

  void _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('Cannot launch URL: $url');
      }
    } catch (e) {
      debugPrint('Error launching URL: $e');
    }
  }

  void _launchPhone(String phone) async {
    // حذف کاراکترهای غیرعددی از شماره (فقط اعداد و +)
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    
    // اگر شماره با 0 شروع می‌شود و + ندارد، +98 را اضافه کنید
    String finalPhone = cleanPhone;
    if (cleanPhone.startsWith('0') && !cleanPhone.startsWith('+')) {
      finalPhone = '+98' + cleanPhone.substring(1);
    }
    
    final Uri uri = Uri.parse('tel:$finalPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('Cannot launch phone: $phone');
      }
    } catch (e) {
      debugPrint('Error launching phone: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return InfoPage(
      title: 'درباره ما',
      icon: Icons.info_outline,
      sections: [
        InfoSection(
          heading: 'اپلیکیشن اصالت خودرو',
          icon: Icons.web,
          content: 'وب اپلیکیشن اصالت خودرو ابزاری جامع برای اشتراک گذاری و دانش افزایی اطلاعات و مشخصات فنی خودروهای داخلی و خارجی می باشد. این برنامه با هدف تسهیل دسترسی به مشخصات فنی خودروها و کمک به متخصصین حوزه کارشناسی خودرو طراحی شده است.\n\nهرگونه بهره‌برداری غیر قانونی و بارگذاری موضوعات برخلاف قوانین جاری کشور ممنوع و مسئولیت آن بر عهده شخص مرتکب است.',
        ),
        InfoSection(
          heading: 'وبسایت',
          icon: Icons.public,
          content: 'www.esalatcar.ir',
          isClickable: true,
          onTap: () => _launchUrl('https://www.esalatcar.ir'),
        ),
        InfoSection(
          heading: 'توسعه‌دهنده',
          icon: Icons.code,
          content: 'محمد بیرامی جم',
        ),
        InfoSection(
          heading: 'شماره تماس توسعه‌دهنده',
          icon: Icons.phone,
          content: '📱 ۰۹۰۰۱۹۰۵۰۸۸',
          isClickable: true,
          onTap: () => _launchPhone('09001905088'),
        ),
        InfoSection(
          heading: 'وبسایت توسعه‌دهنده',
          icon: Icons.web,
          content: 'websera.ir',
          isClickable: true,
          onTap: () => _launchUrl('https://websera.ir'),
        ),
        InfoSection(
          heading: 'نسخه برنامه',
          icon: Icons.info_outline,
          content: 'نسخه 2.0.1۰',
        ),
      ],
    );
  }
}

class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({Key? key}) : super(key: key);

  void _launchPhone(String phone) async {
    // حذف کاراکترهای غیرعددی از شماره (فقط اعداد و +)
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    
    // اگر شماره با 0 شروع می‌شود و + ندارد، +98 را اضافه کنید
    String finalPhone = cleanPhone;
    if (cleanPhone.startsWith('0') && !cleanPhone.startsWith('+')) {
      finalPhone = '+98' + cleanPhone.substring(1);
    }
    
    final Uri uri = Uri.parse('tel:$finalPhone');
    
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('Cannot launch phone: $uri');
      }
    } catch (e) {
      debugPrint('Error launching phone: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return InfoPage(
      title: 'تماس با ما',
      icon: Icons.headset_mic_outlined,
      sections: [
        InfoSection(
          heading: 'ارتباط با ما',
          icon: Icons.phone,
          content: '📞 ۰۹۳۷۲۵۲۱۱۴۵',
          isClickable: true,
          onTap: () => _launchPhone('09372521145'),
        ),
        InfoSection(
          heading: 'پشتیبانی',
          icon: Icons.support_agent,
          content: 'تنها راه ارتباطی ما از طریق شماره تماس فوق می‌باشد.\n\nساعات پاسخگویی:\nشنبه تا پنجشنبه\nساعت 12 الی 18',
        ),
        InfoSection(
          heading: 'ایمیل',
          icon: Icons.email_outlined,
          content: 'پشتیبانی از طریق ایمیل نیز امکان‌پذیر است:\nsupport@esalatcar.ir',
        ),
      ],
    );
  }
}

class PrivacySecurityScreen extends StatelessWidget {
  const PrivacySecurityScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InfoPage(
      title: 'حریم خصوصی و امنیت',
      icon: Icons.security_outlined,
      sections: [
        InfoSection(
          heading: 'محافظت از داده‌ها',
          icon: Icons.lock_outline,
          content: 'ما به حریم خصوصی کاربران خود احترام می‌گذاریم. اطلاعات شخصی شما (مانند شماره موبایل) تنها برای احراز هویت و ارائه خدمات استفاده می‌شود و هرگز به شخص ثالث فروخته یا منتقل نخواهد شد.',
        ),
        InfoSection(
          heading: 'امنیت تراکنش‌ها',
          icon: Icons.verified,
          content: 'تمامی ارتباطات بین اپلیکیشن شما و سرورهای ما از طریق پروتکل‌های رمزنگاری شده (SSL/HTTPS) انجام می‌شود تا از شنود اطلاعات جلوگیری شود.',
        ),
        InfoSection(
          heading: 'رمز عبور برنامه',
          icon: Icons.password_outlined,
          content: 'شما می‌توانید با تنظیم رمز عبور در بخش حساب کاربری، از ورود افراد غیرمجاز به اپلیکیشن خود جلوگیری کنید. این رمز به صورت محلی روی دستگاه شما ذخیره می‌شود.',
        ),
        InfoSection(
          heading: 'دسترسی‌های اپلیکیشن',
          icon: Icons.phone_android,
          content: 'این اپلیکیشن تنها به حداقل دسترسی‌های لازم (دسترسی به اینترنت برای ارسال درخواست‌ها) نیاز دارد و هیچ دسترسی غیرضروری به مخاطبین، گالری یا موقعیت مکانی شما ندارد.',
        ),
      ],
    );
  }
}

class FAQScreen extends StatelessWidget {
  const FAQScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InfoPage(
      title: 'سوالات متداول',
      icon: Icons.question_answer_outlined,
      sections: [
        InfoSection(
          heading: 'چگونه اشتراک خود را فعال کنم؟',
          icon: Icons.shopping_bag_outlined,
          content: 'پس از ثبت‌نام در اپلیکیشن، جهت دسترسی به امکانات لازم است از طریق بخش "خرید اشتراک" نسبت به تهیه اشتراک اقدام نمایید.',
        ),
        InfoSection(
          heading: 'اطلاعات خودروها از کجا می‌آید؟',
          icon: Icons.storage,
          content: 'اطلاعات خودروها توسط متخصصین و کارشناسان حوزه خودرو جمع‌آوری و ثبت می‌شود و به مرور زمان تکمیل خواهد شد.',
        ),
        InfoSection(
          heading: 'چگونه می‌توانم خودرو جدید ثبت کنم؟',
          icon: Icons.add_circle_outline,
          content: 'از صفحه اصلی اپلیکیشن روی دکمه "ثبت خودرو جدید" بزنید و اطلاعات خودرو را وارد کنید. پس از تایید، خودرو به لیست خودروهای شما اضافه می‌شود.',
        ),
        InfoSection(
          heading: 'چرا کد تایید برای من ارسال نمی‌شود؟',
          icon: Icons.sms_failed,
          content: 'لطفاً مطمئن شوید شماره موبایل را به درستی وارد کرده‌اید و گوشی شما آنتن شبکه موبایل دارد. همچنین پیامک‌های تبلیغاتی گوشی خود را غیرمسدود کنید.',
        ),
        InfoSection(
          heading: 'آیا استفاده از برنامه رایگان است؟',
          icon: Icons.money_off,
          content: 'استفاده از بخش استعلامات رسمی رایگان است. برای استفاده از سایر بخش‌ها نیاز به خرید اشتراک دارید.',
        ),
        InfoSection(
          heading: 'چگونه رمز عبور برنامه را تنظیم کنم؟',
          icon: Icons.security,
          content: 'از طریق بخش "حساب کاربری" و سپس "تنظیمات امنیتی" می‌توانید رمز عبور برای ورود به برنامه تنظیم کنید.',
        ),
      ],
    );
  }
}

class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InfoPage(
      title: 'اطلاعات برنامه',
      icon: Icons.info_outline,
      sections: [
        InfoSection(
          heading: 'نام برنامه',
          icon: Icons.apps,
          content: 'اصالت خودرو',
        ),
        InfoSection(
          heading: 'نسخه',
          icon: Icons.code,
          content: '۱.۰.۰',
        ),
        InfoSection(
          heading: 'ساخته شده با',
          icon: Icons.flutter_dash,
          content: 'Flutter & Dart',
        ),
        InfoSection(
          heading: 'وبسایت',
          icon: Icons.public,
          content: 'www.esalatcar.ir',
          isClickable: true,
          onTap: () {
            final Uri url = Uri.parse('https://www.esalatcar.ir');
            canLaunchUrl(url).then((value) {
              if (value) launchUrl(url, mode: LaunchMode.externalApplication);
            });
          },
        ),
      ],
    );
  }
}