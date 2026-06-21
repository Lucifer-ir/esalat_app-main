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
  final String _appPurchaseUrl = 'https://esalatcar.ir/app_purchase.php'; // ✅ آدرس جدید
  
  bool _isLoading = true;
  bool _isUploading = false;
  bool _isAppPurchased = false;
  bool _hasSubscription = false;
  
  String _monthlyPrice = '...';
  String _appPrice = '...';
  String _cardNumber = '...';
  String _cardOwner = '...';
  
  int _monthlyPriceValue = 0;
  int _appPriceValue = 0;
  
  File? _receiptImage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _checkUserStatus();
  }

  // ==========================================
  // 1. بررسی وضعیت کاربر (از api.php)
  // ==========================================
  Future<void> _checkUserStatus() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      String? phone = prefs.getString('userPhone');

      print('📱 Session ID: $sessionId');
      print('📱 Phone: $phone');

      if (sessionId == null || phone == null) {
        print('❌ کاربر لاگین نیست');
        _navigateToLogin();
        return;
      }

      // ✅ 1. دریافت اطلاعات اشتراک از api.php
      final response = await http.get(
        Uri.parse('$_apiUrl?action=getUserInfo'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 getUserInfo Response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        
        if (data['success'] == true && data['data'] != null) {
          Map<String, dynamic> userData = data['data'];
          
          int remainingDays = userData['remaining_days'] ?? 0;
          
          print('📱 Remaining Days: $remainingDays');
          
          setState(() {
            _hasSubscription = remainingDays > 0;
          });
          
          // ✅ 2. بررسی خرید برنامه از app_purchase.php
          await _checkAppPurchase(sessionId);
          
          // اطلاعات قیمت‌ها رو بگیر
          print('⏳ دریافت اطلاعات قیمت‌ها');
          _fetchPaymentInfo();
        } else {
          print('❌ خطا در دریافت اطلاعات: ${data['message']}');
          _showAlert('خطا در دریافت اطلاعات کاربر', isError: true);
          setState(() => _isLoading = false);
        }
      } else {
        print('❌ خطا در ارتباط با سرور: ${response.statusCode}');
        _showAlert('خطا در ارتباط با سرور', isError: true);
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('❌ Error checking user status: $e');
      _showAlert('خطا در بررسی وضعیت کاربر', isError: true);
      setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // 2. بررسی خرید برنامه از app_purchase.php
  // ==========================================
  Future<void> _checkAppPurchase(String sessionId) async {
    try {
      final response = await http.get(
        Uri.parse('$_appPurchaseUrl?action=check_app_purchase'),
        headers: {
          'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 check_app_purchase Response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        
        if (data['status'] == 'success') {
          int appPurchased = data['app_purchased'] ?? 0;
          
          print('📱 App Purchased: $appPurchased');
          
          setState(() {
            _isAppPurchased = appPurchased == 1;
          });
        }
      }
    } catch (e) {
      print('❌ Error checking app purchase: $e');
    }
  }

  // ==========================================
  // 3. گرفتن اطلاعات قیمت‌ها
  // ==========================================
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

      print('📱 getSettings Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          setState(() {
            // قیمت اشتراک
            String? priceStr = data['data']['monthly_subscription_price'];
            if (priceStr != null && priceStr.isNotEmpty) {
              _monthlyPriceValue = int.tryParse(priceStr) ?? 0;
              _monthlyPrice = _formatPrice(priceStr);
            } else {
              _monthlyPrice = 'تنظیم نشده';
              _monthlyPriceValue = 0;
            }
            
            // قیمت اپلیکیشن
            String? appPriceStr = data['data']['app_purchase_price'];
            if (appPriceStr != null && appPriceStr.isNotEmpty) {
              _appPriceValue = int.tryParse(appPriceStr) ?? 0;
              _appPrice = _formatPrice(appPriceStr);
            } else {
              _appPrice = 'تنظیم نشده';
              _appPriceValue = 0;
            }

            // شماره کارت و نام صاحب کارت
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
      debugPrint("❌ Error fetching settings: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // 4. فرمت قیمت
  // ==========================================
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

  // ==========================================
  // 5. محاسبه مبلغ کل
  // ==========================================
  String _getTotalPrice() {
    int total = _monthlyPriceValue;
    if (!_isAppPurchased) {
      total += _appPriceValue;
    }
    if (total == 0) return '...';
    String formatted = total.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
      (Match m) => '${m[1]},'
    );
    return '$formatted تومان';
  }

  // ==========================================
  // 6. انتخاب تصویر
  // ==========================================
  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery, 
      imageQuality: 70
    );
    if (image != null) {
      setState(() {
        _receiptImage = File(image.path);
      });
    }
  }

  // ==========================================
  // 7. ارسال رسید (بهینه شده برای هاست‌های ایرانی)
  // ==========================================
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

      print('📱 Submitting receipt...');

      String url;
      Map<String, String> fields = {};

      if (!_isAppPurchased) {
        url = '$_appPurchaseUrl?action=submit_app_receipt';
        fields = {
          'vehicle_name': 'خرید برنامه + تمدید اشتراک',
          'description': 'خرید برنامه و تمدید اشتراک توسط $phone',
        };
      } else {
        url = '$_apiUrl?action=submitReceipt';
        fields = {
          'vehicle_name': 'اشتراک ماهانه',
          'description': 'تمدید اشتراک توسط $phone',
        };
      }

      var request = http.MultipartRequest('POST', Uri.parse(url));

      // ✅ فقط کوکی را می‌فرستیم. هیچ هدر Content-Type ای اضافه نمی‌کنیم!
      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields.addAll(fields);

      var stream = http.ByteStream(_receiptImage!.openRead());
      var length = await _receiptImage!.length();
      
      var multipartFile = http.MultipartFile(
        'receipt', // نام فیلد دقیقاً receipt است
        stream, 
        length, 
        filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg'
      );
      request.files.add(multipartFile);

      // ✅ اضافه کردن تایم‌اوت ۳۰ ثانیه‌ای برای جلوگیری از قطع شدن توسط هاست
      var response = await request.send().timeout(const Duration(seconds: 30));
      var responseData = await response.stream.bytesToString();

      print('📱 submitReceipt Response: $responseData');

      // ✅ بررسی امن برای جلوگیری از کرش برنامه (اگر پاسخ JSON نبود)
      if (!responseData.trim().startsWith('{')) {
        _showAlert('خطای سرور: پاسخ نامعتبر از سمت هاست', isError: true);
        return;
      }

      final data = jsonDecode(responseData);

      // ✅ اگر هنوز در حالت دیباگ هستیم (در PHP قرار داده بودیم)
      if (data['status'] == 'debug') {
         _showAlert('تست سرور: ${data['message']}', isError: false);
         return;
      }

      if (data['success'] == true || data['status'] == 'success') {
        if (mounted) {
          String message = _isAppPurchased 
              ? '✅ رسید با موفقیت ارسال شد!\nپس از تایید ادمین، اشتراک شما فعال می‌شود.'
              : '✅ رسید با موفقیت ارسال شد!\nپس از تایید ادمین، اشتراک و برنامه شما فعال می‌شود.';
          
          _showAlert(message, isError: false);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) Navigator.pop(context);
          });
        }
      } else {
        _showAlert(data['message'] ?? 'خطا در ارسال رسید', isError: true);
      }
    } catch (e) {
      print('❌ Error submitting receipt: $e');
      _showAlert('خطا در ارتباط با سرور', isError: true);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // ==========================================
  // 8. نمایش پیام
  // ==========================================
  void _showAlert(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message, 
          style: const TextStyle(fontFamily: 'Peyda', fontSize: 14)
        ),
        backgroundColor: isError ? AppColors.danger : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ==========================================
  // 9. هدایت به صفحه ورود
  // ==========================================
  void _navigateToLogin() {
    if (mounted) {
      Navigator.pop(context);
    }
  }

  // ==========================================
  // 10. Build Widget
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Text(
          'تمدید اشتراک', 
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)
        ),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: _isLoading 
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary)
                  )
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
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000), 
                              blurRadius: 10, 
                              offset: Offset(0, 5)
                            )
                          ],
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.account_balance_wallet, 
                              color: Colors.white, 
                              size: 40
                            ),
                            const SizedBox(height: 16),
                            
                            const Text(
                              'مبلغ اشتراک ماهانه',
                              style: TextStyle(
                                fontFamily: 'Peyda', 
                                color: Colors.white70, 
                                fontSize: 14
                              )
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _monthlyPrice, 
                              style: const TextStyle(
                                fontFamily: 'Peyda', 
                                color: Colors.white, 
                                fontWeight: FontWeight.w800, 
                                fontSize: 24
                              )
                            ),
                            
                            // بخش خرید برنامه - فقط اگه برنامه رو نخریده باشه
                            if (!_isAppPurchased && _appPrice != 'تنظیم نشده' && _appPrice != '...') ...[
                              const SizedBox(height: 16),
                              const Divider(color: Colors.white24, height: 8),
                              const SizedBox(height: 16),
                              
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.3)
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '🚀 خرید اپلیکیشن',
                                          style: TextStyle(
                                            fontFamily: 'Peyda', 
                                            color: Colors.white, 
                                            fontWeight: FontWeight.w700, 
                                            fontSize: 16
                                          ),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          'یکبار پرداخت، مادام‌العمر',
                                          style: TextStyle(
                                            fontFamily: 'Peyda', 
                                            color: Colors.white70, 
                                            fontSize: 12
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      _appPrice,
                                      style: const TextStyle(
                                        fontFamily: 'Peyda', 
                                        color: Colors.white, 
                                        fontWeight: FontWeight.w800, 
                                        fontSize: 20
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            
                            // پیام هشدار - فقط اگه برنامه رو نخریده باشه
                            if (!_isAppPurchased) ...[
                              const SizedBox(height: 16),
                              const Divider(color: Colors.white24, height: 8),
                              const SizedBox(height: 16),
                              
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.red.withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      color: Colors.amber,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            '⚠️ توجه مهم!',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'در صورتی که هزینه خرید اپلیکیشن را واریز نکنید، '
                                            'برنامه شما فعال نخواهد شد!',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              color: Colors.white.withOpacity(0.9),
                                              fontSize: 13,
                                            ),
                                            textAlign: TextAlign.justify,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            
                            // پیام برای کسایی که برنامه رو خریدن
                            if (_isAppPurchased) ...[
                              const SizedBox(height: 16),
                              const Divider(color: Colors.white24, height: 8),
                              const SizedBox(height: 16),
                              
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.green.withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle,
                                      color: Colors.green,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            '✅ برنامه قبلاً خریداری شده!',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'شما فقط نیاز به تمدید اشتراک ماهانه دارید.',
                                            style: TextStyle(
                                              fontFamily: 'Peyda',
                                              color: Colors.white.withOpacity(0.9),
                                              fontSize: 13,
                                            ),
                                            textAlign: TextAlign.justify,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            
                            // مبلغ کل قابل پرداخت
                            const SizedBox(height: 16),
                            const Divider(color: Colors.white24, height: 8),
                            const SizedBox(height: 16),
                            
                            Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12, 
                                horizontal: 16
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.green.withOpacity(0.5),
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        '💰 مبلغ قابل پرداخت',
                                        style: TextStyle(
                                          fontFamily: 'Peyda',
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _isAppPurchased 
                                          ? '(فقط اشتراک ماهانه)' 
                                          : '(اشتراک ماهانه + خرید اپلیکیشن)',
                                        style: TextStyle(
                                          fontFamily: 'Peyda',
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    _getTotalPrice(),
                                    style: const TextStyle(
                                      fontFamily: 'Peyda',
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            // اطلاعات کارت
                            const SizedBox(height: 16),
                            const Divider(color: Colors.white24, height: 8),
                            const SizedBox(height: 16),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'شماره کارت:',
                                  style: TextStyle(
                                    fontFamily: 'Peyda', 
                                    color: Colors.white70, 
                                    fontSize: 13
                                  )
                                ),
                                Flexible(
                                  child: Text(
                                    _cardNumber, 
                                    style: const TextStyle(
                                      fontFamily: 'Peyda', 
                                      color: Colors.white, 
                                      fontWeight: FontWeight.w700, 
                                      fontSize: 15, 
                                      letterSpacing: 1
                                    ),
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
                                const Text(
                                  'به نام:',
                                  style: TextStyle(
                                    fontFamily: 'Peyda', 
                                    color: Colors.white70, 
                                    fontSize: 13
                                  )
                                ),
                                Flexible(
                                  child: Text(
                                    _cardOwner, 
                                    style: const TextStyle(
                                      fontFamily: 'Peyda', 
                                      color: Colors.white, 
                                      fontWeight: FontWeight.w700, 
                                      fontSize: 15
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            
                            const SizedBox(height: 12),
                            Text(
                              _isAppPurchased 
                                ? '⚠️ لطفاً مبلغ اشتراک را به شماره کارت فوق واریز کنید'
                                : '⚠️ لطفاً مبلغ کل را به شماره کارت فوق واریز کنید',
                              style: const TextStyle(
                                fontFamily: 'Peyda', 
                                color: Colors.white70, 
                                fontSize: 12
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),
                      
                      // بخش آپلود تصویر رسید
                      const Text(
                        'آپلود تصویر رسید',
                        style: TextStyle(
                          fontFamily: 'Peyda', 
                          fontWeight: FontWeight.w700, 
                          fontSize: 16
                        )
                      ),
                      const SizedBox(height: 12),
                      
                      GestureDetector(
                        onTap: _isUploading ? null : _pickImage,
                        child: Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark 
                                ? const Color(0xFF1E1E1E) 
                                : const Color(0xFFF5F7FA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _receiptImage == null 
                                  ? (isDark ? Colors.white24 : Colors.grey.shade300) 
                                  : AppColors.primary, 
                              width: 2
                            ),
                          ),
                          child: _receiptImage != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(_receiptImage!, fit: BoxFit.cover),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.cloud_upload_outlined, 
                                      size: 50, 
                                      color: isDark 
                                          ? Colors.white38 
                                          : Colors.grey.shade400
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'برای انتخاب تصویر لمس کنید',
                                      style: TextStyle(
                                        fontFamily: 'Peyda', 
                                        color: isDark 
                                            ? Colors.white38 
                                            : Colors.grey.shade500
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // دکمه ارسال
                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _isUploading ? null : _submitReceipt,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)
                            ),
                          ),
                          child: _isUploading
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 24, 
                                      height: 24, 
                                      child: CircularProgressIndicator(
                                        color: Colors.white, 
                                        strokeWidth: 3
                                      )
                                    ),
                                    SizedBox(width: 12),
                                    Text(
                                      'در حال ارسال...',
                                      style: TextStyle(
                                        fontFamily: 'Peyda', 
                                        color: Colors.white, 
                                        fontWeight: FontWeight.w600
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isAppPurchased 
                                        ? 'ارسال رسید و درخواست تمدید'
                                        : 'ارسال رسید و درخواست تمدید',
                                      style: const TextStyle(
                                        fontFamily: 'Peyda', 
                                        color: Colors.white, 
                                        fontWeight: FontWeight.w700, 
                                        fontSize: 16
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _isAppPurchased 
                                        ? 'فقط تمدید اشتراک'
                                        : 'همراه با خرید اپلیکیشن',
                                      style: const TextStyle(
                                        fontFamily: 'Peyda', 
                                        color: Colors.white70, 
                                        fontSize: 11,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      
                      // توضیحات پایانی
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark 
                              ? Colors.grey.shade800.withOpacity(0.3)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: isDark ? Colors.white54 : Colors.grey.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'نکات مهم:',
                                  style: TextStyle(
                                    fontFamily: 'Peyda',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: isDark ? Colors.white70 : Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isAppPurchased
                                ? '• پس از ارسال رسید، ادمین آن را بررسی کرده و در صورت تأیید، اشتراک شما تمدید می‌شود.\n'
                                  '• فقط مبلغ اشتراک ماهانه را واریز کنید.\n'
                                  '• برنامه شما قبلاً فعال است و نیازی به پرداخت مجدد ندارد.'
                                : '• پس از ارسال رسید، ادمین آن را بررسی کرده و در صورت تأیید، اشتراک شما فعال می‌شود.\n'
                                  '• حتماً مبلغ کل (اشتراک + برنامه) را واریز کنید.\n'
                                  '• در غیر این صورت، درخواست شما تأیید نخواهد شد.',
                              style: TextStyle(
                                fontFamily: 'Peyda',
                                fontSize: 12,
                                color: isDark ? Colors.white54 : Colors.grey.shade600,
                                height: 1.8,
                              ),
                              textAlign: TextAlign.justify,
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
}