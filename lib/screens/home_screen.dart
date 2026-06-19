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
        Uri.parse('$_apiUrl?action=getAllVehiclesForSearch'),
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
      
      // استفاده از API جدید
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
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddCarScreen())),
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
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AddCarScreen(carData: car)),
                      );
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
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddCarScreen()))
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
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddCarScreen(carData: car)),
                  );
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

class AddCarScreen extends StatefulWidget {
  final Map<String, dynamic>? carData;
  const AddCarScreen({Key? key, this.carData}) : super(key: key);
  @override
  State<AddCarScreen> createState() => _AddCarScreenState();
}

class _AddCarScreenState extends State<AddCarScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ثبت خودرو جدید')),
      body: const Center(child: Text('فرم ثبت خودرو')),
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

  @override
  void initState() {
    super.initState();
    _filteredCars = widget.allCars;
    _searchController.addListener(() {
      final query = _searchController.text.trim().toLowerCase();
      setState(() {
        _filteredCars = query.isEmpty
            ? widget.allCars
            : widget.allCars.where((car) =>
                (car['car_name']?.toString().toLowerCase() ?? '').contains(query) ||
                (car['car_model']?.toString().toLowerCase() ?? '').contains(query)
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'جستجو...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => _searchController.clear()
              ),
              filled: true,
              fillColor: isDark ? Colors.grey[800] : Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _filteredCars.length,
            itemBuilder: (ctx, index) {
              final car = _filteredCars[index];
              return ListTile(
                title: Text(car['car_name'] ?? ''),
                subtitle: Text(car['car_model'] ?? ''),
                onTap: () {
                  Navigator.pop(ctx);
                  String brandName = car['manufacturer_group'] ?? '';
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
                      const SnackBar(content: Text('برند این خودرو مشخص نیست'))
                    );
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class AccidentFormScreen extends StatefulWidget {
  const AccidentFormScreen({Key? key}) : super(key: key);

  @override
  State<AccidentFormScreen> createState() => _AccidentFormScreenState();
}

class _AccidentFormScreenState extends State<AccidentFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _weather = TextEditingController();

  final TextEditingController _guilty1Vehicle = TextEditingController();
  final TextEditingController _guilty1Police = TextEditingController();
  final TextEditingController _guilty1Name = TextEditingController();
  final TextEditingController _guilty1Father = TextEditingController();
  final TextEditingController _guilty1License = TextEditingController();
  final TextEditingController _guilty1Route = TextEditingController();

  final TextEditingController _guilty2Vehicle = TextEditingController();
  final TextEditingController _guilty2Police = TextEditingController();
  final TextEditingController _guilty2Name = TextEditingController();
  final TextEditingController _guilty2Father = TextEditingController();
  final TextEditingController _guilty2License = TextEditingController();
  final TextEditingController _guilty2Route = TextEditingController();

  final TextEditingController _victim1Vehicle = TextEditingController();
  final TextEditingController _victim1Police = TextEditingController();
  final TextEditingController _victim1Name = TextEditingController();
  final TextEditingController _victim1Father = TextEditingController();
  final TextEditingController _victim1License = TextEditingController();
  final TextEditingController _victim1Route = TextEditingController();

  final TextEditingController _victim2Vehicle = TextEditingController();
  final TextEditingController _victim2Police = TextEditingController();
  final TextEditingController _victim2Name = TextEditingController();
  final TextEditingController _victim2Father = TextEditingController();
  final TextEditingController _victim2License = TextEditingController();
  final TextEditingController _victim2Route = TextEditingController();

  final TextEditingController _victim3Vehicle = TextEditingController();
  final TextEditingController _victim3Police = TextEditingController();
  final TextEditingController _victim3Name = TextEditingController();
  final TextEditingController _victim3Father = TextEditingController();
  final TextEditingController _victim3License = TextEditingController();
  final TextEditingController _victim3Route = TextEditingController();

  final TextEditingController _analysis = TextEditingController();
  final TextEditingController _theory = TextEditingController();
  final TextEditingController _expertSignature = TextEditingController();

  int _year = 1403;
  int _month = 1;
  int _day = 1;

  bool _showGuilty1 = true;
  bool _showGuilty2 = true;
  bool _showVictim1 = true;
  bool _showVictim2 = true;
  bool _showVictim3 = true;

  @override
  void dispose() {
    _caseNumber.dispose();
    _attachment.dispose();
    _address.dispose();
    _time.dispose();
    _weather.dispose();
    _guilty1Vehicle.dispose();
    _guilty1Police.dispose();
    _guilty1Name.dispose();
    _guilty1Father.dispose();
    _guilty1License.dispose();
    _guilty1Route.dispose();
    _guilty2Vehicle.dispose();
    _guilty2Police.dispose();
    _guilty2Name.dispose();
    _guilty2Father.dispose();
    _guilty2License.dispose();
    _guilty2Route.dispose();
    _victim1Vehicle.dispose();
    _victim1Police.dispose();
    _victim1Name.dispose();
    _victim1Father.dispose();
    _victim1License.dispose();
    _victim1Route.dispose();
    _victim2Vehicle.dispose();
    _victim2Police.dispose();
    _victim2Name.dispose();
    _victim2Father.dispose();
    _victim2License.dispose();
    _victim2Route.dispose();
    _victim3Vehicle.dispose();
    _victim3Police.dispose();
    _victim3Name.dispose();
    _victim3Father.dispose();
    _victim3License.dispose();
    _victim3Route.dispose();
    _analysis.dispose();
    _theory.dispose();
    _expertSignature.dispose();
    super.dispose();
  }

  Future<pw.Font> _loadPeydaFont() async {
    final ByteData byteData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    return pw.Font.ttf(byteData);
  }

  Future<pw.Font> _loadTitrFont() async {
    try {
      final ByteData byteData = await rootBundle.load('assets/fonts/B-Titr.ttf');
      return pw.Font.ttf(byteData);
    } catch (e) {
      return await _loadPeydaFont();
    }
  }

  Future<void> _saveAndGeneratePdf() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final Map<String, dynamic> data = {
      'type': 'کارشناسی تصادفات',
      'caseNumber': _caseNumber.text,
      'attachment': _attachment.text,
      'date': '$_year/$_month/$_day',
      'address': _address.text,
      'time': _time.text,
      'weather': _weather.text,
      'guilty1': {
        'vehicle': _guilty1Vehicle.text,
        'police': _guilty1Police.text,
        'name': _guilty1Name.text,
        'father': _guilty1Father.text,
        'license': _guilty1License.text,
        'route': _guilty1Route.text,
      },
      'guilty2': {
        'vehicle': _guilty2Vehicle.text,
        'police': _guilty2Police.text,
        'name': _guilty2Name.text,
        'father': _guilty2Father.text,
        'license': _guilty2License.text,
        'route': _guilty2Route.text,
      },
      'victim1': {
        'vehicle': _victim1Vehicle.text,
        'police': _victim1Police.text,
        'name': _victim1Name.text,
        'father': _victim1Father.text,
        'license': _victim1License.text,
        'route': _victim1Route.text,
      },
      'victim2': {
        'vehicle': _victim2Vehicle.text,
        'police': _victim2Police.text,
        'name': _victim2Name.text,
        'father': _victim2Father.text,
        'license': _victim2License.text,
        'route': _victim2Route.text,
      },
      'victim3': {
        'vehicle': _victim3Vehicle.text,
        'police': _victim3Police.text,
        'name': _victim3Name.text,
        'father': _victim3Father.text,
        'license': _victim3License.text,
        'route': _victim3Route.text,
      },
      'analysis': _analysis.text,
      'theory': _theory.text,
      'expertSignature': _expertSignature.text,
    };

    final pw.Font peydaFont = await _loadPeydaFont();
    final pw.Font titrFont = await _loadTitrFont();
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: peydaFont));

    final now = Jalali.now();
    final dateStr = '${now.year}/${now.month}/${now.day}';

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (pw.Context context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                'بسمه تعالی',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 14,
                  color: PdfColors.blue800,
                ),
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Center(
              child: pw.Text(
                'گزارش کارشناسی تصادفات',
                style: pw.TextStyle(
                  font: titrFont,
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey400),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'شماره پرونده', _caseNumber.text),
                  _buildPdfRow2(peydaFont, 'پیوست', _attachment.text),
                  _buildPdfRow2(peydaFont, 'تاریخ', '$_year/$_month/$_day'),
                  _buildPdfRow2(peydaFont, 'آدرس', _address.text),
                  _buildPdfRow2(peydaFont, 'زمان حادثه', _time.text),
                  _buildPdfRow2(peydaFont, 'وضعیت آب و هوا', _weather.text),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'مقصر اول',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.red800,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'نوع وسیله نقلیه', _guilty1Vehicle.text),
                  _buildPdfRow2(peydaFont, 'شماره انتظامی', _guilty1Police.text),
                  _buildPdfRow2(peydaFont, 'نام راننده', _guilty1Name.text),
                  _buildPdfRow2(peydaFont, 'نام پدر', _guilty1Father.text),
                  _buildPdfRow2(peydaFont, 'شماره گواهینامه', _guilty1License.text),
                  _buildPdfRow2(peydaFont, 'مسیر حرکت', _guilty1Route.text),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'مقصر دوم',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.orange800,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'نوع وسیله نقلیه', _guilty2Vehicle.text),
                  _buildPdfRow2(peydaFont, 'شماره انتظامی', _guilty2Police.text),
                  _buildPdfRow2(peydaFont, 'نام راننده', _guilty2Name.text),
                  _buildPdfRow2(peydaFont, 'نام پدر', _guilty2Father.text),
                  _buildPdfRow2(peydaFont, 'شماره گواهینامه', _guilty2License.text),
                  _buildPdfRow2(peydaFont, 'مسیر حرکت', _guilty2Route.text),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'زیان‌دیده اول',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green800,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'نوع وسیله نقلیه', _victim1Vehicle.text),
                  _buildPdfRow2(peydaFont, 'شماره انتظامی', _victim1Police.text),
                  _buildPdfRow2(peydaFont, 'نام راننده', _victim1Name.text),
                  _buildPdfRow2(peydaFont, 'نام پدر', _victim1Father.text),
                  _buildPdfRow2(peydaFont, 'شماره گواهینامه', _victim1License.text),
                  _buildPdfRow2(peydaFont, 'مسیر حرکت', _victim1Route.text),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'زیان‌دیده دوم',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue800,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'نوع وسیله نقلیه', _victim2Vehicle.text),
                  _buildPdfRow2(peydaFont, 'شماره انتظامی', _victim2Police.text),
                  _buildPdfRow2(peydaFont, 'نام راننده', _victim2Name.text),
                  _buildPdfRow2(peydaFont, 'نام پدر', _victim2Father.text),
                  _buildPdfRow2(peydaFont, 'شماره گواهینامه', _victim2License.text),
                  _buildPdfRow2(peydaFont, 'مسیر حرکت', _victim2Route.text),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'زیان‌دیده سوم',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.purple800,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: const {
                  0: pw.FlexColumnWidth(0.3),
                  1: pw.FlexColumnWidth(0.7),
                },
                children: [
                  _buildPdfRow2(peydaFont, 'نوع وسیله نقلیه', _victim3Vehicle.text),
                  _buildPdfRow2(peydaFont, 'شماره انتظامی', _victim3Police.text),
                  _buildPdfRow2(peydaFont, 'نام راننده', _victim3Name.text),
                  _buildPdfRow2(peydaFont, 'نام پدر', _victim3Father.text),
                  _buildPdfRow2(peydaFont, 'شماره گواهینامه', _victim3License.text),
                  _buildPdfRow2(peydaFont, 'مسیر حرکت', _victim3Route.text),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'تجزیه و تحلیل:',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                _analysis.text.isEmpty ? '--------------------' : _analysis.text,
                style: pw.TextStyle(
                  font: peydaFont,
                  fontSize: 10,
                ),
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text(
              'نظریه کارشناسی:',
              style: pw.TextStyle(
                font: titrFont,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                _theory.text.isEmpty ? '--------------------' : _theory.text,
                style: pw.TextStyle(
                  font: peydaFont,
                  fontSize: 10,
                ),
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'مهر و امضای کارشناس:',
                  style: pw.TextStyle(
                    font: titrFont,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _expertSignature.text.isEmpty ? '________________' : _expertSignature.text,
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey400),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'تاریخ چاپ: $dateStr',
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.Text(
                  'نسخه چاپی',
                  style: pw.TextStyle(
                    font: peydaFont,
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ));

    final pdfBytes = await pdf.save();
    data['pdfBytes'] = pdfBytes;

    ArchiveDatabase.addReport(data);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش در بایگانی ذخیره شد'), backgroundColor: Colors.green)
      );
    }

    await Printing.sharePdf(bytes: pdfBytes, filename: 'accident_report.pdf');
  }

  pw.TableRow _buildPdfRow2(pw.Font font, String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: font,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(
            value.isEmpty ? '---' : value,
            style: pw.TextStyle(
              font: font,
              fontSize: 9,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children, {bool isExpanded = true}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildToggleCard(String title, bool isVisible, Function(bool) onChange, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Column(
        children: [
          CheckboxListTile(
            title: Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            value: isVisible,
            onChanged: (v) => onChange(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.primary,
          ),
          if (isVisible)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(children: children),
            ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textDirection: TextDirection.rtl,
        style: const TextStyle(
          fontFamily: 'Peyda',
          fontSize: 13,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint ?? label,
          hintStyle: const TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
          ),
          labelStyle: const TextStyle(
            fontFamily: 'Peyda',
            fontSize: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2D3748)
              : const Color(0xFFF8FAFC),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'لطفاً $label را وارد کنید';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'کارشناسی تصادفات',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
            onPressed: _saveAndGeneratePdf,
            tooltip: 'ذخیره و خروجی PDF',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'بسمه تعالی',
                  style: TextStyle(
                    fontFamily: 'B Titr',
                    fontSize: 16,
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'کارشناسی تصادفات',
                  style: TextStyle(
                    fontFamily: 'B Titr',
                    fontSize: 14,
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _buildCard('اطلاعات پرونده', [
                _buildFormField(
                  controller: _caseNumber,
                  label: 'شماره پرونده',
                ),
                _buildFormField(
                  controller: _attachment,
                  label: 'پیوست',
                ),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    const Text(
                      'تاریخ: ',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'سال',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _year = int.tryParse(v) ?? 1403,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'ماه',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _month = int.tryParse(v) ?? 1,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'روز',
                          hintStyle: TextStyle(fontFamily: 'Peyda', fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (v) => _day = int.tryParse(v) ?? 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildFormField(
                  controller: _address,
                  label: 'آدرس',
                ),
                _buildFormField(
                  controller: _time,
                  label: 'زمان حادثه (ساعت)',
                  hint: 'مثال: 14:30',
                ),
                _buildFormField(
                  controller: _weather,
                  label: 'وضعیت آب و هوا',
                  hint: 'آفتابی / بارانی / برفی / ابری',
                ),
              ]),
              _buildToggleCard('مقصر اول', _showGuilty1, (val) => setState(() => _showGuilty1 = val), [
                _buildFormField(
                  controller: _guilty1Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _guilty1Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _guilty1Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _guilty1Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _guilty1License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _guilty1Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('مقصر دوم', _showGuilty2, (val) => setState(() => _showGuilty2 = val), [
                _buildFormField(
                  controller: _guilty2Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _guilty2Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _guilty2Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _guilty2Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _guilty2License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _guilty2Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده اول', _showVictim1, (val) => setState(() => _showVictim1 = val), [
                _buildFormField(
                  controller: _victim1Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim1Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim1Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim1Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim1License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim1Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده دوم', _showVictim2, (val) => setState(() => _showVictim2 = val), [
                _buildFormField(
                  controller: _victim2Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim2Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim2Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim2Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim2License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim2Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildToggleCard('زیان‌دیده سوم', _showVictim3, (val) => setState(() => _showVictim3 = val), [
                _buildFormField(
                  controller: _victim3Vehicle,
                  label: 'نوع وسیله نقلیه',
                ),
                _buildFormField(
                  controller: _victim3Police,
                  label: 'شماره انتظامی',
                ),
                _buildFormField(
                  controller: _victim3Name,
                  label: 'نام راننده',
                ),
                _buildFormField(
                  controller: _victim3Father,
                  label: 'نام پدر',
                ),
                _buildFormField(
                  controller: _victim3License,
                  label: 'شماره گواهینامه',
                ),
                _buildFormField(
                  controller: _victim3Route,
                  label: 'مسیر حرکت',
                ),
              ]),
              _buildCard('تجزیه و تحلیل', [
                _buildFormField(
                  controller: _analysis,
                  label: 'تجزیه و تحلیل',
                  maxLines: 4,
                ),
              ]),
              _buildCard('نظریه کارشناسی', [
                _buildFormField(
                  controller: _theory,
                  label: 'نظریه کارشناسی',
                  maxLines: 4,
                ),
              ]),
              _buildCard('مهر و امضای کارشناس', [
                _buildFormField(
                  controller: _expertSignature,
                  label: 'مهر و امضای کارشناس',
                ),
              ]),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _saveAndGeneratePdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    'ذخیره و خروجی PDF',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class ExpertiseFormScreen extends StatefulWidget {
  const ExpertiseFormScreen({Key? key}) : super(key: key);

  @override
  State<ExpertiseFormScreen> createState() => _ExpertiseFormScreenState();
}

class _ExpertiseFormScreenState extends State<ExpertiseFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _reportTitle = TextEditingController(text: 'گزارش کارشناسی اصالت خودرو');
  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _reportText = TextEditingController(
    text: 'با احترام در اجرای قرار صادره موضوع پرونده کلاسه فوق در تاریخ مندرج ضمن بازدید و معاینه فنی وسیله نقلیه مذکور نظریه کارشناسی به شرح ذیل به آگاهی می رساند'
  );
  final TextEditingController _opinion = TextEditingController(
    text: 'با توجه به بازدید ارکان وسیله نقلیه یاد شده بالا و مطابقت آن با اسناد وسیله نقلیه ، اصالت آن مورد تایید اعلام می گردد.'
  );

  final TextEditingController _vehicleType = TextEditingController();
  final TextEditingController _system = TextEditingController();
  final TextEditingController _tip = TextEditingController();
  final TextEditingController _policeNumber = TextEditingController();
  final TextEditingController _engineNo = TextEditingController();
  final TextEditingController _chassisNo = TextEditingController();
  final TextEditingController _color = TextEditingController();
  final TextEditingController _axles = TextEditingController();
  final TextEditingController _model = TextEditingController();

  int _year = 1403, _month = 1, _day = 1;
  bool _showVehicleFields = true;

  Future<pw.Font> _loadPeydaFont() async {
    final ByteData byteData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    return pw.Font.ttf(byteData);
  }

  Future<void> _saveAndGeneratePdf() async {
    final Map<String, dynamic> data = {
      'type': 'تعیین اصالت',
      'caseNumber': _caseNumber.text,
      'date': '$_year/$_month/$_day',
      'attachment': _attachment.text,
      'opinion': _opinion.text,
      'vehicleType': _vehicleType.text,
      'reportText': _reportText.text,
    };

    final pw.Font ttf = await _loadPeydaFont();
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: ttf));
    final now = Jalali.now();

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (pw.Context context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              color: PdfColors.blue800,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('گزارش تعیین اصالت', style: pw.TextStyle(fontSize: 18, color: PdfColors.white, fontWeight: pw.FontWeight.bold, font: ttf)),
                  pw.Text('تاریخ: ${now.year}/${now.month}/${now.day}', style: pw.TextStyle(fontSize: 10, color: PdfColors.white, font: ttf)),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            _buildPdfRow(ttf, 'عنوان گزارش', _reportTitle.text),
            _buildPdfRow(ttf, 'شماره پرونده', _caseNumber.text),
            _buildPdfRow(ttf, 'پیوست', _attachment.text),
            pw.SizedBox(height: 20),
            pw.Text('مشخصات وسیله نقلیه:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf, fontSize: 14)),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1.5)},
              children: [
                _buildPdfRow2(ttf, 'نوع وسیله', _vehicleType.text),
                _buildPdfRow2(ttf, 'سیستم', _system.text),
                _buildPdfRow2(ttf, 'تیپ', _tip.text),
                _buildPdfRow2(ttf, 'شماره انتظامی', _policeNumber.text),
                _buildPdfRow2(ttf, 'شماره موتور', _engineNo.text),
                _buildPdfRow2(ttf, 'شماره شاسی', _chassisNo.text),
                _buildPdfRow2(ttf, 'رنگ', _color.text),
                _buildPdfRow2(ttf, 'تعداد محور', _axles.text),
                _buildPdfRow2(ttf, 'مدل', _model.text),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text('گزارش کارشناس:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf)),
            pw.Text(_reportText.text, style: pw.TextStyle(font: ttf, fontSize: 10)),
            pw.SizedBox(height: 20),
            pw.Text('نظریه کارشناسی:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf)),
            pw.Text(_opinion.text, style: pw.TextStyle(font: ttf, fontSize: 10)),
          ],
        ),
      ),
    ));

    final pdfBytes = await pdf.save();
    data['pdfBytes'] = pdfBytes;

    ArchiveDatabase.addReport(data);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش ذخیره شد'), backgroundColor: Colors.green)
      );
    }

    await Printing.sharePdf(bytes: pdfBytes, filename: 'expertise_report.pdf');
  }

  pw.Widget _buildPdfRow(pw.Font ttf, String label, String value) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
      child: pw.Row(children: [
        pw.SizedBox(width: 100, child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf))),
        pw.Expanded(child: pw.Text(value, style: pw.TextStyle(font: ttf))),
      ]),
    );
  }

  pw.TableRow _buildPdfRow2(pw.Font ttf, String label, String value) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey50),
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf, fontSize: 10))),
        pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(value, style: pw.TextStyle(font: ttf, fontSize: 10))),
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  Widget _buildToggleCard(String title, bool isVisible, Function(bool) onChange, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          CheckboxListTile(
            title: Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            value: isVisible,
            onChanged: (v) => onChange(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (isVisible)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(children: children),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text('تعیین اصالت', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCard('اطلاعات اولیه', [
                _buildFormField(
                  controller: _reportTitle,
                  label: 'عنوان گزارش',
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _caseNumber,
                      label: 'شماره پرونده',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _attachment,
                      label: 'پیوست',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    const Text('تاریخ: '),
                    SizedBox(
                      width: 50,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'سال'),
                        onChanged: (v) => _year = int.tryParse(v) ?? 1403,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'ماه'),
                        onChanged: (v) => _month = int.tryParse(v) ?? 1,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'روز'),
                        onChanged: (v) => _day = int.tryParse(v) ?? 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _reportText,
                  label: 'متن گزارش پایه',
                  maxLines: 3,
                ),
              ]),
              _buildToggleCard('مشخصات وسیله نقلیه', _showVehicleFields, (val) => setState(() => _showVehicleFields = val), [
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _vehicleType,
                      label: 'نوع وسیله',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _system,
                      label: 'سیستم',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _tip,
                      label: 'تیپ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _policeNumber,
                      label: 'شماره انتظامی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _engineNo,
                      label: 'شماره موتور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _chassisNo,
                      label: 'شماره شاسی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _color,
                      label: 'رنگ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _axles,
                      label: 'تعداد محور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _model,
                      label: 'مدل',
                    )
                  ),
                ]),
              ]),
              const SizedBox(height: 10),
              _buildFormField(
                controller: _opinion,
                label: 'نظریه کارشناسی',
                maxLines: 3,
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saveAndGeneratePdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    'ذخیره و خروجی PDF',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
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
}

class DamageFormScreen extends StatefulWidget {
  const DamageFormScreen({Key? key}) : super(key: key);

  @override
  State<DamageFormScreen> createState() => _DamageFormScreenState();
}

class _DamageFormScreenState extends State<DamageFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _caseNumber = TextEditingController();
  final TextEditingController _attachment = TextEditingController();
  final TextEditingController _reportText = TextEditingController(
    text: 'با احترام در اجرای قرار صادره موضوع پرونده کلاسه فوق در تاریخ مندرج ضمن بازدید و معاینه فنی خودروی مذکور نظریه کارشناسی به شرح ذیل به آگاهی می رساند'
  );
  final TextEditingController _opinion = TextEditingController(
    text: 'با توجه به تعمیر و تعویض قطعات و با احتساب اجرت تعمیرات صافکاری ، نقاشی و مکانیکی میزان خسارت وارده جمعا مبلغ ریال معادل تومان برآورد و تعیین می گردد'
  );

  final TextEditingController _vehicleType = TextEditingController();
  final TextEditingController _system = TextEditingController();
  final TextEditingController _tip = TextEditingController();
  final TextEditingController _policeNumber = TextEditingController();
  final TextEditingController _engineNo = TextEditingController();
  final TextEditingController _chassisNo = TextEditingController();
  final TextEditingController _color = TextEditingController();
  final TextEditingController _axles = TextEditingController();
  final TextEditingController _model = TextEditingController();

  final TextEditingController _damageParts = TextEditingController();
  final TextEditingController _priceDrop = TextEditingController();

  int _year = 1403, _month = 1, _day = 1;

  Future<pw.Font> _loadPeydaFont() async {
    final ByteData byteData = await rootBundle.load('assets/fonts/Peyda-Regular.ttf');
    return pw.Font.ttf(byteData);
  }

  Future<void> _saveAndGeneratePdf() async {
    final Map<String, dynamic> data = {
      'type': 'ارزیابی خسارت',
      'caseNumber': _caseNumber.text,
      'date': '$_year/$_month/$_day',
      'damageParts': _damageParts.text,
      'priceDrop': _priceDrop.text,
      'reportText': _reportText.text,
      'opinion': _opinion.text,
    };

    final pw.Font ttf = await _loadPeydaFont();
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: ttf));
    final now = Jalali.now();

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (pw.Context context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              color: PdfColors.orange800,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('گزارش ارزیابی خسارت', style: pw.TextStyle(fontSize: 18, color: PdfColors.white, fontWeight: pw.FontWeight.bold, font: ttf)),
                  pw.Text('تاریخ: ${now.year}/${now.month}/${now.day}', style: pw.TextStyle(fontSize: 10, color: PdfColors.white, font: ttf)),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            _buildPdfRow(ttf, 'شماره پرونده', _caseNumber.text),
            pw.SizedBox(height: 20),
            pw.Text('مشخصات وسیله نقلیه:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf)),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1.5)},
              children: [
                _buildPdfRow2(ttf, 'نوع وسیله', _vehicleType.text),
                _buildPdfRow2(ttf, 'سیستم', _system.text),
                _buildPdfRow2(ttf, 'تیپ', _tip.text),
                _buildPdfRow2(ttf, 'شماره انتظامی', _policeNumber.text),
                _buildPdfRow2(ttf, 'شماره موتور', _engineNo.text),
                _buildPdfRow2(ttf, 'شماره شاسی', _chassisNo.text),
                _buildPdfRow2(ttf, 'رنگ', _color.text),
                _buildPdfRow2(ttf, 'تعداد محور', _axles.text),
                _buildPdfRow2(ttf, 'مدل', _model.text),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(color: PdfColors.red50, borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('قسمت‌های آسیب دیده:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf, color: PdfColors.red800)),
                  pw.SizedBox(height: 5),
                  pw.Text(_damageParts.text, style: pw.TextStyle(font: ttf)),
                  pw.SizedBox(height: 10),
                  pw.Text('افت قیمت خودرو: ${_priceDrop.text} تومان', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf)),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text('نظریه کارشناسی:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf)),
            pw.Text(_opinion.text, style: pw.TextStyle(font: ttf, fontSize: 10)),
          ],
        ),
      ),
    ));

    final pdfBytes = await pdf.save();
    data['pdfBytes'] = pdfBytes;

    ArchiveDatabase.addReport(data);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('گزارش ذخیره شد'), backgroundColor: Colors.green)
      );
    }

    await Printing.sharePdf(bytes: pdfBytes, filename: 'damage_report.pdf');
  }

  pw.Widget _buildPdfRow(pw.Font ttf, String label, String value) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
      child: pw.Row(children: [
        pw.SizedBox(width: 100, child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf))),
        pw.Expanded(child: pw.Text(value, style: pw.TextStyle(font: ttf))),
      ]),
    );
  }

  pw.TableRow _buildPdfRow2(pw.Font ttf, String label, String value) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey50),
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttf, fontSize: 10))),
        pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(value, style: pw.TextStyle(font: ttf, fontSize: 10))),
      ],
    );
  }

  Widget _buildCard(String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: const TextStyle(fontFamily: 'Peyda', fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text('ارزیابی خسارت', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCard('اطلاعات پرونده', [
                _buildFormField(
                  controller: _caseNumber,
                  label: 'شماره پرونده',
                ),
                const SizedBox(height: 10),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    const Text('تاریخ: '),
                    SizedBox(
                      width: 50,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'سال'),
                        onChanged: (v) => _year = int.tryParse(v) ?? 1403,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'ماه'),
                        onChanged: (v) => _month = int.tryParse(v) ?? 1,
                      ),
                    ),
                    const Text(' / '),
                    SizedBox(
                      width: 40,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'روز'),
                        onChanged: (v) => _day = int.tryParse(v) ?? 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _attachment,
                  label: 'پیوست',
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _reportText,
                  label: 'گزارش',
                  maxLines: 3,
                ),
              ]),
              _buildCard('مشخصات وسیله نقلیه', [
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _vehicleType,
                      label: 'نوع وسیله',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _system,
                      label: 'سیستم',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _tip,
                      label: 'تیپ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _policeNumber,
                      label: 'شماره انتظامی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _engineNo,
                      label: 'شماره موتور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _chassisNo,
                      label: 'شماره شاسی',
                    )
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _buildFormField(
                      controller: _color,
                      label: 'رنگ',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _axles,
                      label: 'تعداد محور',
                    )
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildFormField(
                      controller: _model,
                      label: 'مدل',
                    )
                  ),
                ]),
              ]),
              _buildCard('اطلاعات خسارت', [
                _buildFormField(
                  controller: _damageParts,
                  label: 'قسمت‌های آسیب دیده وسیله نقلیه',
                  maxLines: 3,
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _priceDrop,
                  label: 'افت قیمت خودرو (تومان)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                _buildFormField(
                  controller: _opinion,
                  label: 'نظریه کارشناسی',
                  maxLines: 3,
                ),
              ]),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saveAndGeneratePdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text(
                    'ذخیره و خروجی PDF',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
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
}