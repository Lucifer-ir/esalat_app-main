// lib/screens/unverified_car_form_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../core/app_theme.dart';

class UnverifiedCarFormScreen extends StatefulWidget {
  final Map<String, dynamic>? carData;

  const UnverifiedCarFormScreen({Key? key, this.carData}) : super(key: key);

  @override
  State<UnverifiedCarFormScreen> createState() => _UnverifiedCarFormScreenState();
}

class _UnverifiedCarFormScreenState extends State<UnverifiedCarFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  bool _isLoading = false;
  bool _isEditing = false;
  
  int _selectedYear = 1400;
  int _selectedMonth = 1;
  int _selectedDay = 1;
  
  String _location = '';
  String _carName = '';
  String _carModel = '';
  String _carColor = '';
  String _policeNumber = '';
  String _engineNumber = '';
  String _chassisNumber = '';
  String _expertName = '';
  String _expertPhone = '';
  String _description = '';
  
  // ✅ متغیر برای وضعیت نمایش عمومی
  bool _isPublic = true; // پیش‌فرض: عمومی

  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _carNameController = TextEditingController();
  final TextEditingController _carModelController = TextEditingController();
  final TextEditingController _carColorController = TextEditingController();
  final TextEditingController _policeNumberController = TextEditingController();
  final TextEditingController _engineNumberController = TextEditingController();
  final TextEditingController _chassisNumberController = TextEditingController();
  final TextEditingController _expertNameController = TextEditingController();
  final TextEditingController _expertPhoneController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setCurrentDate();
    if (widget.carData != null) {
      _isEditing = true;
      _fillData();
    }
  }

  void _setCurrentDate() {
    final now = Jalali.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _selectedDay = now.day;
  }

  String _getSelectedDate() {
    return '$_selectedYear/${_selectedMonth.toString().padLeft(2, '0')}/${_selectedDay.toString().padLeft(2, '0')}';
  }

  void _fillData() {
    final data = widget.carData!;
    final dateParts = (data['inspection_date'] ?? _getSelectedDate()).split('/');
    if (dateParts.length == 3) {
      _selectedYear = int.tryParse(dateParts[0]) ?? 1400;
      _selectedMonth = int.tryParse(dateParts[1]) ?? 1;
      _selectedDay = int.tryParse(dateParts[2]) ?? 1;
    }
    
    _location = data['location'] ?? '';
    _carName = data['car_name'] ?? '';
    _carModel = data['car_model'] ?? '';
    _carColor = data['car_color'] ?? '';
    _policeNumber = data['police_number'] ?? '';
    _engineNumber = data['engine_number'] ?? '';
    _chassisNumber = data['chassis_number'] ?? '';
    _expertName = data['expert_name'] ?? '';
    _expertPhone = data['expert_phone'] ?? '';
    _description = data['description'] ?? '';
    // ✅ مقدار is_public را از دیتابیس بخوان
    _isPublic = data['is_public'] == 1 || data['is_public'] == true || data['is_public'] == '1';

    _locationController.text = _location;
    _carNameController.text = _carName;
    _carModelController.text = _carModel;
    _carColorController.text = _carColor;
    _policeNumberController.text = _policeNumber;
    _engineNumberController.text = _engineNumber;
    _chassisNumberController.text = _chassisNumber;
    _expertNameController.text = _expertName;
    _expertPhoneController.text = _expertPhone;
    _descriptionController.text = _description;
  }

  // ============================================================
  // متدهای اعتبارسنجی - همه فیلدها اجباری
  // ============================================================
  String? _validateDate() {
    // تاریخ همیشه انتخاب می‌شود
    return null;
  }

  String? _validateLocation(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً محل بازدید را وارد کنید';
    }
    if (value.trim().length < 3) {
      return 'محل بازدید باید حداقل ۳ کاراکتر باشد';
    }
    return null;
  }

  String? _validateCarName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً نام خودرو را وارد کنید';
    }
    if (value.trim().length < 2) {
      return 'نام خودرو باید حداقل ۲ کاراکتر باشد';
    }
    return null;
  }

  String? _validateCarModel(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً مدل خودرو را وارد کنید';
    }
    if (value.trim().length < 2) {
      return 'مدل خودرو باید حداقل ۲ کاراکتر باشد';
    }
    return null;
  }

  String? _validateCarColor(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً رنگ خودرو را وارد کنید';
    }
    if (value.trim().length < 2) {
      return 'رنگ خودرو باید حداقل ۲ کاراکتر باشد';
    }
    return null;
  }

  String? _validatePoliceNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً شماره انتظامی را وارد کنید';
    }
    if (value.trim().length < 4) {
      return 'شماره انتظامی باید حداقل ۴ کاراکتر باشد';
    }
    return null;
  }

  String? _validateEngineNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً شماره موتور را وارد کنید';
    }
    if (value.trim().length < 4) {
      return 'شماره موتور باید حداقل ۴ کاراکتر باشد';
    }
    return null;
  }

  String? _validateChassisNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً شماره شاسی را وارد کنید';
    }
    if (value.trim().length < 4) {
      return 'شماره شاسی باید حداقل ۴ کاراکتر باشد';
    }
    return null;
  }

  String? _validateExpertName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً نام کارشناس را وارد کنید';
    }
    if (value.trim().length < 3) {
      return 'نام کارشناس باید حداقل ۳ کاراکتر باشد';
    }
    return null;
  }

  String? _validateExpertPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً شماره موبایل کارشناس را وارد کنید';
    }
    String cleanPhone = value.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleanPhone.length < 10) {
      return 'شماره موبایل باید حداقل ۱۰ رقم باشد';
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(cleanPhone)) {
      return 'شماره موبایل باید فقط شامل اعداد باشد';
    }
    return null;
  }

  String? _validateDescription(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'لطفاً توضیحات را وارد کنید';
    }
    if (value.trim().length < 3) {
      return 'توضیحات باید حداقل ۳ کاراکتر باشد';
    }
    return null;
  }

  Future<void> _selectDate() async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'انتخاب تاریخ',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        content: SizedBox(
          height: 200,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            'سال',
                            style: TextStyle(fontFamily: 'Peyda'),
                          ),
                          Expanded(
                            child: ListWheelScrollView(
                              itemExtent: 40,
                              onSelectedItemChanged: (index) {
                                setState(() {
                                  _selectedYear = 1390 + index;
                                });
                              },
                              children: List.generate(50, (i) {
                                final year = 1390 + i;
                                return Center(
                                  child: Text(
                                    year.toString(),
                                    style: const TextStyle(
                                      fontFamily: 'Peyda',
                                      fontSize: 16,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            'ماه',
                            style: TextStyle(fontFamily: 'Peyda'),
                          ),
                          Expanded(
                            child: ListWheelScrollView(
                              itemExtent: 40,
                              onSelectedItemChanged: (index) {
                                setState(() {
                                  _selectedMonth = 1 + index;
                                });
                              },
                              children: List.generate(12, (i) {
                                final month = 1 + i;
                                return Center(
                                  child: Text(
                                    month.toString(),
                                    style: const TextStyle(
                                      fontFamily: 'Peyda',
                                      fontSize: 16,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            'روز',
                            style: TextStyle(fontFamily: 'Peyda'),
                          ),
                          Expanded(
                            child: ListWheelScrollView(
                              itemExtent: 40,
                              onSelectedItemChanged: (index) {
                                setState(() {
                                  _selectedDay = 1 + index;
                                });
                              },
                              children: List.generate(31, (i) {
                                final day = 1 + i;
                                return Center(
                                  child: Text(
                                    day.toString(),
                                    style: const TextStyle(
                                      fontFamily: 'Peyda',
                                      fontSize: 16,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
            onPressed: () {
              setState(() {});
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
            child: const Text(
              'تایید',
              style: TextStyle(
                fontFamily: 'Peyda',
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ✅ ارسال به صورت GET با اضافه کردن is_public
  Future<void> _submitForm() async {
    // ============================================================
    // اعتبارسنجی فرم - همه فیلدها اجباری
    // ============================================================
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '❌ لطفاً همه فیلدها را پر کنید',
            style: TextStyle(fontFamily: 'Peyda'),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    setState(() => _isLoading = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      Map<String, String> queryParams = {
        'action': 'save_unverified_car',
        'inspection_date': _getSelectedDate(),
        'location': _location,
        'car_name': _carName,
        'car_model': _carModel,
        'car_color': _carColor,
        'police_number': _policeNumber,
        'engine_number': _engineNumber,
        'chassis_number': _chassisNumber,
        'expert_name': _expertName,
        'expert_phone': _expertPhone,
        'description': _description,
        // ✅ اضافه کردن is_public به پارامترها
        'is_public': _isPublic ? '1' : '0',
      };

      if (_isEditing && widget.carData != null) {
        queryParams['id'] = widget.carData!['id'].toString();
      }

      Uri uri = Uri.parse(_apiUrl).replace(queryParameters: queryParams);
      
      print('📱 Request URL: $uri');

      final response = await http.get(
        uri,
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
      );

      print('📱 save_unverified_car Response: ${response.body}');

      final result = jsonDecode(response.body);

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing ? '✅ اطلاعات با موفقیت ویرایش شد' : '✅ خودرو با موفقیت ثبت شد',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'خطا در ثبت اطلاعات',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('❌ Error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خطا در ارتباط با سرور',
            style: const TextStyle(fontFamily: 'Peyda'),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
        title: Text(
          _isEditing ? 'ویرایش خودروی تایید نشده' : 'ثبت خودروی تایید نشده',
          style: const TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ============================================================
              // تاریخ بازدید - اجباری
              // ============================================================
              _buildDateField(isDark),
              const SizedBox(height: 16),
              
              // ============================================================
              // محل بازدید - اجباری
              // ============================================================
              _buildTextField(
                controller: _locationController,
                label: 'محل بازدید',
                hint: 'مثال: تهران، خیابان آزادی',
                icon: Icons.location_on,
                isDark: isDark,
                onChanged: (val) => _location = val,
                validator: _validateLocation,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // نام خودرو - اجباری
              // ============================================================
              _buildTextField(
                controller: _carNameController,
                label: 'نام خودرو',
                hint: 'مثال: پراید ۱۳۱',
                icon: Icons.directions_car,
                isDark: isDark,
                onChanged: (val) => _carName = val,
                validator: _validateCarName,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // مدل خودرو - اجباری
              // ============================================================
              _buildTextField(
                controller: _carModelController,
                label: 'مدل خودرو',
                hint: 'مثال: ۱۳۹۸',
                icon: Icons.calendar_today,
                isDark: isDark,
                onChanged: (val) => _carModel = val,
                validator: _validateCarModel,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // رنگ خودرو - اجباری
              // ============================================================
              _buildTextField(
                controller: _carColorController,
                label: 'رنگ خودرو',
                hint: 'مثال: سفید',
                icon: Icons.color_lens,
                isDark: isDark,
                onChanged: (val) => _carColor = val,
                validator: _validateCarColor,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // شماره انتظامی - اجباری
              // ============================================================
              _buildTextField(
                controller: _policeNumberController,
                label: 'شماره انتظامی',
                hint: 'مثال: ۱۲۳۴۵۶',
                icon: Icons.numbers,
                isDark: isDark,
                onChanged: (val) => _policeNumber = val,
                validator: _validatePoliceNumber,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // شماره موتور - اجباری
              // ============================================================
              _buildTextField(
                controller: _engineNumberController,
                label: 'شماره موتور',
                hint: 'مثال: ۱۲۳۴۵۶۷۸۹',
                icon: Icons.settings,
                isDark: isDark,
                onChanged: (val) => _engineNumber = val,
                validator: _validateEngineNumber,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // شماره شاسی - اجباری
              // ============================================================
              _buildTextField(
                controller: _chassisNumberController,
                label: 'شماره شاسی',
                hint: 'مثال: ۱۲۳۴۵۶۷۸۹۰۱۲۳۴۵۶۷۸',
                icon: Icons.view_quilt,
                isDark: isDark,
                onChanged: (val) => _chassisNumber = val,
                validator: _validateChassisNumber,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // نام کارشناس - اجباری
              // ============================================================
              _buildTextField(
                controller: _expertNameController,
                label: 'نام کارشناس بازدید',
                hint: 'مثال: علی محمدی',
                icon: Icons.person,
                isDark: isDark,
                onChanged: (val) => _expertName = val,
                validator: _validateExpertName,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // شماره موبایل کارشناس - اجباری
              // ============================================================
              _buildTextField(
                controller: _expertPhoneController,
                label: 'شماره موبایل کارشناس',
                hint: 'مثال: ۰۹۱۲۳۴۵۶۷۸۹',
                icon: Icons.phone,
                isDark: isDark,
                onChanged: (val) => _expertPhone = val,
                validator: _validateExpertPhone,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              
              // ============================================================
              // توضیحات - اجباری
              // ============================================================
              _buildTextField(
                controller: _descriptionController,
                label: 'توضیحات',
                hint: 'توضیحات تکمیلی...',
                icon: Icons.description,
                isDark: isDark,
                onChanged: (val) => _description = val,
                validator: _validateDescription,
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              
              // ============================================================
              // ✅ چک‌باکس نمایش به همه کاربران
              // ============================================================
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: _isPublic,
                      onChanged: _isLoading ? null : (value) {
                        setState(() {
                          _isPublic = value ?? true;
                        });
                      },
                      activeColor: AppColors.primary,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'نمایش به تمام کاربران',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.grey[800],
                            ),
                          ),
                          Text(
                            'در صورت فعال بودن، این خودرو برای همه کاربران قابل مشاهده است',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 12,
                              color: isDark ? Colors.white54 : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              // نمایش وضعیت محرمانه بودن
              if (!_isPublic)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.red.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'این خودرو محرمانه ثبت می‌شود و فقط شما و ادمین می‌توانید آن را ببینید',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: Colors.red[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              
              const SizedBox(height: 32),
              
              // ============================================================
              // دکمه‌ها
              // ============================================================
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isLoading ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'انصراف',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isEditing ? 'ویرایش' : 'ذخیره',
                              style: const TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateField(bool isDark) {
    return GestureDetector(
      onTap: _selectDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? Colors.grey[800]! : Colors.grey[300]!,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today,
              color: isDark ? Colors.white54 : Colors.grey[600],
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تاریخ بازدید',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _getSelectedDate(),
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.grey[800],
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              color: isDark ? Colors.white54 : Colors.grey[600],
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required bool isDark,
    required Function(String) onChanged,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      textDirection: TextDirection.rtl,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontFamily: 'Peyda',
          color: isDark ? Colors.white54 : Colors.grey[700],
        ),
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: 'Peyda',
          color: isDark ? Colors.white38 : Colors.grey[400],
        ),
        prefixIcon: Icon(icon, color: AppColors.primary),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.red.shade300, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.red.shade300, width: 2),
        ),
        errorStyle: TextStyle(
          fontFamily: 'Peyda',
          fontSize: 12,
          color: Colors.red.shade700,
        ),
      ),
      style: TextStyle(
        fontFamily: 'Peyda',
        color: isDark ? Colors.white : Colors.grey[800],
      ),
    );
  }

  @override
  void dispose() {
    _locationController.dispose();
    _carNameController.dispose();
    _carModelController.dispose();
    _carColorController.dispose();
    _policeNumberController.dispose();
    _engineNumberController.dispose();
    _chassisNumberController.dispose();
    _expertNameController.dispose();
    _expertPhoneController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}