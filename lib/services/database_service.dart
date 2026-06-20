import 'dart:convert';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import '../models/damage_report.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, 'damage_reports.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE damage_reports(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        caseNumber TEXT,
        date TEXT,
        attachment TEXT,
        reportText TEXT,
        opinion TEXT,
        vehicleType TEXT,
        system TEXT,
        tip TEXT,
        policeNumber TEXT,
        engineNo TEXT,
        chassisNo TEXT,
        color TEXT,
        axles TEXT,
        model TEXT,
        damageParts TEXT,
        priceDrop TEXT,
        expertSignature TEXT,
        pdfBytes TEXT,
        createdAt TEXT
      )
    ''');
  }

  // ذخیره گزارش جدید
  Future<int> insertReport(DamageReport report) async {
    Database db = await database;
    return await db.insert('damage_reports', report.toMap());
  }

  // دریافت همه گزارش‌ها (مرتب‌سازی بر اساس جدیدترین)
  Future<List<DamageReport>> getAllReports() async {
    Database db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'damage_reports',
      orderBy: 'createdAt DESC',
    );
    return List.generate(maps.length, (i) {
      return DamageReport.fromMap(maps[i]);
    });
  }

  // دریافت یک گزارش با id
  Future<DamageReport?> getReportById(int id) async {
    Database db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'damage_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return DamageReport.fromMap(maps.first);
    }
    return null;
  }

  // حذف یک گزارش
  Future<int> deleteReport(int id) async {
    Database db = await database;
    return await db.delete(
      'damage_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // حذف همه گزارش‌ها
  Future<void> deleteAllReports() async {
    Database db = await database;
    await db.delete('damage_reports');
  }

  // آمار تعداد گزارش‌ها
  Future<int> getReportsCount() async {
    Database db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM damage_reports')
    );
    return count ?? 0;
  }
}