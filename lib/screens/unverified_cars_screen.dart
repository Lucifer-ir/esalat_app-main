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
  List<Map<String, dynamic>> _filteredCars = [];
  bool _isLoading = true;
  final Set<int> _expandedCards = {};
  String? _currentUserId;
  final TextEditingController _searchController = TextEditingController();
  
  // ✅ فیلتر بر اساس وضعیت نمایش
  String _visibilityFilter = 'همه'; // 'همه', 'عمومی', 'محرمانه'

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
    _searchController.addListener(_filterCars);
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
            List<Map<String, dynamic>> cars = List<Map<String, dynamic>>.from(data['data'] ?? []);
            
            // ✅ فیلتر بر اساس دسترسی:
            // - اگر ادمین است: همه را ببیند
            // - اگر کاربر عادی است: فقط موارد عمومی یا متعلق به خودش
            if (!_isAdmin()) {
              cars = cars.where((car) {
                bool isPublic = car['is_public'] == 1 || car['is_public'] == true || car['is_public'] == '1';
                bool isOwner = _isOwner(car);
                return isPublic || isOwner;
              }).toList();
            }
            
            cars.sort((a, b) {
              String? dateA = a['created_at']?.toString();
              String? dateB = b['created_at']?.toString();
              if (dateA != null && dateB != null) {
                return dateB.compareTo(dateA);
              }
              int idA = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
              int idB = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
              return idB.compareTo(idA);
            });
            _unverifiedCars = cars;
            _applyFilters();
            _isLoading = false;
          });
        } else {
          setState(() {
            _unverifiedCars = [];
            _filteredCars = [];
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _unverifiedCars = [];
          _filteredCars = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching unverified cars: $e");
      setState(() {
        _unverifiedCars = [];
        _filteredCars = [];
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchController.text.trim().toLowerCase();
    
    setState(() {
      _filteredCars = _unverifiedCars.where((car) {
        // فیلتر جستجو
        if (query.isNotEmpty) {
          final carName = (car['car_name'] ?? '').toLowerCase();
          final carModel = (car['car_model'] ?? '').toLowerCase();
          final carColor = (car['car_color'] ?? '').toLowerCase();
          final policeNumber = (car['police_number'] ?? '').toLowerCase();
          final engineNumber = (car['engine_number'] ?? '').toLowerCase();
          final chassisNumber = (car['chassis_number'] ?? '').toLowerCase();
          final expertName = (car['expert_name'] ?? '').toLowerCase();
          final location = (car['location'] ?? '').toLowerCase();
          final inspectionDate = (car['inspection_date'] ?? '').toLowerCase();
          final description = (car['description'] ?? '').toLowerCase();
          
          bool matchesSearch = carName.contains(query) ||
                 carModel.contains(query) ||
                 carColor.contains(query) ||
                 policeNumber.contains(query) ||
                 engineNumber.contains(query) ||
                 chassisNumber.contains(query) ||
                 expertName.contains(query) ||
                 location.contains(query) ||
                 inspectionDate.contains(query) ||
                 description.contains(query);
          
          if (!matchesSearch) return false;
        }
        
        // ✅ فیلتر بر اساس وضعیت نمایش
        bool isPublic = car['is_public'] == 1 || car['is_public'] == true || car['is_public'] == '1';
        
        if (_visibilityFilter == 'عمومی') {
          return isPublic;
        } else if (_visibilityFilter == 'خودرو های من') {
          return !isPublic;
        }
        
        return true;
      }).toList();
    });
  }

  void _filterCars() {
    _applyFilters();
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
    bool isPublic = car['is_public'] == 1 || car['is_public'] == true || car['is_public'] == '1';
    String text = '🚗 اطلاعات خودروی تایید نشده\n━━━━━━━━━━━━━━━━━━\n';
    for (String field in _displayFields) {
      String value = car[field]?.toString() ?? '';
      String title = _fieldTitles[field] ?? field;
      if (value.isNotEmpty) text += '🔹 $title: $value\n';
    }
    text += '━━━━━━━━━━━━━━━━━━\n';
    text += isPublic ? '🌐 عمومی' : '🔒 خودرو من';
    text += '\n📎 ارسال شده از اپلیکیشن اصالت خودرو';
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

  // ✅ تغییر وضعیت عمومی/محرمانه توسط ادمین
  Future<void> _toggleVisibility(Map<String, dynamic> car) async {
    if (!_isAdmin()) return;
    
    bool currentStatus = car['is_public'] == 1 || car['is_public'] == true || car['is_public'] == '1';
    bool newStatus = !currentStatus;
    
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=updateCarVisibility'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
        body: {
          'id': car['id'].toString(),
          'is_public': newStatus ? '1' : '0',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                newStatus ? '✅ خودرو عمومی شد' : '✅ خودرو محرمانه شد',
                style: const TextStyle(fontFamily: 'Peyda'),
              ),
              backgroundColor: Colors.green,
            ),
          );
          _fetchUnverifiedCars();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'خطا در تغییر وضعیت'),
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
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _buildSearchBar(isDark),
          ),
        ),
      ),
      body: Column(
        children: [
          // ✅ فیلتر وضعیت نمایش
          _buildVisibilityFilter(isDark),
          
          const SizedBox(height: 4),
          
          // ============================================================
          // لیست خودروها
          // ============================================================
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredCars.isEmpty
                    ? _buildEmptyState(isDark)
                    : _buildCarsList(isDark),
          ),
        ],
      ),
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

  // ✅ ویجت فیلتر وضعیت نمایش
  Widget _buildVisibilityFilter(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildFilterChip('همه', isDark),
          _buildFilterChip('عمومی', isDark),
          _buildFilterChip('خودرو های من', isDark),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isDark) {
    bool isSelected = _visibilityFilter == label;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _visibilityFilter = label;
            _applyFilters();
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected 
                ? AppColors.primary 
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected 
                    ? Colors.white 
                    : (isDark ? Colors.white70 : Colors.grey[700]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        textDirection: TextDirection.rtl,
        decoration: InputDecoration(
          hintText: 'جستجو در خودروهای تایید نشده...',
          hintStyle: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 13,
            color: isDark ? Colors.white38 : Colors.grey[400],
          ),
          prefixIcon: Icon(
            Icons.search,
            color: isDark ? Colors.white38 : Colors.grey[400],
            size: 22,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear,
                    color: isDark ? Colors.white38 : Colors.grey[400],
                    size: 20,
                  ),
                  onPressed: () {
                    _searchController.clear();
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        style: TextStyle(
          fontFamily: 'Peyda',
          fontSize: 14,
          color: isDark ? Colors.white : Colors.grey[800],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    bool hasSearch = _searchController.text.trim().isNotEmpty;
    bool hasFilter = _visibilityFilter != 'همه';
    
    String message = 'هیچ خودروی تایید نشده‌ای وجود ندارد';
    if (hasSearch) {
      message = 'نتیجه‌ای برای جستجوی شما یافت نشد';
    } else if (hasFilter) {
      message = 'هیچ خودرویی با این وضعیت پیدا نشد';
    }
    
    String subMessage = 'برای ثبت خودروی جدید، روی دکمه + کلیک کنید';
    if (hasSearch) {
      subMessage = 'لطفاً عبارت دیگری را جستجو کنید';
    } else if (hasFilter) {
      subMessage = 'فیلتر را تغییر دهید';
    }
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasSearch ? Icons.search_off : Icons.check_circle_outline,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subMessage,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            if (hasSearch || hasFilter)
              TextButton(
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                    _visibilityFilter = 'همه';
                    _applyFilters();
                  });
                },
                child: const Text(
                  'حذف فیلترها',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarsList(bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 80),
      itemCount: _filteredCars.length,
      itemBuilder: (context, index) {
        final car = _filteredCars[index];
        bool isExpanded = _expandedCards.contains(index);
        bool isOwner = _isOwner(car);
        bool isAdmin = _isAdmin();
        bool canDelete = isOwner || isAdmin;
        bool isPublic = car['is_public'] == 1 || car['is_public'] == true || car['is_public'] == '1';
        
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
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            car['car_name'] ?? 'نامشخص',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: isDark ? Colors.white : Colors.grey[800],
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        // ✅ نشانگر عمومی/محرمانه
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isPublic 
                                                ? Colors.green.withOpacity(0.15) 
                                                : Colors.red.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                isPublic 
                                                    ? Icons.public 
                                                    : Icons.lock_outline,
                                                size: 12,
                                                color: isPublic 
                                                    ? Colors.green 
                                                    : Colors.red,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                isPublic ? 'عمومی' : 'محرمانه',
                                                style: TextStyle(
                                                  fontFamily: 'Peyda',
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w600,
                                                  color: isPublic 
                                                      ? Colors.green 
                                                      : Colors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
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
                          _buildActionChip(
                            label: 'اشتراک',
                            icon: Icons.share_outlined,
                            color: const Color(0xFF2457A8),
                            onTap: () => Share.share(_buildShareText(car)),
                          ),
                          // ✅ دکمه تغییر وضعیت برای ادمین
                          if (isAdmin)
                            _buildActionChip(
                              label: isPublic ? 'محرمانه کن' : 'عمومی کن',
                              icon: isPublic ? Icons.lock_outline : Icons.public,
                              color: isPublic ? Colors.orange : Colors.green,
                              onTap: () => _toggleVisibility(car),
                            ),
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