import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  String? _sessionId;
  String? _userPhone;
  String? _userPassword;
  String? _userId;
  String? _authToken;
  static const _secure = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static const _otpUrl = 'https://esalatcar.ir/app_otp_melipayamak.php';
  bool _isLoggedIn = false;

  // Getter ها
  String? get sessionId => _sessionId;
  String? get userPhone => _userPhone;
  String? get userId => _userId;
  bool get isLoggedIn => _isLoggedIn;

  // شماره، رمز و سشن رو از حافظه می‌خونه
  Future<void> loadCredentials() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _sessionId = await _secure.read(key: 'PHPSESSID') ?? prefs.getString('PHPSESSID');
      _userPhone = await _secure.read(key: 'userPhone') ?? prefs.getString('userPhone');
      _userPassword = await _secure.read(key: 'userPassword') ?? prefs.getString('userPassword') ?? '';
      _userId = await _secure.read(key: 'userId') ?? prefs.getString('userId');
      _authToken = await _secure.read(key: 'authToken');
      if ((_sessionId ?? '').isNotEmpty) await _secure.write(key: 'PHPSESSID', value: _sessionId);
      if ((_userPhone ?? '').isNotEmpty) await _secure.write(key: 'userPhone', value: _userPhone);
      if ((_userPassword ?? '').isNotEmpty) await _secure.write(key: 'userPassword', value: _userPassword);
      if ((_userId ?? '').isNotEmpty) await _secure.write(key: 'userId', value: _userId);
      _isLoggedIn = (_userPhone ?? '').isNotEmpty &&
          ((_authToken ?? '').isNotEmpty || (_sessionId ?? '').isNotEmpty || (_userPassword ?? '').isNotEmpty);
    } catch (e) {
      print('Error loading credentials: $e');
      _isLoggedIn = false;
    }
  }

  // ذخیره شماره، رمز و سشن
  Future<void> saveSession({
    required String sessionId,
    required String userPhone,
    required String userId,
    String userPassword = '',
    String? authToken,
  }) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _sessionId = sessionId;
      _userPhone = userPhone;
      if (userPassword.isNotEmpty) _userPassword = userPassword;
      _userId = userId;
      if (userPassword.isNotEmpty) _userPassword = userPassword;
      if ((authToken ?? '').isNotEmpty) _authToken = authToken;
      _isLoggedIn = true;
      
      await _secure.write(key: 'PHPSESSID', value: sessionId);
      await _secure.write(key: 'userPhone', value: userPhone);
      await _secure.write(key: 'userId', value: userId);
      if ((_userPassword ?? '').isNotEmpty) await _secure.write(key: 'userPassword', value: _userPassword);
      if ((_authToken ?? '').isNotEmpty) await _secure.write(key: 'authToken', value: _authToken);
      // Keep PHPSESSID in SharedPreferences for older screens that read it directly.
      await prefs.setString('PHPSESSID', sessionId);
      await prefs.setString('userPhone', userPhone);
      await prefs.setString('userId', userId);
      await prefs.setBool('isLoggedIn', true);
      await prefs.setInt('authSessionSavedAt', DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      print('Error saving credentials: $e');
    }
  }

  // پاک کردن اطلاعات (خروج)
  Future<void> clearSession() async {
    try {
      if ((_authToken ?? '').isNotEmpty) {
        try {
          await http.post(
            Uri.parse(_otpUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_authToken',
            },
            body: jsonEncode({'action': 'logout'}),
          ).timeout(const Duration(seconds: 5));
        } catch (_) {
          // Local logout must still complete if the network is unavailable.
        }
      }
      SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final key in ['PHPSESSID','userPhone','userPassword','userId','authToken']) { await _secure.delete(key: key); }
      await prefs.remove('PHPSESSID'); // پاک کردن سشن
      await prefs.remove('authSessionSavedAt');
      await prefs.remove('userPhone');
      await prefs.remove('userPassword');
      await prefs.remove('userId');
      await prefs.remove('isLoggedIn');
      await prefs.remove('remainingDays');
      await prefs.remove('hasActiveSubscription');
      await prefs.remove('appPurchased');
      await prefs.remove('isNewUser');
      
      _sessionId = null;
      _userPhone = null;
      _userPassword = null;
      _userId = null;
      _authToken = null;
      _isLoggedIn = false;
    } catch (e) {
      print('Error clearing session: $e');
    }
  }

  // متد اصلی: هر بار با رمز عبور لاگین می‌کند و سشن تازه می‌گیرد و ذخیره می‌کند
  // Session OTP ذخیره‌شده را برای ورود خودکار استفاده می‌کند.
  Future<bool> loginWithPassword() async {
    if ((_userPhone ?? '').isEmpty) return false;

    // Legacy app sessions can still be used during migration.
    if ((_authToken ?? '').isEmpty && (_userPassword ?? '').isEmpty &&
        (_sessionId ?? '').isNotEmpty) {
      final legacy = await http.get(
        Uri.parse('https://esalatcar.ir/api.php?action=getUserInfo'),
        headers: {'Cookie': 'PHPSESSID=$_sessionId'},
      ).timeout(const Duration(seconds: 12));
      final raw = legacy.body.trimLeft();
      final dynamic decoded = raw.startsWith('<') ? <String, dynamic>{} : jsonDecode(legacy.body);
      if (legacy.statusCode == 200 && decoded is Map && decoded['success'] == true) {
        _isLoggedIn = true;
        return true;
      }
    }

    Future<bool> attempt(String action, {String? token}) async {
      final response = await http.post(
        Uri.parse(_otpUrl),
        headers: {
          'Content-Type': 'application/json',
          if ((token ?? '').isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'action': action,
          'phone': _userPhone,
          if (action == 'login_password') 'password': _userPassword,
        }),
      ).timeout(const Duration(seconds: 15));
      final raw = response.body.trimLeft();
      final dynamic decoded = raw.startsWith('<') ? <String, dynamic>{} : jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map && decoded['ok'] == true) {
        final data = decoded as Map<String, dynamic>;
        final user = data['user'] is Map ? data['user'] as Map : <String, dynamic>{};
        await saveSession(
          sessionId: (data['session_id'] ?? _sessionId ?? '').toString(),
          userPhone: _userPhone!,
          userId: (user['id'] ?? _userId ?? _userPhone).toString(),
          authToken: data['auth_token']?.toString(),
        );
        _isLoggedIn = true;
        return true;
      }
      return false;
    }

    try {
      if ((_authToken ?? '').isNotEmpty &&
          await attempt('restore_session', token: _authToken)) return true;
      if ((_userPassword ?? '').isNotEmpty &&
          await attempt('login_password')) return true;
      await clearSession();
      return false;
    } catch (error) {
      // Network failures never erase locally encrypted credentials.
      _isLoggedIn = true;
      rethrow;
    }
  }

  Future<bool> setPassword(String password) async {
    final response = await http.post(
      Uri.parse(_otpUrl),
      headers: {'Content-Type': 'application/json', if ((_authToken ?? '').isNotEmpty) 'Authorization': 'Bearer $_authToken'},
      body: jsonEncode({'action': 'set_password', 'password': password}),
    ).timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data is Map && data['ok'] == true) {
      _userPassword = password;
      await _secure.write(key: 'userPassword', value: password);
      return true;
    }
    throw Exception(data is Map ? (data['message'] ?? 'ذخیره رمز انجام نشد') : 'ذخیره رمز انجام نشد');
  }

  // ==========================================
  // متد کمکی برای جلوگیری از کرش با خطاهای HTML سرور
  // ==========================================
  http.Response _cleanResponse(http.Response response) {
    if (response.body.trimLeft().startsWith('<')) {
      return http.Response('{}', response.statusCode, headers: response.headers);
    }
    return response;
  }

  // ارسال درخواست GET با احراز هویت
  Future<http.Response> authenticatedGet(String url) async {
    if (_sessionId == null || _sessionId!.isEmpty) {
      await loginWithPassword();
    }
    var response = await http.get(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
        if (_authToken != null && _authToken!.isNotEmpty) 'Authorization': 'Bearer $_authToken',
      },
    );
    return _cleanResponse(response);
  }

  // ارسال درخواست POST با احراز هویت
  Future<http.Response> authenticatedPost(String url, {Map<String, String>? body}) async {
    if (_sessionId == null || _sessionId!.isEmpty) {
      await loginWithPassword();
    }
    var response = await http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        if (_sessionId != null && _sessionId!.isNotEmpty) 'Cookie': 'PHPSESSID=$_sessionId',
        if (_authToken != null && _authToken!.isNotEmpty) 'Authorization': 'Bearer $_authToken',
      },
      body: body,
    );
    return _cleanResponse(response);
  }

  // ارسال درخواست POST با JSON
  Future<http.Response> authenticatedPostJson(String url, {Map<String, dynamic>? body}) async {
    if (_sessionId == null || _sessionId!.isEmpty) {
      await loginWithPassword();
    }
    var response = await http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        if (_sessionId != null && _sessionId!.isNotEmpty) 'Cookie': 'PHPSESSID=$_sessionId',
        if (_authToken != null && _authToken!.isNotEmpty) 'Authorization': 'Bearer $_authToken',
      },
      body: jsonEncode(body),
    );
    return _cleanResponse(response);
  }

  // بررسی وضعیت اشتراک
  Future<Map<String, dynamic>> checkSubscription() async {
    if (!_isLoggedIn) {
      return {"hasSubscription": false, "daysLeft": 0};
    }

    try {
      final response = await authenticatedPost(
        'https://esalatcar.ir/api.php?action=getUserInfo',
      );

      if (response.statusCode == 200 && response.body != '{}') {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          int days = data['data']['remaining_days'] ?? 0;
          SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setInt('remainingDays', days);
          return {"hasSubscription": days > 0, "daysLeft": days};
        }
      }
    } catch (e) {
      print('Error checking subscription: $e');
    }

    SharedPreferences prefs = await SharedPreferences.getInstance();
    int days = prefs.getInt('remainingDays') ?? 0;
    return {"hasSubscription": days > 0, "daysLeft": days};
  }

  Future<Map<String, dynamic>> getUserInfo() async {
    if (!_isLoggedIn) {
      return {"success": false, "message": "لطفاً ابتدا وارد شوید"};
    }

    try {
      final response = await authenticatedPost(
        'https://esalatcar.ir/api.php?action=getUserInfo',
      );
      if (response.statusCode == 200 && response.body != '{}') {
        return jsonDecode(response.body);
      }
    } catch (e) {
      print('Error getting user info: $e');
    }
    return {"success": false, "message": "خطا در دریافت اطلاعات کاربر"};
  }
}

final authService = AuthService();