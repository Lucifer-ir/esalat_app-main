// lib/screens/home_screen.dart

import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shamsi_date/shamsi_date.dart';

import '../core/app_theme.dart';
import 'profile_screen.dart' as profile;
import 'brands_cars_screen.dart';
import 'add_car_screen.dart';
import 'accident_form_screen.dart';
import 'expertise_form_screen.dart';
import 'damage_form_screen.dart';
import 'subscription_screen.dart';
import 'archive_screen.dart';
import 'password_screen.dart';
import '../services/auth_service.dart';
import 'auth_screen.dart';
import 'document_screen.dart';
import 'unverified_cars_screen.dart';
import 'knowledge_screen.dart';
import 'expert_calculations_screen.dart';
import 'notification_screen.dart';
import 'administrative_letters_screen.dart';
import 'contract_screen.dart';
import 'color_inspection_screen.dart';
import 'wallet_screen.dart';

class ArchiveDatabase {
  static final List<Map<String, dynamic>> _reports = [];

  static void addReport(Map<String, dynamic> report) {
    final j = Jalali.now();
    final dateStr = '${j.year}/${j.month}/${j.day}';

    final reportCopy = Map<String, dynamic>.from(report);
    reportCopy['id'] = DateTime.now().millisecondsSinceEpoch;
    reportCopy['date'] = dateStr;
    reportCopy['timestamp'] = DateTime.now().toIso8601String();

    if (reportCopy.containsKey('pdfBytes') &&
        reportCopy['pdfBytes'] is Uint8List) {
      reportCopy['pdfBytes'] = reportCopy['pdfBytes'] as Uint8List;
    }

    _reports.add(reportCopy);
  }

  static List<Map<String, dynamic>> getReports() {
    return _reports.reversed.toList();
  }

  static Future<void> clearAll() async {
    _reports.clear();
  }

  static Future<void> deleteReport(int id) async {
    _reports.removeWhere((report) => report['id'] == id);
  }

  static Future<void> updateReport(Map<String, dynamic> updatedReport) async {
    final index = _reports.indexWhere((r) => r['id'] == updatedReport['id']);
    if (index != -1) {
      _reports[index] = updatedReport;
    }
  }
}

class HomeScreen extends StatefulWidget {
  final ValueNotifier<ThemeMode> themeNotifier;
  const HomeScreen({Key? key, required this.themeNotifier}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showReadyForms = false;
  int _walletBalance = 0;

  Widget _buildReadyFormsPanel(bool isDark) {
    final items = <Map<String, dynamic>>[
      {'title': 'افت قیمت', 'icon': Icons.trending_down, 'route': 'price_drop', 'color': const Color(0xFF0EA5E9)},
      {'title': 'ارزیابی خسارت', 'icon': Icons.payments_outlined, 'route': 'damage', 'color': const Color(0xFF22C55E)},
      {'title': 'تعیین اصالت', 'icon': Icons.verified_outlined, 'route': 'authenticity', 'color': const Color(0xFFEF4444)},
      {'title': 'کارشناسی تصادفات', 'icon': Icons.car_crash_outlined, 'route': 'accident', 'color': const Color(0xFFF97316)},
      {'title': 'بایگانی کارشناسی شده', 'icon': Icons.inventory_2_outlined, 'route': 'archive', 'color': const Color(0xFF3B82F6)},
      {'title': 'تشخیص رنگ خودرو', 'icon': Icons.color_lens_outlined, 'route': 'color_inspection', 'color': const Color(0xFF8B5CF6)},
    ];
    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: _showReadyForms
          ? Container(
              margin: const EdgeInsets.only(top: 8, bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF18263A) : const Color(0xFFF7FAFE),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE0E8F2)),
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 9,
                  mainAxisSpacing: 9,
                  childAspectRatio: 1.48,
                ),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final color = item['color'] as Color;
                  return Material(
                    color: isDark ? const Color(0xFF26364B) : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () {
                        setState(() => _showReadyForms = false);
                        _checkAccessAndNavigate(item['title'] as String, item['route'] as String);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(item['icon'] as IconData, color: color, size: 22),
                            const SizedBox(height: 4),
                            Text(
                              item['title'] as String,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Peyda',
                                fontSize: 10.5,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : const Color(0xFF263447),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  final PageController _knowledgeCarouselController = PageController();
  Timer? _knowledgeCarouselTimer;
  int _knowledgeCarouselIndex = 0;
  bool _isUnlocked = false;
  bool _checkingLock = true;
  bool _needsLockScreen = false;
  bool _isLoadingGroups = true;
  bool _hasSubscription = false;
  bool _isAppPurchased = false;

  String _userPhone = '';
  String _userId = '';
  int _daysLeft = 0;
  String _subscriptionPrice = '...';
  String _appPrice = '...';

  String _bannerUrl = 'https://websera.ir/banner.jpg';
  String _bannerLink = 'https://websera.ir/offer';

  List<Map<String, dynamic>> _carBrands = [];
  List<Map<String, dynamic>> _allCarsForSearch = [];
  List<Map<String, dynamic>> _userCars = [];

  final List<Map<String, dynamic>> _mainActions = [
    {
      'icon': Icons.car_crash,
      'title': 'کارشناسی تصادفات',
      'route': 'accident',
      'color': 0xFFF97316,
    },
    {
      'icon': Icons.check_circle,
      'title': 'تعیین اصالت',
      'route': 'authenticity',
      'color': 0xFFEF4444,
    },
    {
      'icon': Icons.attach_money,
      'title': 'ارزیابی خسارت',
      'route': 'damage',
      'color': 0xFF22C55E,
    },
    {
      'icon': Icons.trending_down,
      'title': 'افت قیمت',
      'route': 'price_drop',
      'color': 0xFF0EA5E9,
    },
    {
      'icon': Icons.car_repair,
      'title': 'تشخیص رنگ خودرو',
      'route': 'color_inspection',
      'color': 0xFF06B6D4,
    },
    {
      'icon': Icons.description_outlined,
      'title': 'مبایعه‌نامه الکترونیکی خودرو',
      'route': 'contract',
      'color': 0xFF8B5CF6,
    },
    {
      'icon': Icons.mail_outline,
      'title': 'مکاتبات اداری',
      'route': 'administrative_letters',
      'color': 0xFF0F766E,
    },
    {
      'icon': Icons.archive,
      'title': 'بایگانی کارشناسی‌ها',
      'route': 'archive',
      'color': 0xFF3B82F6,
    },
  ];

  final List<Map<String, dynamic>> _brandIcons = [
    {'icon': Icons.directions_car, 'color': 0xFFEAB308},
    {'icon': Icons.directions_car, 'color': 0xFF22C55E},
    {'icon': Icons.directions_car, 'color': 0xFF3B82F6},
    {'icon': Icons.directions_car, 'color': 0xFF8B5CF6},
    {'icon': Icons.directions_car, 'color': 0xFFEF4444},
    {'icon': Icons.directions_car, 'color': 0xFFF97316},
    {'icon': Icons.two_wheeler, 'color': 0xFFEC4899},
    {'icon': Icons.public, 'color': 0xFF14B8A6},
    {'icon': Icons.local_shipping, 'color': 0xFFF59E0B},
    {'icon': Icons.local_shipping, 'color': 0xFF6366F1},
    {'icon': Icons.agriculture, 'color': 0xFF84CC16},
    {'icon': Icons.directions_bus, 'color': 0xFF06B6D4},
    {'icon': Icons.more_horiz, 'color': 0xFFF472B6},
  ];

  final String _apiUrl = 'https://esalatcar.ir/api.php';

  @override
  void initState() {
    super.initState();
    _checkLockStatus();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _checkLockStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasPassword = prefs.getBool('hasPassword') ?? false;

    if (hasPassword) {
      if (mounted) {
        setState(() {
          _needsLockScreen = true;
          _checkingLock = false;
        });
      }
    } else {
      await _checkSession();
    }
  }

  void _showLockScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PasswordScreen(mode: PasswordMode.lockScreen),
        fullscreenDialog: true,
      ),
    ).then((isSuccess) {
      if (!mounted) {
        SystemNavigator.pop();
        return;
      }

      if (isSuccess == true) {
        setState(() {
          _needsLockScreen = false;
          _isUnlocked = true;
        });
        _loadHomeData();
      } else {
        SystemNavigator.pop();
      }
    });
  }

  void _loadHomeData() async {
    if (mounted)
      setState(() {
        _checkingLock = false;
        _isUnlocked = true;
      });
    await _getUserData();
    await _getUserInfo();
    await _syncWalletBilling();
    await _checkSubscriptionStatus();
    await _fetchAppPurchaseInfo();
    _fetchGroups();
    _fetchAllCarsForSearch();
    _fetchHomeData();
    _fetchUserCars();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _daysLeft > 0 && _daysLeft <= 3) {
        _showSubscriptionWarningDialog();
      }
    });
  }

  Future<void> _checkSession() async {
    await authService.loadCredentials();

    if (!authService.isLoggedIn) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => AuthScreen()),
        );
      }
      return;
    }

    _loadHomeData();
  }

  Future<void> _fetchAppPurchaseInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      if (sessionId == null) return;

      final response = await http.get(
        Uri.parse(
          'https://esalatcar.ir/app_purchase.php?action=check_app_purchase',
        ),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          int appPurchased = data['app_purchased'] ?? 0;
          setState(() {
            _isAppPurchased = appPurchased == 1;
          });
          await prefs.setBool('appPurchased', _isAppPurchased);
        }
      }
    } catch (e) {
      debugPrint("Error fetching app purchase info: $e");
    }
  }

  Future<void> _getUserInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = authService.sessionId;
      String? phone = prefs.getString('userPhone');

      if (mounted)
        setState(() {
          _userPhone = phone ?? 'کاربر';
        });

      if (sessionId == null || sessionId.isEmpty) {
        debugPrint("No session ID found, using cached data");
        int days = prefs.getInt('remainingDays') ?? 0;
        if (mounted)
          setState(() {
            _daysLeft = days;
            _hasSubscription = days > 0;
          });
        return;
      }

      try {
        final response = await authService.authenticatedGet(
          '$_apiUrl?action=getUserInfo',
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);

          if (data['success'] == true && data['data'] != null && mounted) {
            int days = data['data']['remaining_days'] ?? 0;

            setState(() {
              _daysLeft = days;
              _hasSubscription = days > 0;
            });

            await prefs.setInt('remainingDays', days);
            await prefs.setBool('hasActiveSubscription', days > 0);
          } else {
            int days = prefs.getInt('remainingDays') ?? 0;
            if (mounted)
              setState(() {
                _daysLeft = days;
                _hasSubscription = days > 0;
              });
          }
        }
      } catch (e) {
        if (e.toString().contains('expired')) {
          if (mounted) {
            await authService.clearSession();
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => AuthScreen()),
            );
          }
          return;
        }
        debugPrint("Error getting user info: $e");
        int days = prefs.getInt('remainingDays') ?? 0;
        if (mounted)
          setState(() {
            _daysLeft = days;
            _hasSubscription = days > 0;
          });
      }
    } catch (e) {
      debugPrint("Error in getUserInfo: $e");
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int days = prefs.getInt('remainingDays') ?? 0;
      if (mounted)
        setState(() {
          _daysLeft = days;
          _hasSubscription = days > 0;
        });
    }
  }

  String _formatWalletAmount(int amount) {
    return amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
  }

  Future<void> _syncWalletBilling() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedBalance = prefs.getInt('walletBalance') ?? 0;
    if (mounted) setState(() => _walletBalance = cachedBalance);

    try {
      final response = await authService.authenticatedGet(
        '$_apiUrl?action=get_wallet',
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['success'] == true) {
          final balance = int.tryParse(data['balance'].toString()) ?? 0;
          await prefs.setInt('walletBalance', balance);
          if (mounted) setState(() => _walletBalance = balance);
        }
      } else {
        debugPrint('Wallet billing sync failed: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Wallet billing sync error: $e');
    }
  }

  Future<void> _getUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _userPhone = prefs.getString('userPhone') ?? '';
        _userId = prefs.getString('userId') ?? '';
      });
    }
  }

  Future<void> _checkSubscriptionStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int remainingDays = prefs.getInt('remainingDays') ?? 0;

    if (remainingDays == 0) {
      await _getUserInfo();
    } else {
      if (mounted)
        setState(() {
          _daysLeft = remainingDays;
          _hasSubscription = remainingDays > 0;
        });
    }
  }

  void _fetchUserCars() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getAllVehiclesFull'),
        headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          List<Map<String, dynamic>> allCars = List<Map<String, dynamic>>.from(
            data['data'],
          );
          setState(() {
            _userCars = allCars
                .where(
                  (car) =>
                      car['created_by']?.toString() == _userId &&
                      car['is_seed'] != 1 &&
                      car['created_by_username'] != 'admin',
                )
                .toList();
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching user cars: $e");
    }
  }

  void _fetchAllCarsForSearch() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getAllVehiclesFull'),
        headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            _allCarsForSearch = List<Map<String, dynamic>>.from(data['data']);
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching all cars: $e");
    }
  }

  void _fetchGroups() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getGroups'),
        headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          List<dynamic> groupsFromServer = data['data'];
          List<dynamic> filteredGroups = groupsFromServer
              .where(
                (g) =>
                    g['name'] != 'ثبت تصاویر' && g['name'] != 'مستندات تصویری',
              )
              .toList();
          if (mounted) {
            setState(() {
              List<Map<String, dynamic>> tempBrands = [];

              tempBrands.addAll(
                filteredGroups.asMap().entries.map((entry) {
                  int index = entry.key;
                  var group = entry.value;
                  var brandIcon = _brandIcons[index % _brandIcons.length];

                  String groupName = group['name'];

                  return {
                    'name': groupName,
                    'icon': brandIcon['icon'],
                    'color': brandIcon['color'],
                    'isUnverified': false,
                  };
                }).toList(),
              );

              tempBrands.add({
                'name': 'خودروهای تایید نشده',
                'icon': Icons.lock_outline,
                'color': 0xFFEF4444,
                'isUnverified': true,
                'requiresSubscription': true,
              });

              _carBrands = tempBrands;
              _isLoadingGroups = false;
            });
          }
        } else {
          if (mounted) setState(() => _isLoadingGroups = false);
        }
      } else {
        if (mounted) setState(() => _isLoadingGroups = false);
      }
    } catch (e) {
      debugPrint("Error fetching groups: $e");
      if (mounted) setState(() => _isLoadingGroups = false);
    }
  }

  String _formatPrice(String? priceString) {
    if (priceString == null || priceString.isEmpty) return 'تنظیم نشده';
    try {
      int price = int.parse(priceString);
      String formatted = price.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]},',
      );
      return '$formatted تومان';
    } catch (e) {
      return 'تنظیم نشده';
    }
  }

  String _formatThreeMonthPrice(String? priceString) {
    final price = int.tryParse(priceString ?? '');
    return price == null ? 'تنظیم نشده' : _formatPrice((price * 3).toString());
  }

  Future<void> _fetchHomeData() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getSettings'),
        headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null && mounted) {
          String formattedSubPrice = _formatThreeMonthPrice(
            data['data']['monthly_subscription_price'],
          );
          String formattedAppPrice = _formatPrice(
            data['data']['app_purchase_price'],
          );

          setState(() {
            _subscriptionPrice = formattedSubPrice;
            _appPrice = formattedAppPrice;
          });

          await prefs.setString(
            'monthly_subscription_price',
            formattedSubPrice,
          );
          await prefs.setString('app_purchase_price', formattedAppPrice);
        }
      }
    } catch (e) {
      debugPrint("Error fetching prices: $e");
    }
  }

  void _toggleTheme() async {
    bool isDark = widget.themeNotifier.value == ThemeMode.dark;
    widget.themeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', !isDark);
  }

  void _handleTopButtonTap(String title) {
    if (title == 'استعلامات رسمی') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InquiryScreen()),
      );
      return;
    }

    if (title == 'مستندات تصویری') {
      if (!_isAppPurchased || !_hasSubscription) {
        _showForceSubscriptionDialog();
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentScreen(
            isAppPurchased: _isAppPurchased,
            hasSubscription: _hasSubscription,
          ),
        ),
      );
      return;
    }
  }

  void _checkAccessAndNavigate(String title, String route) {
    if (!_isAppPurchased) {
      _showForceSubscriptionDialog();
      return;
    }

    if (!_hasSubscription) {
      _showForceSubscriptionDialog();
      return;
    }

    switch (route) {
      case 'accident':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AccidentFormScreen()),
        );
        break;
      case 'authenticity':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ExpertiseFormScreen()),
        );
        break;
      case 'damage':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DamageFormScreen()),
        );
        break;
      case 'price_drop':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const DamageFormScreen(reportTitle: 'افت قیمت', isPriceDrop: true),
          ),
        );
        break;
      case 'contract':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ContractScreen()),
        );
        break;
      case 'color_inspection':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ColorInspectionScreen()),
        );
        break;
      case 'archive':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ArchiveScreen()),
        );
        break;
      case 'administrative_letters':
        if (!_isAppPurchased || !_hasSubscription) {
          _showForceSubscriptionDialog();
          return;
        }
        Navigator.push(context, MaterialPageRoute(builder: (_) => const AdministrativeLettersScreen()));
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('باز شدن: $title'),
            backgroundColor: AppColors.primary,
          ),
        );
    }
  }

  void _handleBrandTap(String title, {bool isUnverified = false}) {
    if (isUnverified) {
      if (!_hasSubscription) {
        _showForceSubscriptionDialog();
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UnverifiedCarsScreen(
            allCars: _allCarsForSearch,
            userId: _userId,
            userPhone: _userPhone,
          ),
        ),
      );
      return;
    }

    if (!_isAppPurchased) {
      _showForceSubscriptionDialog();
      return;
    }

    if (!_hasSubscription) {
      _showForceSubscriptionDialog();
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrandsCarsScreen(
          brandName: title,
          allCars: _allCarsForSearch,
          userId: _userId,
          userPhone: _userPhone,
        ),
      ),
    );
  }

  // ============================================================
  // تابع ناوبری به دانستنی‌ها - با بررسی اشتراک
  // ============================================================
  void _navigateToKnowledge() {
    // بررسی خرید اپلیکیشن
    if (!_isAppPurchased) {
      _showForceSubscriptionDialog();
      return;
    }

    // بررسی اشتراک فعال
    if (!_hasSubscription) {
      _showForceSubscriptionDialog();
      return;
    }

    // باز کردن صفحه دانستنی‌ها
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const KnowledgeScreen()),
    );
  }

  void _navigateToExpertCalculations({String? section}) {
    if (!_isAppPurchased || !_hasSubscription) {
      _showForceSubscriptionDialog();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExpertCalculationsScreen(section: section)),
    );
  }

  void _showSearchCarDialog() {
    if (!_isAppPurchased) {
      _showForceSubscriptionDialog();
      return;
    }

    if (!_hasSubscription) {
      _showForceSubscriptionDialog();
      return;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: _SearchCarForm(
            allCars: _allCarsForSearch,
            userId: _userId,
            userPhone: _userPhone,
          ),
        ),
      ),
    );
  }

  void _showForceSubscriptionDialog() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      enableDrag: true,
      isDismissible: true,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.18),
                    blurRadius: 28,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'بستن',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: Icon(
                        Icons.close_rounded,
                        color: isDark ? Colors.white60 : Colors.grey[600],
                        size: 24,
                      ),
                    ),
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      color: Colors.orange,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'خرید اپلیکیشن و اشتراک',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'برای استفاده از این بخش نیاز به خرید اپلیکیشن و اشتراک فعال دارید.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 14,
                      height: 1.8,
                      color: isDark
                          ? Colors.white70
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.05)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withOpacity(0.08)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      children: [
                        _buildPurchasePriceRow(
                          'قیمت اپلیکیشن',
                          _appPrice,
                          isDark,
                        ),
                        const SizedBox(height: 10),
                        Divider(
                          height: 1,
                          color: isDark ? Colors.white12 : Colors.black12,
                        ),
                        const SizedBox(height: 10),
                        _buildPurchasePriceRow(
                          'اشتراک سه ماهه',
                          _subscriptionPrice,
                          isDark,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SubscriptionScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'خرید اپلیکیشن و اشتراک',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPurchasePriceRow(String title, String price, bool isDark) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Peyda',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : const Color(0xFF64748B),
            ),
          ),
        ),
        Text(
          price,
          textAlign: TextAlign.left,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  void _showSubscriptionWarningDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E293B)
                : Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '⚠️ هشدار اتمام اشتراک',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'تنها $_daysLeft روز تا پایان اشتراک شما باقی مانده است.\nلطفاً هرچه سریعتر نسبت به تمدید اشتراک خود اقدام کنید.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 14,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white70
                      : const Color(0xFF64748B),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'بعداً',
                        style: TextStyle(fontFamily: 'Peyda'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SubscriptionScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'تمدید اشتراک',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceCard(Map<String, dynamic> item, bool isDark) {
    Color color = Color(item['color']);
    return GestureDetector(
      onTap: () => _checkAccessAndNavigate(item['title'], item['route']),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item['icon'], color: color, size: 28),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  item['title'],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // کارت برند - فقط یک آیکون (بدون دایره اضافی)
  // ============================================================
  Widget _buildBrandCard(Map<String, dynamic> item, bool isDark) {
    Color color = Color(item['color']);
    bool isUnverified = item['isUnverified'] ?? false;

    return GestureDetector(
      onTap: () => _handleBrandTap(item['name'], isUnverified: isUnverified),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isUnverified
                  ? Colors.red.withOpacity(0.5)
                  : (isDark ? Colors.grey[800]! : Colors.grey[200]!),
              width: isUnverified ? 2 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: isUnverified
                    ? Colors.red.withOpacity(0.1)
                    : Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item['icon'], color: color, size: 26),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  item['name'],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // کارت برند دسکتاپ - فقط یک آیکون (بدون دایره اضافی)
  // ============================================================
  Widget _buildBrandCardDesktop(
    Map<String, dynamic> item,
    bool isDark,
    ThemeData theme,
  ) {
    Color color = Color(item['color']);
    bool isUnverified = item['isUnverified'] ?? false;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUnverified
              ? Colors.red.withOpacity(0.5)
              : (isDark ? Colors.grey[800]! : Colors.grey[200]!),
          width: isUnverified ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () =>
              _handleBrandTap(item['name'], isUnverified: isUnverified),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(item['color']).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    item['icon'],
                    color: Color(item['color']),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['name'],
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.grey[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopButtons(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: _buildTopButton(
              title: 'مستندات تصویری',
              icon: Icons.photo_library,
              color: const Color(0xFF8B5CF6),
              isDark: isDark,
              onTap: () => _handleTopButtonTap('مستندات تصویری'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildTopButton(
              title: 'استعلامات رسمی',
              icon: Icons.description,
              color: const Color(0xFFF97316),
              isDark: isDark,
              onTap: () => _handleTopButtonTap('استعلامات رسمی'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopButton({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ویجت بخش دانستنی‌ها - با پس‌زمینه بنفش (اصلاح شده با بررسی اشتراک)
  // ============================================================
  Widget _buildKnowledgeSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'دانستنی‌ها',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.grey[800],
                ),
              ),
              GestureDetector(
                onTap: _navigateToKnowledge,
                child: Text(
                  'مشاهده همه',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: GestureDetector(
            onTap: _navigateToKnowledge,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6D28D9), Color(0xFF7C3AED)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6D28D9).withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.lightbulb_outline,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'دانستنی‌های خودرویی',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'دانستنی‌های مفید و کاربردی در مورد خودرو',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.white.withOpacity(0.6),
                  ),
                ],
              ),
            ),
          )),
          const SizedBox(width: 10),
          Expanded(child: GestureDetector(
            onTap: _navigateToExpertCalculations,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF23468C), Color(0xFF3566B5)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(Icons.calculate_outlined, color: Colors.white, size: 38),
                  const SizedBox(height: 10),
                  const Text('اصول و فرمول‌ها', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('محاسبات کارشناسی', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: Colors.white.withOpacity(0.8))),
                  const SizedBox(height: 8),
                  const Icon(Icons.lock_outline, color: Colors.white70, size: 16),
                ],
              ),
            ),
          )),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildCompactKnowledgeSection(bool isDark) {
    Widget card(String title, String subtitle, List<Color> colors, VoidCallback onTap) => Expanded(child: GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13), decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(14)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)), const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Peyda', color: Colors.white70, fontSize: 10))]))));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 7), child: Text('مطالب کاربردی', style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.grey[800]))), Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [card('دانستنی‌های خودرویی', 'دانستنی‌های مفید خودرو', const [Color(0xFF6D28D9), Color(0xFF7C3AED)], _navigateToKnowledge), const SizedBox(width: 8), card('اصول و فرمول‌های کارشناسی', 'محاسبه‌گرهای تخصصی', const [Color(0xFF23468C), Color(0xFF3566B5)], _navigateToExpertCalculations)])), const SizedBox(height: 8)]);
  }

  Widget _buildKnowledgeCarousel(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 24, 16, 8), child: Text('مطالب کاربردی', style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.grey[800]))),
        SizedBox(height: 132, child: PageView(controller: _knowledgeCarouselController, onPageChanged: (i) => setState(() => _knowledgeCarouselIndex = i), children: [
          _buildCarouselCard(Icons.lightbulb_outline, 'دانستنی‌های خودرویی', 'دانستنی‌های مفید و کاربردی در مورد خودرو', const [Color(0xFF6D28D9), Color(0xFF7C3AED)], _navigateToKnowledge),
          _buildCarouselCard(Icons.calculate_outlined, 'اصول و فرمول‌های محاسبات کارشناسی', 'محاسبه‌گرها و فرمول‌های تخصصی کارشناسی', const [Color(0xFF23468C), Color(0xFF3566B5)], _navigateToExpertCalculations),
        ])),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(2, (i) => AnimatedContainer(duration: const Duration(milliseconds: 250), margin: const EdgeInsets.symmetric(horizontal: 3), width: _knowledgeCarouselIndex == i ? 18 : 6, height: 6, decoration: BoxDecoration(color: _knowledgeCarouselIndex == i ? AppColors.primary : Colors.grey.shade400, borderRadius: BorderRadius.circular(8))))),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildCarouselCard(IconData icon, String title, String subtitle, List<Color> colors, VoidCallback onTap) {
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: colors.first.withOpacity(.25), blurRadius: 12, offset: const Offset(0, 5))]), child: Row(children: [Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withOpacity(.15), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: Colors.white, size: 29)), const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text(title, style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)), const SizedBox(height: 5), Text(subtitle, style: TextStyle(fontFamily: 'Peyda', color: Colors.white.withOpacity(.8), fontSize: 12))])), const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 17)]))));
  }

  Widget _buildHeaderIcon({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Center(child: Icon(icon, color: Colors.white, size: 20)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingLock) {
      return const Scaffold(
        backgroundColor: AppColors.primary,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (_needsLockScreen && !_isUnlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _needsLockScreen) {
          _showLockScreen();
        }
      });

      return const Scaffold(
        backgroundColor: AppColors.primary,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    final theme = Theme.of(context);
    bool isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0F172A)
          : const Color(0xFFF5F7FA),
      appBar: (MediaQuery.of(context).size.width > 800 ? PreferredSize(
        preferredSize: const Size.fromHeight(75),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E3A8A) : const Color(0xFF2563EB),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withOpacity(0.4)
                    : const Color(0xFF2563EB).withOpacity(0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'اپلیکیشن اصالت خودرو',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'مرجع تخصصی اطلاعات خودرو',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    _buildHeaderIcon(
                      icon: isDark ? Icons.light_mode : Icons.dark_mode,
                      onTap: _toggleTheme,
                    ),
                    const SizedBox(width: 4),
                    Stack(
                      children: [
                        _buildHeaderIcon(
                          icon: Icons.notifications,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NotificationScreen(),
                            ),
                          ),
                        ),
                        if (_daysLeft > 0 && _daysLeft <= 3)
                          Positioned(
                            right: 4,
                            top: 4,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '${_daysLeft == 3
                                      ? '3'
                                      : _daysLeft == 2
                                      ? '2'
                                      : '1'}',
                                  style: const TextStyle(
                                    fontSize: 7,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_daysLeft == 0 && !_hasSubscription)
                          Positioned(
                            right: 4,
                            top: 4,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: Text(
                                  '!',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    _buildHeaderIcon(
                      icon: Icons.person,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const profile.ProfileScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ) : null),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 800)
              return _buildDesktopLayout(isDark, theme);
            return _buildMobileLayout(isDark, theme);
          },
        ),
      ),
      bottomNavigationBar: MediaQuery.of(context).size.width <= 800
          ? _buildFloatingBottomNav(isDark)
          : null,
    );
  }

  Widget _buildFloatingBottomNav(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      height: 60,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildNavButton(
              icon: Icons.add_circle,
              label: 'ثبت خودرو جدید',
              isDark: isDark,
              onTap: () {
                if (!_isAppPurchased) {
                  _showForceSubscriptionDialog();
                  return;
                }
                if (!_hasSubscription) {
                  _showForceSubscriptionDialog();
                  return;
                }
                _navigateToAddCar();
              },
            ),
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: isDark ? Colors.white24 : Colors.grey.shade300,
            indent: 12,
            endIndent: 12,
          ),
          Expanded(
            child: _buildNavButton(
              icon: Icons.search,
              label: 'جستجوی خودرو',
              isDark: isDark,
              onTap: _showSearchCarDialog,
            ),
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: isDark ? Colors.white24 : Colors.grey.shade300,
            indent: 12,
            endIndent: 12,
          ),
          Expanded(
            child: _buildNavButton(
              icon: Icons.inventory_2_outlined,
              label: 'بایگانی',
              isDark: isDark,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ArchiveScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToAddCar() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddCarScreen()),
    );
    if (result == true) {
      _fetchAllCarsForSearch();
      _fetchUserCars();
      _fetchGroups();
    }
  }

  Widget _buildNavButton({
    required IconData icon,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout(bool isDark, ThemeData theme) {
    final surface = isDark ? const Color(0xFF1E293B) : Colors.white;
    final foreground = isDark ? Colors.white : const Color(0xFF334155);
    final muted = isDark ? Colors.white70 : const Color(0xFF64748B);
    Widget sectionTitle(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Text(text, textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Peyda', fontSize: 17, fontWeight: FontWeight.w800, color: foreground)),
    );
    Widget headerIcon(IconData icon, VoidCallback onTap) => InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(30),
      child: Container(width: 34, height: 34, decoration: BoxDecoration(color: isDark ? const Color(0xFF334155) : Colors.white.withOpacity(.22), shape: BoxShape.circle), child: Icon(icon, color: Colors.white, size: 17)),
    );
    Widget tile(String title, IconData icon, Color color, VoidCallback action) => Material(
      color: Colors.transparent, child: InkWell(onTap: action, borderRadius: BorderRadius.circular(22),
        child: Container(height: 116, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? .12 : .045), blurRadius: 14, offset: const Offset(0,5))]),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: color, size: 30), const SizedBox(height: 12), Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Peyda', fontSize: 12, fontWeight: FontWeight.w700, color: foreground))]),
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
          decoration: BoxDecoration(color: isDark ? const Color(0xFF1E3A8A) : const Color(0xFF2757A3), borderRadius: BorderRadius.circular(34)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: isDark ? const Color(0xFF172554) : const Color(0xFF1D4E89), borderRadius: BorderRadius.circular(40)),
                child: Row(children: [headerIcon(isDark ? Icons.light_mode : Icons.dark_mode, _toggleTheme), const SizedBox(width:3), headerIcon(Icons.notifications, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen()))), const SizedBox(width:5), headerIcon(Icons.person, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const profile.ProfileScreen())))])),
              GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())), child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: isDark ? const Color(0xFF334155) : Colors.white.withOpacity(.95), borderRadius: BorderRadius.circular(22)),
                child: Row(children: [Icon(Icons.account_balance_wallet, color: isDark ? Colors.white : const Color(0xFF2757A3), size: 18), const SizedBox(width:5), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('کیف پول', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700, fontSize: 10, color: isDark ? Colors.white70 : Colors.blueGrey[800])), Text('موجودی', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 11, color: isDark ? Colors.white : Colors.blueGrey[900]))]) ]))),
            ]),
            const SizedBox(height: 14),
            Container(width: 62, height: 62, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.directions_car_filled, color: Color(0xFFF28C28), size: 30)),
            const SizedBox(height: 12),
            const Text('اپلیکیشن اصالت خودرو', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFFD400))),
            const SizedBox(height: 6),
            Text('مرجع تخصصی اطلاعات خودرو', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda', fontSize: 12, color: Colors.white.withOpacity(.8))),
          ]),
        ),
        const SizedBox(height: 12),
        _buildTopButtons(isDark),
        GestureDetector(
          onTap: () => setState(() => _showReadyForms = !_showReadyForms),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFD9DCE3),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18)), child: Icon(Icons.assignment, color: isDark ? Colors.white : const Color(0xFF334155), size: 28)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('فرم‌های آماده کارشناسی', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 15, color: foreground)),
                const SizedBox(height: 4),
                Text('برای مشاهده و انتخاب فرم مورد نظر لمس کنید', style: TextStyle(fontFamily: 'Peyda', fontSize: 11, color: muted)),
              ])),
              AnimatedRotation(
                turns: _showReadyForms ? .25 : 0,
                duration: const Duration(milliseconds: 220),
                child: const Icon(Icons.expand_more_rounded, size: 24),
              ),
            ]),
          ),
        ),
        _buildReadyFormsPanel(isDark),
        sectionTitle('محاسبات و فرمول‌های کارشناسی'),
        Padding(padding: const EdgeInsets.symmetric(horizontal:4), child: GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:3,crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:.92,children:[
          tile('محاسبه اجرت المثل',Icons.layers,const Color(0xFF9B51E0),()=>_navigateToExpertCalculations(section: 'ejrat')),
          tile('محاسبه افت قیمت',Icons.show_chart,const Color(0xFF22C55E),()=>_navigateToExpertCalculations(section: 'dep')),
          tile('محاسبه سرعت خودرو',Icons.speed,const Color(0xFF3B82F6),()=>_navigateToExpertCalculations(section: 'speed')),
          tile('مکاتبات اداری',Icons.mail_outline,const Color(0xFF14B8A6),()=>_checkAccessAndNavigate('مکاتبات اداری','administrative_letters')),
          tile('محاسبه دستمزد کارشناسی',Icons.volunteer_activism,const Color(0xFFF97316),()=>_navigateToExpertCalculations(section: 'fee')),
          tile('مبایعه‌نامه الکترونیکی',Icons.edit_note,const Color(0xFFEC4899),()=>_checkAccessAndNavigate('مبایعه‌نامه','contract')),
        ])),
        sectionTitle('قوانین، دستورالعمل و دانستنی‌ها'),
        Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:Row(children:[
          Expanded(child:_dashboardTileNoIcon('قوانین و مقررات و دانستنی‌های وسایل نقلیه',const Color(0xFF7C1FD1),_navigateToKnowledge)),
          const SizedBox(width:12),
          Expanded(child:_dashboardTileNoIcon('دستورالعمل‌های دستمزد و افت قیمت',const Color(0xFF23418D),_navigateToExpertCalculations)),
        ])),
        sectionTitle('مشخصات ارکان وسایل نقلیه'),
        Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:_isLoadingGroups?_buildSkeletonGrid(isDark):GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:_carBrands.length,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:1.05),itemBuilder:(context,index)=>_buildBrandCardRounded(_carBrands[index],isDark))),
        if(_userCars.isNotEmpty)...[sectionTitle('خودروهای ثبت‌شده من'),Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ListView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:_userCars.length,itemBuilder:(context,index)=>_buildUserCarCard(_userCars[index],isDark)))],
      ]),
    );
  }

  Widget _buildBrandCardRounded(Map<String, dynamic> item, bool isDark) {
    final color = Color(item['color']); final isUnverified = item['isUnverified'] ?? false;
    return GestureDetector(onTap:()=>_handleBrandTap(item['name'],isUnverified:isUnverified),child:AspectRatio(aspectRatio:1,child:Container(
      decoration:BoxDecoration(color:isUnverified?(isDark?const Color(0xFF3B1F2B):const Color(0xFFFFF3F4)):(isDark?const Color(0xFF1E293B):Colors.white),borderRadius:BorderRadius.circular(26),border:isUnverified?Border.all(color:Colors.red.withOpacity(.35),width:1.5):null,boxShadow:[BoxShadow(color:Colors.black.withOpacity(isDark ? .12 : .05),blurRadius:16,offset:const Offset(0,5))]),
      child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(isUnverified?Icons.lock:item['icon'],color:isUnverified?Colors.red:color,size:30),const SizedBox(height:10),Padding(padding:const EdgeInsets.symmetric(horizontal:5),child:Text(item['name'],textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(fontFamily:'Peyda',fontSize:12,fontWeight:FontWeight.w700,color:isDark?Colors.white:const Color(0xFF334155))))]),
    )));
  }

  Widget _dashboardStat(String title,String value,IconData icon,bool isDark) => Container(
    padding:const EdgeInsets.symmetric(vertical:12,horizontal:10),
    decoration:BoxDecoration(color:Colors.white.withOpacity(.12),borderRadius:BorderRadius.circular(14)),
    child:Row(children:[Icon(icon,color:Colors.white,size:19),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:TextStyle(fontFamily:'Peyda',fontSize:10,color:Colors.white70)),Text(value,style:const TextStyle(fontFamily:'Peyda',fontSize:13,fontWeight:FontWeight.w700,color:Colors.white))]))]),
  );

  Widget _dashboardTile(String title,String subtitle,IconData icon,Color color,VoidCallback onTap) => Material(
    color:Colors.transparent,child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(18),child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:Colors.white,size:28),const SizedBox(height:14),Text(title,style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:14,color:Colors.white)),const SizedBox(height:5),Text(subtitle,style:TextStyle(fontFamily:'Peyda',fontSize:11,color:Colors.white.withOpacity(.75)))]))),
  );
  Widget _dashboardTileNoIcon(String title, Color color, VoidCallback onTap) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
        child: Center(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white))),
      ),
    ),
  );

  Widget _buildUserCarCard(Map<String, dynamic> car, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.directions_car_filled,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  car['car_name'] ?? 'نامشخص',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                ),
              ),
              Row(
                children: [
                  _buildActionIcon(
                    icon: Icons.edit_outlined,
                    color: Colors.orange,
                    onTap: () async {
                      if (!_isAppPurchased) {
                        _showForceSubscriptionDialog();
                        return;
                      }
                      if (!_hasSubscription) {
                        _showForceSubscriptionDialog();
                        return;
                      }
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddCarScreen(carData: car),
                        ),
                      );
                      if (result == true) {
                        _fetchUserCars();
                        _fetchAllCarsForSearch();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildActionIcon(
                    icon: Icons.delete_outline,
                    color: Colors.red,
                    onTap: () {
                      if (!_isAppPurchased) {
                        _showForceSubscriptionDialog();
                        return;
                      }
                      if (!_hasSubscription) {
                        _showForceSubscriptionDialog();
                        return;
                      }
                      _showDeleteCarDialog(car['id'], car['car_name'] ?? '');
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'مدل: ${car['car_model'] ?? '-'}',
            style: TextStyle(
              fontFamily: 'Peyda',
              fontSize: 12,
              color: isDark ? Colors.white60 : AppColors.textSecondary,
            ),
          ),
          if (car['engine_number_location'] != null &&
              car['engine_number_location'].toString().isNotEmpty)
            Text(
              'محل حک موتور: ${car['engine_number_location']}',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 12,
                color: isDark ? Colors.white60 : AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  void _showDeleteCarDialog(int carId, String carName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف خودرو'),
        content: Text('آیا از حذف "$carName" اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _deleteCar(carId);
            },
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _deleteCar(int carId) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=deleteVehicle'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: {'id': carId.toString()},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('خودرو با موفقیت حذف شد'),
              backgroundColor: Colors.green,
            ),
          );
          _fetchUserCars();
          _fetchAllCarsForSearch();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'خطا در حذف'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در ارتباط با سرور'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Widget _buildSkeletonGrid(bool isDark) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 14,
      ),
      itemCount: 6,
      itemBuilder: (context, index) => Shimmer.fromColors(
        baseColor: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        highlightColor: isDark ? Colors.grey[700]! : Colors.white,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[800] : Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout(bool isDark, ThemeData theme) {
    return SafeArea(
      top: false,
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Container(
            width: 320,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              border: Border(
                left: BorderSide(
                  color: isDark ? Colors.white24 : Colors.grey.shade200,
                  width: 1,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF2C2C2C)
                        : const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.primary.withOpacity(0.1),
                            child: const Icon(
                              Icons.person,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'کاربر گرامی',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontFamily: 'Peyda',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _userPhone,
                                  style: const TextStyle(
                                    fontFamily: 'Peyda',
                                    color: AppColors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1,
                                  ),
                                  textDirection: TextDirection.ltr,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        'وضعیت اشتراک:',
                        _hasSubscription ? 'فعال' : 'منقضی شده',
                        isDark,
                        theme,
                        textColor: _hasSubscription ? Colors.green : Colors.red,
                      ),
                      const SizedBox(height: 4),
                      _buildInfoRow(
                        'وضعیت برنامه:',
                        _isAppPurchased ? 'خریداری شده' : 'خریداری نشده',
                        isDark,
                        theme,
                        textColor: _isAppPurchased
                            ? Colors.green
                            : Colors.orange,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildTopButtons(isDark),
                const SizedBox(height: 16),
                ..._mainActions
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildSidebarActionCard(item, isDark, theme),
                      ),
                    )
                    .toList(),
                const Spacer(),
                _buildSidebarButton(
                  'ثبت خودروی جدید',
                  Icons.add_circle,
                  isDark,
                  () {
                    if (!_isAppPurchased) {
                      _showForceSubscriptionDialog();
                      return;
                    }
                    if (!_hasSubscription) {
                      _showForceSubscriptionDialog();
                      return;
                    }
                    _navigateToAddCar();
                  },
                ),
                const SizedBox(height: 10),
                _buildSidebarButton(
                  'جستجوی خودرو',
                  Icons.search,
                  isDark,
                  _showSearchCarDialog,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBanner(isDark, height: 250),
                  const SizedBox(height: 32),

                  GestureDetector(
                    onTap: _showSearchCarDialog,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 20,
                      ),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green, width: 1.5),
                      ),
                      child: const Row(
                        textDirection: TextDirection.rtl,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search, color: Colors.green, size: 22),
                          SizedBox(width: 10),
                          Text(
                            'جستجوی سریع خودرو...',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ============================================================
                  // بخش دانستنی‌ها در نسخه دسکتاپ (اصلاح شده با بررسی اشتراک)
                  // ============================================================
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '📚 دانستنی‌ها',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: isDark ? Colors.white : Colors.grey[800],
                        ),
                      ),
                      TextButton(
                        onPressed: _navigateToKnowledge,
                        child: const Text(
                          'مشاهده همه',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _navigateToKnowledge,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6D28D9), Color(0xFF7C3AED)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6D28D9).withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.lightbulb_outline,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'دانستنی‌های خودرویی',
                                  style: const TextStyle(
                                    fontFamily: 'Peyda',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  'دانستنی‌های مفید و کاربردی در مورد خودرو',
                                  style: TextStyle(
                                    fontFamily: 'Peyda',
                                    fontSize: 14,
                                    color: Colors.white.withOpacity(0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios,
                            size: 20,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  Text(
                    'برندهای خودرو',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _isLoadingGroups
                      ? _buildSkeletonGridDesktop(isDark)
                      : GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.8,
                              ),
                          itemCount: _carBrands.length,
                          itemBuilder: (context, index) =>
                              _buildBrandCardDesktop(
                                _carBrands[index],
                                isDark,
                                theme,
                              ),
                        ),
                  if (_userCars.isNotEmpty) ...[
                    const SizedBox(height: 32),
                    Text(
                      'خودروهای من',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: 'Peyda',
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _userCars.length,
                      itemBuilder: (context, index) {
                        final car = _userCars[index];
                        return _buildDesktopUserCarCard(car, isDark, theme);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopUserCarCard(
    Map<String, dynamic> car,
    bool isDark,
    ThemeData theme,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.directions_car_filled,
            color: AppColors.primary,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  car['car_name'] ?? 'نامشخص',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                ),
                Text(
                  'مدل: ${car['car_model'] ?? '-'}',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
                if (car['engine_number_location'] != null &&
                    car['engine_number_location'].toString().isNotEmpty)
                  Text(
                    'محل حک موتور: ${car['engine_number_location']}',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 13,
                      color: isDark ? Colors.white60 : AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              _buildActionButton(
                title: 'ویرایش',
                icon: Icons.edit_outlined,
                color: Colors.orange,
                onTap: () async {
                  if (!_isAppPurchased) {
                    _showForceSubscriptionDialog();
                    return;
                  }
                  if (!_hasSubscription) {
                    _showForceSubscriptionDialog();
                    return;
                  }
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddCarScreen(carData: car),
                    ),
                  );
                  if (result == true) {
                    _fetchUserCars();
                    _fetchAllCarsForSearch();
                  }
                },
              ),
              const SizedBox(width: 8),
              _buildActionButton(
                title: 'حذف',
                icon: Icons.delete_outline,
                color: Colors.red,
                onTap: () {
                  if (!_isAppPurchased) {
                    _showForceSubscriptionDialog();
                    return;
                  }
                  if (!_hasSubscription) {
                    _showForceSubscriptionDialog();
                    return;
                  }
                  _showDeleteCarDialog(car['id'], car['car_name'] ?? '');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 4),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    String title,
    String value,
    bool isDark,
    ThemeData theme, {
    Color? textColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 11,
            color: isDark ? Colors.white54 : Colors.grey[600],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: textColor ?? theme.textTheme.bodyLarge?.color,
          ),
        ),
      ],
    );
  }

  Widget _buildSidebarActionCard(
    Map<String, dynamic> item,
    bool isDark,
    ThemeData theme,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _checkAccessAndNavigate(item['title'], item['route']),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Color(item['color']).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  item['icon'],
                  color: Color(item['color']),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item['title'],
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarButton(
    String title,
    IconData icon,
    bool isDark,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonGridDesktop(bool isDark) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.8,
      ),
      itemCount: 8,
      itemBuilder: (context, index) => Shimmer.fromColors(
        baseColor: isDark ? Colors.grey[800]! : Colors.grey[200]!,
        highlightColor: isDark ? Colors.grey[700]! : Colors.white,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[800] : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(bool isDark, {double height = 150}) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse(_bannerLink);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CachedNetworkImage(
          imageUrl: _bannerUrl,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          placeholder: (context, url) => Container(
            height: height,
            color: isDark ? Colors.grey[800] : Colors.grey[200],
            child: const Center(child: CircularProgressIndicator()),
          ),
          errorWidget: (context, url, error) => Container(
            height: height,
            color: isDark ? Colors.grey[800] : Colors.grey[200],
            child: const Icon(Icons.broken_image, color: Colors.grey, size: 40),
          ),
        ),
      ),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          'اعلانات',
          style: TextStyle(fontFamily: 'Peyda', fontSize: 18),
        ),
      ),
    );
  }
}

class InquiryScreen extends StatelessWidget {
  const InquiryScreen({Key? key}) : super(key: key);

  void _launchInquiryUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('خطا در باز کردن مرورگر'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطا: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    const List<Map<String, dynamic>> inquiries = [
      {
        'title': 'استعلام قیمت خودرو',
        'icon': Icons.attach_money,
        'color': Colors.green,
        'url': 'https://asbe-bokhar.com/',
      },
      {
        'title': 'استعلام خلافی خودرو',
        'icon': Icons.compare_arrows,
        'color': Colors.blue,
        'url': 'https://ghabzino.com/',
      },
      {
        'title': 'استعلام سوابق بیمه',
        'icon': Icons.health_and_safety,
        'color': Colors.red,
        'url': 'https://bimebazar.com',
      },
      {
        'title': 'استعلام کارت خودرو',
        'icon': Icons.credit_card,
        'color': Colors.purple,
        'url': 'https://service.rahvar120.ir/',
      },
      {
        'title': 'کد پستی',
        'icon': Icons.markunread_mailbox_outlined,
        'color': Colors.deepPurple,
        'url': 'https://gnaf.post.ir/portal',
      },
      {
        'title': 'استعلام تاریخچه پلاک',
        'icon': Icons.history,
        'color': Colors.teal,
        'url': 'https://ghabzino.com/',
      },
      {
        'title': 'استعلام نمره منفی',
        'icon': Icons.gavel,
        'color': Colors.brown,
        'url': 'https://service.rahvar120.ir/',
      },
      {
        'title': 'رهگیری مرسولات پستی',
        'icon': Icons.local_shipping,
        'color': Colors.orange,
        'url': 'https://tracking.post.ir/',
      },
      {
        'title': 'نوبت دهی تعویض پلاک',
        'icon': Icons.sync_alt_rounded,
        'color': Colors.indigo,
        'url': 'https://nobatdehi.epolice.ir/',
      },
    ];

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0F172A)
          : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'استعلامات رسمی',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: inquiries.length,
        itemBuilder: (context, index) {
          final item = inquiries[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (item['url'] == 'app://contract') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ContractScreen()),
                    );
                  } else {
                    _launchInquiryUrl(context, item['url'] as String);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: (item['color'] as Color).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          item['icon'] as IconData,
                          color: item['color'] as Color,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          item['title'] as String,
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : Colors.grey[800],
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        color: isDark ? Colors.white38 : Colors.grey[500],
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SearchCarForm extends StatefulWidget {
  final List<Map<String, dynamic>> allCars;
  final String userId;
  final String userPhone;

  const _SearchCarForm({
    Key? key,
    required this.allCars,
    required this.userId,
    required this.userPhone,
  }) : super(key: key);

  @override
  State<_SearchCarForm> createState() => _SearchCarFormState();
}

class _SearchCarFormState extends State<_SearchCarForm> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  final Set<int> _expandedCards = {};

  final Map<String, String> _fieldTitles = {
    'car_name': 'نام خودرو',
    'manufacturer_group': 'گروه سازنده',
    'car_model': 'مدل',
    'engine_number_location': 'محل حک موتور',
    'engine_number_format': 'فرمت موتور',
    'chassis_number_location': 'محل حک شاسی',
    'chassis_number_format': 'فرمت شاسی',
    'specs_plate_location': 'محل پلاک مشخصات',
    'chassis_plate_location': 'محل پلاک شاسی',
    'label_location': 'محل لیبل',
    'vin_location': 'محل VIN',
    'other_notes': 'توضیحات',
    'created_by_username': 'ثبت شده توسط',
  };

  final List<String> _displayFields = [
    'car_name',
    'manufacturer_group',
    'car_model',
    'engine_number_location',
    'engine_number_format',
    'chassis_number_location',
    'chassis_number_format',
    'specs_plate_location',
    'chassis_plate_location',
    'label_location',
    'vin_location',
    'other_notes',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_performSearch);
  }

  void _performSearch() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() => _results = []);
      return;
    }

    setState(() {
      _results = widget.allCars.where((car) {
        final name = (car['car_name'] ?? '').toLowerCase();
        return name.contains(query);
      }).toList();
    });
  }

  bool _isOwner(Map<String, dynamic> car) {
    if (car['is_seed'] == 1 || car['created_by_username'] == 'admin')
      return false;
    String? carCreatedBy = car['created_by']?.toString();
    String? carCreatedByUsername = car['created_by_username']?.toString();
    if (carCreatedBy == widget.userId) return true;
    if (carCreatedByUsername == widget.userPhone) return true;
    return false;
  }

  void _deleteCar(int carId) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      final response = await http.post(
        Uri.parse('https://esalatcar.ir/api.php?action=deleteVehicle'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: {'id': carId.toString()},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('خودرو با موفقیت حذف شد'),
              backgroundColor: Colors.green,
            ),
          );
          _performSearch();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'خطا در حذف'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در ارتباط با سرور'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _editCar(Map<String, dynamic> car) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddCarScreen(carData: car)),
    ).then((isUpdated) {
      if (isUpdated == true) _performSearch();
    });
  }

  String _buildShareText(Map<String, dynamic> car) {
    String text = '🚗 اطلاعات خودرو\n━━━━━━━━━━━━━━━━━━\n';
    for (String field in _displayFields) {
      String value = car[field]?.toString() ?? '';
      String title = _fieldTitles[field] ?? field;
      if (value.isNotEmpty) text += '🔹 $title: $value\n';
    }
    text += '━━━━━━━━━━━━━━━━━━\n📎 ارسال شده از اپلیکیشن اصالت خودرو';
    return text;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            textDirection: TextDirection.rtl,
            decoration: InputDecoration(
              hintText: 'نام خودرو را جستجو کنید...',
              hintStyle: const TextStyle(fontFamily: 'Peyda'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: isDark
                  ? const Color(0xFF2C2C2C)
                  : const Color(0xFFF1F5F9),
            ),
          ),
        ),
        Expanded(
          child: _results.isEmpty && _searchController.text.isEmpty
              ? const Center(
                  child: Text(
                    'جستجو را شروع کنید',
                    style: TextStyle(fontFamily: 'Peyda', color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final car = _results[index];
                    bool isExpanded = _expandedCards.contains(index);
                    bool isOwner = _isOwner(car);

                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFF1F2937),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedCards.remove(index);
                                  } else {
                                    _expandedCards.add(index);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        textDirection: TextDirection.rtl,
                                        children: [
                                          const Icon(
                                            Icons.directions_car_filled,
                                            color: AppColors.primary,
                                            size: 24,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  car['car_name'] ?? 'نامشخص',
                                                  style: const TextStyle(
                                                    fontFamily: 'Peyda',
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.white,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                if (car['car_model']
                                                        ?.toString()
                                                        .isNotEmpty ??
                                                    false)
                                                  Text(
                                                    'مدل: ${car['car_model']}',
                                                    style: const TextStyle(
                                                      fontFamily: 'Peyda',
                                                      fontSize: 13,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: isExpanded ? -0.5 : 0,
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      child: const Icon(
                                        Icons.keyboard_arrow_left,
                                        color: Colors.grey,
                                        size: 24,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          AnimatedCrossFade(
                            firstChild: const SizedBox(
                              height: 0,
                              width: double.infinity,
                            ),
                            secondChild: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (isOwner) ...[
                                    Wrap(
                                      alignment: WrapAlignment.end,
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        _buildActionChip(
                                          label: 'ویرایش',
                                          icon: Icons.edit_outlined,
                                          color: Colors.orange,
                                          onTap: () => _editCar(car),
                                        ),
                                        _buildActionChip(
                                          label: 'حذف',
                                          icon: Icons.delete_outline,
                                          color: Colors.red,
                                          onTap: () => _deleteCar(car['id']),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                  ],

                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFF1E1E2E),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Table(
                                      columnWidths: const {
                                        0: FractionColumnWidth(0.35),
                                        1: FractionColumnWidth(0.65),
                                      },
                                      defaultVerticalAlignment:
                                          TableCellVerticalAlignment.middle,
                                      children: _displayFields
                                          .map((field) {
                                            String value =
                                                car[field]?.toString() ?? '';
                                            String title =
                                                _fieldTitles[field] ?? field;
                                            if (value.isEmpty) return null;
                                            return TableRow(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  bottom: BorderSide(
                                                    color: isDark
                                                        ? Colors.grey[800]!
                                                        : Colors.grey[700]!,
                                                    width: 0.5,
                                                  ),
                                                ),
                                              ),
                                              children: [
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 8,
                                                        horizontal: 6,
                                                      ),
                                                  child: Text(
                                                    title,
                                                    style: const TextStyle(
                                                      fontFamily: 'Peyda',
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.blueAccent,
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 8,
                                                        horizontal: 6,
                                                      ),
                                                  child: Text(
                                                    value,
                                                    style: const TextStyle(
                                                      fontFamily: 'Peyda',
                                                      fontSize: 13,
                                                      color: Colors.white70,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          })
                                          .whereType<TableRow>()
                                          .toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            crossFadeState: isExpanded
                                ? CrossFadeState.showSecond
                                : CrossFadeState.showFirst,
                            duration: const Duration(milliseconds: 300),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildActionChip({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.3), width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
