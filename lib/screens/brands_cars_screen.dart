import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../core/app_theme.dart';
import 'add_car_screen.dart';

class BrandsCarsScreen extends StatefulWidget {
  final String brandName;
  final List<Map<String, dynamic>> allCars;
  final String userId;
  final String userPhone;

  const BrandsCarsScreen({
    Key? key,
    required this.brandName,
    required this.allCars,
    required this.userId,
    required this.userPhone,
  }) : super(key: key);

  @override
  State<BrandsCarsScreen> createState() => _BrandsCarsScreenState();
}

class _BrandsCarsScreenState extends State<BrandsCarsScreen> {
  List<dynamic> _cars = [];
  bool _isLoading = true;
  final String _apiUrl = 'https://esalatcar.ir/api.php';

  final Map<String, String> _fieldTitles = {
    'id': 'شناسه',
    'manufacturer_group': 'گروه سازنده',
    'car_name': 'نام خودرو',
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
    'created_at': 'تاریخ ثبت',
    'original_manufacturer_group': 'گروه اصلی',
    'is_seed': 'پایه',
    'created_by': 'ثبت کننده',
  };

  final List<String> _allDisplayFields = [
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
    'created_by_username',
    'created_at',
  ];

  @override
  void initState() {
    super.initState();
    _loadData(); // بار اولی که صفحه باز می‌شود
  }

  // متد جدید برای دریافت دیتای تازه از سرور و نمایش لودینگ
  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _isLoading = true; // شروع لودینگ اسکلتی
      });
    }

    // یک تاخیر کوچک برای اینکه کاربر لودینگ را ببیند
    await Future.delayed(const Duration(milliseconds: 600));

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getAllVehiclesFull'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          List<Map<String, dynamic>> freshCars = List<Map<String, dynamic>>.from(data['data']);
          
          // فیلتر کردن ماشین‌های حذف شده (برای اطمینان)
          freshCars = freshCars.where((car) => car['is_deleted'] != 1).toList();

          // فیلتر کردن بر اساس نام برند
          final filtered = freshCars.where((car) =>
              car['manufacturer_group']?.toString().trim() == widget.brandName.trim()
          ).toList();

          setState(() {
            _cars = filtered;
            _isLoading = false; // پایان لودینگ
          });
        } else if (mounted) {
          setState(() => _isLoading = false);
        }
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error loading fresh data: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _isOwner(Map<String, dynamic> car) {
    if (car['is_seed'] == 1 || car['created_by_username'] == 'admin') {
      return false;
    }
    String? carCreatedBy = car['created_by']?.toString();
    String? carCreatedByUsername = car['created_by_username']?.toString();
    
    if (carCreatedBy == widget.userId) {
      return true;
    }
    
    if (carCreatedByUsername == widget.userPhone) {
      return true;
    }
    
    return false;
  }

  String _convertToJalali(String? dateString) {
    if (dateString == null || dateString.isEmpty || dateString == '-') return '-';
    
    try {
      // اگر تاریخ قبلاً شمسی است، همان را برگردان
      if (dateString.contains('/')) {
        final parts = dateString.split(' ');
        final dateParts = parts[0].split('/');
        if (dateParts.length == 3) {
          final year = int.tryParse(dateParts[0]);
          if (year != null && year >= 1300 && year <= 1500) {
            return dateString;
          }
        }
      }

      // پاکسازی تاریخ از کاراکترهای اضافی
      String cleanDate = dateString.trim();
      
      // استخراج تاریخ از رشته (فرمت‌های مختلف)
      DateTime? date;
      
      // فرمت: "2026-06-19 21:47:00"
      if (cleanDate.contains('-') && cleanDate.contains(':')) {
        final parts = cleanDate.split(' ');
        if (parts.length >= 2) {
          final dateParts = parts[0].split('-');
          final timeParts = parts[1].split(':');
          if (dateParts.length == 3 && timeParts.length >= 2) {
            date = DateTime(
              int.parse(dateParts[0]),
              int.parse(dateParts[1]),
              int.parse(dateParts[2]),
              int.parse(timeParts[0]),
              int.parse(timeParts[1]),
            );
          }
        }
      }
      // فرمت: "2026-06-19"
      else if (cleanDate.contains('-')) {
        final dateParts = cleanDate.split('-');
        if (dateParts.length == 3) {
          date = DateTime(
            int.parse(dateParts[0]),
            int.parse(dateParts[1]),
            int.parse(dateParts[2]),
          );
        }
      }
      // فرمت: "2026/06/19 21:47"
      else if (cleanDate.contains('/') && cleanDate.contains(':')) {
        final parts = cleanDate.split(' ');
        if (parts.length >= 2) {
          final dateParts = parts[0].split('/');
          final timeParts = parts[1].split(':');
          if (dateParts.length == 3 && timeParts.length >= 2) {
            date = DateTime(
              int.parse(dateParts[0]),
              int.parse(dateParts[1]),
              int.parse(dateParts[2]),
              int.parse(timeParts[0]),
              int.parse(timeParts[1]),
            );
          }
        }
      }
      // فرمت: "2026/06/19"
      else if (cleanDate.contains('/')) {
        final dateParts = cleanDate.split('/');
        if (dateParts.length == 3) {
          date = DateTime(
            int.parse(dateParts[0]),
            int.parse(dateParts[1]),
            int.parse(dateParts[2]),
          );
        }
      }
      
      if (date == null) return dateString;
      
      // تبدیل به شمسی با استفاده از کتابخانه shamsi_date
      final jalali = Jalali.fromDateTime(date);
      final hour = date.hour;
      final minute = date.minute;
      final hourStr = hour.toString().padLeft(2, '0');
      final minuteStr = minute.toString().padLeft(2, '0');
      
      // اگر ساعت و دقیقه صفر بود و تاریخ فقط تاریخ بود، بدون زمان نمایش بده
      if (hour == 0 && minute == 0 && !dateString.contains(':')) {
        return '${jalali.year}/${jalali.month.toString().padLeft(2, '0')}/${jalali.day.toString().padLeft(2, '0')}';
      }
      
      return '${jalali.year}/${jalali.month.toString().padLeft(2, '0')}/${jalali.day.toString().padLeft(2, '0')} ${hourStr}:${minuteStr}';
    } catch (e) {
      debugPrint('Error converting date: $dateString, error: $e');
      return dateString;
    }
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
          _loadData(); // به جای فیلتر کردن لیست قدیمی، دیتای تازه می‌گیرد با لودینگ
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

  void _editCar(Map<String, dynamic> car) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AddCarScreen(carData: car))).then((isUpdated) {
      if (isUpdated == true) {
        _loadData(); // به جای فیلتر کردن لیست قدیمی، دیتای تازه می‌گیرد با لودینگ
      }
    });
  }

  String _buildShareText(Map<String, dynamic> car) {
    String text = '🚗 اطلاعات خودرو (${widget.brandName})\n';
    text += '━━━━━━━━━━━━━━━━━━\n';
    
    for (String field in _allDisplayFields) {
      String value = car[field]?.toString() ?? '';
      String title = _fieldTitles[field] ?? field;
      if (value.isNotEmpty) {
        text += '🔹 $title: $value\n';
      }
    }
    
    text += '━━━━━━━━━━━━━━━━━━\n';
    text += '📎 ارسال شده از اپلیکیشن اصالت خودرو';
    return text;
  }

  void _shareCarInfo(Map<String, dynamic> car) {
    final shareText = _buildShareText(car);
    Share.share(
      shareText,
      subject: 'اطلاعات خودرو ${car['car_name'] ?? ''}',
    );
  }

  void _showDeleteConfirmation(int carId, String carName) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف خودرو', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, color: Colors.red)),
        content: Text('آیا از حذف "$carName" اطمینان دارید؟', style: const TextStyle(fontFamily: 'Peyda', color: AppColors.textSecondary, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف', style: TextStyle(fontFamily: 'Peyda'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () { Navigator.pop(context); _deleteCar(carId); },
            child: const Text('حذف کنیم', style: TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonItem() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Shimmer.fromColors(
      baseColor: isDark ? Colors.grey[800]! : Colors.grey[200]!,
      highlightColor: isDark ? Colors.grey[700]! : Colors.white,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 16,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 100,
                        height: 12,
                        color: Colors.grey[300],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              height: 100,
              color: Colors.grey[300],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: Text(widget.brandName, style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: _isLoading 
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 6,
              itemBuilder: (context, index) => _buildSkeletonItem(),
            )
          : _cars.isEmpty 
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.directions_car,
                        size: 64,
                        color: isDark ? Colors.white24 : Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'خودرویی یافت نشد',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white54 : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cars.length,
                  itemBuilder: (context, index) {
                    final car = _cars[index] as Map<String, dynamic>;
                    
                    bool isOwner = _isOwner(car);
                    bool isAdminCar = (car['created_by_username'] == 'admin' || car['is_seed'] == 1);
                    String jalaliDate = _convertToJalali(car['created_at']);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFF1F2937),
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // هدر کارت
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      car['car_name'] ?? 'نامشخص',
                                      style: const TextStyle(
                                        fontFamily: 'Peyda',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    if (car['car_model']?.toString().isNotEmpty ?? false)
                                      Text(
                                        'مدل: ${car['car_model']}',
                                        style: const TextStyle(
                                          fontFamily: 'Peyda',
                                          fontSize: 15,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    Text(
                                      'ثبت: ${car['created_by_username'] ?? 'نامشخص'}',
                                      style: const TextStyle(
                                        fontFamily: 'Peyda',
                                        fontSize: 15,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // دکمه‌های اکشن - فقط برای مالک خودرو
                              if (isOwner) ...[
                                Wrap(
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
                                      onTap: () => _showDeleteConfirmation(car['id'], car['car_name'] ?? ''),
                                    ),
                                    _buildActionChip(
                                      label: 'اشتراک',
                                      icon: Icons.share_outlined,
                                      color: const Color(0xFF2457A8),
                                      onTap: () => _shareCarInfo(car),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                // اگر مالک نیست فقط دکمه اشتراک
                                _buildActionChip(
                                  label: 'اشتراک',
                                  icon: Icons.share_outlined,
                                  color: const Color(0xFF2457A8),
                                  onTap: () => _shareCarInfo(car),
                                ),
                              ],
                            ],
                          ),
                          
                          const SizedBox(height: 12),
                          
                          // جدول جزئیات با خط جداکننده
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFF1E1E2E),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Table(
                              columnWidths: const {
                                0: FractionColumnWidth(0.35),
                                1: FractionColumnWidth(0.65),
                              },
                              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                              children: _allDisplayFields
                                  .map((field) {
                                    String value = car[field]?.toString() ?? '';
                                    String title = _fieldTitles[field] ?? field;
                                    if (value.isEmpty) return null;
                                    return TableRow(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: isDark ? Colors.grey[800]! : Colors.grey[700]!,
                                            width: 0.5,
                                          ),
                                        ),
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
                                              color: Colors.blueAccent.shade200,
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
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
                    );
                  },
                ),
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