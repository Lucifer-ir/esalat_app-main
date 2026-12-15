import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

class DigitalSketchScreen extends StatefulWidget {
  const DigitalSketchScreen({super.key});

  @override
  State<DigitalSketchScreen> createState() => _DigitalSketchScreenState();
}

class _DigitalSketchScreenState extends State<DigitalSketchScreen> {
  static const String _archiveStorageKey = 'esalat_digital_sketch_archive_v1';

  late final WebViewController _controller;
  String _archiveJson = '[]';
  bool _pageLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadSavedArchive();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'KrokiStorage',
        onMessageReceived: _handleArchiveUpdate,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) async {
            if (!mounted) return;
            setState(() => _pageLoaded = true);
            await _restoreSavedArchive();
          },
        ),
      )
      ..loadFlutterAsset('assets/digital_sketch.html');
  }

  Future<void> _loadSavedArchive() async {
    final prefs = await SharedPreferences.getInstance();
    _archiveJson = prefs.getString(_archiveStorageKey) ?? '[]';
    if (_pageLoaded) {
      await _restoreSavedArchive();
    }
  }

  Future<void> _handleArchiveUpdate(JavaScriptMessage message) async {
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! List) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_archiveStorageKey, jsonEncode(decoded));
    } catch (error) {
      debugPrint('Digital sketch archive save failed: $error');
    }
  }

  Future<void> _restoreSavedArchive() async {
    try {
      await _controller.runJavaScript(
        'window.setNativeArchive(${jsonEncode(_archiveJson)});',
      );
    } catch (error) {
      debugPrint('Digital sketch archive restore failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'کروکی دیجیتال',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (!_pageLoaded)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.white,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}
