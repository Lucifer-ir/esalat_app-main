import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';
import 'core/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/payment_result_screen.dart';
import 'screens/damage_form_screen.dart'; 
import 'screens/reports_list_screen.dart'; 
import 'package:flutter/services.dart';

const MethodChannel _capturePolicyChannel = MethodChannel('esalat_car/screenshot_policy');

class ScreenshotPolicyObserver extends NavigatorObserver {
  void _apply(Route<dynamic>? route) {
    final allowed = route?.settings.name == '/home';
    _capturePolicyChannel.invokeMethod<void>('setAllowed', allowed).catchError((_) {});
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _apply(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _apply(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _apply(newRoute);
}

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

class MyApp extends StatefulWidget {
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
          navigatorObservers: [ScreenshotPolicyObserver()],
          home: const AuthScreen(),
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
