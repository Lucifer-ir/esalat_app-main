import 'package:flutter/material.dart';\nimport 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';
import 'core/app_theme.dart';
import 'screens/auth_screen.dart';\nimport 'screens/auth_screen.dart';\nimport 'services/auth_service.dart';\nimport 'package:http/http.dart' as http;
import 'screens/home_screen.dart';
import 'screens/payment_result_screen.dart';
import 'screens/damage_form_screen.dart'; 
import 'screens/reports_list_screen.dart'; 

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _handleIncomingLinks();
  runApp(const MyApp());
}

void _handleIncomingLinks() async {
  final _appLinks = AppLinks();
  
  try {
    final initialLink = await _appLinks.getInitialLink();
    if (initialLink != null) {
      _processLink(Uri.parse(initialLink.toString()));
    }
  } catch (e) {
    debugPrint("Initial Link Error: $e");
  }

  _appLinks.uriLinkStream.listen((Uri? uri) {
    if (uri != null) {
      _processLink(uri);
    }
  }, onError: (err) {
    debugPrint("Deep Link Stream Error: $err");
  });
}

void _processLink(Uri uri) {
  if (uri.host == 'payment-result') {
    String status = uri.queryParameters['status'] ?? 'fail';
    String amount = uri.queryParameters['amount'] ?? '0';
    bool isSuccess = status == 'success';

    Future.delayed(const Duration(seconds: 1), () {
      if (navigatorKey.currentContext != null) {
        Navigator.push(
          navigatorKey.currentContext!,
          MaterialPageRoute(
            builder: (_) => PaymentResultScreen(
              isSuccess: isSuccess,
              amount: amount,
            ),
          ),
        );
      }
    });
  }
}

class StartupGate extends StatefulWidget {
  const StartupGate({super.key});
  @override
  State<StartupGate> createState() => _StartupGateState();
}
class _StartupGateState extends State<StartupGate> {
  bool _loading = true;
  String? _error;
  @override
  void initState() { super.initState(); _run(); }
  Future<void> _run() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      await authService.loadCredentials();
      if (!authService.isLoggedIn) {
        if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthFormScreen()));
        return;
      }
      final ok = await authService.loginWithPassword().timeout(const Duration(seconds: 12));
      if (ok) {
        if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => HomeScreen(themeNotifier: themeNotifier)));
      } else {
        if (mounted) setState(() => _error = 'ورود خودکار انجام نشد. لطفاً اتصال اینترنت را بررسی کرده و تلاش کنید؛ در صورت ادامه مشکل وارد حساب شوید.');
      }
    } on TimeoutException {
      if (mounted) setState(() => _error = 'زمان اتصال به سرور به پایان رسید. اینترنت خود را بررسی کنید.');
    } catch (_) {
      if (mounted) setState(() => _error = 'اتصال برقرار نشد. لطفاً اینترنت و دسترسی به سرور را بررسی کنید.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.directions_car_filled, size: 38, color: AppColors.primary), SizedBox(height: 16), Text('اصالت خودرو', style: TextStyle(fontFamily: 'Peyda', fontSize: 18, fontWeight: FontWeight.w700)), SizedBox(height: 20), SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))])));
    return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.cloud_off_outlined, size: 56, color: isDark ? Colors.white70 : AppColors.primary), const SizedBox(height: 20), const Text('با خطا مواجه شد', style: TextStyle(fontFamily: 'Peyda', fontSize: 20, fontWeight: FontWeight.w800)), const SizedBox(height: 12), Text(_error ?? 'لطفاً دوباره تلاش کنید.', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Peyda')), const SizedBox(height: 28), SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: _run, style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('تلاش مجدد', style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700))))]))));
  }
}
\nclass MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _loadSavedTheme();
  }

  void _loadSavedTheme() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool isDarkMode = prefs.getBool('isDarkMode') ?? false;
    themeNotifier.value = isDarkMode ? ThemeMode.dark : ThemeMode.light;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp(
          title: 'اصالت خودرو',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: currentMode,
          navigatorKey: navigatorKey,
          home: const StartupGate(),
          routes: {
            '/home': (context) => HomeScreen(themeNotifier: themeNotifier),
            '/auth': (context) => const AuthScreen(),
            '/payment-result': (context) => const PaymentResultScreen(
                  isSuccess: true,
                  amount: '0',
                ),
            '/damage-form': (context) => const DamageFormScreen(), 
            '/reports-list': (context) => const ReportsListScreen(),
          },
          onGenerateRoute: (settings) {
            if (settings.name == '/payment-result') {
              final args = settings.arguments as Map<String, dynamic>?;
              return MaterialPageRoute(
                builder: (_) => PaymentResultScreen(
                  isSuccess: args?['isSuccess'] ?? false,
                  amount: args?['amount'] ?? '0',
                ),
              );
            }
            return null;
          },
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            );
          },
        );
      },
    );
  }
}
