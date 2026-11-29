// lib/screens/auth_screen.dart
import '../core/app_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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
  bool _isChecking = true;
  String _checkError = '';

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    await authService.loadCredentials();
    if (authService.isLoggedIn) {
      try {
        final success = await authService.loginWithPassword();
        if (success && mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(
            settings: const RouteSettings(name: '/home'),
            builder: (_) => HomeScreen(themeNotifier: themeNotifier),
          ));
          return;
        }
        if (mounted) _checkError = 'لطفاً دوباره وارد شوید';
      } catch (_) {
        if (mounted) _checkError = 'خطا در اتصال به اینترنت';
      }
    }
    if (mounted) setState(() => _isChecking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(child: Center(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 120, height: 120, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
            const SizedBox(height: 28),
            Text(_checkError.isNotEmpty ? _checkError : 'در حال بررسی حساب کاربری...',
              style: const TextStyle(color: Colors.white70, fontFamily: 'Peyda')),
          ],
        ))),
      );
    }
    return const AuthFormScreen();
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
