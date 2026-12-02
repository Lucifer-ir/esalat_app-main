import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  String? _sessionId;
  String? _userPhone;
  String? _userPassword;
  String? _userId;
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
      _sessionId = prefs.getString('PHPSESSID'); // خوندن سشن
      _userPhone = prefs.getString('userPhone');
      _userPassword = prefs.getString('userPassword') ?? '';
      _userId = prefs.getString('userId');
      _isLoggedIn = (_userPhone != null && _userPhone!.isNotEmpty && _sessionId != null && _sessionId!.isNotEmpty);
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
  }) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _sessionId = sessionId;
      _userPhone = userPhone;
      _userPassword = userPassword;
      _userId = userId;
      _isLoggedIn = true;
      
      await prefs.setString('PHPSESSID', sessionId); // ذخیره سشن
      await prefs.setString('userPhone', userPhone);
      await prefs.setString('userPassword', userPassword);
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
      SharedPreferences prefs = await SharedPreferences.getInstance();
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
      _isLoggedIn = false;
    } catch (e) {
      print('Error clearing session: $e');
    }
  }

  // متد اصلی: هر بار با رمز عبور لاگین می‌کند و سشن تازه می‌گیرد و ذخیره می‌کند
  // Session OTP ذخیره‌شده را برای ورود خودکار استفاده می‌کند.
  Future<bool> loginWithPassword() async {
    if (_sessionId == null ||
        _sessionId!.isEmpty ||
        _userPhone == null ||
        _userPhone!.isEmpty) {
      return false;
    }

    try {
      final response = await http.get(
        Uri.parse('https://esalatcar.ir/api.php?action=getUserInfo'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': 'PHPSESSID=$_sessionId',
        },
      ).timeout(const Duration(seconds: 12));

      final clean = _cleanResponse(response);
      if (clean.statusCode == 200 && clean.body != '{}') {
        final decoded = jsonDecode(clean.body);
        if (decoded is Map &&
            decoded['success'] == true &&
            decoded['data'] != null) {
          _isLoggedIn = true;
          return true;
        }
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        await clearSession();
        return false;
      }

      // A reachable API that explicitly reports an unauthenticated user
      // means the PHP session expired on the server.
      if (clean.statusCode == 200 && clean.body != '{}') {
        final decoded = jsonDecode(clean.body);
        if (decoded is Map &&
            decoded['success'] == false &&
            (decoded['message']?.toString().contains('وارد') == true ||
             decoded['message']?.toString().contains('احراز') == true)) {
          await clearSession();
          return false;
        }
      }
    } catch (error) {
      // A temporary network error must not erase the locally saved OTP session.
      print('Session validation skipped: $error');
      _isLoggedIn = true;
      return true;
    }

    // Keep local credentials for other non-authentication API responses.
    _isLoggedIn = true;
    return true;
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
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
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
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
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