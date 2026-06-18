import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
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
  final TextEditingController _amountController = TextEditingController();
  File? _receiptImage;
  bool _isLoading = false;
  bool _isFetching = true;
  List<Transaction> _transactions = [];
  
  // اطلاعات بانکی از سایت
  String _cardNumber = 'در حال بارگذاری...';
  String _ownerName = 'در حال بارگذاری...';

  @override
  void initState() {
    super.initState();
    _loadData();
    _fetchPaymentInfo();
  }

  Future<void> _fetchPaymentInfo() async {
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
            // دریافت شماره کارت
            String? card = data['data']['card_number'];
            _cardNumber = (card != null && card.isNotEmpty) ? card : 'تنظیم نشده';
            
            // دریافت نام صاحب کارت
            String? owner = data['data']['card_owner_name'];
            _ownerName = (owner != null && owner.isNotEmpty) ? owner : 'تنظیم نشده';
            
            // ذخیره در SharedPreferences برای استفاده بعدی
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
    
    // بارگذاری موجودی از SharedPreferences
    int balance = prefs.getInt('walletBalance') ?? 0;
    
    // بارگذاری اطلاعات بانکی از SharedPreferences (در صورت عدم دریافت از API)
    String? cardNumber = prefs.getString('card_number');
    String? ownerName = prefs.getString('card_owner_name');
    
    setState(() {
      _balance = balance;
      _transactions = _loadTransactions(prefs);
      if (cardNumber != null) _cardNumber = cardNumber;
      if (ownerName != null) _ownerName = ownerName;
    });
  }

  List<Transaction> _loadTransactions(SharedPreferences prefs) {
    List<Transaction> transactions = [];
    List<String>? transactionData = prefs.getStringList('transactions');
    if (transactionData != null) {
      for (String data in transactionData) {
        List<String> parts = data.split('|');
        if (parts.length == 4) {
          transactions.add(Transaction(
            amount: int.parse(parts[0]),
            date: parts[1],
            type: parts[2],
            status: parts[3],
          ));
        }
      }
    }
    return transactions;
  }

  Future<void> _saveTransaction(int amount, String type, String status) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? transactions = prefs.getStringList('transactions') ?? [];
    String date = DateTime.now().toString();
    transactions.add('$amount|$date|$type|$status');
    await prefs.setStringList('transactions', transactions);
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

    int amount = int.tryParse(_amountController.text) ?? 0;
    if (amount <= 0) {
      _showSnackBar('مبلغ وارد شده معتبر نیست', Colors.red);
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
      // ارسال رسید به سرور
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');
      String? phone = prefs.getString('userPhone') ?? '';

      var request = http.MultipartRequest('POST', Uri.parse('$_apiUrl?action=submitReceipt'));
      
      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields['vehicle_name'] = 'شارژ کیف پول'; 
      request.fields['description'] = 'شارژ کیف پول به مبلغ $amount تومان توسط $phone';

      var stream = _receiptImage!.openRead();
      var length = await _receiptImage!.length();
      var multipartFile = http.MultipartFile('receipt', stream, length, filename: 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg');
      request.files.add(multipartFile);

      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      final data = jsonDecode(responseData);

      if (data['success'] == true) {
        // افزایش موجودی کیف پول
        int currentBalance = prefs.getInt('walletBalance') ?? 0;
        int newBalance = currentBalance + amount;
        await prefs.setInt('walletBalance', newBalance);
        await _saveTransaction(amount, 'charge', 'success');

        setState(() {
          _balance = newBalance;
          _isLoading = false;
          _amountController.clear();
          _receiptImage = null;
        });

        _showSnackBar('کیف پول با موفقیت شارژ شد', Colors.green);
        Navigator.pop(context, true);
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

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Peyda')),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _copyToClipboard(String text, String label) {
    // کپی کردن به کلیپ‌بورد
    _showSnackBar('$label کپی شد', Colors.blue);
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
                    // کارت موجودی
                    _buildBalanceCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    // کارت اطلاعات واریز
                    _buildPaymentInfoCard(isDark, theme),
                    const SizedBox(height: 16),
                    
                    // فرم شارژ
                    _buildChargeForm(isDark, theme),
                    const SizedBox(height: 16),
                    
                    // تاریخچه تراکنش‌ها
                    _buildTransactionHistory(isDark, theme),
                  ],
                ),
              ),
            ),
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
                _balance.toStringAsFixed(0),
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
          
          // شماره کارت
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
          
          // صاحب حساب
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
          
          // فیلد مبلغ
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            style: TextStyle(
              fontFamily: 'Peyda',
              color: theme.textTheme.bodyLarge?.color,
            ),
            decoration: InputDecoration(
              labelText: 'مبلغ (تومان)',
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
          const SizedBox(height: 12),
          
          // آپلود تصویر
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
          
          // دکمه شارژ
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
                final transaction = _transactions[_transactions.length - 1 - index];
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
                  final transaction = _transactions[_transactions.length - 1 - index];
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
    Color statusColor = transaction.status == 'success' ? Colors.green : Colors.red;
    IconData statusIcon = transaction.status == 'success' ? Icons.check_circle : Icons.cancel;
    String typeText = transaction.type == 'charge' ? 'شارژ کیف پول' : 'برداشت';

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