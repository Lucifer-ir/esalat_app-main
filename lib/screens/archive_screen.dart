// lib/screens/archive_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import 'damage_form_screen.dart';
import 'expertise_form_screen.dart'; 
import 'accident_form_screen.dart'; 
import 'contract_screen.dart';
import 'color_inspection_screen.dart';
import 'administrative_letters_screen.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({Key? key}) : super(key: key);

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  List<Map<String, dynamic>> _allReports = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAllReports();
  }

  Future<void> _fetchAllReports() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? sessionId = prefs.getString('PHPSESSID');

    try {
      final response = await http.get(
        Uri.parse('$_apiUrl?action=get_all_user_reports'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
      );

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (res['success'] == true) {
          setState(() {
            _allReports = List<Map<String, dynamic>>.from(res['data']);
          });
        } else {
          _showError(res['message'] ?? 'خطا در دریافت اطلاعات');
        }
      } else {
        _showError('خطا در ارتباط با سرور');
      }
    } catch (e) {
      _showError('خطا در اتصال به اینترنت');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteReport(String type, int id) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? sessionId = prefs.getString('PHPSESSID');

    String action = '';
    if (type == 'خسارت') action = 'delete_damage';
    else if (type == 'افت قیمت') action = 'delete_price_drop';
    else if (type == 'اصالت') action = 'delete_expertise';
    else if (type == 'تصادفات') action = 'delete_accident';
    else if (type == 'مبایعه‌نامه') action = 'delete_sale_contract';
    else if (type == 'تشخیص رنگ') action = 'delete_color_inspection';
    else if (type == 'مکاتبات اداری') action = 'delete_administrative_letter';

    try {
      final response = await http.post(
        Uri.parse('$_apiUrl?action=$action'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'
        },
        body: jsonEncode({'id': id}),
      );

      final res = jsonDecode(response.body);
      if (res['success'] == true) {
        _fetchAllReports();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('گزارش با موفقیت حذف شد'), backgroundColor: Colors.green),
          );
        }
      } else {
        _showError(res['message'] ?? 'خطا در حذف');
      }
    } catch (e) {
      _showError('خطا در ارتباط با سرور');
    }
  }

  void _openReportForm(Map<String, dynamic> report, bool isViewOnly) async {
    if (!mounted) return;
    Widget targetScreen;
    
    switch (report['type']) {
      case 'خسارت':
        targetScreen = DamageFormScreen(editData: report, viewOnly: isViewOnly);
        break;
      case 'افت قیمت':
        targetScreen = DamageFormScreen(editData: report, viewOnly: isViewOnly, reportTitle: 'افت قیمت', isPriceDrop: true);
        break;
      case 'اصالت':
        targetScreen = ExpertiseFormScreen(editData: report, viewOnly: isViewOnly);
        break;
      case 'تصادفات':
        targetScreen = AccidentFormScreen(editData: report, viewOnly: isViewOnly);
        break;
      case 'مبایعه‌نامه':
        final id = report['id'];
        final prefs = await SharedPreferences.getInstance();
        final sessionId = prefs.getString('PHPSESSID');
        final response = await http.get(Uri.parse('$_apiUrl?action=get_sale_contract_details&id=$id'), headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'});
        final resultData = jsonDecode(response.body);
        if (resultData['success'] != true) { _showError(resultData['message'] ?? 'خطا در دریافت قرارداد'); return; }
        targetScreen = ContractScreen(initialData: Map<String, dynamic>.from(resultData['contract']), serverId: int.tryParse(id.toString()), viewOnly: isViewOnly);
        break;
      case 'تشخیص رنگ':
        final id = report['id'];
        final prefs = await SharedPreferences.getInstance();
        final sessionId = prefs.getString('PHPSESSID');
        final response = await http.get(Uri.parse('$_apiUrl?action=get_color_inspection_details&id=$id'), headers: {if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId'});
        final resultData = jsonDecode(response.body);
        if (resultData['success'] != true) { _showError(resultData['message'] ?? 'خطا در دریافت گزارش'); return; }
        targetScreen = ColorInspectionScreen(initialData: Map<String, dynamic>.from(resultData['report']), serverId: int.tryParse(id.toString()), viewOnly: isViewOnly);
        break;
      case 'مکاتبات اداری':
        targetScreen = AdministrativeLettersScreen(initialLetter: Map<String, dynamic>.from(report));
        break;
      default:
        targetScreen = DamageFormScreen(editData: report, viewOnly: isViewOnly);
    }

    final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => targetScreen));
    
    if (result == true && !isViewOnly) {
      _fetchAllReports(); 
    }
  }

  IconData _getTypeIcon(String type) {
    if (type == 'خسارت') return Icons.attach_money;
    if (type == 'تشخیص رنگ') return Icons.color_lens;
    if (type == 'مبایعه‌نامه') return Icons.description;
    if (type == 'تصادفات') return Icons.car_crash;
    if (type == 'مکاتبات اداری') return Icons.mail_outline;
    if (type == 'اصالت') return Icons.verified_user;
    return Icons.description;
  }

  Color _getTypeColor(String type) {
    if (type == 'خسارت') return Colors.red;
    if (type == 'تصادفات') return Colors.orange;
    if (type == 'اصالت') return Colors.green;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'بایگانی کارشناسی‌ها',
          style: TextStyle(fontFamily: 'Peyda', fontWeight: FontWeight.w700),
        ),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _allReports.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.folder_open, size: 80, color: isDark ? Colors.grey[700] : Colors.grey[300]),
                      const SizedBox(height: 16),
                      Text(
                        'هیچ گزارشی ثبت نشده است',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          color: isDark ? Colors.grey[400] : Colors.grey[600]
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchAllReports,
                  color: AppColors.primary,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _allReports.length,
                    itemBuilder: (context, index) {
                      final report = _allReports[index];
                      final type = report['type'] ?? 'نامشخص';
                      final attachment = report['attachment'] ?? report['letter_id'] ?? '---';
                      final date = report['report_date'] ?? report['created_at'] ?? '---';
                      final id = report['id'];
                      final expert = report['expert_signature'] ?? '';

                      return Card(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            backgroundColor: _getTypeColor(type).withOpacity(0.1),
                            child: Icon(_getTypeIcon(type), color: _getTypeColor(type), size: 22),
                          ),
                          title: Text(
                            type,
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: _getTypeColor(type)
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'شماره پیوست: $attachment',
                                style: TextStyle(
                                  fontFamily: 'Peyda',
                                  fontSize: 12,
                                  color: isDark ? Colors.white60 : Colors.grey[600]
                                ),
                              ),
                              Text(
                                'تاریخ: $date',
                                style: TextStyle(
                                  fontFamily: 'Peyda',
                                  fontSize: 12,
                                  color: isDark ? Colors.white60 : Colors.grey[600]
                                ),
                              ),
                            ],
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (expert.isNotEmpty) _buildInfoRow('کارشناس:', expert, isDark),
                                  if (type == 'مبایعه‌نامه') ...[
                                    if ((report['seller_name'] ?? '').toString().isNotEmpty) _buildInfoRow('فروشنده:', report['seller_name'].toString(), isDark),
                                    if ((report['buyer_name'] ?? '').toString().isNotEmpty) _buildInfoRow('خریدار:', report['buyer_name'].toString(), isDark),
                                    if ((report['vehicle_type'] ?? '').toString().isNotEmpty) _buildInfoRow('خودرو:', report['vehicle_type'].toString(), isDark),
                                    if ((report['police_number'] ?? '').toString().isNotEmpty) _buildInfoRow('پلاک:', report['police_number'].toString(), isDark),
                                    _buildInfoRow(
                                      'وضعیت پرداخت:',
                                      report['payment_status'] == 'paid' ? 'پرداخت‌شده' : 'در انتظار پرداخت',
                                      isDark,
                                    ),
                                    if (report['payment_amount'] != null)
                                      _buildInfoRow('مبلغ پرداخت:', '${report['payment_amount']} تومان', isDark),
                                  ],
                                  if (type == 'تشخیص رنگ') ...[
                                    if ((report['customer_name'] ?? '').toString().isNotEmpty) _buildInfoRow('مراجعه‌کننده:', report['customer_name'].toString(), isDark),
                                    if ((report['vehicle_type'] ?? '').toString().isNotEmpty) _buildInfoRow('نوع خودرو:', report['vehicle_type'].toString(), isDark),
                                    if ((report['attachment'] ?? '').toString().isNotEmpty) _buildInfoRow('پلاک:', report['attachment'].toString(), isDark),
                                  ],
                                  
                                  if (type == 'خسارت') ...[
                                    if (report['vehicle_type'] != null && report['vehicle_type'].toString().isNotEmpty) 
                                      _buildInfoRow('نوع خودرو:', report['vehicle_type'], isDark),
                                    if (report['damage_parts'] != null && report['damage_parts'].toString().isNotEmpty) 
                                      _buildInfoRow('قطعات آسیب‌دیده:', report['damage_parts'], isDark),
                                  ],
                                  
                                  if (type == 'اصالت' && report['report_title'] != null) 
                                    _buildInfoRow('عنوان:', report['report_title'], isDark),
                                  if (type == 'تصادفات' && report['address'] != null && report['address'].toString().isNotEmpty) 
                                    _buildInfoRow('آدرس حادثه:', report['address'], isDark),
                                  if (type == 'مکاتبات اداری') ...[
                                    _buildInfoRow('عنوان:', report['title'] ?? '---', isDark),
                                    _buildInfoRow('موضوع:', report['subject'] ?? '---', isDark),
                                  ],

                                  const Divider(height: 24),
                                  
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildActionButton(
                                          label: 'چاپ',
                                          icon: Icons.picture_as_pdf,
                                          color: Colors.red,
                                          onPressed: () => _openReportForm(report, true),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildActionButton(
                                          label: 'ویرایش',
                                          icon: Icons.edit_outlined,
                                          color: Colors.blue,
                                          onPressed: () => _openReportForm(report, false),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildActionButton(
                                          label: 'حذف',
                                          icon: Icons.delete_outline,
                                          color: Colors.grey,
                                          onPressed: () => _showDeleteDialog(type, id),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildInfoRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Peyda',
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: isDark ? Colors.white70 : Colors.grey[700]
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 12,
                color: isDark ? Colors.white60 : Colors.grey[600]
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    VoidCallback? onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: onPressed != null ? color : Colors.grey),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Peyda',
          fontSize: 12,
          color: onPressed != null ? color : Colors.grey
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: onPressed != null ? color : Colors.grey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showDeleteDialog(String type, int id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف گزارش',
          style: TextStyle(fontFamily: 'Peyda')
        ),
        content: const Text(
          'آیا از حذف این گزارش اطمینان دارید؟',
          style: TextStyle(fontFamily: 'Peyda')
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'انصراف',
              style: TextStyle(fontFamily: 'Peyda')
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteReport(type, id);
            },
            child: const Text(
              'حذف',
              style: TextStyle(fontFamily: 'Peyda', color: Colors.red)
            ),
          ),
        ],
      ),
    );
  }
}
