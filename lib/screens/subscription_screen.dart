import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_theme.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({Key? key}) : super(key: key);

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  bool _isLoading = true;
  bool _isUploading = false;
  
  String _monthlyPrice = '...';
  String _appPrice = '...';
  String _cardNumber = '...';
  String _cardOwner = '...';
  
  File? _receiptImage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchPaymentInfo();
  }

  // متد اصلاح شده برای گرفتن واقعی اطلاعات از اکشن getSettings سرور
  void _fetchPaymentInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getSettings'),
        headers: { 
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId' 
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          setState(() {
            // فرمت کردن و نمایش قیمت اشتراک
            String? priceStr = data['data']['monthly_subscription_price'];
            _monthlyPrice = priceStr != null && priceStr.isNotEmpty ? _formatPrice(priceStr) : 'تنظیم نشده';
            
            // فرمت کردن و نمایش قیمت اپلیکیشن
            String? appPriceStr = data['data']['app_purchase_price'];
            _appPrice = appPriceStr != null && appPriceStr.isNotEmpty ? _formatPrice(appPriceStr) : 'تنظیم نشده';

            // دریافت شماره کارت و نام صاحب کارت
            String? card = data['data']['card_number'];
            _cardNumber = (card != null && card.isNotEmpty) ? card : 'تنظیم نشده';
            
            String? owner = data['data']['card_owner_name'];
            _cardOwner = (owner != null && owner.isNotEmpty) ? owner : 'تنظیم نشده';
            
            _isLoading = false;
          });
        } else {
          if (mounted) setState(() => _isLoading = false);
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error fetching settings: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // متد کمکی برای تبدیل عدد به فرمت ریالی زیبا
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

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (image != null) {
      setState(() {
        _receiptImage = File(image.path);
      });
    }
  }

  void _submitReceipt() async {
    if (_receiptImage == null) {
      _showAlert('لطفاً تصویر رسید را انتخاب کنید', isError: true);
      return;
    }

    setState(() => _isUploading = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      String? phone = prefs.getString('userPhone') ?? '';

      var request = http.MultipartRequest('POST', Uri.parse('$_apiUrl?action=submitReceipt'));
      
      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      // فیلدهای اجباری طبق کد PHP شما
      request.fields['vehicle_name'] = 'اشتراک ماهانه'; 
      request.fields['description'] = 'تمدید اشتراک توسط $phone';

      var stream = http.ByteStream(_receiptImage!.openRead());
      var length = await _receiptImage!.length();
      var multipartFile = http.MultipartFile('receipt', stream, length, filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg');
      request.files.add(multipartFile);

      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      final data = jsonDecode(responseData);

      if (data['success'] == true) {
        if (mounted) {
          _showAlert('رسید با موفقیت ارسال شد و پس از تایید ادمین اشتراک شما فعال می‌شود.', isError: false);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) Navigator.pop(context);
          });
        }
      } else {
        _showAlert(data['message'] ?? 'خطا در ارسال رسید', isError: true);
      }
    } catch (e) {
      _showAlert('خطا در ارتباط با سرور', isError: true);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showAlert(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Peyda', fontSize: 14)),
        backgroundColor: isError ? AppColors.danger : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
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
        title: const Text('تمدید اشتراک', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // کارت اطلاعات پرداخت
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 5))],
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.account_balance_wallet, color: Colors.white, size: 40),
                            const SizedBox(height: 16),
                            const Text('مبلغ اشتراک ماهانه', style: TextStyle(fontFamily: 'Peyda', color: Colors.white70, fontSize: 14)),
                            const SizedBox(height: 8),
                            Text(_monthlyPrice, style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 24)),
                            
                            // نمایش قیمت اپلیکیشن در صورت وجود
                            if (_appPrice != 'تنظیم نشده' && _appPrice != '...') ...[
                              const SizedBox(height: 8),
                              const Text('قیمت خرید اپلیکیشن', style: TextStyle(fontFamily: 'Peyda', color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              Text(_appPrice, style: const TextStyle(fontFamily: 'Peyda', color: Colors.white54, fontWeight: FontWeight.w600, fontSize: 16)),
                            ],

                            const Divider(color: Colors.white24, height: 32),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('شماره کارت:', style: TextStyle(fontFamily: 'Peyda', color: Colors.white70, fontSize: 13)),
                                Flexible(
                                  child: Text(_cardNumber, 
                                    style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 1),
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.left,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('به نام:', style: TextStyle(fontFamily: 'Peyda', color: Colors.white70, fontSize: 13)),
                                Flexible(
                                  child: Text(_cardOwner, 
                                    style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),
                      
                      // بخش آپلود تصویر
                      const Text('آپلود تصویر رسید', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 12),
                      
                      GestureDetector(
                        onTap: _isUploading ? null : _pickImage,
                        child: Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F7FA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _receiptImage == null ? (isDark ? Colors.white24 : Colors.grey.shade300) : AppColors.primary, width: 2),
                          ),
                          child: _receiptImage != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(_receiptImage!, fit: BoxFit.cover),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.cloud_upload_outlined, size: 50, color: isDark ? Colors.white38 : Colors.grey.shade400),
                                    const SizedBox(height: 12),
                                    Text('برای انتخاب تصویر لمس کنید', style: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white38 : Colors.grey.shade500)),
                                  ],
                                ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _isUploading ? null : _submitReceipt,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _isUploading
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
                                    SizedBox(width: 12),
                                    Text('در حال ارسال...', style: TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w600)),
                                  ],
                                )
                              : const Text('ارسال رسید و درخواست تمدید', style: TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}