import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';

class AddCarScreen extends StatefulWidget {
  final Map<String, dynamic>? carData;
  const AddCarScreen({Key? key, this.carData}) : super(key: key);

  @override
  State<AddCarScreen> createState() => _AddCarScreenState();
}

class _AddCarScreenState extends State<AddCarScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;
  
  final TextEditingController _carNameController = TextEditingController();
  final TextEditingController _carModelController = TextEditingController();
  final TextEditingController _engineLocController = TextEditingController();
  final TextEditingController _engineFormatController = TextEditingController();
  final TextEditingController _chassisLocController = TextEditingController();
  final TextEditingController _chassisFormatController = TextEditingController();
  final TextEditingController _plateSpecController = TextEditingController();
  final TextEditingController _plateChassisController = TextEditingController();
  final TextEditingController _labelLocController = TextEditingController();
  final TextEditingController _vinLocController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  String? _selectedGroup;
  bool get _isEditing => widget.carData != null;

  final List<String> _carGroups = [
    'ایران خودرو', 'سایپا', 'پارس خودرو', 'بهمن موتور', 'مدیران خودرو',
    'کرمان موتور', 'وانت و پیکاپ', 'وارداتی جدید', 'موتور سیکلت',
    'سایر خودروهای سبک', 'سنگین و نیمه‌سنگین', 'راه‌سازی و کشاورزی', 'اتوبوس و مینی‌بوس'
  ];

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _selectedGroup = widget.carData!['manufacturer_group'];
      _carNameController.text = widget.carData!['car_name'] ?? '';
      _carModelController.text = widget.carData!['car_model'] ?? '';
      _engineLocController.text = widget.carData!['engine_number_location'] ?? '';
      _engineFormatController.text = widget.carData!['engine_number_format'] ?? '';
      _chassisLocController.text = widget.carData!['chassis_number_location'] ?? '';
      _chassisFormatController.text = widget.carData!['chassis_number_format'] ?? '';
      _plateSpecController.text = widget.carData!['specs_plate_location'] ?? '';
      _plateChassisController.text = widget.carData!['chassis_plate_location'] ?? '';
      _labelLocController.text = widget.carData!['label_location'] ?? '';
      _vinLocController.text = widget.carData!['vin_location'] ?? '';
      _descController.text = widget.carData!['other_notes'] ?? '';
    }
  }

  @override
  void dispose() {
    _carNameController.dispose();
    _carModelController.dispose();
    _engineLocController.dispose();
    _engineFormatController.dispose();
    _chassisLocController.dispose();
    _chassisFormatController.dispose();
    _plateSpecController.dispose();
    _plateChassisController.dispose();
    _labelLocController.dispose();
    _vinLocController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    // اگر گروه انتخاب نشده بود (مخصوصاً در حالت ویرایش اگر مشکلی پیش آمده بود)
    if (_selectedGroup == null || _selectedGroup!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً گروه خودرو را انتخاب کنید'), backgroundColor: AppColors.danger),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      // تبدیل مپ به لیست برای ارسال صحیح و انکود شدن فارسی توسط پکیج http
      Map<String, String> requestBody = {
        'manufacturer_group': _selectedGroup!, // این خط اصلاح شد تا در ویرایش هم ارسال شود
        'car_name': _carNameController.text,
        'car_model': _carModelController.text,
        'engine_number_location': _engineLocController.text,
        'engine_number_format': _engineFormatController.text,
        'chassis_number_location': _chassisLocController.text,
        'chassis_number_format': _chassisFormatController.text,
        'specs_plate_location': _plateSpecController.text,
        'chassis_plate_location': _plateChassisController.text,
        'label_location': _labelLocController.text,
        'vin_location': _vinLocController.text,
        'other_notes': _descController.text,
      };

      // اضافه کردن آیدی در حالت ویرایش
      if (_isEditing) {
        requestBody['id'] = widget.carData!['id'].toString();
      }

      final response = await http.post(
        Uri.parse('https://esalatcar.ir/api.php?action=saveVehicle'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
        // پکیج http خودش این مپ را به درستی انکود می‌کند
        body: requestBody, 
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          if (mounted) {
            String msg = _isEditing ? 'خودرو با موفقیت ویرایش شد' : 'خودرو با موفقیت ثبت شد';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating),
            );
            Navigator.pop(context, true);
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(data['message'] ?? 'خطا در ذخیره اطلاعات'), backgroundColor: AppColors.danger),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('خطا در ارتباط با سرور'), backgroundColor: AppColors.danger),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خطا در اتصال به اینترنت'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(_isEditing ? 'ویرایش خودرو' : 'افزودن خودرو جدید', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700, color: theme.appBarTheme.foregroundColor)),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDropdownField(isDark, theme),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _carNameController, label: 'نام خودرو', isDark: isDark, isRequired: true),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _carModelController, label: 'مدل', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _engineLocController, label: 'محل حک موتور', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _engineFormatController, label: 'فرمت موتور', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _chassisLocController, label: 'محل حک شاسی', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _chassisFormatController, label: 'فرمت شاسی', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _plateSpecController, label: 'پلاکت مشخصات', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _plateChassisController, label: 'پلاکت شاسی', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _labelLocController, label: 'محل لیبل', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _vinLocController, label: 'محل VIN', isDark: isDark),
                  const SizedBox(height: 16),
                  _buildTextFormField(controller: _descController, label: 'توضیحات', isDark: isDark, maxLines: 3),
                  
                  const SizedBox(height: 30),
                  
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade400),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                          child: Text('انصراف', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87, fontSize: 15)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary, 
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isSubmitting ? null : _submitForm,
                          child: _isSubmitting 
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                              : Text(_isEditing ? 'ذخیره تغییرات' : 'ذخیره خودرو', style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    required bool isDark,
    bool isRequired = false,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(fontFamily: 'Peyda', fontSize: 15, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white54 : Colors.black54),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F7FA),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade300, width: 1)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.red, width: 1)),
      ),
      validator: (value) {
        if (isRequired && (value == null || value.trim().isEmpty)) {
          return 'لطفاً $label را وارد کنید';
        }
        return null;
      },
    );
  }

  Widget _buildDropdownField(bool isDark, ThemeData theme) {
    return DropdownButtonFormField<String>(
      value: _selectedGroup,
      isExpanded: true,
      style: TextStyle(fontFamily: 'Peyda', fontSize: 15, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: 'گروه خودرو',
        labelStyle: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white54 : Colors.black54),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F7FA),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade300, width: 1)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.red, width: 1)),
      ),
      hint: const Text('انتخاب گروه...', style: TextStyle(fontFamily: 'Peyda')),
      items: _carGroups.map((String group) {
        return DropdownMenuItem<String>(
          value: group,
          child: Text(group, style: const TextStyle(fontFamily: 'Peyda')),
        );
      }).toList(),
      onChanged: (String? newValue) {
        setState(() {
          _selectedGroup = newValue;
        });
      },
      validator: (value) => value == null ? 'لطفاً گروه خودرو را انتخاب کنید' : null,
    );
  }
}