import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  String? _sessionId;
  String? _userPhone;
  String? _userId;
  bool _isLoggedIn = false;

  // Getter ها
  String? get sessionId => _sessionId;
  String? get userPhone => _userPhone;
  String? get userId => _userId;
  bool get isLoggedIn => _isLoggedIn;

  // بارگذاری اطلاعات از SharedPreferences
  Future<void> loadSession() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _sessionId = prefs.getString('PHPSESSID');
      _userPhone = prefs.getString('userPhone');
      _userId = prefs.getString('userId');
      _isLoggedIn = _sessionId != null && _sessionId!.isNotEmpty;
    } catch (e) {
      print('Error loading session: $e');
      _isLoggedIn = false;
    }
  }

  // ذخیره Session
  Future<void> saveSession({
    required String sessionId,
    required String userPhone,
    required String userId,
  }) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _sessionId = sessionId;
      _userPhone = userPhone;
      _userId = userId;
      _isLoggedIn = true;
      
      await prefs.setString('PHPSESSID', sessionId);
      await prefs.setString('userPhone', userPhone);
      await prefs.setString('userId', userId);
      await prefs.setBool('isLoggedIn', true);
      // ذخیره زمان ایجاد Session
      await prefs.setInt('sessionCreatedAt', DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      print('Error saving session: $e');
    }
  }

  // پاک کردن Session (خروج)
  Future<void> clearSession() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('PHPSESSID');
      await prefs.remove('userPhone');
      await prefs.remove('userId');
      await prefs.remove('isLoggedIn');
      await prefs.remove('remainingDays');
      await prefs.remove('hasActiveSubscription');
      await prefs.remove('appPurchased');
      await prefs.remove('isNewUser');
      await prefs.remove('sessionCreatedAt');
      
      _sessionId = null;
      _userPhone = null;
      _userId = null;
      _isLoggedIn = false;
    } catch (e) {
      print('Error clearing session: $e');
    }
  }

  // بررسی انقضای Session (بیش از 24 ساعت)
  Future<bool> isSessionExpired() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? createdAt = prefs.getInt('sessionCreatedAt');
    
    if (createdAt == null) return true;
    
    // محاسبه مدت زمان گذشته (به ساعت)
    int hoursPassed = (DateTime.now().millisecondsSinceEpoch - createdAt) ~/ (1000 * 60 * 60);
    
    // اگر بیش از 24 ساعت گذشته، Session منقضی شده
    if (hoursPassed >= 24) {
      await clearSession();
      return true;
    }
    
    return false;
  }

  // ارسال درخواست GET با احراز هویت
  Future<http.Response> authenticatedGet(String url) async {
    await loadSession();
    return http.get(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
      },
    );
  }

  // ارسال درخواست POST با احراز هویت
  Future<http.Response> authenticatedPost(String url, {Map<String, String>? body}) async {
    await loadSession();
    return http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
      },
      body: body,
    );
  }

  // ارسال درخواست POST با JSON
  Future<http.Response> authenticatedPostJson(String url, {Map<String, dynamic>? body}) async {
    await loadSession();
    return http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        if (_sessionId != null && _sessionId!.isNotEmpty) 
          'Cookie': 'PHPSESSID=$_sessionId',
      },
      body: jsonEncode(body),
    );
  }

  // بررسی وضعیت اشتراک
  Future<Map<String, dynamic>> checkSubscription() async {
    await loadSession();
    
    if (!_isLoggedIn) {
      return {'hasSubscription': false, 'daysLeft': 0};
    }

    try {
      final response = await authenticatedPost(
        'https://esalatcar.ir/api.php?action=getUserInfo',
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          int days = data['data']['remaining_days'] ?? 0;
          
          SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setInt('remainingDays', days);
          
          return {
            'hasSubscription': days > 0,
            'daysLeft': days,
          };
        }
      }
    } catch (e) {
      print('Error checking subscription: $e');
    }

    SharedPreferences prefs = await SharedPreferences.getInstance();
    int days = prefs.getInt('remainingDays') ?? 0;
    return {
      'hasSubscription': days > 0,
      'daysLeft': days,
    };
  }

  // دریافت اطلاعات کاربر
  Future<Map<String, dynamic>> getUserInfo() async {
    await loadSession();
    
    if (!_isLoggedIn) {
      return {'success': false, 'message': 'لطفاً ابتدا وارد شوید'};
    }

    try {
      final response = await authenticatedPost(
        'https://esalatcar.ir/api.php?action=getUserInfo',
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (e) {
      print('Error getting user info: $e');
    }
    
    return {'success': false, 'message': 'خطا در دریافت اطلاعات کاربر'};
  }
}

// سینگلتون برای دسترسی آسان
final authService = AuthService();