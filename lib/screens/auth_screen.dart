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
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  bool _isLoading = false;
  bool _codeSent = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _showAlert(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(fontFamily: 'Peyda')),
      backgroundColor: isError ? AppColors.danger : Colors.green,
    ));
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendCode() async {
    final phone = _phoneController.text.trim();
    if (phone.length != 11 || !phone.startsWith('09')) {
      _showAlert('شماره موبایل معتبر وارد کنید', isError: true);
      return;
    }
    if (_resendSeconds > 0 && _codeSent) return;
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse('https://esalatcar.ir/app_otp_melipayamak.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'action': 'send_otp', 'phone': phone}),
      ).timeout(const Duration(seconds: 25));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && (data['success'] == true || data['status'] == 'success')) {
        setState(() => _codeSent = true);
        _startResendTimer();
        _showAlert(data['message'] ?? 'کد تایید ارسال شد');
      } else {
        _showAlert(data['message'] ?? data['error'] ?? 'ارسال کد انجام نشد', isError: true);
      }
    } catch (_) {
      _showAlert('خطا در ارتباط با سرور ارسال پیامک', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyCode() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();
    if (code.length < 4) {
      _showAlert('کد تایید را وارد کنید', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse('https://esalatcar.ir/app_otp_melipayamak.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'action': 'verify_otp', 'phone': phone, 'code': code}),
      ).timeout(const Duration(seconds: 25));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && (data['success'] == true || data['status'] == 'success')) {
        String? sessionId;
        final cookie = response.headers['set-cookie'];
        if (cookie != null) {
          for (final part in cookie.split(';')) {
            final p = part.trim();
            if (p.startsWith('PHPSESSID=')) {
              sessionId = p.substring('PHPSESSID='.length);
              break;
            }
          }
        }
        sessionId ??= data['session_id']?.toString();
        if (sessionId == null || sessionId.isEmpty) {
          _showAlert('ورود تایید شد اما Session دریافت نشد. لطفاً دوباره تلاش کنید.', isError: true);
          return;
        }
        await authService.saveSession(
          sessionId: sessionId,
          userPhone: phone,
          userId: data['user_id']?.toString() ?? phone,
          userPassword: '',
        );
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (_) => HomeScreen(themeNotifier: themeNotifier)),
            (route) => false,
          );
        }
      } else {
        _showAlert(data['message'] ?? data['error'] ?? 'کد تایید اشتباه است یا منقضی شده', isError: true);
      }
    } catch (_) {
      _showAlert('خطا در تایید کد یا ارتباط با سرور', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.textPrimary;
    final secondary = isDark ? Colors.white70 : AppColors.textSecondary;
    final fill = isDark ? const Color(0xFF2D3748) : AppColors.mattedGrey;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F6FA),
      body: SafeArea(child: Center(child: SingleChildScrollView(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 38), margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: isDark ? const Color(0xFF1E1E1E) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.05), blurRadius: 20, offset: const Offset(0,10))]),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Align(alignment: AlignmentDirectional.centerStart, child: IconButton(icon: Icon(Icons.arrow_back, color: fg), onPressed: () => Navigator.pop(context))),
            const SizedBox(height: 8),
            Text('ورود با شماره موبایل', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, fontFamily: 'Peyda', color: fg)),
            const SizedBox(height: 8),
            Text(_codeSent ? 'کد ارسال‌شده به شماره خود را وارد کنید' : 'برای ورود یا ساخت حساب، شماره موبایل خود را وارد کنید', style: TextStyle(color: secondary, fontFamily: 'Peyda')),
            const SizedBox(height: 28),
            TextField(
              controller: _phoneController, enabled: !_codeSent, keyboardType: TextInputType.phone, textAlign: TextAlign.left,
              style: TextStyle(fontFamily: 'Peyda', letterSpacing: 1.5, fontSize: 16, color: fg),
              decoration: InputDecoration(labelText: 'شماره موبایل', labelStyle: TextStyle(color: secondary, fontFamily: 'Peyda'), filled: true, fillColor: fill, enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2))),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 18),
              TextField(
                controller: _codeController, keyboardType: TextInputType.number, textAlign: TextAlign.center, maxLength: 6,
                style: TextStyle(fontFamily: 'Peyda', letterSpacing: 6, fontSize: 20, color: fg),
                decoration: InputDecoration(counterText: '', labelText: 'کد تایید پیامکی', labelStyle: TextStyle(color: secondary, fontFamily: 'Peyda'), filled: true, fillColor: fill, enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2))),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: _isLoading ? null : (_codeSent ? _verifyCode : _sendCode),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0),
              child: _isLoading ? const SizedBox(width: 20,height:20,child:CircularProgressIndicator(color:Colors.white,strokeWidth:2)) : Text(_codeSent ? 'تایید و ورود' : 'ارسال کد ورود',style:const TextStyle(fontFamily:'Peyda',color:Colors.white,fontWeight:FontWeight.bold)),
            )),
            if (_codeSent) ...[
              const SizedBox(height: 14),
              Center(child: TextButton(onPressed: _resendSeconds == 0 && !_isLoading ? () { _codeController.clear(); _sendCode(); } : null, child: Text(_resendSeconds == 0 ? 'ارسال مجدد کد' : 'ارسال مجدد تا $_resendSeconds ثانیه',style:TextStyle(fontFamily:'Peyda',color:_resendSeconds==0?AppColors.primary:secondary)))),
            ],
            const SizedBox(height: 24),
            Wrap(alignment:WrapAlignment.center,children:[
              Text('ورود شما به معنای پذیرش ',style:TextStyle(fontSize:12,color:secondary,fontFamily:'Peyda')),
              GestureDetector(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const TermsScreen(title:'شرایط',content:'متن شرایط...'))),child:const Text('شرایط اصالت خودرو',style:TextStyle(fontSize:12,color:AppColors.primary,fontWeight:FontWeight.bold,fontFamily:'Peyda'))),
              Text(' و ',style:TextStyle(fontSize:12,color:secondary,fontFamily:'Peyda')),
              GestureDetector(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const TermsScreen(title:'حریم خصوصی',content:'متن حریم خصوصی...'))),child:const Text('حریم خصوصی',style:TextStyle(fontSize:12,color:AppColors.primary,fontWeight:FontWeight.bold,fontFamily:'Peyda'))),
              Text(' است.',style:TextStyle(fontSize:12,color:secondary,fontFamily:'Peyda')),
            ]),
          ]),
        ),
      )))),
    );
  }
}
