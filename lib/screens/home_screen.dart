import 'dart:convert';
import 'dart:typed_data';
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
import 'package:share_plus/share_plus.dart';
import '../core/app_theme.dart';
import 'profile_screen.dart' as profile;
import 'brands_cars_screen.dart';
import 'add_car_screen.dart';
import 'accident_form_screen.dart';
import 'expertise_form_screen.dart';
import 'damage_form_screen.dart';

class ArchiveDatabase {
  static final List<Map<String, dynamic>> _reports = [];

  static void addReport(Map<String, dynamic> report) {
    final j = Jalali.now();
    final dateStr = '${j.year}/${j.month}/${j.day}';

    final reportCopy = Map<String, dynamic>.from(report);
    reportCopy['id'] = DateTime.now().millisecondsSinceEpoch;
    reportCopy['date'] = dateStr;
    reportCopy['timestamp'] = DateTime.now().toIso8601String();

    if (reportCopy.containsKey('pdfBytes') && reportCopy['pdfBytes'] is Uint8List) {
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
  bool _isUnlocked = false;
  bool _checkingLock = true;
  bool _isLoadingGroups = true;
  bool _hasSubscription = false;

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
    {'icon': Icons.car_crash, 'title': 'کارشناسی تصادفات', 'route': 'accident', 'color': 0xFFF97316},
    {'icon': Icons.check_circle, 'title': 'تعیین اصالت', 'route': 'authenticity', 'color': 0xFFEF4444},
    {'icon': Icons.attach_money, 'title': 'ارزیابی خسارت', 'route': 'damage', 'color': 0xFF22C55E},
    {'icon': Icons.archive, 'title': 'بایگانی کارشناسی‌ها', 'route': 'archive', 'color': 0xFF3B82F6},
    {'icon': Icons.description, 'title': 'استعلامات رسمی', 'route': 'inquiry', 'color': 0xFF8B5CF6},
  ];

  final List<Map<String, dynamic>> _brandIcons = [
    {'icon': Icons.directions_car, 'color': 0xFFEF4444},
    {'icon': Icons.directions_car, 'color': 0xFFF97316},
    {'icon': Icons.directions_car, 'color': 0xFFEAB308},
    {'icon': Icons.directions_car, 'color': 0xFF22C55E},
    {'icon': Icons.directions_car, 'color': 0xFF3B82F6},
    {'icon': Icons.directions_car, 'color': 0xFF8B5CF6},
    {'icon': Icons.local_shipping, 'color': 0xFFEC4899},
    {'icon': Icons.public, 'color': 0xFF14B8A6},
    {'icon': Icons.directions_car, 'color': 0xFFF59E0B},
    {'icon': Icons.two_wheeler, 'color': 0xFF6366F1},
    {'icon': Icons.directions_bus, 'color': 0xFF84CC16},
    {'icon': Icons.agriculture, 'color': 0xFF06B6D4},
    {'icon': Icons.local_shipping, 'color': 0xFFF472B6},
  ];

  final String _apiUrl = 'https://esalatcar.ir/api.php';

  @override
  void initState() {
    super.initState();
    _checkLockStatus();
  }

  void _checkLockStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasPassword = prefs.getBool('hasPassword') ?? false;
    String? savedPass = prefs.getString('appPassword');

    if (hasPassword && savedPass != null) {
      if (mounted) setState(() => _checkingLock = false);
      _showLockScreen();
    } else {
      _loadHomeData();
    }
  }

  void _showLockScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PasswordScreen(mode: PasswordMode.lockScreen),
        fullscreenDialog: true,
      )
    ).then((isSuccess) {
      if (isSuccess == true) {
        setState(() => _isUnlocked = true);
        _loadHomeData();
      } else {
        SystemNavigator.pop();
      }
    });
  }

  void _loadHomeData() async {
    if (mounted) setState(() { _checkingLock = false; _isUnlocked = true; });
    await _getUserData();
    await _getUserInfo();
    await _checkSubscriptionStatus();
    _fetchGroups();
    _fetchAllCarsForSearch();
    _fetchHomeData();
    _fetchUserCars();
  }

  Future<void> _getUserInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      String? phone = prefs.getString('userPhone');
      
      if (mounted) setState(() { _userPhone = phone ?? 'کاربر'; });

      if (sessionId == null || sessionId.isEmpty) {
        debugPrint("No session ID found, using cached data");
        int days = prefs.getInt('remainingDays') ?? 0;
        if (mounted) setState(() { 
          _daysLeft = days; 
          _hasSubscription = days > 0; 
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$_apiUrl?action=getUserInfo'),
        headers: { 
          'Content-Type': 'application/x-www-form-urlencoded', 
          'Cookie': 'PHPSESSID=$sessionId' 
        },
      );

      debugPrint("getUserInfo Response: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        if (data['success'] == true && data['data'] != null && mounted) {
          int days = data['data']['remaining_days'] ?? 0;
          
          setState(() { 
            _daysLeft = days; 
            _hasSubscription = days > 0; 
          });
          
          await prefs.setInt('remainingDays', days);
          debugPrint("Subscription days updated from API: $days");
        } else {
          debugPrint("API returned success=false or no data");
          int days = prefs.getInt('remainingDays') ?? 0;
          if (mounted) setState(() { 
            _daysLeft = days; 
            _hasSubscription = days > 0; 
          });
        }
      } else {
        debugPrint("HTTP error: ${response.statusCode}");
        int days = prefs.getInt('remainingDays') ?? 0;
        if (mounted) setState(() { 
          _daysLeft = days; 
          _hasSubscription = days > 0; 
        });
      }
    } catch (e) {
      debugPrint("Error getting user info: $e");
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int days = prefs.getInt('remainingDays') ?? 0;
      if (mounted) setState(() { 
        _daysLeft = days; 
        _hasSubscription = days > 0; 
      });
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
      if (mounted) setState(() { 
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
        headers: { if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          List<Map<String, dynamic>> allCars = List<Map<String, dynamic>>.from(data['data']);
          setState(() {
            _userCars = allCars.where((car) =>
              car['created_by']?.toString() == _userId &&
              car['is_seed'] != 1 &&
              car['created_by_username'] != 'admin'
            ).toList();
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
        headers: { if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' },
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
        headers: { if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          List<dynamic> groupsFromServer = data['data'];
          List<dynamic> filteredGroups = groupsFromServer
              .where((g) => g['name'] != 'ثبت تصاویر' && g['name'] != 'مستندات تصویری')
              .toList();
          if (mounted) {
            setState(() {
              _carBrands = filteredGroups.asMap().entries.map((entry) {
                int index = entry.key;
                var group = entry.value;
                var brandIcon = _brandIcons[index % _brandIcons.length];

                String groupName = group['name'];
                if (groupName == 'سایر گروهها') {
                  groupName = 'سایر خودروهای سبک';
                }

                return {
                  'name': groupName,
                  'icon': brandIcon['icon'],
                  'color': brandIcon['color'],
                };
              }).toList();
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
        (Match m) => '${m[1]},'
      );
      return '$formatted تومان';
    } catch (e) { return 'تنظیم نشده'; }
  }

  Future<void> _fetchHomeData() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getSettings'),
        headers: { if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null && mounted) {
          String formattedSubPrice = _formatPrice(data['data']['monthly_subscription_price']);
          String formattedAppPrice = _formatPrice(data['data']['app_purchase_price']);

          setState(() {
            _subscriptionPrice = formattedSubPrice;
            _appPrice = formattedAppPrice;
          });

          await prefs.setString('monthly_subscription_price', formattedSubPrice);
          await prefs.setString('app_purchase_price', formattedAppPrice);
        }
      }
    } catch (e) { debugPrint("Error fetching prices: $e"); }
  }

  void _toggleTheme() async {
    bool isDark = widget.themeNotifier.value == ThemeMode.dark;
    widget.themeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', !isDark);
  }

  void _handleNavigation(String title, String route) {
    if (!_hasSubscription && route != 'inquiry') {
      _showForceSubscriptionDialog();
      return;
    }

    switch (route) {
      case 'accident':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const AccidentFormScreen()));
        break;
      case 'authenticity':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ExpertiseFormScreen()));
        break;
      case 'damage':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const DamageFormScreen()));
        break;
      case 'archive':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchiveScreen()));
        break;
      case 'inquiry':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const InquiryScreen()));
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('باز شدن: $title'), backgroundColor: AppColors.primary)
        );
    }
  }

  void _handleBrandTap(String title) {
    if (!_hasSubscription) { _showForceSubscriptionDialog(); return; }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BrandsCarsScreen(
          brandName: title,
          allCars: _allCarsForSearch,
          userId: _userId,
          userPhone: _userPhone,
        )
      )
    );
  }

  void _showSearchCarDialog() {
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24))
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
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          width: MediaQuery.of(context).size.width * 0.85,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E293B)
                : Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.close,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white54
                          : Colors.grey[600],
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline,
                  color: AppColors.primary,
                  size: 36,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'دسترسی محدود',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'برای استفاده از این بخش نیاز به اشتراک فعال دارید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : const Color(0xFF64748B),
                    height: 1.8,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'خرید اشتراک',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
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
      onTap: () => _handleNavigation(item['title'], item['route']),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!, width: 2),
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

  Widget _buildBrandCard(Map<String, dynamic> item, bool isDark) {
    Color color = Color(item['color']);
    return GestureDetector(
      onTap: () => _handleBrandTap(item['name']),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? Colors.grey[800]! : Colors.grey[200]!, width: 2),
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

  @override
  Widget build(BuildContext context) {
    if (_checkingLock || !_isUnlocked) {
      return const Scaffold(
        backgroundColor: AppColors.primary,
        body: Center(child: CircularProgressIndicator(color: Colors.white))
      );
    }
    final theme = Theme.of(context);
    bool isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(120),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E3A8A) : const Color(0xFF2563EB),
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black.withOpacity(0.4) : const Color(0xFF2563EB).withOpacity(0.25),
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
                Text(
                  'اپلیکیشن اصالت خودرو',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Row(
                  children: [
                    _buildHeaderIcon(
                      icon: isDark ? Icons.light_mode : Icons.dark_mode,
                      onTap: _toggleTheme,
                    ),
                    const SizedBox(width: 4),
                    _buildHeaderIcon(
                      icon: Icons.notifications,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                    ),
                    const SizedBox(width: 4),
                    _buildHeaderIcon(
                      icon: Icons.person,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const profile.ProfileScreen())),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth > 800) return _buildDesktopLayout(isDark, theme);
        return _buildMobileLayout(isDark, theme);
      }),
      bottomNavigationBar: MediaQuery.of(context).size.width <= 800 ? _buildFloatingBottomNav(isDark) : null,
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
          )
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildNavButton(
              icon: Icons.add_circle,
              label: 'ثبت خودرو جدید',
              isDark: isDark,
              onTap: () async {
                final result = await Navigator.push(
                  context, 
                  MaterialPageRoute(builder: (_) => const AddCarScreen())
                );
                if (result == true) {
                  _fetchAllCarsForSearch();
                  _fetchUserCars();
                  _fetchGroups();
                }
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
        ],
      ),
    );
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

  Widget _buildHeaderIcon({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            icon,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(bool isDark, ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'فرم ها و خدمات تخصصی',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
              ),
              itemCount: _mainActions.length,
              itemBuilder: (context, index) {
                return _buildServiceCard(_mainActions[index], isDark);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'برندهای خودرو',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _isLoadingGroups
                ? _buildSkeletonGrid(isDark)
                : GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 14,
              ),
              itemCount: _carBrands.length,
              itemBuilder: (context, index) {
                return _buildBrandCard(_carBrands[index], isDark);
              },
            ),
          ),
          if (_userCars.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(
                'خودروهای من',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.grey[800],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _userCars.length,
                itemBuilder: (context, index) {
                  final car = _userCars[index];
                  return _buildUserCarCard(car, isDark);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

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
              const Icon(Icons.directions_car_filled, color: AppColors.primary, size: 20),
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
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AddCarScreen(carData: car)),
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
          if (car['engine_number_location'] != null && car['engine_number_location'].toString().isNotEmpty)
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

  Widget _buildActionIcon({required IconData icon, required Color color, required VoidCallback onTap}) {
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
        body: {'id': carId.toString()},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('خودرو با موفقیت حذف شد'), backgroundColor: Colors.green)
          );
          _fetchUserCars();
          _fetchAllCarsForSearch();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['message'] ?? 'خطا در حذف'), backgroundColor: AppColors.danger)
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خطا در ارتباط با سرور'), backgroundColor: AppColors.danger)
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
                  width: 1
                )
              )
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF8F9FA),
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
                            child: const Icon(Icons.person, color: AppColors.primary)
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
                                    fontSize: 15
                                  )
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _userPhone,
                                  style: const TextStyle(
                                    fontFamily: 'Peyda',
                                    color: AppColors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1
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
                        textColor: _hasSubscription ? Colors.green : Colors.red
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ..._mainActions.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _buildSidebarActionCard(item, isDark, theme)
                )).toList(),
                const Spacer(),
                _buildSidebarButton(
                  'ثبت خودروی جدید',
                  Icons.add_circle,
                  isDark,
                  () async {
                    final result = await Navigator.push(
                      context, 
                      MaterialPageRoute(builder: (_) => const AddCarScreen())
                    );
                    if (result == true) {
                      _fetchAllCarsForSearch();
                      _fetchUserCars();
                      _fetchGroups();
                    }
                  }
                ),
                const SizedBox(height: 10),
                _buildSidebarButton(
                  'جستجوی خودرو',
                  Icons.search,
                  isDark,
                  _showSearchCarDialog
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
                  Text(
                    'برندهای خودرو',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w800
                    )
                  ),
                  const SizedBox(height: 16),
                  _isLoadingGroups
                      ? _buildSkeletonGridDesktop(isDark)
                      : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.8,
                    ),
                    itemCount: _carBrands.length,
                    itemBuilder: (context, index) =>
                        _buildBrandCardDesktop(_carBrands[index], isDark, theme),
                  ),
                  if (_userCars.isNotEmpty) ...[
                    const SizedBox(height: 32),
                    Text(
                      'خودروهای من',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: 'Peyda',
                        fontWeight: FontWeight.w800
                      )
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

  Widget _buildDesktopUserCarCard(Map<String, dynamic> car, bool isDark, ThemeData theme) {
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
          const Icon(Icons.directions_car_filled, color: AppColors.primary, size: 24),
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
                if (car['engine_number_location'] != null && car['engine_number_location'].toString().isNotEmpty)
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
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddCarScreen(carData: car)),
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

  Widget _buildInfoRow(String title, String value, bool isDark, ThemeData theme, {Color? textColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 11,
            color: isDark ? Colors.white54 : Colors.grey[600]
          )
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: textColor ?? theme.textTheme.bodyLarge?.color
          )
        ),
      ],
    );
  }

  Widget _buildSidebarActionCard(Map<String, dynamic> item, bool isDark, ThemeData theme) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleNavigation(item['title'], item['route']),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(item['icon'], color: AppColors.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item['title'],
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: theme.textTheme.bodyLarge?.color
                  ),
                  overflow: TextOverflow.ellipsis,
                )
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: isDark ? Colors.white54 : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarButton(String title, IconData icon, bool isDark, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 20),
        label: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Peyda',
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600
          ),
        ),
      ),
    );
  }

  Widget _buildBrandCardDesktop(Map<String, dynamic> item, bool isDark, ThemeData theme) {
    Color color = Color(item['color']);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleBrandTap(item['name']),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Colors.white10 : Colors.grey.shade200,
              width: 1
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item['icon'], color: color, size: 26),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  item['name'],
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'Peyda',
                    fontWeight: FontWeight.w600,
                    fontSize: 11
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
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
            borderRadius: BorderRadius.circular(12)
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(bool isDark, {required double height}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: GestureDetector(
        onTap: () {
          if (_bannerLink.isNotEmpty && _bannerLink != 'https://websera.ir/offer') {
            launchUrl(Uri.parse(_bannerLink));
          }
        },
        child: CachedNetworkImage(
          imageUrl: _bannerUrl,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          httpHeaders: const {"Accept": "image/*"},
          placeholder: (context, url) => Shimmer.fromColors(
            baseColor: isDark ? Colors.grey[800]! : Colors.grey[200]!,
            highlightColor: isDark ? Colors.grey[700]! : Colors.white,
            child: Container(
              height: height,
              color: isDark ? Colors.grey[800] : Colors.white
            ),
          ),
          errorWidget: (context, url, error) => Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.image_not_supported_outlined,
              color: AppColors.textSecondary
            ),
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
    return Scaffold(
      appBar: AppBar(title: const Text('اعلانات')),
      body: const Center(child: Text('صفحه اعلانات')),
    );
  }
}

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اشتراک')),
      body: const Center(child: Text('صفحه اشتراک')),
    );
  }
}

class PasswordScreen extends StatelessWidget {
  final PasswordMode mode;
  const PasswordScreen({Key? key, required this.mode}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, color: Colors.white, size: 80),
            const SizedBox(height: 24),
            const Text(
              'صفحه قفل',
              style: TextStyle(
                fontFamily: 'Peyda',
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'برای دسترسی به برنامه رمز را وارد کنید',
              style: TextStyle(
                fontFamily: 'Peyda',
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 200,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'ورود',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum PasswordMode { lockScreen, setPassword }

class InquiryScreen extends StatelessWidget {
  const InquiryScreen({Key? key}) : super(key: key);

  final List<Map<String, dynamic>> _inquiries = const [
    {'title': 'استعلام خلافی خودرو', 'icon': Icons.gavel, 'url': 'https://khodrooi.ir/check-violation', 'color': 0xFFE53935},
    {'title': 'استعلام سوابق بیمه', 'icon': Icons.security, 'url': 'https://www.iranecar.com/insurance-inquiry', 'color': 0xFF43A047},
    {'title': 'استعلام کارت خودرو', 'icon': Icons.badge, 'url': 'https://estelam.naja24.ir/', 'color': 0xFF1E88E5},
    {'title': 'استعلام تاریخچه پلاک', 'icon': Icons.history, 'url': 'https://pelak.ir/plate-history', 'color': 0xFFFB8C00},
    {'title': 'استعلام نمره منفی', 'icon': Icons.remove_circle_outline, 'url': 'https://rahvar120.ir/negative-score', 'color': 0xFF8E24AA},
    {'title': 'رهگیری مرسولات پستی', 'icon': Icons.local_post_office, 'url': 'https://tracking.post.ir/', 'color': 0xFF00ACC1},
    {'title': 'نوبت‌دهی تعویض پلاک', 'icon': Icons.event, 'url': 'https://نوبت.police.ir/plate-appointment', 'color': 0xFF5E35B1},
    {'title': 'ارسال مجدد کارت', 'icon': Icons.send, 'url': 'https://estelam.naja24.ir/request-card', 'color': 0xFF3949AB},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text('استعلامات رسمی', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.1,
        ),
        itemCount: _inquiries.length,
        itemBuilder: (context, index) {
          final item = _inquiries[index];
          return InkWell(
            onTap: () async {
              final uri = Uri.parse(item['url']);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                  )
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Color(item['color']).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item['icon'],
                      color: Color(item['color']),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item['title'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({Key? key}) : super(key: key);

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  List<Map<String, dynamic>> _reports = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  void _loadReports() {
    setState(() {
      _reports = ArchiveDatabase.getReports();
    });
  }

  Future<void> _deleteReport(int id) async {
    await ArchiveDatabase.deleteReport(id);
    _loadReports();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('گزارش با موفقیت حذف شد'), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('بایگانی گزارش‌ها', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep, color: Colors.red),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('پاکسازی همه'),
                  content: const Text('آیا مطمئن هستید که تمام گزارش‌ها پاک شوند؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('خیر')),
                    TextButton(
                      onPressed: () async {
                        await ArchiveDatabase.clearAll();
                        _loadReports();
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('همه گزارش‌ها پاک شدند'), backgroundColor: Colors.red),
                        );
                      },
                      child: const Text('بله'),
                    ),
                  ],
                ),
              );
            },
          )
        ],
      ),
      body: _reports.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open, size: 64, color: isDark ? Colors.white24 : Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('هنوز گزارشی ثبت نشده است.', style: TextStyle(fontFamily: 'Peyda')),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _reports.length,
              itemBuilder: (context, index) {
                final report = _reports[index];
                return Card(
                  color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    title: Text(
                      report['type'] ?? 'گزارش',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Peyda')
                    ),
                    subtitle: Text(
                      'تاریخ: ${report['date']} | شماره: ${report['caseNumber'] ?? '---'}',
                      style: const TextStyle(fontFamily: 'Peyda')
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.visibility),
                          tooltip: 'مشاهده',
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text(report['caseNumber'] ?? 'بدون شماره پرونده'),
                                content: Text(report['summary'] ?? 'بدون توضیحات'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('بستن')
                                  )
                                ],
                              )
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
                          tooltip: 'PDF',
                          onPressed: () async {
                            final dynamic pdfData = report['pdfBytes'];
                            if (pdfData is Uint8List) {
                              await Printing.sharePdf(
                                bytes: pdfData,
                                filename: '${report['type']}_${report['id']}.pdf',
                              );
                            } else if (pdfData != null) {
                              try {
                                if (pdfData is String) {
                                  final bytes = base64Decode(pdfData);
                                  await Printing.sharePdf(
                                    bytes: bytes,
                                    filename: '${report['type']}_${report['id']}.pdf',
                                  );
                                  return;
                                }
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('فایل PDF یافت نشد. لطفا مجددا گزارش را بسازید.'), backgroundColor: Colors.red)
                                );
                              }
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('فایل PDF یافت نشد. لطفا مجددا گزارش را بسازید.'), backgroundColor: Colors.red)
                              );
                            }
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: Colors.red),
                          tooltip: 'حذف',
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('حذف گزارش'),
                                content: const Text('آیا از حذف این گزارش اطمینان دارید؟'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('انصراف')
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _deleteReport(report['id']);
                                    },
                                    child: const Text('حذف', style: TextStyle(color: Colors.red)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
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
    required this.allCars,
    required this.userId,
    required this.userPhone,
  });

  @override
  State<_SearchCarForm> createState() => _SearchCarFormState();
}

class _SearchCarFormState extends State<_SearchCarForm> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredCars = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _filteredCars = widget.allCars;
    _searchController.addListener(() {
      final query = _searchController.text.trim().toLowerCase();
      setState(() {
        _isSearching = query.isNotEmpty;
        _filteredCars = query.isEmpty
            ? widget.allCars
            : widget.allCars.where((car) =>
                (car['car_name']?.toString().toLowerCase() ?? '').contains(query) ||
                (car['car_model']?.toString().toLowerCase() ?? '').contains(query) ||
                (car['manufacturer_group']?.toString().toLowerCase() ?? '').contains(query)
            ).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'جستجوی پیشرفته خودرو',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: isDark ? Colors.white54 : Colors.grey[600]),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.grey[100],
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isSearching ? AppColors.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 15,
                color: isDark ? Colors.white : Colors.black87,
              ),
              decoration: InputDecoration(
                hintText: 'جستجو بر اساس نام، مدل یا برند...',
                hintStyle: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 14,
                  color: isDark ? Colors.white54 : Colors.grey[500],
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: isDark ? Colors.white54 : Colors.grey[500],
                  size: 24,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear,
                          color: isDark ? Colors.white54 : Colors.grey[500],
                          size: 20,
                        ),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              ),
            ),
          ),
        ),
        if (_searchController.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${_filteredCars.length} نتیجه پیدا شد',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 13,
                  color: isDark ? Colors.white54 : Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: _filteredCars.isEmpty && _searchController.text.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off,
                        size: 64,
                        color: isDark ? Colors.white24 : Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'نتیجه‌ای یافت نشد',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white54 : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'سعی کنید با کلمات دیگری جستجو کنید',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 13,
                          color: isDark ? Colors.white38 : Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _filteredCars.length,
                  itemBuilder: (ctx, index) {
                    final car = _filteredCars[index];
                    final String carName = car['car_name']?.toString() ?? 'نامشخص';
                    final String carModel = car['car_model']?.toString() ?? '';
                    final String brandName = car['manufacturer_group']?.toString() ?? '';

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          if (brandName.isNotEmpty) {
                            Navigator.push(
                              ctx,
                              MaterialPageRoute(
                                builder: (_) => BrandsCarsScreen(
                                  brandName: brandName,
                                  allCars: widget.allCars,
                                  userId: widget.userId,
                                  userPhone: widget.userPhone,
                                ),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('برند این خودرو مشخص نیست'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.directions_car,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      carName,
                                      style: TextStyle(
                                        fontFamily: 'Peyda',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        if (carModel.isNotEmpty) ...[
                                          Icon(
                                            Icons.event_note,
                                            size: 14,
                                            color: isDark ? Colors.white54 : Colors.grey[500],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            carModel,
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              fontSize: 13,
                                              color: isDark ? Colors.white70 : Colors.grey[700],
                                            ),
                                          ),
                                        ],
                                        if (brandName.isNotEmpty && carModel.isNotEmpty)
                                          Container(
                                            width: 4,
                                            height: 4,
                                            margin: const EdgeInsets.symmetric(horizontal: 8),
                                            decoration: BoxDecoration(
                                              color: isDark ? Colors.white38 : Colors.grey[400],
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        if (brandName.isNotEmpty)
                                          Flexible(
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.business,
                                                  size: 14,
                                                  color: isDark ? Colors.white54 : Colors.grey[500],
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    brandName,
                                                    style: TextStyle(
                                                      fontFamily: 'Peyda',
                                                      fontSize: 13,
                                                      color: isDark ? Colors.white70 : Colors.grey[700],
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_left,
                                color: isDark ? Colors.white38 : Colors.grey[400],
                                size: 28,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// این کلاس‌ها حذف شدند و به فایل‌های جداگانه منتقل شدند:
// AccidentFormScreen -> accident_form_screen.dart
// ExpertiseFormScreen -> expertise_form_screen.dart  
// DamageFormScreen -> damage_form_screen.dart