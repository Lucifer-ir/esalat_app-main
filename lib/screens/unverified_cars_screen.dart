// lib/screens/unverified_cars_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../core/app_theme.dart';
import 'unverified_car_form_screen.dart';

class UnverifiedCarsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> allCars;
  final String userId;
  final String userPhone;

  const UnverifiedCarsScreen({
    Key? key,
    required this.allCars,
    required this.userId,
    required this.userPhone,
  }) : super(key: key);

  @override
  State<UnverifiedCarsScreen> createState() => _UnverifiedCarsScreenState();
}

class _UnverifiedCarsScreenState extends State<UnverifiedCarsScreen> {
  List<Map<String, dynamic>> _unverifiedCars = [];
  bool _isLoading = true;
  final Set<int> _expandedCards = {};
  String? _currentUserId;

  final Map<String, String> _fieldTitles = {
    'inspection_date': 'تاریخ بازدید',
    'location': 'محل بازدید',
    'car_name': 'نام خودرو',
    'car_model': 'مدل خودرو',
    'car_color': 'رنگ خودرو',
    'police_number': 'شماره انتظامی',
    'engine_number': 'شماره موتور',
    'chassis_number': 'شماره شاسی',
    'expert_name': 'نام کارشناس',
    'expert_phone': 'شماره کارشناس',
    'description': 'توضیحات',
    'created_by_username': 'ثبت شده توسط',
  };

  final List<String> _displayFields = [
    'inspection_date', 'location', 'car_name', 'car_model', 'car_color',
    'police_number', 'engine_number', 'chassis_number', 
    'expert_name', 'expert_phone', 'description',
  ];

  final String _apiUrl = 'https://esalatcar.ir/api.php';

  @override
  void initState() {
    super.initState();
    _getCurrentUserId();
  }

  Future<void> _getCurrentUserId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString('userId');
    _fetchUnverifiedCars();
  }

  Future<void> _fetchUnverifiedCars() async {
    setState(() => _isLoading = true);
    
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getUnverifiedCars'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            // ✅ مرتب‌سازی بر اساس جدیدترین ثبت (id یا created_at)
            List<Map<String, dynamic>> cars = List<Map<String, dynamic>>.from(data['data'] ?? []);
            cars.sort((a, b) {
              // اولویت با created_at اگر وجود داشته باشد
              String? dateA = a['created_at']?.toString();
              String? dateB = b['created_at']?.toString();
              if (dateA != null && dateB != null) {
                return dateB.compareTo(dateA); // جدیدترین اول
              }
              // در غیر این صورت بر اساس id
              int idA = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
              int idB = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
              return idB.compareTo(idA); // بزرگترین id (جدیدترین) اول
            });
            _unverifiedCars = cars;
            _isLoading = false;
          });
        } else {
          setState(() {
            _unverifiedCars = [];
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _unverifiedCars = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching unverified cars: $e");
      setState(() {
        _unverifiedCars = [];
        _isLoading = false;
      });
    }
  }

  bool _isOwner(Map<String, dynamic> car) {
    if (_currentUserId == null) return false;
    String? createdBy = car['created_by']?.toString();
    return createdBy == _currentUserId;
  }

  bool _isAdmin() {
    return widget.userPhone == 'admin' || widget.userId == '1';
  }

  String _buildShareText(Map<String, dynamic> car) {
    String text = '🚗 اطلاعات خودروی تایید نشده\n━━━━━━━━━━━━━━━━━━\n';
    for (String field in _displayFields) {
      String value = car[field]?.toString() ?? '';
      String title = _fieldTitles[field] ?? field;
      if (value.isNotEmpty) text += '🔹 $title: $value\n';
    }
    text += '━━━━━━━━━━━━━━━━━━\n📎 ارسال شده از اپلیکیشن اصالت خودرو';
    return text;
  }

  Future<void> _deleteCar(int carId) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف خودرو',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        content: const Text(
          'آیا از حذف این خودرو اطمینان دارید؟',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'انصراف',
              style: TextStyle(fontFamily: 'Peyda'),
            ),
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
              _confirmDeleteCar(carId);
            },
            child: const Text(
              'حذف',
              style: TextStyle(fontFamily: 'Peyda', color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteCar(int carId) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=deleteUnverifiedCar'),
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
            const SnackBar(
              content: Text('✅ خودرو با موفقیت حذف شد'),
              backgroundColor: Colors.green,
            ),
          );
          _fetchUnverifiedCars();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'خطا در حذف خودرو'),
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

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'خودروهای تایید نشده',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh,
              color: isDark ? Colors.white : Colors.grey[700],
            ),
            onPressed: _fetchUnverifiedCars,
            tooltip: 'بروزرسانی',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _unverifiedCars.isEmpty
              ? _buildEmptyState(isDark)
              : _buildCarsList(isDark),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const UnverifiedCarFormScreen(),
            ),
          ).then((result) {
            if (result == true) {
              _fetchUnverifiedCars();
            }
          });
        },
        backgroundColor: AppColors.primary,
        child: const Icon(
          Icons.add,
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'هیچ خودروی تایید نشده‌ای وجود ندارد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'برای ثبت خودروی جدید، روی دکمه + کلیک کنید',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarsList(bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 16, bottom: 80),
      itemCount: _unverifiedCars.length,
      itemBuilder: (context, index) {
        final car = _unverifiedCars[index];
        bool isExpanded = _expandedCards.contains(index);
        bool isOwner = _isOwner(car);
        bool isAdmin = _isAdmin();
        
        // ✅ نمایش دکمه حذف فقط برای صاحب خودرو یا ادمین
        bool canDelete = isOwner || isAdmin;
        
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            textDirection: TextDirection.rtl,
                            children: [
                              const Icon(
                                Icons.directions_car_filled,
                                color: Colors.orange,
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
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: isDark ? Colors.white : Colors.grey[800],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Row(
                                      children: [
                                        if (car['inspection_date'] != null)
                                          Text(
                                            '📅 ${car['inspection_date']}',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              fontSize: 12,
                                              color: isDark ? Colors.grey : Colors.grey[600],
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.orange.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: const Text(
                                            'تایید نشده',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.orange,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedRotation(
                          turns: isExpanded ? -0.5 : 0,
                          duration: const Duration(milliseconds: 300),
                          child: Icon(
                            Icons.keyboard_arrow_left,
                            color: isDark ? Colors.grey : Colors.grey[600],
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              
              AnimatedCrossFade(
                firstChild: const SizedBox(height: 0, width: double.infinity),
                secondChild: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8F9FA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Table(
                          columnWidths: const {
                            0: FractionColumnWidth(0.35),
                            1: FractionColumnWidth(0.65),
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: _displayFields.map((field) {
                            String value = car[field]?.toString() ?? '';
                            String title = _fieldTitles[field] ?? field;
                            if (value.isEmpty) return null;
                            return TableRow(
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: isDark ? Colors.grey[800]! : Colors.grey[300]!, width: 0.5)),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontFamily: 'Peyda',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.blueAccent : Colors.blue[700],
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                                  child: Text(
                                    value,
                                    style: TextStyle(
                                      fontFamily: 'Peyda',
                                      fontSize: 13,
                                      color: isDark ? Colors.white70 : Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).whereType<TableRow>().toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          // ✅ دکمه ویرایش فقط برای صاحب خودرو
                          if (isOwner)
                            _buildActionChip(
                              label: 'ویرایش',
                              icon: Icons.edit_outlined,
                              color: Colors.blue,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => UnverifiedCarFormScreen(carData: car),
                                  ),
                                ).then((result) {
                                  if (result == true) {
                                    _fetchUnverifiedCars();
                                  }
                                });
                              },
                            ),
                          // ✅ دکمه اشتراک‌گذاری برای همه کاربران
                          _buildActionChip(
                            label: 'اشتراک',
                            icon: Icons.share_outlined,
                            color: const Color(0xFF2457A8),
                            onTap: () => Share.share(_buildShareText(car)),
                          ),
                          // ✅ دکمه حذف فقط برای صاحب خودرو یا ادمین
                          if (canDelete)
                            _buildActionChip(
                              label: 'حذف',
                              icon: Icons.delete_outline,
                              color: Colors.red,
                              onTap: () => _deleteCar(car['id']),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 300),
              ),
            ],
          ),
        );
      },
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.3), width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 12,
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