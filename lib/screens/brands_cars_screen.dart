import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../core/app_theme.dart';
import 'add_car_screen.dart';

class BrandsCarsScreen extends StatefulWidget {
  final String brandName;
  const BrandsCarsScreen({Key? key, required this.brandName}) : super(key: key);

  @override
  State<BrandsCarsScreen> createState() => _BrandsCarsScreenState();
}

class _BrandsCarsScreenState extends State<BrandsCarsScreen> {
  List<dynamic> _cars = [];
  bool _isLoading = true;
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  String _userPhone = '';
  String _userId = '';

  // دیکشنری برای تبدیل نام فیلدهای دیتابیس به فارسی زیبا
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

  // فیلدهایی که نباید نمایش داده شوند
  final List<String> _hiddenFields = [
    'is_deleted',
    'deleted_at',
    'source_timestamp',
    'source_user_id',
    'source_user_phone',
    'source_id',
    'updated_at'
  ];

  // لیست فیلدهایی که باید در کارت نمایش داده شوند (به ترتیب)
  List<String> get _displayFields {
    // این لیست از دیتاهای دریافتی ساخته میشه
    if (_cars.isEmpty) return [];
    final firstCar = _cars[0] as Map<String, dynamic>;
    return firstCar.keys.where((key) => !_hiddenFields.contains(key)).toList();
  }

  @override
  void initState() {
    super.initState();
    _getUserData();
    _fetchCars();
  }

  void _getUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _userPhone = prefs.getString('userPhone') ?? '';
      _userId = prefs.getString('userId') ?? '';
    });
  }

  void _fetchCars() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      debugPrint("=========================================");
      debugPrint("🔍 نام برند ارسالی به API: [${widget.brandName}]");
      debugPrint("=========================================");

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getGroupCars&group=${Uri.encodeComponent(widget.brandName)}'),
        headers: { if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' },
      );

      debugPrint("📡 وضعیت پاسخ سرور: ${response.statusCode}");
      debugPrint("📄 بدنه پاسخ سرور: ${response.body}");
      debugPrint("=========================================");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          if (mounted) {
            setState(() { 
              _cars = data['data']; 
              _isLoading = false; 
            });
          }
        } else {
          debugPrint("❌ خطای برگشتی از سرور: ${data['message'] ?? 'نامشخص'}");
          if (mounted) setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      debugPrint("❌ خطا در ارتباط: $e");
      if (mounted) setState(() => _isLoading = false);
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
          _fetchCars();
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
      if (isUpdated == true) _fetchCars();
    });
  }

  // بررسی اینکه آیا کاربر مالک خودرو هست یا نه
  bool _isOwner(Map<String, dynamic> car) {
    // اگر کاربر ادمین است یا خودرو پایه است، مالک نیست
    if (car['is_seed'] == 1 || car['created_by_username'] == 'admin') {
      return false;
    }
    // بررسی با شماره موبایل
    return car['created_by_username'] == _userPhone;
  }

  // ساخت متن کامل برای اشتراک‌گذاری
  String _buildShareText(Map<String, dynamic> car) {
    String text = '🚗 اطلاعات خودرو (${car['manufacturer_group'] ?? ''})\n';
    text += '━━━━━━━━━━━━━━━━━━\n';
    
    for (String field in _displayFields) {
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

  // اشتراک‌گذاری مستقیم
  void _shareCarInfo(Map<String, dynamic> car) {
    final shareText = _buildShareText(car);
    Share.share(
      shareText,
      subject: 'اطلاعات خودرو ${car['car_name'] ?? ''}',
    );
  }

  // مودال مشاهده کامل
  void _showFullDetailsModal(Map<String, dynamic> car) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.directions_car_filled, color: AppColors.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      car['car_name'] ?? 'نامشخص',
                      style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800, fontSize: 18),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: _displayFields.map((field) {
                  String value = car[field]?.toString() ?? '';
                  String title = _fieldTitles[field] ?? field;
                  return _buildModalInfoRow(context, title, value.isNotEmpty ? value : '-');
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModalInfoRow(BuildContext context, String title, String value) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$title:', 
              style: const TextStyle(
                fontFamily: 'Peyda', 
                fontSize: 14, 
                color: AppColors.textSecondary, 
                fontWeight: FontWeight.w700
              )
            ),
          ),
          Expanded(
            child: Text(
              value, 
              style: const TextStyle(
                fontFamily: 'Peyda', 
                fontSize: 14, 
                fontWeight: FontWeight.w600, 
                height: 1.5
              )
            ),
          ),
        ],
      ),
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
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _cars.isEmpty 
              ? Center(child: Text('خودروی یافت نشد', style: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white54 : Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cars.length,
                  itemBuilder: (context, index) {
                    final car = _cars[index] as Map<String, dynamic>;
                    
                    bool isOwner = _isOwner(car);
                    bool isAdminCar = (car['created_by_username'] == 'admin' || car['is_seed'] == 1);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.2 : 0.04), blurRadius: 8)],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.directions_car_filled, color: AppColors.primary, size: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  car['car_name'] ?? 'نامشخص', 
                                  style: const TextStyle(
                                    fontFamily: 'Peyda', 
                                    fontWeight: FontWeight.w800, 
                                    fontSize: 16
                                  )
                                ),
                              ),
                              if (isAdminCar)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                                  child: const Text('پایه ادمین', style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: Colors.blue, fontWeight: FontWeight.w700)),
                                )
                              else if (isOwner)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                                  child: const Text('خودروی من', style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: Colors.green, fontWeight: FontWeight.w700)),
                                ),
                            ],
                          ),
                          
                          const Divider(height: 24),

                          // نمایش تمام فیلدهایی که از API اومدن
                          ..._displayFields.map((field) {
                            String value = car[field]?.toString() ?? '';
                            String title = _fieldTitles[field] ?? field;
                            return _buildInfoRow(title, value.isNotEmpty ? value : '-');
                          }).toList(),

                          const Divider(height: 24),

                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            children: [
                              _buildActionButton(
                                title: 'مشاهده کامل', 
                                icon: Icons.visibility_outlined, 
                                color: Colors.teal, 
                                onTap: () => _showFullDetailsModal(car)
                              ),
                              _buildActionButton(
                                title: 'اشتراک‌گذاری', 
                                icon: Icons.share_outlined, 
                                color: AppColors.primary, 
                                onTap: () => _shareCarInfo(car)
                              ),
                              if (isOwner && !isAdminCar) ...[
                                _buildActionButton(
                                  title: 'ویرایش', 
                                  icon: Icons.edit_outlined, 
                                  color: Colors.orange, 
                                  onTap: () => _editCar(car)
                                ),
                                _buildActionButton(
                                  title: 'حذف', 
                                  icon: Icons.delete_outline, 
                                  color: Colors.red, 
                                  onTap: () => _showDeleteConfirmation(car['id'], car['car_name'] ?? '')
                                ),
                              ],
                            ],
                          )
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildInfoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120, 
            child: Text(
              title, 
              style: const TextStyle(
                fontFamily: 'Peyda', 
                fontSize: 13, 
                color: AppColors.textSecondary
              )
            )
          ),
          Expanded(
            child: Text(
              value, 
              style: const TextStyle(
                fontFamily: 'Peyda', 
                fontSize: 13, 
                fontWeight: FontWeight.w600
              )
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({required String title, required IconData icon, required Color color, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.5), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(
                title, 
                style: TextStyle(
                  fontFamily: 'Peyda', 
                  color: color, 
                  fontWeight: FontWeight.w700, 
                  fontSize: 12
                )
              ),
            ],
          ),
        ),
      ),
    );
  }
}