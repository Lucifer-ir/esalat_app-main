// lib/screens/auth_screen.dart
import '../core/app_theme.dart'; // فقط از این فایل استفاده کنید
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:lottie/lottie.dart';
import '../main.dart';
import 'terms_screen.dart';
import 'home_screen.dart'; // این خط را اضافه کنید

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<String> _lottieFiles = [
    'assets/animation/check.json',
    'assets/animation/Car.json',
    'assets/animation/Document.json',
  ];

  final List<Map<String, dynamic>> _slides = [
    {
      'title': 'تعیین اصالت خودرو',
      'desc': 'اولین سامانه و اپلیکیشن تخصصی اصالت خودرو در کشور'
    },
    {
      'title': 'ارزیابی خسارت',
      'desc': 'دسترسی ساده و سریع به فرم‌های تخصصی کارشناسی تصادفات، تعیین اصالت و ارزیابی خسارت'
    },
    {
      'title': 'کارشناسی تصادفات',
      'desc': 'اطلاعات و مشخصات فنی بیش از ۴۹۰ نوع خودروی داخلی و خارجی'
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _checkLoginStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    if (isLoggedIn && mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeScreen(themeNotifier: themeNotifier),
        ),
      );
    }
  }

  void _showAlert(String message, {bool isError = false}) {
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 50,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isError ? AppColors.danger : Colors.green,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Peyda',
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry?.remove());
  }

  void _onNextPressed() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const PhoneScreen(),
          fullscreenDialog: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (index) => setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return Padding(
                        padding: const EdgeInsets.all(40.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ColorFiltered(
                              colorFilter: const ColorFilter.mode(
                                Colors.white,
                                BlendMode.srcIn,
                              ),
                              child: SizedBox(
                                height: 180,
                                width: 180,
                                child: Lottie.asset(
                                  _lottieFiles[index],
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            const SizedBox(height: 50),
                            Text(
                              slide['title'],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                fontFamily: 'Peyda',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              slide['desc'],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white70,
                                height: 1.5,
                                fontFamily: 'Peyda',
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (index) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 24 : 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _currentPage == index ? Colors.white : Colors.white54,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      );
                    }),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton(
                            onPressed: _currentPage == 0
                                ? null
                                : () => _pageController.previousPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.ease,
                                  ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: _currentPage == 0 ? Colors.white24 : Colors.white,
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'قبل',
                              style: TextStyle(
                                color: Colors.white,
                                fontFamily: 'Peyda',
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _onNextPressed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _currentPage == _slides.length - 1
                                  ? Colors.white
                                  : AppColors.primary,
                              foregroundColor: _currentPage == _slides.length - 1
                                  ? AppColors.primary
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              _currentPage == _slides.length - 1
                                  ? 'ورود / ثبت‌نام'
                                  : 'بعدی',
                              style: const TextStyle(
                                fontFamily: 'Peyda',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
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

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({Key? key}) : super(key: key);

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoadingBtn = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _showAlert(String message, {bool isError = false}) {
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 50,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isError ? AppColors.danger : Colors.green,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Peyda',
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry?.remove());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F6FA),
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 48.0),
              margin: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      icon: Icon(
                        Icons.arrow_back,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'ورود / ثبت‌نام',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Peyda',
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'لطفا شماره موبایل خود را وارد کنید',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : AppColors.textSecondary,
                      fontFamily: 'Peyda',
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      letterSpacing: 2,
                      fontSize: 16,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      labelText: 'شماره موبایل',
                      labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : AppColors.textSecondary,
                        fontFamily: 'Peyda',
                      ),
                      floatingLabelStyle: const TextStyle(
                        color: AppColors.primary,
                        fontFamily: 'Peyda',
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? Colors.grey.shade700 : Colors.transparent,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColors.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isLoadingBtn
                              ? null
                              : () async {
                                  if (_phoneController.text.length != 11) {
                                    _showAlert(
                                      'شماره موبایل نامعتبر است',
                                      isError: true,
                                    );
                                    return;
                                  }

                                  setState(() => _isLoadingBtn = true);
                                  await Future.delayed(
                                    const Duration(milliseconds: 500),
                                  );
                                  setState(() => _isLoadingBtn = false);

                                  if (mounted) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => OtpScreen(
                                          phone: _phoneController.text,
                                        ),
                                        fullscreenDialog: true,
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            elevation: 0,
                          ),
                          child: _isLoadingBtn
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'ارسال کد تایید',
                                  style: TextStyle(
                                    fontFamily: 'Peyda',
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          Text(
                            'ورود شما به معنای پذیرش ',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white60 : AppColors.textSecondary,
                              fontFamily: 'Peyda',
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const TermsScreen(
                                  title: 'شرایط',
                                  content: 'متن شرایط...',
                                ),
                              ),
                            ),
                            child: Text(
                              'شرایط اصالت خودرو',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Peyda',
                              ),
                            ),
                          ),
                          Text(
                            ' و ',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white60 : AppColors.textSecondary,
                              fontFamily: 'Peyda',
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const TermsScreen(
                                  title: 'حریم خصوصی',
                                  content: 'متن حریم خصوصی...',
                                ),
                              ),
                            ),
                            child: Text(
                              'حریم خصوصی',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Peyda',
                              ),
                            ),
                          ),
                          Text(
                            ' است.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white60 : AppColors.textSecondary,
                              fontFamily: 'Peyda',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OtpScreen extends StatefulWidget {
  final String phone;
  const OtpScreen({Key? key, required this.phone}) : super(key: key);

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<TextEditingController> _otpControllers =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(4, (_) => FocusNode());

  Timer? _timer;
  final ValueNotifier<int> _timerNotifier = ValueNotifier<int>(120);
  final ValueNotifier<bool> _timerActiveNotifier = ValueNotifier<bool>(true);
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var c in _otpControllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    _timerNotifier.dispose();
    _timerActiveNotifier.dispose();
    super.dispose();
  }

  void _showAlert(String message, {bool isError = false}) {
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 50,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isError ? AppColors.danger : Colors.green,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Peyda',
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry?.remove());
  }

  void _startTimer() {
    _timer?.cancel();
    _timerNotifier.value = 120;
    _timerActiveNotifier.value = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timerNotifier.value == 0) {
        timer.cancel();
        _timerActiveNotifier.value = false;
      } else {
        _timerNotifier.value--;
      }
    });
  }

  void _resendCode() {
    _startTimer();
    _showAlert('کد مجدداً ارسال شد (کد ثابت: 1234)');
  }

  String _getOtpCode() => _otpControllers.map((c) => c.text).join();

  void _clearOtp() {
    for (var c in _otpControllers) {
      c.clear();
    }
    _focusNodes[0].requestFocus();
  }

  void _verifyOtp() async {
    if (_isVerifying) return;

    String code = _getOtpCode();

    if (code.length != 4) {
      _showAlert('لطفا کد تایید را کامل وارد کنید', isError: true);
      return;
    }

    if (code != '1234') {
      _showAlert('کد تایید اشتباه است', isError: true);
      _clearOtp();
      return;
    }

    setState(() => _isVerifying = true);

    try {
      final response = await http.post(
        Uri.parse('https://esalatcar.ir/app_login.php'),
        body: {
          'username': widget.phone,
          'password': '1234',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String? rawCookie = response.headers['set-cookie'];
        String? sessionId;

        if (rawCookie != null && rawCookie.contains('PHPSESSID=')) {
          sessionId = rawCookie.split('PHPSESSID=')[1].split(';')[0];
        }

        SharedPreferences prefs = await SharedPreferences.getInstance();
        if (sessionId != null) await prefs.setString('PHPSESSID', sessionId);

        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('userPhone', widget.phone);

        bool hasSub = data['success'] == true;
        await prefs.setBool('hasActiveSubscription', hasSub);

        DateTime expireDate = DateTime.now().add(const Duration(days: 90));
        await prefs.setString('subExpire', expireDate.toIso8601String());

        if (mounted) {
          _timer?.cancel();
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (_) => HomeScreen(themeNotifier: themeNotifier),
            ),
            (route) => false,
          );
        }
      } else {
        _showAlert('خطا در ارتباط با سرور', isError: true);
      }
    } catch (e) {
      _showAlert('خطا در اتصال به اینترنت', isError: true);
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F6FA),
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 48.0),
              margin: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      icon: Icon(
                        Icons.arrow_back,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                      onPressed: () {
                        _timer?.cancel();
                        Navigator.pop(context);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'کد تایید',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Peyda',
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: _timerActiveNotifier,
                        builder: (context, isActive, child) {
                          if (isActive) {
                            return ValueListenableBuilder<int>(
                              valueListenable: _timerNotifier,
                              builder: (context, timeValue, child) {
                                String formattedTime =
                                    "${(timeValue ~/ 60).toString().padLeft(2, '0')}:${(timeValue % 60).toString().padLeft(2, '0')}";
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    formattedTime,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white70 : AppColors.textSecondary,
                                      fontFamily: 'Peyda',
                                    ),
                                  ),
                                );
                              },
                            );
                          } else {
                            return GestureDetector(
                              onTap: _resendCode,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'ارسال مجدد',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                    fontFamily: 'Peyda',
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'لطفا کد ارسال شده به شماره ${widget.phone} را وارد کنید',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : AppColors.textSecondary,
                      fontFamily: 'Peyda',
                    ),
                  ),
                  const SizedBox(height: 36),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(4, (index) {
                        return SizedBox(
                          width: 60,
                          child: TextField(
                            controller: _otpControllers[index],
                            focusNode: _focusNodes[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Peyda',
                              color: isDark ? Colors.white : AppColors.textPrimary,
                            ),
                            cursorColor: AppColors.primary,
                            decoration: InputDecoration(
                              counterText: "",
                              filled: true,
                              fillColor: isDark
                                  ? const Color(0xFF2D3748).withOpacity(0.5)
                                  : AppColors.mattedGrey.withOpacity(0.5),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: isDark ? Colors.grey.shade700 : Colors.grey,
                                  width: 1,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AppColors.primary,
                                  width: 2,
                                ),
                              ),
                            ),
                            onChanged: (value) {
                              if (value.isNotEmpty && index < 3) {
                                _focusNodes[index + 1].requestFocus();
                              } else if (value.isEmpty && index > 0) {
                                _focusNodes[index - 1].requestFocus();
                              }
                              if (_getOtpCode().length == 4) {
                                FocusScope.of(context).unfocus();
                                _verifyOtp();
                              }
                            },
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        _timer?.cancel();
                        Navigator.pop(context);
                      },
                      child: Text(
                        'ویرایش شماره موبایل',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Peyda',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isVerifying ? null : _verifyOtp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        elevation: 0,
                      ),
                      child: _isVerifying
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'ورود به اپلیکیشن',
                              style: TextStyle(
                                fontFamily: 'Peyda',
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}