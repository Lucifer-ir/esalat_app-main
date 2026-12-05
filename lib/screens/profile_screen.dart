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
import 'wallet_screen.dart';
import 'fine_inquiry_screen.dart';
import '../widgets/expert_letterhead.dart';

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
  int _walletBalance = 0;
  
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
      
      await _fetchSubscriptionInfo(sessionId);
      
      await _fetchAppPurchaseInfo(sessionId);
      
      await _fetchPrices(sessionId);
      await _fetchWalletBalance(sessionId);
      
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


  Future<void> _fetchWalletBalance(String sessionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_apiUrl?action=get_wallet'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['success'] == true) {
          final balance = int.tryParse(data['balance'].toString()) ?? 0;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt('walletBalance', balance);
          if (mounted) setState(() => _walletBalance = balance);
          return;
        }
      }
    } catch (e) {
      debugPrint('Profile wallet balance fetch failed: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _walletBalance = prefs.getInt('walletBalance') ?? 0);
  }

  String _formatAmount(int amount) {
    return amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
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
                ? _formatThreeMonthPrice(subPrice) 
                : 'تنظیم نشده';
            _appPrice = appPriceStr != null && appPriceStr.isNotEmpty 
                ? _formatPrice(appPriceStr) 
                : 'تنظیم نشده';
          });
          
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

  String _formatThreeMonthPrice(String priceString) {
    final price = int.tryParse(priceString);
    return price == null ? 'تنظیم نشده' : _formatPrice((price * 3).toString());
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
                    _buildSubscriptionCard(isDark, theme),
                    const SizedBox(height: 12),
                    const ExpertLetterheadSettingsCard(),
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
    final secondary = isDark ? Colors.white60 : AppColors.textSecondary;
    final statusColor = _isActive ? AppColors.primary : AppColors.danger;
    String expiry = 'ثبت نشده';
    if (_expireDate != null) {
      final j = Jalali.fromDateTime(_expireDate!);
      expiry = '${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE7ECF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(isDark ? 0.18 : 0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.workspace_premium_outlined, color: statusColor, size: 23),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('وضعیت اشتراک', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: secondary)),
                    const SizedBox(height: 3),
                    Text(
                      _isActive ? 'اشتراک فعال است' : 'اشتراک به پایان رسیده',
                      style: TextStyle(fontFamily: 'Peyda', fontSize: 14, fontWeight: FontWeight.w800, color: statusColor),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(isDark ? 0.18 : 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isActive ? '$_daysLeft روز باقی‌مانده' : 'منقضی',
                  style: TextStyle(fontFamily: 'Peyda', fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: _profileInfoTile(
                  icon: Icons.event_outlined,
                  title: 'تاریخ انقضا',
                  value: expiry,
                  isDark: isDark,
                  secondary: secondary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _profileInfoTile(
                  icon: _isAppPurchased ? Icons.check_circle_outline : Icons.shopping_bag_outlined,
                  title: 'وضعیت برنامه',
                  value: _isAppPurchased ? 'خریداری شده' : 'خریداری نشده',
                  isDark: isDark,
                  secondary: secondary,
                  valueColor: _isAppPurchased ? Colors.green : Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            color: isDark ? const Color(0xFF1E3440) : const Color(0xFFF0F7F6),
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: AppColors.primary.withOpacity(.12), borderRadius: BorderRadius.circular(11)),
                      child: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('موجودی کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: secondary)),
                          const SizedBox(height: 2),
                          Text(
                            '${_formatAmount(_walletBalance)} تومان',
                            style: TextStyle(fontFamily: 'Peyda', fontSize: 15, fontWeight: FontWeight.w800, color: theme.textTheme.bodyLarge?.color),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, size: 15, color: secondary),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SubscriptionScreen())),
                  icon: const Icon(Icons.autorenew_rounded, size: 17),
                  label: Text(_isActive ? 'تمدید اشتراک' : 'خرید اشتراک', style: const TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(color: AppColors.primary.withOpacity(.35)),
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
                  icon: const Icon(Icons.add_card_rounded, size: 17),
                  label: const Text('شارژ کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? Colors.white70 : AppColors.textSecondary,
                    side: BorderSide(color: isDark ? Colors.white24 : const Color(0xFFDCE3EA)),
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profileInfoTile({
    required IconData icon,
    required String title,
    required String value,
    required bool isDark,
    required Color secondary,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(.045) : const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: secondary),
              const SizedBox(width: 5),
              Expanded(child: Text(title, style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: secondary))),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Peyda',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: valueColor ?? (isDark ? Colors.white : AppColors.textPrimary),
            ),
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
