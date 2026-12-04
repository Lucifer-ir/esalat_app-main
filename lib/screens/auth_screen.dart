// lib/screens/auth_screen.dart
import '../core/app_theme.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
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
  bool _isLoading = false, _codeSent = false;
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
      behavior: SnackBarBehavior.floating,
    ));
  }

  bool _isSuccess(Map<String, dynamic> data) =>
      data['ok'] == true || data['success'] == true || data['status'] == 'success';

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 120);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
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
    if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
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
      final decoded = jsonDecode(response.body);
      final data = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      if (response.statusCode == 200 && _isSuccess(data)) {
        setState(() => _codeSent = true);
        _startResendTimer();
        _showAlert(data['message']?.toString() ?? 'کد تایید ارسال شد');
      } else {
        _showAlert(data['message']?.toString() ?? data['error']?.toString() ?? 'ارسال کد انجام نشد', isError: true);
      }
    } catch (_) {
      _showAlert('خطا در ارتباط با سرور ارسال پیامک', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _extractSession(Map<String, dynamic> data, Map<String, String> headers) {
    final cookieName = (data['session_cookie'] ?? 'PHPSESSID').toString();
    final setCookie = headers['set-cookie'];
    if (setCookie != null) {
      final match = RegExp('(?:^|[,;\\s])' + RegExp.escape(cookieName) + r'=([^;,\s]+)').firstMatch(setCookie);
      if (match != null) return match.group(1);
      final fallback = RegExp(r'(?:^|[,;\s])PHPSESSID=([^;,\s]+)').firstMatch(setCookie);
      if (fallback != null) return fallback.group(1);
    }
    return data['session_id']?.toString();
  }

  Future<void> _verifyCode() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showAlert('کد ۶ رقمی را وارد کنید', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse('https://esalatcar.ir/app_otp_melipayamak.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'action': 'verify_otp', 'phone': phone, 'code': code, 'device_id': 'esalat-android', 'device_name': 'اصالت خودرو Android'}),
      ).timeout(const Duration(seconds: 25));
      final decoded = jsonDecode(response.body);
      final data = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      if (response.statusCode == 200 && _isSuccess(data)) {
        final sessionId = _extractSession(data, response.headers);
        if (sessionId == null || sessionId.isEmpty) {
          _showAlert('ورود تایید شد اما شناسه سشن دریافت نشد.', isError: true);
          return;
        }
        final user = data['user'] is Map ? data['user'] as Map : <String, dynamic>{};
        await authService.saveSession(
          sessionId: sessionId,
          userPhone: phone,
          userId: (user['id'] ?? data['user_id'] ?? phone).toString(),
          userPassword: '',
          authToken: data['auth_token']?.toString(),
        );
        // Create a strong device/server password silently. The user signs in
        // with OTP; this credential is only for secure session restoration.
        final hasPassword = user['has_password'] == true;
        if (!hasPassword) {
          final random = Random.secure();
          const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%';
          final generatedPassword = List.generate(
            32,
            (_) => alphabet[random.nextInt(alphabet.length)],
          ).join();
          try {
            await authService.setPassword(generatedPassword);
          } catch (error) {
            // OTP token remains stored, so login still works. A later
            // authenticated session can retry setting a password silently.
            debugPrint('Automatic password setup deferred: $error');
          }
        }
        if (mounted) {
          Navigator.pushAndRemoveUntil(context, MaterialPageRoute(
            settings: const RouteSettings(name: '/home'),
            builder: (_) => HomeScreen(themeNotifier: themeNotifier),
          ), (route) => false);
        }
      } else {
        _showAlert(data['message']?.toString() ?? data['error']?.toString() ?? 'کد اشتباه است یا منقضی شده', isError: true);
      }
    } catch (_) {
      _showAlert('خطا در تایید کد یا ارتباط با سرور', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Future<bool> _promptPasswordSetup({required bool required}) async {
    final password = TextEditingController();
    final confirm = TextEditingController();
    bool saving = false;
    bool obscure = true;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: !required,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => PopScope(
          canPop: !required,
          child: AlertDialog(
            title: Text(required ? 'ساخت رمز عبور' : 'تغییر رمز عبور',
              style: const TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800)),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('برای ورودهای بعدی، یک رمز عبور امن بسازید. رمز فقط به‌صورت امن روی گوشی ذخیره می‌شود.',
                style: TextStyle(fontFamily: 'Peyda', height: 1.7)),
              const SizedBox(height: 16),
              TextField(controller: password, obscureText: obscure,
                decoration: InputDecoration(labelText: 'رمز عبور جدید', suffixIcon: IconButton(
                  onPressed: () => setDialogState(() => obscure = !obscure),
                  icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined)))),
              const SizedBox(height: 10),
              TextField(controller: confirm, obscureText: obscure,
                decoration: const InputDecoration(labelText: 'تکرار رمز عبور')),
            ]),
            actions: [
              if (!required) TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext, true),
                child: const Text('فعلاً نه', style: TextStyle(fontFamily: 'Peyda'))),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (password.text.length < 8) {
                    _showAlert('رمز عبور باید حداقل ۸ کاراکتر باشد', isError: true);
                    return;
                  }
                  if (password.text != confirm.text) {
                    _showAlert('تکرار رمز عبور مطابقت ندارد', isError: true);
                    return;
                  }
                  setDialogState(() => saving = true);
                  try {
                    await authService.setPassword(password.text);
                    if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    _showAlert('رمز عبور با موفقیت ذخیره شد');
                  } catch (_) {
                    setDialogState(() => saving = false);
                    _showAlert('ذخیره رمز عبور انجام نشد؛ دوباره تلاش کنید', isError: true);
                  }
                },
                child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('ذخیره رمز عبور', style: TextStyle(fontFamily: 'Peyda')),
              ),
            ],
          ),
        ),
      ),
    );
    password.dispose();
    confirm.dispose();
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : const Color(0xFF172033);
    final secondary = dark ? Colors.white70 : const Color(0xFF64748B);
    final card = dark ? const Color(0xFF1B2432) : Colors.white;
    final fill = dark ? const Color(0xFF263246) : const Color(0xFFF1F5F9);
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF101722) : const Color(0xFFF3F6FB),
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 22),
            padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
            decoration: BoxDecoration(
              color: card, borderRadius: BorderRadius.circular(26),
              border: Border.all(color: dark ? Colors.white10 : const Color(0xFFE5EAF2)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(dark ? .18 : .06), blurRadius: 30, offset: const Offset(0, 12))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Align(alignment: AlignmentDirectional.centerStart,
                child: IconButton(onPressed: () { if (Navigator.canPop(context)) Navigator.pop(context); },
                  icon: Icon(Icons.arrow_back_rounded, color: fg))),
              Container(width: 76, height: 76, alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primary.withOpacity(.12), borderRadius: BorderRadius.circular(22)),
                child: const Icon(Icons.verified_user_rounded, color: AppColors.primary, size: 38)),
              const SizedBox(height: 22),
              Text(_codeSent ? 'تایید شماره موبایل' : 'ورود به اصالت خودرو',
                textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda',fontSize: 24,fontWeight: FontWeight.w800,color: fg)),
              const SizedBox(height: 10),
              Text(_codeSent ? 'کد ۶ رقمی ارسال‌شده به شماره موبایل را وارد کنید.' : 'برای ورود، شماره موبایل خود را وارد کنید تا کد تایید برایتان ارسال شود.',
                textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Peyda',fontSize: 14,height: 1.8,color: secondary)),
              const SizedBox(height: 28),
              Text('شماره موبایل', style: TextStyle(fontFamily: 'Peyda',fontWeight: FontWeight.w700,color: fg)),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneController, enabled: !_codeSent, keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr, textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Peyda',fontSize: 18,letterSpacing: 1.2,color: fg),
                decoration: InputDecoration(hintText: '0912xxxxxxx', hintStyle: TextStyle(color: secondary),
                  filled: true,fillColor: fill, contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),borderSide: const BorderSide(color: AppColors.primary,width: 1.5))),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 20),
                Text('کد تایید', style: TextStyle(fontFamily: 'Peyda',fontWeight: FontWeight.w700,color: fg)),
                const SizedBox(height: 8),
                TextField(controller: _codeController, keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,textAlign: TextAlign.center,maxLength: 6,
                  style: TextStyle(fontFamily: 'Peyda',fontSize: 24,letterSpacing: 8,color: fg),
                  decoration: InputDecoration(counterText:'',hintText:'••••••',hintStyle: TextStyle(color: secondary),
                    filled:true,fillColor:fill,contentPadding:const EdgeInsets.symmetric(vertical:16),
                    border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),
                    focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:AppColors.primary,width:1.5))),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(height: 54, child: ElevatedButton(
                onPressed: _isLoading ? null : (_codeSent ? _verifyCode : _sendCode),
                style: ElevatedButton.styleFrom(backgroundColor:AppColors.primary,foregroundColor:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
                child:_isLoading ? const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white))
                  :Text(_codeSent?'تایید و ورود':'ارسال کد ورود',style:const TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.bold,fontSize:16)),
              )),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                TextButton(onPressed:_resendSeconds==0&&!_isLoading?(){_codeController.clear();_sendCode();}:null,
                  child:Text(_resendSeconds==0?'ارسال مجدد کد':'ارسال مجدد تا $_resendSeconds ثانیه',style:TextStyle(fontFamily:'Peyda',color:_resendSeconds==0?AppColors.primary:secondary))),
                TextButton(onPressed:(){setState(()=>_codeSent=false);_codeController.clear();_resendTimer?.cancel();setState(()=>_resendSeconds=0);},
                  child:Text('تغییر شماره موبایل',style:TextStyle(fontFamily:'Peyda',color:secondary))),
              ],
              const SizedBox(height: 22),
              Wrap(alignment:WrapAlignment.center,children:[
                Text('با ورود، با شرایط استفاده و حریم خصوصی موافقت می‌کنید.',style:TextStyle(fontSize:12,color:secondary,fontFamily:'Peyda')),
              ]),
            ]),
          ),
        ),
      ))),
    );
  }
}
