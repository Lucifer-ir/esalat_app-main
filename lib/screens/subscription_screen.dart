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
  final String _appPurchaseUrl = 'https://esalatcar.ir/app_purchase.php';
  
  bool _isLoading = true;
  bool _isUploading = false;
  bool _isAppPurchased = false;
  bool _hasSubscription = false;
  
  bool _isSubmittedSuccessfully = false;
  
  String _monthlyPrice = '...';
  String _appPrice = '...';
  String _cardNumber = '...';
  String _cardOwner = '...';
  
  int _monthlyPriceValue = 0;
  int _appPriceValue = 0;
  int _subscriptionMonths = 3;
  
  File? _receiptImage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _checkUserStatus();
  }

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
          
          await _checkAppPurchase(sessionId);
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
            String? priceStr = data['data']['monthly_subscription_price'];
            if (priceStr != null && priceStr.isNotEmpty) {
              _monthlyPriceValue = int.tryParse(priceStr) ?? 0;
              _monthlyPrice = _formatPrice(priceStr);
            } else {
              _monthlyPrice = 'تنظیم نشده';
              _monthlyPriceValue = 0;
            }
            
            String? appPriceStr = data['data']['app_purchase_price'];
            if (appPriceStr != null && appPriceStr.isNotEmpty) {
              _appPriceValue = int.tryParse(appPriceStr) ?? 0;
              _appPrice = _formatPrice(appPriceStr);
            } else {
              _appPrice = 'تنظیم نشده';
              _appPriceValue = 0;
            }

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

  String _getTotalPrice() {
    int total = _monthlyPriceValue * _subscriptionMonths;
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

  Future<void> _pickImage() async {
    if (_isSubmittedSuccessfully) return;
    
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

  void _submitReceipt() async {
    if (_isSubmittedSuccessfully) {
      _showAlert('رسید شما قبلاً ارسال شده است. در انتظار تایید ادمین باشید.', isError: false);
      return;
    }
    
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
          'months': _subscriptionMonths.toString(),
        };
      } else {
        url = '$_apiUrl?action=submitReceipt';
        fields = {
          'vehicle_name': _subscriptionMonths == 3 ? 'اشتراک سه ماهه' : 'اشتراک ماهانه',
          'description': 'تمدید اشتراک ${_subscriptionMonths} ماهه توسط $phone',
          'months': _subscriptionMonths.toString(),
        };
      }

      var request = http.MultipartRequest('POST', Uri.parse(url));

      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields.addAll(fields);

      var stream = http.ByteStream(_receiptImage!.openRead());
      var length = await _receiptImage!.length();
      
      var multipartFile = http.MultipartFile(
        'receipt',
        stream, 
        length, 
        filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg'
      );
      request.files.add(multipartFile);

      var response = await request.send().timeout(const Duration(seconds: 30));
      var responseData = await response.stream.bytesToString();

      print('📱 submitReceipt Response: $responseData');

      if (!responseData.trim().startsWith('{')) {
        _showAlert('خطای سرور: پاسخ نامعتبر', isError: true);
        setState(() => _isUploading = false);
        return;
      }

      final data = jsonDecode(responseData);

      if (data['status'] == 'debug') {
         _showAlert('تست سرور: ${data['message']}', isError: false);
         setState(() => _isUploading = false);
         return;
      }

      if (data['success'] == true || data['status'] == 'success') {
        setState(() {
          _isUploading = false;
          _isSubmittedSuccessfully = true;
        });
        
        _showAlert(
          '✅ رسید با موفقیت ارسال شد!\nپس از تایید ادمین، اشتراک شما فعال می‌شود.',
          isError: false
        );
        
      } else {
        _showAlert(data['message'] ?? 'خطا در ارسال رسید', isError: true);
        setState(() => _isUploading = false);
      }
    } catch (e) {
      print('❌ Error submitting receipt: $e');
      _showAlert('خطا در ارتباط با سرور', isError: true);
      setState(() => _isUploading = false);
    }
  }

  Future<void> _payWithWallet() async {
    if (_isUploading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('پرداخت از کیف پول', style: TextStyle(fontFamily: 'Peyda')),
        content: Text('مبلغ ${_getTotalPrice()} از موجودی کیف پول کسر شود؟', style: const TextStyle(fontFamily: 'Peyda')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأیید پرداخت')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _isUploading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionId = prefs.getString('PHPSESSID');
      final response = await http.post(
        Uri.parse('$_apiUrl?action=wallet_purchase'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded', if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'},
        body: {'purchase_type': _isAppPurchased ? 'subscription' : 'app_purchase', 'months': _subscriptionMonths.toString()},
      ).timeout(const Duration(seconds: 25));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true) {
        await prefs.setBool('appPurchased', data['app_purchased'] == 1 || _isAppPurchased);
        if (data['remaining_days'] != null) await prefs.setInt('remainingDays', int.tryParse(data['remaining_days'].toString()) ?? 0);
        if (mounted) {
          setState(() { _isUploading = false; _isAppPurchased = true; });
          _showAlert(data['message'] ?? 'پرداخت با موفقیت انجام شد');
          Navigator.of(context).pop(true);
        }
      } else if (mounted) {
        setState(() => _isUploading = false);
        _showAlert(data['message'] ?? 'پرداخت انجام نشد', isError: true);
      }
    } catch (e) {
      if (mounted) { setState(() => _isUploading = false); _showAlert('خطا در ارتباط با سرور', isError: true); }
    }
  }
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

  void _navigateToLogin() {
    if (mounted) {
      Navigator.pop(context);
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
                              'مبلغ اشتراک سه ماهه',
                              style: TextStyle(
                                fontFamily: 'Peyda', 
                                color: Colors.white70, 
                                fontSize: 14
                              )
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _formatPrice((_monthlyPriceValue * _subscriptionMonths).toString()), 
                              style: const TextStyle(
                                fontFamily: 'Peyda', 
                                color: Colors.white, 
                                fontWeight: FontWeight.w800, 
                                fontSize: 24
                              )
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'اشتراک سه ماهه',
                              style: TextStyle(fontFamily: 'Peyda', color: Colors.white),
                            ),
                            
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
                                            'شما فقط نیاز به تمدید اشتراک سه ماهه دارید.',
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
                                  Expanded( 
                                    child: Column(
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
                                            ? '(فقط اشتراک سه ماهه)' 
                                            : '(اشتراک سه ماهه + خرید اپلیکیشن)',
                                          style: const TextStyle(
                                            fontFamily: 'Peyda',
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      _getTotalPrice(),
                                      style: const TextStyle(
                                        fontFamily: 'Peyda',
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 22,
                                      ),
                                      textAlign: TextAlign.end,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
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
                        onTap: (_isUploading || _isSubmittedSuccessfully) ? null : _pickImage,
                        child: Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark 
                                ? const Color(0xFF1E1E1E) 
                                : const Color(0xFFF5F7FA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _isSubmittedSuccessfully
                                  ? Colors.green
                                  : (_receiptImage == null 
                                      ? (isDark ? Colors.white24 : Colors.grey.shade300) 
                                      : AppColors.primary), 
                              width: 2
                            ),
                          ),
                          child: _isSubmittedSuccessfully
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.check_circle,
                                      color: Colors.green,
                                      size: 50,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'رسید با موفقیت ارسال شد',
                                      style: TextStyle(
                                        fontFamily: 'Peyda',
                                        color: Colors.green,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'در انتظار تایید ادمین',
                                      style: TextStyle(
                                        fontFamily: 'Peyda',
                                        color: isDark ? Colors.white54 : Colors.grey[600],
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                )
                              : (_receiptImage != null
                                  ? Center(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: Image.file(_receiptImage!, fit: BoxFit.cover),
                                      ),
                                    )
                                  : Center(
                                      child: Column(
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
                                    )
                              ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: (_isUploading || _isSubmittedSuccessfully) ? null : _submitReceipt,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isSubmittedSuccessfully 
                                ? Colors.grey.shade600  
                                : AppColors.primary,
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
                              : _isSubmittedSuccessfully
                                  ? const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.hourglass_top,
                                          color: Colors.white70,
                                          size: 22,
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          'رسید در حال بررسی',
                                          style: TextStyle(
                                            fontFamily: 'Peyda', 
                                            color: Colors.white70, 
                                            fontWeight: FontWeight.w700, 
                                            fontSize: 15
                                          ),
                                        ),
                                      ],
                                    )
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Column(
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
                      ),
                      const SizedBox(height: 12),
                      SizedBox(height: 52, width: double.infinity, child: OutlinedButton.icon(
                        onPressed: _isUploading ? null : _payWithWallet,
                        icon: const Icon(Icons.account_balance_wallet_outlined),
                        label: Text('پرداخت با کیف پول · ${_getTotalPrice()}', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary, side: const BorderSide(color: AppColors.primary), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      )),
                      const SizedBox(height: 20),
                      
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
                                  '• فقط مبلغ اشتراک سه ماهه را واریز کنید.\n'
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
