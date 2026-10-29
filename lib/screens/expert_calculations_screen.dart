import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_theme.dart';

class ExpertCalculationsScreen extends StatefulWidget {
  const ExpertCalculationsScreen({Key? key}) : super(key: key);

  @override
  State<ExpertCalculationsScreen> createState() => _ExpertCalculationsScreenState();
}

class _ExpertCalculationsScreenState extends State<ExpertCalculationsScreen> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Theme.of(context).scaffoldBackgroundColor)
      ..loadFlutterAsset('assets/expert_calculations.html');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('اصول و فرمول‌های محاسبات کارشناسی', style: TextStyle(fontFamily: 'Peyda')),
        centerTitle: true,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
