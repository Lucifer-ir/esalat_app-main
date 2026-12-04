import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class DrivingLicenseExamScreen extends StatefulWidget {
  const DrivingLicenseExamScreen({super.key});

  @override
  State<DrivingLicenseExamScreen> createState() => _DrivingLicenseExamScreenState();
}

class _DrivingLicenseExamScreenState extends State<DrivingLicenseExamScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF4F4F4))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            debugPrint('Driving exam web resource error: ${error.description}');
          },
        ),
      )
      ..loadFlutterAsset('assets/driving_license_exam.html');
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0D1726) : const Color(0xFFF4F7FA),
      appBar: AppBar(
        title: const Text(
          'آزمون آیین‌نامه رانندگی',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        backgroundColor: dark ? const Color(0xFF111E30) : Colors.white,
        foregroundColor: dark ? Colors.white : const Color(0xFF17263C),
        elevation: 0,
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            Positioned.fill(
              child: ColoredBox(
                color: dark ? const Color(0xFF0D1726) : const Color(0xFFF4F7FA),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        'در حال بارگذاری آزمون... $_progress%',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          color: dark ? Colors.white70 : Colors.blueGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
