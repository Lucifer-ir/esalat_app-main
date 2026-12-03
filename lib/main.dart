import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/damage_form_screen.dart';
import 'screens/home_screen.dart';
import 'screens/payment_result_screen.dart';
import 'screens/reports_list_screen.dart';
import 'services/auth_service.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier<ThemeMode>(
  ThemeMode.light,
);

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _handleIncomingLinks();
  runApp(const MyApp());
}

Future<void> _handleIncomingLinks() async {
  final appLinks = AppLinks();

  try {
    final initialLink = await appLinks.getInitialLink();

    if (initialLink != null) {
      _processLink(initialLink);
    }
  } catch (error) {
    debugPrint('Initial link error: $error');
  }

  appLinks.uriLinkStream.listen(
    (uri) {
      if (uri != null) {
        _processLink(uri);
      }
    },
    onError: (error) {
      debugPrint('Deep link stream error: $error');
    },
  );
}

void _processLink(Uri uri) {
  if (uri.host != 'payment-result') {
    return;
  }

  final status = uri.queryParameters['status'] ?? 'fail';
  final amount = uri.queryParameters['amount'] ?? '0';
  final isSuccess = status == 'success';

  Future.delayed(const Duration(seconds: 1), () {
    final context = navigatorKey.currentContext;

    if (context == null) {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PaymentResultScreen(
          isSuccess: isSuccess,
          amount: amount,
        ),
      ),
    );
  });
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
  void initState() {
    super.initState();
    _runStartupCheck();
  }

  Future<void> _runStartupCheck({bool isRetry = false}) async {
    if (!mounted) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await authService.loadCredentials();

      if (!authService.isLoggedIn) {
        if (isRetry) {
          if (mounted) {
            setState(() {
              _error = 'اطلاعات ورود ذخیره‌شده در دسترس نیست. پس از برقراری اینترنت دوباره تلاش کنید.';
            });
          }
          return;
        }
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const AuthFormScreen(),
            ),
          );
        }
        return;
      }

      final isAuthenticated = await authService
          .loginWithPassword()
          .timeout(const Duration(seconds: 12));

      if (!mounted) {
        return;
      }

      if (isAuthenticated) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomeScreen(themeNotifier: themeNotifier),
          ),
        );
      } else {
        setState(() {
          _error =
              'ورود خودکار انجام نشد. اتصال اینترنت را بررسی کنید یا وارد حساب خود شوید.';
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _error = 'زمان اتصال به سرور به پایان رسید. اینترنت خود را بررسی کنید.';
        });
      }
    } catch (error) {
      debugPrint('Startup authentication error: $error');

      if (mounted) {
        setState(() {
          _error = 'اتصال برقرار نشد. اینترنت و دسترسی به سرور را بررسی کنید.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _openLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const AuthFormScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_loading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.directions_car_filled,
                size: 38,
                color: AppColors.primary,
              ),
              SizedBox(height: 16),
              Text(
                'اصالت خودرو',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 20),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 56,
                color: isDark ? Colors.white70 : AppColors.primary,
              ),
              const SizedBox(height: 20),
              const Text(
                'با خطا مواجه شد',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _error ?? 'لطفاً دوباره تلاش کنید.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Peyda'),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => _runStartupCheck(isRetry: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'تلاش مجدد',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: _openLogin,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? Colors.white : AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'ورود به حساب کاربری',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _loadSavedTheme();
  }

  Future<void> _loadSavedTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDarkMode = prefs.getBool('isDarkMode') ?? false;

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
