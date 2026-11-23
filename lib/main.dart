import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';
import 'core/app_theme.dart';
import 'screens/auth_screen.dart';\nimport 'services/auth_service.dart';\nimport 'package:http/http.dart' as http;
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

class StartupGate extends StatefulWidget { const StartupGate({super.key}); @override State<StartupGate> createState()=>_StartupGateState(); }
class _StartupGateState extends State<StartupGate>{
 bool loading=true; bool hasSavedLogin=false; String? error;
 @override void initState(){super.initState();_check();}
 Future<void> _check() async {
  if(!mounted)return; setState(()=>loading=true); error=null;
  try {
   await authService.loadCredentials();
   if(!authService.isLoggedIn){if(mounted)Navigator.of(context).pushReplacement(MaterialPageRoute(builder:(_)=>AuthScreen()));return;}
   try {
    final ping=await http.get(Uri.parse('https://esalatcar.ir/')).timeout(const Duration(seconds:6));
    if(ping.statusCode>=500)throw Exception('server');
   } on Exception { if(mounted)setState(()=>error='اتصال اینترنت برقرار نیست یا سرور در دسترس نیست. اتصال خود را بررسی کنید و دوباره تلاش کنید.'); return; }
   final ok=await authService.loginWithPassword().timeout(const Duration(seconds:10));
   if(ok){if(mounted)Navigator.of(context).pushReplacement(MaterialPageRoute(builder:(_)=>HomeScreen(themeNotifier:themeNotifier)));return;}
   if(mounted)setState(()=>error='ورود خودکار انجام نشد. لطفاً دوباره تلاش کنید یا وارد حساب خود شوید.');
  } catch(_){if(mounted)setState(()=>error='با خطا مواجه شدیم. لطفاً اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.');}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override Widget build(BuildContext context){
  if(loading)return Scaffold(backgroundColor:Theme.of(context).scaffoldBackgroundColor,body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.directions_car_rounded,size:42,color:Color(0xFF2757A3)),const SizedBox(height:20),const Text('اصالت خودرو',style:TextStyle(fontFamily:'Peyda',fontSize:20,fontWeight:FontWeight.w800)),const SizedBox(height:18),const SizedBox(width:24,height:24,child:CircularProgressIndicator(strokeWidth:2.5))])));
  return Scaffold(backgroundColor:Theme.of(context).scaffoldBackgroundColor,body:SafeArea(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.cloud_off_outlined,size:56,color:Color(0xFF2757A3)),const SizedBox(height:20),const Text('با خطا مواجه شد',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:20)),const SizedBox(height:10),Text(error??'لطفاً دوباره تلاش کنید.',textAlign:TextAlign.center,style:const TextStyle(fontFamily:'Peyda',fontSize:14)),const SizedBox(height:32),SizedBox(width:double.infinity,height:52,child:ElevatedButton(onPressed:_check,style:ElevatedButton.styleFrom(backgroundColor:Colors.white,foregroundColor:const Color(0xFF2757A3),elevation:1,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),child:const Text('تلاش مجدد',style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:15))))]))));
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
