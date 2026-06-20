// services/archive_database.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/damage_report.dart';
import 'database_service.dart';

class ArchiveDatabase {
  // ذخیره گزارش (با دیتابیس)
  static Future<void> addReport(Map<String, dynamic> data) async {
    try {
      final db = DatabaseService();
      
      // تبدیل pdfBytes به رشته base64
      String pdfBase64 = '';
      if (data['pdfBytes'] != null) {
        final bytes = data['pdfBytes'] as List<int>;
        pdfBase64 = base64Encode(bytes);
      }

      final report = DamageReport(
        caseNumber: data['caseNumber'] ?? '',
        date: data['date'] ?? '',
        attachment: data['attachment'] ?? '',
        reportText: data['reportText'] ?? '',
        opinion: data['opinion'] ?? '',
        vehicleType: data['vehicleType'] ?? '',
        system: data['system'] ?? '',
        tip: data['tip'] ?? '',
        policeNumber: data['policeNumber'] ?? '',
        engineNo: data['engineNo'] ?? '',
        chassisNo: data['chassisNo'] ?? '',
        color: data['color'] ?? '',
        axles: data['axles'] ?? '',
        model: data['model'] ?? '',
        damageParts: data['damageParts'] ?? '',
        priceDrop: data['priceDrop'] ?? '',
        expertSignature: data['expertSignature'] ?? '',
        pdfBytes: pdfBase64,
        createdAt: DateTime.now(),
      );

      await db.insertReport(report);
      
      debugPrint('✅ گزارش در دیتابیس ذخیره شد');
    } catch (e) {
      debugPrint('❌ خطا در ذخیره گزارش: $e');
    }
  }

  // دریافت همه گزارش‌ها
  static Future<List<DamageReport>> getAllReports() async {
    try {
      final db = DatabaseService();
      return await db.getAllReports();
    } catch (e) {
      debugPrint('❌ خطا در دریافت گزارش‌ها: $e');
      return [];
    }
  }

  // حذف یک گزارش
  static Future<bool> deleteReport(int id) async {
    try {
      final db = DatabaseService();
      await db.deleteReport(id);
      return true;
    } catch (e) {
      debugPrint('❌ خطا در حذف گزارش: $e');
      return false;
    }
  }

  // دریافت تعداد گزارش‌ها
  static Future<int> getReportsCount() async {
    try {
      final db = DatabaseService();
      return await db.getReportsCount();
    } catch (e) {
      return 0;
    }
  }
}