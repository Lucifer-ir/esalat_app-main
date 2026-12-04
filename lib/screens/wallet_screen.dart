import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../core/app_theme.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({Key? key}) : super(key: key);

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  int _balance = 0;

  String _formatAmount(int amount) {
    return amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
  }
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  File? _receiptImage;
  bool _isLoading = false;
  bool _isFetching = true;
  List<Transaction> _transactions = [];
  
  String _cardNumber = 'در حال بارگذاری...';
  String _ownerName = 'در حال بارگذاری...';

  @override
  void dispose() {
    _amountController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _fetchPaymentInfo();
  }

  Future<void> _fetchPaymentInfo() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = authService.sessionId;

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
            String? card = data['data']['card_number'];
            _cardNumber = (card != null && card.isNotEmpty) ? card : 'تنظیم نشده';
            String? owner = data['data']['card_owner_name'];
            _ownerName = (owner != null && owner.isNotEmpty) ? owner : 'تنظیم نشده';
            
            prefs.setString('card_number', _cardNumber);
            prefs.setString('card_owner_name', _ownerName);
            
            _isFetching = false;
          });
        } else {
          if (mounted) setState(() => _isFetching = false);
        }
      } else {
        if (mounted) setState(() => _isFetching = false);
      }
    } catch (e) {
      debugPrint("Error fetching settings: $e");
      if (mounted) setState(() => _isFetching = false);
    }
  }

  Future<void> _loadData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? cardNumber = prefs.getString('card_number');
    String? ownerName = prefs.getString('card_owner_name');
    if (cardNumber != null) _cardNumber = cardNumber;
    if (ownerName != null) _ownerName = ownerName;
    try {
      final response = await http.get(Uri.parse('$_apiUrl?action=get_wallet'), headers: {
        if (authService.sessionId != null) 'Cookie': 'PHPSESSID=${authService.sessionId}',
      });
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true && mounted) {
        setState(() {
          _balance = int.tryParse(data['balance'].toString()) ?? 0;
          _transactions = (data['transactions'] as List<dynamic>? ?? []).map((row) => Transaction(
            id: int.tryParse(row['id']?.toString() ?? '') ?? 0,
            amount: int.tryParse(row['amount'].toString()) ?? 0,
            mobile: row['mobile']?.toString() ?? '',
            trackingCode: row['tracking_code']?.toString() ?? '',
            date: row['created_at']?.toString() ?? '',
            type: row['type']?.toString() == 'topup' ? 'charge' : (row['type']?.toString() ?? 'transaction'),
            status: row['status']?.toString() ?? 'pending',
          )).toList();
        });
      }
    } catch (e) { debugPrint('Error loading wallet: $e'); }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _receiptImage = File(image.path);
      });
    }
  }

  Future<void> _chargeWallet() async {
    if (_amountController.text.isEmpty) {
      _showSnackBar('لطفاً مبلغ را وارد کنید', Colors.red);
      return;
    }

    int amount = int.tryParse(_toEnglishDigits(_amountController.text).replaceAll(',', '').trim()) ?? 0;
    if (amount < 50000) {
      _showSnackBar('حداقل مبلغ شارژ کیف پول ۵۰٬۰۰۰ تومان است', Colors.red);
      return;
    }
    if (amount > 1000000) {
      _showSnackBar('حداکثر مبلغ شارژ کیف پول ۱٬۰۰۰٬۰۰۰ تومان است', Colors.red);
      return;
    }

    final mobile = _toEnglishDigits(_mobileController.text.trim());
    if (mobile.isEmpty) {
      _showSnackBar('وارد کردن شماره موبایل الزامی است', Colors.red);
      return;
    }
    if (!RegExp(r'^09\d{9}
      _showSnackBar('شماره موبایل باید به‌صورت ۰۹xxxxxxxxx باشد', Colors.red);
      return;
    }

    if (_receiptImage == null) {
      _showSnackBar('لطفاً تصویر رسید را آپلود کنید', Colors.red);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = authService.sessionId;
      var request = http.MultipartRequest('POST', Uri.parse('$_apiUrl?action=submit_wallet_charge'));
      
      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields['amount'] = amount.toString();
      request.fields['mobile'] = mobile;

      var stream = _receiptImage!.openRead();
      var length = await _receiptImage!.length();
      var multipartFile = http.MultipartFile('receipt', stream, length, filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg');
      request.files.add(multipartFile);

      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      final data = jsonDecode(responseData);

      if (data['success'] == true) {
        setState(() {
          _isLoading = false;
          _amountController.clear();
          _mobileController.clear();
          _receiptImage = null;
        });
        _showSnackBar(data['message'] ?? 'درخواست شارژ برای بررسی ارسال شد', Colors.green);
        await _loadData();
      } else {
        _showSnackBar(data['message'] ?? 'خطا در ارسال رسید', Colors.red);
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      _showSnackBar('خطا در ارتباط با سرور', Colors.red);
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _toEnglishDigits(String value) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var n = 0; n < 10; n++) {
      value = value.replaceAll(fa[n], '$n').replaceAll(ar[n], '$n');
    }
    return value;
  }

  void _setQuickAmount(int amount) {
    _amountController.text = amount.toString();
    _amountController.selection = TextSelection.collapsed(offset: _amountController.text.length);
  }

  void _showWalletRules() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('قوانین و راهنمای کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w800)),
            SizedBox(height: 14),
            Text('• حداقل مبلغ هر درخواست شارژ ۵۰٬۰۰۰ تومان است.\n• حداکثر مبلغ هر درخواست شارژ ۱٬۰۰۰٬۰۰۰ تومان است.\n• شماره موبایل واریزکننده باید به‌صورت صحیح ثبت شود.\n• پس از ثبت درخواست، رسید توسط پشتیبانی بررسی می‌شود.\n• مبلغ پس از تأیید به موجودی کیف پول اضافه خواهد شد.\n• کد پیگیری ۶ رقمی برای هر درخواست صادر می‌شود.\n• سوابق تراکنش‌ها از بخش تاریخچه قابل مشاهده است.',
              style: TextStyle(fontFamily: 'Peyda', height: 2, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Peyda')),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _showSnackBar('$label کپی شد', Colors.blue);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'کیف پول من',
          style: TextStyle(
            color: theme.appBarTheme.foregroundColor,
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.appBarTheme.foregroundColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isFetching
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildBalanceCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildWalletActions(isDark, theme),
                    const SizedBox(height: 16),
                    _buildPaymentInfoCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildChargeForm(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildTransactionHistory(isDark, theme),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildWalletActions(bool isDark, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _showWalletRules,
            icon: const Icon(Icons.info_outline_rounded, size: 18),
            label: const Text('قوانین کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 11)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('به‌روزرسانی سوابق', style: TextStyle(fontFamily: 'Peyda', fontSize: 11)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primary.withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'موجودی کیف پول',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'قابل استفاده',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 10,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _formatAmount(_balance),
                style: const TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'تومان',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentInfoCard(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.credit_card, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'اطلاعات واریز',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Icon(Icons.credit_card, size: 18, color: isDark ? Colors.white60 : AppColors.textSecondary),
              const SizedBox(width: 10),
              SizedBox(
                width: 80,
                child: Text(
                  'شماره کارت',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _cardNumber,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodyLarge?.color,
                    letterSpacing: 1,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.copy,
                  size: 16,
                  color: AppColors.primary,
                ),
                onPressed: () => _copyToClipboard(_cardNumber, 'شماره کارت'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? Colors.white12 : Colors.grey.shade100),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Icon(Icons.person, size: 18, color: isDark ? Colors.white60 : AppColors.textSecondary),
              const SizedBox(width: 10),
              SizedBox(
                width: 80,
                child: Text(
                  'صاحب حساب',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _ownerName,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChargeForm(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.add_circle_outline, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'شارژ کیف پول',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: TextStyle(
              fontFamily: 'Peyda',
              color: theme.textTheme.bodyLarge?.color,
            ),
            decoration: InputDecoration(
              labelText: 'مبلغ (تومان)',
              helperText: 'حداقل ۵۰٬۰۰۰ و حداکثر ۱٬۰۰۰٬۰۰۰ تومان',
              labelStyle: TextStyle(
                fontFamily: 'Peyda',
                color: isDark ? Colors.white60 : AppColors.textSecondary,
              ),
              prefixIcon: Icon(Icons.attach_money, color: AppColors.primary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
              filled: true,
              fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [50000, 100000, 250000, 500000, 1000000].map((amount) =>
              ActionChip(
                label: Text('${_formatAmount(amount)} تومان', style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: theme.textTheme.bodyMedium?.color)),
                onPressed: _isLoading ? null : () => _setQuickAmount(amount),
                backgroundColor: AppColors.primary.withOpacity(isDark ? .2 : .08),
                side: BorderSide(color: AppColors.primary.withOpacity(.25)),
              ),
            ).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _mobileController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontFamily: 'Peyda', color: theme.textTheme.bodyLarge?.color),
            decoration: InputDecoration(
              labelText: 'شماره موبایل واریزکننده (الزامی)',
              hintText: '09xxxxxxxxx',
              labelStyle: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white60 : AppColors.textSecondary),
              prefixIcon: const Icon(Icons.phone_iphone_rounded, color: AppColors.primary),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 12),
          
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              width: double.infinity,
              height: 80,
              decoration: BoxDecoration(
                border: Border.all(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  width: 2,
                  style: BorderStyle.solid,
                ),
                borderRadius: BorderRadius.circular(10),
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
              ),
              child: _receiptImage != null
                  ? Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            _receiptImage!,
                            width: double.infinity,
                            height: 76,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _receiptImage = null;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 28,
                          color: isDark ? Colors.white60 : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'آپلود تصویر رسید',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            color: isDark ? Colors.white60 : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            height: 45,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _chargeWallet,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'شارژ کیف پول',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionHistory(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'تاریخچه تراکنش‌ها',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_transactions.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Icon(
                      Icons.history,
                      size: 40,
                      color: isDark ? Colors.white38 : Colors.grey[400],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'هیچ تراکنشی ثبت نشده است',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        color: isDark ? Colors.white60 : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _transactions.length > 5 ? 5 : _transactions.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: isDark ? Colors.white24 : Colors.grey.shade200,
              ),
              itemBuilder: (context, index) {
                final transaction = _transactions[index];
                return _buildTransactionItem(transaction, isDark);
              },
            ),
          if (_transactions.length > 5)
            Center(
              child: TextButton(
                onPressed: () {
                  _showAllTransactions(context, isDark, theme);
                },
                child: Text(
                  'مشاهده همه (${_transactions.length})',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAllTransactions(BuildContext context, bool isDark, ThemeData theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'تمام تراکنش‌ها',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: _transactions.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: isDark ? Colors.white24 : Colors.grey.shade200,
                ),
                itemBuilder: (context, index) {
                  final transaction = _transactions[index];
                  return _buildTransactionItem(transaction, isDark);
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'بستن',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareTransaction(Transaction transaction) async {
    final details = [
      'سوابق تراکنش کیف پول اصالت خودرو',
      'تاریخ و ساعت: ${_formatDate(transaction.date)}',
      'مبلغ: ${_formatAmount(transaction.amount)} تومان',
      if (transaction.mobile.isNotEmpty) 'شماره موبایل: ${transaction.mobile}',
      if (transaction.trackingCode.isNotEmpty) 'کد پیگیری: ${transaction.trackingCode}',
      'وضعیت: ${transaction.status == 'approved' ? 'تأیید شده' : transaction.status == 'pending' ? 'در انتظار تأیید' : 'رد شده'}',
    ].join('\n');
    await Share.share(details, subject: 'سوابق تراکنش کیف پول');
  }

  Future<void> _deleteTransaction(Transaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف تراکنش'),
        content: const Text('آیا از حذف این سابقه تراکنش مطمئن هستید؟ این کار موجودی کیف پول را تغییر نمی‌دهد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final response = await http.post(
        Uri.parse('$_apiUrl?action=delete_wallet_transaction'),
        headers: {
          if (authService.sessionId != null) 'Cookie': 'PHPSESSID=${authService.sessionId}',
        },
        body: {'id': transaction.id.toString()},
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        if (mounted) {
          setState(() => _transactions.removeWhere((item) => item.id == transaction.id));
          _showSnackBar('سابقه تراکنش حذف شد', Colors.green);
        }
      } else {
        _showSnackBar(data['message'] ?? 'حذف تراکنش انجام نشد', Colors.red);
      }
    } catch (_) {
      _showSnackBar('خطا در ارتباط با سرور', Colors.red);
    }
  }

  Widget _buildTransactionItem(Transaction transaction, bool isDark) {
    final statusColor = transaction.status == 'approved'
        ? Colors.green
        : transaction.status == 'pending' ? Colors.orange : Colors.red;
    final typeText = transaction.type == 'charge'
        ? 'شارژ کیف پول'
        : transaction.type == 'purchase' ? 'خرید یا تمدید با کیف پول' : 'تراکنش کیف پول';
    final statusText = transaction.status == 'approved'
        ? 'تأیید شد'
        : transaction.status == 'pending' ? 'در انتظار تأیید' : 'رد شد';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(transaction.type == 'charge' ? Icons.add_circle : Icons.remove_circle,
                color: AppColors.primary, size: 17),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(typeText, style: TextStyle(fontFamily: 'Peyda', fontSize: 12,
                    fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.black87)),
                Text(_formatDate(transaction.date), style: TextStyle(fontFamily: 'Peyda',
                    fontSize: 10, color: isDark ? Colors.white60 : AppColors.textSecondary)),
                if (transaction.mobile.isNotEmpty)
                  Text('موبایل: ${transaction.mobile}', style: TextStyle(fontFamily: 'Peyda',
                      fontSize: 10, color: isDark ? Colors.white60 : AppColors.textSecondary)),
                if (transaction.trackingCode.isNotEmpty)
                  Text('کد پیگیری: ${transaction.trackingCode}', style: TextStyle(fontFamily: 'Peyda',
                      fontSize: 10, color: isDark ? Colors.white60 : AppColors.textSecondary)),
                Text(statusText, style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: statusColor)),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${_formatAmount(transaction.amount.abs())} تومان',
                  style: TextStyle(fontFamily: 'Peyda', fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: transaction.type == 'charge' ? Colors.green : Colors.red)),
              Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'اشتراک‌گذاری',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _shareTransaction(transaction),
                  icon: const Icon(Icons.share_outlined, size: 17, color: AppColors.primary),
                ),
                IconButton(
                  tooltip: 'حذف سابقه',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _deleteTransaction(transaction),
                  icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                ),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      Jalali j = Jalali.fromDateTime(date);
      return "${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return dateStr;
    }
  }
}

class Transaction {
  final int id;
  final int amount;
  final String mobile;
  final String trackingCode;
  final String date;
  final String type;
  final String status;

  Transaction({
    required this.id,
    required this.amount,
    required this.mobile,
    required this.trackingCode,
    required this.date,
    required this.type,
    required this.status,
  });
}).hasMatch(mobile)) {
      _showSnackBar('شماره موبایل باید به‌صورت ۰۹xxxxxxxxx باشد', Colors.red);
      return;
    }

    if (_receiptImage == null) {
      _showSnackBar('لطفاً تصویر رسید را آپلود کنید', Colors.red);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = authService.sessionId;
      var request = http.MultipartRequest('POST', Uri.parse('$_apiUrl?action=submit_wallet_charge'));
      
      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields['amount'] = amount.toString();

      var stream = _receiptImage!.openRead();
      var length = await _receiptImage!.length();
      var multipartFile = http.MultipartFile('receipt', stream, length, filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg');
      request.files.add(multipartFile);

      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      final data = jsonDecode(responseData);

      if (data['success'] == true) {
        setState(() {
          _isLoading = false;
          _amountController.clear();
          _mobileController.clear();
          _receiptImage = null;
        });
        _showSnackBar(data['message'] ?? 'درخواست شارژ برای بررسی ارسال شد', Colors.green);
        await _loadData();
      } else {
        _showSnackBar(data['message'] ?? 'خطا در ارسال رسید', Colors.red);
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      _showSnackBar('خطا در ارتباط با سرور', Colors.red);
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _toEnglishDigits(String value) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var n = 0; n < 10; n++) {
      value = value.replaceAll(fa[n], '$n').replaceAll(ar[n], '$n');
    }
    return value;
  }

  void _setQuickAmount(int amount) {
    _amountController.text = amount.toString();
    _amountController.selection = TextSelection.collapsed(offset: _amountController.text.length);
  }

  void _showWalletRules() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('قوانین و راهنمای کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 16, fontWeight: FontWeight.w800)),
            SizedBox(height: 14),
            Text('• حداقل مبلغ درخواست شارژ ۱۵۰٬۰۰۰ تومان است.\\n• پس از ثبت درخواست، رسید توسط پشتیبانی بررسی می‌شود.\\n• مبلغ پس از تأیید به موجودی کیف پول اضافه خواهد شد.\\n• سوابق تراکنش‌ها از بخش تاریخچه قابل مشاهده است.',
              style: TextStyle(fontFamily: 'Peyda', height: 2, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Peyda')),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _showSnackBar('$label کپی شد', Colors.blue);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'کیف پول من',
          style: TextStyle(
            color: theme.appBarTheme.foregroundColor,
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.appBarTheme.foregroundColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isFetching
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildBalanceCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildWalletActions(isDark, theme),
                    const SizedBox(height: 16),
                    _buildPaymentInfoCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildChargeForm(isDark, theme),
                    const SizedBox(height: 16),
                    
                    _buildTransactionHistory(isDark, theme),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildWalletActions(bool isDark, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _showWalletRules,
            icon: const Icon(Icons.info_outline_rounded, size: 18),
            label: const Text('قوانین کیف پول', style: TextStyle(fontFamily: 'Peyda', fontSize: 11)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('به‌روزرسانی سوابق', style: TextStyle(fontFamily: 'Peyda', fontSize: 11)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primary.withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'موجودی کیف پول',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'قابل استفاده',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 10,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _formatAmount(_balance),
                style: const TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'تومان',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentInfoCard(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.credit_card, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'اطلاعات واریز',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Icon(Icons.credit_card, size: 18, color: isDark ? Colors.white60 : AppColors.textSecondary),
              const SizedBox(width: 10),
              SizedBox(
                width: 80,
                child: Text(
                  'شماره کارت',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _cardNumber,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodyLarge?.color,
                    letterSpacing: 1,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.copy,
                  size: 16,
                  color: AppColors.primary,
                ),
                onPressed: () => _copyToClipboard(_cardNumber, 'شماره کارت'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? Colors.white12 : Colors.grey.shade100),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Icon(Icons.person, size: 18, color: isDark ? Colors.white60 : AppColors.textSecondary),
              const SizedBox(width: 10),
              SizedBox(
                width: 80,
                child: Text(
                  'صاحب حساب',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _ownerName,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChargeForm(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.add_circle_outline, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'شارژ کیف پول',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: TextStyle(
              fontFamily: 'Peyda',
              color: theme.textTheme.bodyLarge?.color,
            ),
            decoration: InputDecoration(
              labelText: 'مبلغ (تومان)',
              helperText: 'حداقل شارژ: ۱۵۰٬۰۰۰ تومان',
              labelStyle: TextStyle(
                fontFamily: 'Peyda',
                color: isDark ? Colors.white60 : AppColors.textSecondary,
              ),
              prefixIcon: Icon(Icons.attach_money, color: AppColors.primary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
              filled: true,
              fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [150000, 200000, 300000, 500000].map((amount) =>
              ActionChip(
                label: Text('${_formatAmount(amount)} تومان', style: const TextStyle(fontFamily: 'Peyda', fontSize: 10)),
                onPressed: _isLoading ? null : () => _setQuickAmount(amount),
                backgroundColor: AppColors.primary.withOpacity(isDark ? .2 : .08),
                side: BorderSide(color: AppColors.primary.withOpacity(.25)),
              ),
            ).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _mobileController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontFamily: 'Peyda', color: theme.textTheme.bodyLarge?.color),
            decoration: InputDecoration(
              labelText: 'شماره موبایل واریزکننده (اختیاری)',
              hintText: '09xxxxxxxxx',
              labelStyle: TextStyle(fontFamily: 'Peyda', color: isDark ? Colors.white60 : AppColors.textSecondary),
              prefixIcon: const Icon(Icons.phone_iphone_rounded, color: AppColors.primary),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 12),
          
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              width: double.infinity,
              height: 80,
              decoration: BoxDecoration(
                border: Border.all(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  width: 2,
                  style: BorderStyle.solid,
                ),
                borderRadius: BorderRadius.circular(10),
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
              ),
              child: _receiptImage != null
                  ? Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            _receiptImage!,
                            width: double.infinity,
                            height: 76,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _receiptImage = null;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 28,
                          color: isDark ? Colors.white60 : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'آپلود تصویر رسید',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            color: isDark ? Colors.white60 : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            height: 45,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _chargeWallet,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'شارژ کیف پول',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionHistory(bool isDark, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              Text(
                'تاریخچه تراکنش‌ها',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_transactions.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Icon(
                      Icons.history,
                      size: 40,
                      color: isDark ? Colors.white38 : Colors.grey[400],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'هیچ تراکنشی ثبت نشده است',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        color: isDark ? Colors.white60 : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _transactions.length > 5 ? 5 : _transactions.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: isDark ? Colors.white24 : Colors.grey.shade200,
              ),
              itemBuilder: (context, index) {
                final transaction = _transactions[index];
                return _buildTransactionItem(transaction, isDark);
              },
            ),
          if (_transactions.length > 5)
            Center(
              child: TextButton(
                onPressed: () {
                  _showAllTransactions(context, isDark, theme);
                },
                child: Text(
                  'مشاهده همه (${_transactions.length})',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAllTransactions(BuildContext context, bool isDark, ThemeData theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'تمام تراکنش‌ها',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: _transactions.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: isDark ? Colors.white24 : Colors.grey.shade200,
                ),
                itemBuilder: (context, index) {
                  final transaction = _transactions[index];
                  return _buildTransactionItem(transaction, isDark);
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'بستن',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionItem(Transaction transaction, bool isDark) {
    Color statusColor = transaction.status == 'approved' ? Colors.green : (transaction.status == 'pending' ? Colors.orange : Colors.red);
    IconData statusIcon = transaction.status == 'approved' ? Icons.check_circle : (transaction.status == 'pending' ? Icons.hourglass_top : Icons.cancel);
    String typeText = transaction.type == 'charge' ? 'شارژ کیف پول' : (transaction.type == 'purchase' ? 'خرید یا تمدید با کیف پول' : 'تراکنش کیف پول');
    String statusText = transaction.status == 'approved' ? 'تأیید شد' : (transaction.status == 'pending' ? 'در انتظار تأیید' : 'رد شد');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  transaction.type == 'charge' ? Icons.add_circle : Icons.remove_circle,
                  color: AppColors.primary,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    typeText,
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    _formatDate(transaction.date),
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 10,
                      color: isDark ? Colors.white60 : AppColors.textSecondary,
                    ),
                  ),
                  Text(statusText, style: TextStyle(fontFamily: 'Peyda', fontSize: 10, color: statusColor)),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Icon(
                statusIcon,
                color: statusColor,
                size: 14,
              ),
              const SizedBox(width: 6),
              Text(
                '${transaction.amount.toStringAsFixed(0)} تومان',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                color: transaction.type == 'charge' ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      Jalali j = Jalali.fromDateTime(date);
      return "${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return dateStr;
    }
  }
}

class Transaction {
  final int amount;
  final String date;
  final String type;
  final String status;

  Transaction({
    required this.amount,
    required this.date,
    required this.type,
    required this.status,
  });
}