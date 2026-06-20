// screens/reports_list_screen.dart
import 'package:flutter/material.dart';
import '../services/archive_database.dart';
import '../models/damage_report.dart';
import '../core/app_theme.dart';

class ReportsListScreen extends StatefulWidget {
  const ReportsListScreen({Key? key}) : super(key: key);

  @override
  State<ReportsListScreen> createState() => _ReportsListScreenState();
}

class _ReportsListScreenState extends State<ReportsListScreen> {
  List<DamageReport> _reports = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);
    _reports = await ArchiveDatabase.getAllReports();
    setState(() => _isLoading = false);
  }

  Future<void> _deleteReport(DamageReport report) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف گزارش'),
        content: Text('آیا از حذف گزارش ${report.caseNumber} اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final success = await ArchiveDatabase.deleteReport(report.id!);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('گزارش حذف شد')),
        );
        await _loadReports();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('لیست گزارش‌ها'),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        actions: [
          if (_reports.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () async {
                // حذف همه
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _reports.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.folder_open,
                        size: 80,
                        color: isDark ? Colors.grey[700] : Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'هیچ گزارشی ذخیره نشده است',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pushReplacementNamed(context, '/damage_form');
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('ثبت گزارش جدید'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _reports.length,
                  itemBuilder: (context, index) {
                    final report = _reports[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text(
                          'پرونده: ${report.caseNumber}',
                          style: const TextStyle(
                            fontFamily: 'Peyda',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تاریخ: ${report.date}',
                              style: const TextStyle(fontFamily: 'Peyda'),
                            ),
                            Text(
                              'خودرو: ${report.vehicleType}',
                              style: const TextStyle(fontFamily: 'Peyda'),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _deleteReport(report),
                        ),
                        onTap: () {
                          // نمایش جزئیات گزارش
                          _showReportDetails(report);
                        },
                      ),
                    );
                  },
                ),
    );
  }

  void _showReportDetails(DamageReport report) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('گزارش ${report.caseNumber}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('تاریخ', report.date),
              _detailRow('نوع خودرو', report.vehicleType),
              _detailRow('شماره انتظامی', report.policeNumber),
              _detailRow('قسمت‌های آسیب‌دیده', report.damageParts),
              _detailRow('افت قیمت', '${report.priceDrop} تومان'),
              _detailRow('کارشناس', report.expertSignature),
              const Divider(),
              Text(
                'گزارش:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(report.reportText),
              const SizedBox(height: 8),
              Text(
                'نظریه:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(report.opinion),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('بستن'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}