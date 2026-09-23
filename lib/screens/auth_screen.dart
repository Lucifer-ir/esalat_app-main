// lib/screens/auth_screen.dart
import '../core/app_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:lottie/lottie.dart';
import '../main.dart';
import 'terms_screen.dart';
import 'home_screen.dart';
import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isChecking = true; // کنترل نمایش لودینگ اولیه
  String _checkError = ''; // پیام خطای اینترنت یا سرور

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
    await authService.loadCredentials();
    
    if (authService.isLoggedIn) {
      try {
        bool success = await authService.loginWithPassword();
        if (success && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (_) => HomeScreen(themeNotifier: themeNotifier)),
          );
          return;
        } else {
          // اگر سشن منقضی شده بود و لاگین خودکار شکست خورد
          if (mounted) setState(() => _checkError = 'لطفاً دوباره وارد شوید');
        }
      } catch (e) {
        // اگر اینترنت قطع بود
        if (mounted) setState(() => _checkError = 'خطا در اتصال به اینترنت');
      }
    }

    // اگر به هر دلیلی لاگین نشد، لودینگ رو میبندیم تا اسلایدرها نشون داده بشن
    if (mounted) setState(() => _isChecking = false);
  }

  void _showAlert(String message, {bool isError = false}) {
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 50, left: 16, right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isError ? AppColors.danger : Colors.green,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 14, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry?.remove());
  }

  void _onNextPressed() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AuthFormScreen(), fullscreenDialog: true),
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
            child: _isChecking
                ? _buildLoadingScreen()
                : Column(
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
                                    colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                                    child: SizedBox(height: 180, width: 180, child: Lottie.asset(_lottieFiles[index], fit: BoxFit.contain)),
                                  ),
                                  const SizedBox(height: 50),
                                  Text(slide['title'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white, fontFamily: 'Peyda')),
                                  const SizedBox(height: 16),
                                  Text(slide['desc'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.white70, height: 1.5, fontFamily: 'Peyda')),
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
                                  onPressed: _currentPage == 0 ? null : () => _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.ease),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: _currentPage == 0 ? Colors.white24 : Colors.white, width: 2),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('قبل', style: TextStyle(color: Colors.white, fontFamily: 'Peyda')),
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
                                    backgroundColor: _currentPage == _slides.length - 1 ? Colors.white : AppColors.primary,
                                    foregroundColor: _currentPage == _slides.length - 1 ? AppColors.primary : Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white, width: 2)),
                                    elevation: 0,
                                  ),
                                  child: Text(_currentPage == _slides.length - 1 ? 'ورود / ثبت‌نام' : 'بعدی', style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.bold)),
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

  // ویجت لودینگ اولیه (تصویر + سه نقطه)
  Widget _buildLoadingScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          child: SizedBox(height: 200, width: 200, child: Lottie.asset('assets/animation/check.json', fit: BoxFit.contain)),
        ),
        const SizedBox(height: 40),
        _checkError.isNotEmpty
            ? Text(_checkError, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontFamily: 'Peyda', fontSize: 14))
            : const Text('در حال بررسی حساب کاربری...', style: TextStyle(color: Colors.white70, fontFamily: 'Peyda', fontSize: 14)),
        const SizedBox(height: 20),
        const SizedBox(
          width: 30,
          height: 30,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
        ),
      ],
    );
  }
}

// ==========================================
// کلاس فرم ورود / ثبت نام (جایگزین کلاس‌های قدیمی)
// ==========================================
class AuthFormScreen extends StatefulWidget {
  const AuthFormScreen({Key? key}) : super(key: key);

  @override
  State<AuthFormScreen> createState() => _AuthFormScreenState();
}

class _AuthFormScreenState extends State<AuthFormScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  bool _isLoading = false;
  bool _isLoginMode = true;

  @override
  void dispose() {
    _phoneController.dispose();
    _passController.dispose();
    super.dispose();
  }

  void _showAlert(String message, {bool isError = false}) {
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 50, left: 16, right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isError ? AppColors.danger : Colors.green,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontFamily: 'Peyda', fontSize: 14, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry?.remove());
  }

  void _submit() async {
    final phone = _phoneController.text.trim();
    final password = _passController.text.trim();

    if (phone.isEmpty || password.isEmpty) {
      _showAlert('لطفاً شماره و رمز عبور را وارد کنید', isError: true);
      return;
    }

    if (phone.length != 11 || !phone.startsWith('09')) {
      _showAlert('شماره موبایل نامعتبر است', isError: true);
      return;
    }

    if (password.length < 4) {
      _showAlert('رمز عبور باید حداقل ۴ رقم باشد', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // اگر در حالت ثبت نام هستیم، اول ثبت نام می‌کنیم
      if (!_isLoginMode) {
        final regResponse = await http.post(
          Uri.parse('https://esalatcar.ir/app_login.php?action=register'),
          body: {'username': phone, 'password': password},
        );

        if (regResponse.statusCode == 200) {
          final regData = jsonDecode(regResponse.body);
          if (regData['status'] != 'success') {
            _showAlert(regData['message'] ?? 'خطا در ثبت نام', isError: true);
            if (mounted) setState(() => _isLoading = false);
            return;
          }
        }
      }

      // حالا چه ثبت نام جدید باشد چه ورود، لاگین می‌کنیم
      final loginResponse = await http.post(
        Uri.parse('https://esalatcar.ir/app_login.php?action=auto_login'),
        body: {'phone': phone, 'password': password},
      );

      if (loginResponse.statusCode == 200) {
        final data = jsonDecode(loginResponse.body);
        
        if (data['status'] == 'success') {
          // استخراج سشن
          String? rawCookie = loginResponse.headers['set-cookie'];
          String? sessionId;
          if (rawCookie != null) {
            final parts = rawCookie.split(';');
            for (var part in parts) {
              if (part.trim().startsWith('PHPSESSID=')) {
                sessionId = part.trim().substring('PHPSESSID='.length);
                break;
              }
            }
          }

          // ذخیره در اپلیکیشن
          await authService.saveSession(
            sessionId: sessionId ?? '',
            userPhone: phone,
            userId: data['user_id']?.toString() ?? phone,
            userPassword: password, // رمز رو همیشه ذخیره می‌کنیم برای ریلودهای بعدی
          );

          if (mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (_) => HomeScreen(themeNotifier: themeNotifier)),
              (route) => false,
            );
          }
        } else {
          _showAlert(data['message'] ?? 'نام کاربری یا رمز اشتباه است', isError: true);
        }
      }
    } catch (e) {
      _showAlert('خطا در اتصال به اینترنت', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      icon: Icon(Icons.arrow_back, color: isDark ? Colors.white : AppColors.textPrimary),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _isLoginMode ? 'ورود به حساب' : 'ثبت‌نام',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, fontFamily: 'Peyda', color: isDark ? Colors.white : AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isLoginMode ? 'شماره موبایل و رمز عبور خود را وارد کنید' : 'برای استفاده از برنامه یک حساب بسازید',
                    style: TextStyle(color: isDark ? Colors.white70 : AppColors.textSecondary, fontFamily: 'Peyda'),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textAlign: TextAlign.left,
                    style: TextStyle(fontFamily: 'Peyda', letterSpacing: 2, fontSize: 16, color: isDark ? Colors.white : AppColors.textPrimary),
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      labelText: 'شماره موبایل',
                      labelStyle: TextStyle(color: isDark ? Colors.white70 : AppColors.textSecondary, fontFamily: 'Peyda'),
                      floatingLabelStyle: const TextStyle(color: AppColors.primary, fontFamily: 'Peyda'),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey,
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.grey.shade700 : Colors.transparent)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _passController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    style: TextStyle(fontFamily: 'Peyda', fontSize: 16, color: isDark ? Colors.white : AppColors.textPrimary),
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      labelText: 'رمز عبور (حداقل ۴ رقم)',
                      labelStyle: TextStyle(color: isDark ? Colors.white70 : AppColors.textSecondary, fontFamily: 'Peyda'),
                      floatingLabelStyle: const TextStyle(color: AppColors.primary, fontFamily: 'Peyda'),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey,
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.grey.shade700 : Colors.transparent)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0),
                      child: _isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(_isLoginMode ? 'ورود' : 'ثبت‌نام و ورود', style: const TextStyle(fontFamily: 'Peyda', color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: GestureDetector(
                      onTap: () => setState(() => _isLoginMode = !_isLoginMode),
                      child: Text(
                        _isLoginMode ? 'حساب کاربری ندارید؟ ثبت‌نام کنید' : 'قبلاً ثبت‌نام کرده‌اید؟ وارد شوید',
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontFamily: 'Peyda'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      Text('ورود شما به معنای پذیرش ', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : AppColors.textSecondary, fontFamily: 'Peyda')),
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsScreen(title: 'شرایط', content: 'متن شرایط...'))),
                        child: Text('شرایط اصالت خودرو', style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.bold, fontFamily: 'Peyda')),
                      ),
                      Text(' و ', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : AppColors.textSecondary, fontFamily: 'Peyda')),
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsScreen(title: 'حریم خصوصی', content: 'متن حریم خصوصی...'))),
                        child: Text('حریم خصوصی', style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.bold, fontFamily: 'Peyda')),
                      ),
                      Text(' است.', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : AppColors.textSecondary, fontFamily: 'Peyda')),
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
