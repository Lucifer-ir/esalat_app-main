// lib/screens/notification_screen.dart

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import 'subscription_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({Key? key}) : super(key: key);

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  int _remainingDays = 0;
  bool _isLoading = true;
  bool _hasSubscription = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int days = prefs.getInt('remainingDays') ?? 0;
    bool hasSub = prefs.getBool('hasActiveSubscription') ?? false;
    
    setState(() {
      _remainingDays = days;
      _hasSubscription = hasSub;
      _isLoading = false;
    });
  }

  void _navigateToSubscription() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'اعلان‌ها',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _buildNotificationList(isDark),
    );
  }

  Widget _buildNotificationList(bool isDark) {
    List<Map<String, dynamic>> notifications = [];

    // اعلان مربوط به اشتراک
    if (_hasSubscription && _remainingDays <= 3 && _remainingDays > 0) {
      notifications.add({
        'id': 1,
        'title': '⚠️ هشدار اتمام اشتراک',
        'body': '${_remainingDays == 0 ? 'امروز' : '${_remainingDays} روز'} تا پایان اشتراک شما باقی مانده است. برای تمدید اقدام کنید.',
        'time': DateTime.now(),
        'type': 'subscription_warning',
        'icon': Icons.warning_amber_rounded,
        'color': Colors.orange,
      });
    } else if (!_hasSubscription) {
      notifications.add({
        'id': 1,
        'title': '📢 اشتراک شما منقضی شده است',
        'body': 'برای استفاده از خدمات اپلیکیشن، اشتراک خود را تمدید کنید.',
        'time': DateTime.now(),
        'type': 'subscription_expired',
        'icon': Icons.cancel_outlined,
        'color': Colors.red,
      });
    }

    // اعلان پیش‌فرض در صورت عدم وجود اعلان
    if (notifications.isEmpty) {
      notifications.add({
        'id': 0,
        'title': '✅ همه چیز برقرار است',
        'body': 'در حال حاضر هیچ اعلان جدیدی وجود ندارد.',
        'time': DateTime.now(),
        'type': 'empty',
        'icon': Icons.check_circle_outline,
        'color': Colors.green,
      });
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: notifications.length,
      itemBuilder: (context, index) {
        final notif = notifications[index];
        return _buildNotificationCard(notif, isDark);
      },
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> notif, bool isDark) {
    final isSubscriptionRelated = notif['type'] == 'subscription_warning' || 
                                   notif['type'] == 'subscription_expired';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: notif['color']?.withOpacity(0.3) ?? 
                 (isDark ? Colors.grey[800]! : Colors.grey[200]!),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          if (isSubscriptionRelated) {
            _navigateToSubscription();
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (notif['color'] as Color?)?.withOpacity(0.15) ?? 
                         AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  notif['icon'] ?? Icons.notifications,
                  color: notif['color'] ?? AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notif['title'] ?? 'اعلان',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.grey[800],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notif['body'] ?? '',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        color: isDark ? Colors.white70 : Colors.grey[600],
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isSubscriptionRelated)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '👆 برای تمدید کلیک کنید',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: notif['type'] == 'empty' ? Colors.green : Colors.orange,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}