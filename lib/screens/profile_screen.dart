import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../core/app_theme.dart';
import 'password_screen.dart';
import 'auth_screen.dart';
import 'info_pages.dart';
import 'user_info_screen.dart';
import 'subscription_screen.dart';
import 'fine_inquiry_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  final String _appPurchaseUrl = 'https://esalatcar.ir/app_purchase.php';
  
  int _daysLeft = 0;
  DateTime? _expireDate;
  bool _isActive = false;
  bool _isAppPurchased = false;
  bool _isLoading = true;
  
  String _subscriptionPrice = 'در حال بارگذاری...';
  String _appPrice = 'در حال بارگذاری...';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // هر بار که صفحه نمایش داده میشه، اطلاعات رو از سرور بگیر
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      
      if (sessionId == null) {
        setState(() => _isLoading = false);
        return;
      }
      
      // ✅ 1. دریافت اطلاعات اشتراک از api.php
      await _fetchSubscriptionInfo(sessionId);
      
      // ✅ 2. دریافت اطلاعات خرید برنامه از app_purchase.php
      await _fetchAppPurchaseInfo(sessionId);
      
      // ✅ 3. دریافت قیمت‌ها
      await _fetchPrices(sessionId);
      
    } catch (e) {
      print('❌ Error loading data: $e');
    }
    
    setState(() => _isLoading = false);
  }

  Future<void> _fetchSubscriptionInfo(String sessionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getUserInfo'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 Profile - getUserInfo Response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        
        if (data['success'] == true && data['data'] != null) {
          Map<String, dynamic> userData = data['data'];
          
          int remainingDays = userData['remaining_days'] ?? 0;
          String? expiryDateStr = userData['expiry_date'];
          
          setState(() {
            _daysLeft = remainingDays > 0 ? remainingDays : 0;
            _isActive = remainingDays > 0;
            
            if (expiryDateStr != null && expiryDateStr.isNotEmpty) {
              try {
                _expireDate = DateTime.parse(expiryDateStr);
              } catch (e) {
                _expireDate = null;
              }
            } else {
              _expireDate = null;
            }
          });
          
          // ذخیره در SharedPreferences برای استفاده‌های بعدی
          if (_expireDate != null) {
            await SharedPreferences.getInstance().then((prefs) {
              prefs.setString('subExpire', _expireDate!.toIso8601String());
            });
          }
        }
      }
    } catch (e) {
      print('❌ Error fetching subscription info: $e');
    }
  }

  Future<void> _fetchAppPurchaseInfo(String sessionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_appPurchaseUrl?action=check_app_purchase'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 Profile - check_app_purchase Response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        
        if (data['status'] == 'success') {
          int appPurchased = data['app_purchased'] ?? 0;
          
          setState(() {
            _isAppPurchased = appPurchased == 1;
          });
        }
      }
    } catch (e) {
      print('❌ Error fetching app purchase info: $e');
    }
  }

  Future<void> _fetchPrices(String sessionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getSettings'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 Profile - getSettings Response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        
        if (data['success'] == true && data['data'] != null) {
          String? subPrice = data['data']['monthly_subscription_price'];
          String? appPriceStr = data['data']['app_purchase_price'];
          
          setState(() {
            _subscriptionPrice = subPrice != null && subPrice.isNotEmpty 
                ? _formatPrice(subPrice) 
                : 'تنظیم نشده';
            _appPrice = appPriceStr != null && appPriceStr.isNotEmpty 
                ? _formatPrice(appPriceStr) 
                : 'تنظیم نشده';
          });
          
          // ذخیره در SharedPreferences
          SharedPreferences prefs = await SharedPreferences.getInstance();
          if (subPrice != null) prefs.setString('monthly_subscription_price', _subscriptionPrice);
          if (appPriceStr != null) prefs.setString('app_purchase_price', _appPrice);
        }
      }
    } catch (e) {
      print('❌ Error fetching prices: $e');
    }
  }

  String _formatPrice(String priceString) {
    try {
      int price = int.parse(priceString);
      String formatted = price.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
        (Match m) => '${m[1]},'
      );
      return '$formatted تومان';
    } catch (e) {
      return 'تنظیم نشده';
    }
  }

  void _shareApp() {
    Share.share(
      'با نصب اپلیکیشن اصالت خودرو یک کارشناس حرفه‌ای در جیب خود دارید!\n\n'
      '📲 دانلود از سایت: https://esalatcar.ir',
      subject: 'دعوت به اپلیکیشن اصالت خودرو',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0, 
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.appBarTheme.foregroundColor), 
          onPressed: () => Navigator.pop(context)
        ),
        title: Text(
          'حساب کاربری', 
          style: TextStyle(
            color: theme.appBarTheme.foregroundColor, 
            fontFamily: 'Peyda', 
            fontWeight: FontWeight.w700
          )
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // کارت اشتراک با قیمت‌ها
                    _buildSubscriptionCard(isDark, theme),
                    const SizedBox(height: 12),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.person_outline, 
                      title: 'اطلاعات کاربری', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UserInfoScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.card_membership_outlined, 
                      title: _isActive ? 'تمدید اشتراک' : 'خرید اشتراک', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SubscriptionScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.lock_outline, 
                      title: 'رمز عبور', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => _handlePasswordTap(context)
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.headset_mic_outlined, 
                      title: 'تماس با ما', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactUsScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.info_outline, 
                      title: 'درباره ما', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutUsScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.security_outlined, 
                      title: 'حریم خصوصی و امنیت', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacySecurityScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.question_answer_outlined, 
                      title: 'سوالات متداول', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FAQScreen()))
                    ),
                    const SizedBox(height: 8),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.group_outlined, 
                      title: 'معرفی اپلیکیشن به دوستان', 
                      isDark: isDark, 
                      theme: theme, 
                      onTap: _shareApp
                    ),
                    const SizedBox(height: 24),
                    
                    _buildMenuItem(
                      context, 
                      icon: Icons.exit_to_app, 
                      title: 'خروج از حساب', 
                      isDark: isDark, 
                      theme: theme, 
                      color: AppColors.danger, 
                      onTap: () => _showLogoutSheet(context)
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSubscriptionCard(bool isDark, ThemeData theme) {
    double percent = _daysLeft / 7;
    if (percent > 1.0) percent = 1.0;
    if (percent < 0.0) percent = 0.0;

    String persianExpDate = '';
    if (_expireDate != null) {
      Jalali j = Jalali.fromDateTime(_expireDate!);
      persianExpDate = "${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}";
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20)
      ),
      child: Column(
        children: [
          // دایره درصد و اطلاعات اشتراک در یک ردیف
          Row(
            children: [
              // دایره درصد
              SizedBox(
                width: 80,
                height: 80,
                child: CircularPercentIndicator(
                  radius: 40.0,
                  lineWidth: 8.0,
                  percent: _isActive ? percent : 0.0,
                  animation: true,
                  animationDuration: 1200,
                  circularStrokeCap: CircularStrokeCap.round,
                  backgroundColor: isDark ? Colors.white24 : AppColors.mattedGrey,
                  progressColor: _isActive ? AppColors.primary : AppColors.danger,
                  center: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isActive ? Icons.check_circle_outline : Icons.cancel_outlined,
                        color: _isActive ? AppColors.primary : AppColors.danger,
                        size: 20,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isActive ? '$_daysLeft روز' : 'منقضی',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: _isActive ? AppColors.primary : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // اطلاعات اشتراک
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isActive ? '✅ اشتراک شما فعال است' : '❌ اشتراک شما به پایان رسیده است',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: _isActive ? AppColors.primary : AppColors.danger,
                      ),
                    ),
                    if (persianExpDate.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'تاریخ انقضا: $persianExpDate',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: isDark ? Colors.white60 : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    // ✅ وضعیت خرید برنامه
                    Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Row(
                        children: [
                          Icon(
                            _isAppPurchased ? Icons.check_circle : Icons.cancel,
                            color: _isAppPurchased ? Colors.green : Colors.grey,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isAppPurchased ? '✅ برنامه خریداری شده' : '❌ برنامه خریداری نشده',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 12,
                              color: _isAppPurchased ? Colors.green : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // دکمه تمدید
                    if (_isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'تمدید اشتراک',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'خرید اشتراک',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          Divider(height: 1, color: isDark ? Colors.white24 : const Color(0xFFE0E0E0)),
          const SizedBox(height: 12),
          
          // قیمت‌ها
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    // رفتن به صفحه تمدید اشتراک
                    Navigator.push(context, MaterialPageRoute(builder: (_) => SubscriptionScreen()));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(isDark ? 0.15 : 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primary.withOpacity(isDark ? 0.3 : 0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.autorenew, color: AppColors.primary, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              'تمدید ماهانه',
                              style: TextStyle(
                                fontFamily: 'Peyda',
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                                color: theme.textTheme.bodyLarge?.color,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _subscriptionPrice,
                          style: const TextStyle(
                            fontFamily: 'Peyda',
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _isAppPurchased 
                        ? Colors.green.withOpacity(isDark ? 0.15 : 0.05)
                        : Colors.orange.withOpacity(isDark ? 0.15 : 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _isAppPurchased 
                          ? Colors.green.withOpacity(isDark ? 0.3 : 0.1)
                          : Colors.orange.withOpacity(isDark ? 0.3 : 0.1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isAppPurchased ? Icons.check_circle : Icons.shopping_bag_outlined,
                            color: _isAppPurchased ? Colors.green : Colors.orange,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isAppPurchased ? 'خریداری شده' : 'خرید اپلیکیشن',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              color: _isAppPurchased ? Colors.green : theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isAppPurchased ? 'فعال ✅' : _appPrice,
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: _isAppPurchased ? Colors.green : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, {
    required IconData icon, 
    required String title, 
    required bool isDark, 
    required ThemeData theme, 
    required VoidCallback onTap, 
    Color color = AppColors.textPrimary
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), 
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))]
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween, 
            children: [
              Row(
                children: [
                  Icon(icon, color: color), 
                  const SizedBox(width: 12), 
                  Text(title, 
                    style: TextStyle(
                      fontFamily: 'Peyda', 
                      fontWeight: FontWeight.w500, 
                      color: color == AppColors.textPrimary ? theme.textTheme.bodyLarge?.color : color
                    )
                  )
                ]
              ),
              Icon(Icons.arrow_forward_ios, size: 16, color: isDark ? Colors.white38 : AppColors.textSecondary),
            ]
          ),
        ),
      ),
    );
  }

  void _handlePasswordTap(BuildContext context) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasPassword = prefs.getBool('hasPassword') ?? false;
    if (hasPassword) { 
      _showPasswordOptionsSheet(context); 
    } else { 
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PasswordScreen(mode: PasswordMode.set))); 
    }
  }

  void _showPasswordOptionsSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context, 
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 24),
        decoration: BoxDecoration(
          color: theme.cardColor, 
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20))
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, 
          children: [
            Container(
              width: 40, 
              height: 4, 
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.grey[300], 
                borderRadius: BorderRadius.circular(10)
              )
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () { 
                Navigator.pop(context); 
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PasswordScreen(mode: PasswordMode.confirmForEdit))); 
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), 
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F7FA), 
                  borderRadius: BorderRadius.circular(12)
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl, 
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween, 
                    children: [
                      Row(
                        children: [
                          Icon(Icons.edit_outlined, color: AppColors.primary), 
                          const SizedBox(width: 12), 
                          Text('ویرایش رمز عبور', 
                            style: TextStyle(
                              fontFamily: 'Peyda', 
                              fontWeight: FontWeight.w500, 
                              color: theme.textTheme.bodyLarge?.color
                            )
                          )
                        ]
                      ), 
                      Icon(Icons.arrow_forward_ios, size: 16, color: isDark ? Colors.white38 : AppColors.textSecondary)
                    ]
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8), 
            Divider(color: isDark ? Colors.white24 : const Color(0xFFE0E0E0), height: 1, indent: 40, endIndent: 40), 
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () { 
                Navigator.pop(context); 
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PasswordScreen(mode: PasswordMode.confirmForRemove))); 
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), 
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F7FA), 
                  borderRadius: BorderRadius.circular(12)
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl, 
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween, 
                    children: [
                      Row(
                        children: [
                          Icon(Icons.delete_outline, color: AppColors.danger), 
                          const SizedBox(width: 12), 
                          Text('حذف رمز عبور', 
                            style: TextStyle(
                              fontFamily: 'Peyda', 
                              fontWeight: FontWeight.w500, 
                              color: AppColors.danger
                            )
                          )
                        ]
                      ), 
                      Icon(Icons.arrow_forward_ios, size: 16, color: isDark ? Colors.white38 : AppColors.textSecondary)
                    ]
                  ),
                ),
              ),
            ),
          ]
        ),
      ),
    );
  }

  void _showLogoutSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context, 
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24), 
        decoration: BoxDecoration(
          color: theme.cardColor, 
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20))
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, 
          children: [
            const SizedBox(height: 16),
            Text('آیا تمایل برای خروج از حساب کاربری خود را دارید؟', 
              textAlign: TextAlign.center, 
              style: TextStyle(
                fontFamily: 'Peyda', 
                fontWeight: FontWeight.w500, 
                fontSize: 16, 
                color: theme.textTheme.bodyLarge?.color
              )
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50, 
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context), 
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary), 
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                      ), 
                      child: const Text('انصراف', style: TextStyle(fontFamily: 'Peyda', color: AppColors.primary))
                    )
                  )
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50, 
                    child: ElevatedButton(
                      onPressed: () async { 
                        SharedPreferences prefs = await SharedPreferences.getInstance(); 
                        await prefs.clear(); 
                        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false); 
                      }, 
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary, 
                        elevation: 0
                      ), 
                      child: const Text('خروج', style: TextStyle(fontFamily: 'Peyda', color: Colors.white))
                    )
                  )
                ),
              ]
            ),
          ]
        ),
      ),
    );
  }
}