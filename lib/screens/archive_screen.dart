// lib/screens/archive_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _selectedType = 'همه';

  List<Map<String, dynamic>> get _visibleReports {
    final query = _searchController.text.trim().toLowerCase();
    return _allReports.where((report) {
      final type = (report['type'] ?? 'نامشخص').toString();
      final matchesType = _selectedType == 'همه' || type == _selectedType;
      final haystack = [report['type'], report['seller_name'], report['buyer_name'], report['vehicle_type'], report['attachment'], report['letter_id'], report['report_date'], report['created_at']].join(' ').toLowerCase();
      return matchesType && (query.isEmpty || haystack.contains(query));
    }).toList();
  }

  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  @override
  void initState() {
    super.initState();
    _fetchAllReports();
  }

  Future<void> _fetchAllReports() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    try {
      final response = await authService.authenticatedGet('$_apiUrl?action=get_all_user_reports');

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
    String action = '';
    if (type == 'خسارت') action = 'delete_damage';
    else if (type == 'افت قیمت') action = 'delete_price_drop';
    else if (type == 'اصالت') action = 'delete_expertise';
    else if (type == 'تصادفات') action = 'delete_accident';
    else if (type == 'مبایعه‌نامه') action = 'delete_sale_contract';
    else if (type == 'تشخیص رنگ') action = 'delete_color_inspection';
    else if (type == 'مکاتبات اداری') action = 'delete_administrative_letter';

    try {
      final response = await authService.authenticatedPostJson('$_apiUrl?action=$action', body: {'id': id});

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
        final response = await authService.authenticatedGet('$_apiUrl?action=get_sale_contract_details&id=$id');
        final resultData = jsonDecode(response.body);
        if (resultData['success'] != true) { _showError(resultData['message'] ?? 'خطا در دریافت قرارداد'); return; }
        targetScreen = ContractScreen(initialData: Map<String, dynamic>.from(resultData['contract']), serverId: int.tryParse(id.toString()), viewOnly: isViewOnly);
        break;
      case 'تشخیص رنگ':
        final id = report['id'];
        final response = await authService.authenticatedGet('$_apiUrl?action=get_color_inspection_details&id=$id');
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final visible = _visibleReports;
    final types = ['همه', ..._allReports.map((e) => (e['type'] ?? 'نامشخص').toString()).toSet()];
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B1220) : const Color(0xFFF4F7FB),
      appBar: AppBar(
        title: const Text('بایگانی گزارش‌ها', style: TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800)),
        centerTitle: true, elevation: 0,
        backgroundColor: isDark ? const Color(0xFF111C2D) : Colors.white,
        actions: [IconButton(tooltip:'بارگذاری مجدد',onPressed:_fetchAllReports,icon:const Icon(Icons.refresh_rounded))],
      ),
      body: Column(children: [
        Container(
          width: double.infinity, padding: const EdgeInsets.fromLTRB(18,18,18,16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF111C2D) : Colors.white,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('همه پرونده‌ها در یک نگاه',style:TextStyle(fontFamily:'Peyda',fontSize:17,fontWeight:FontWeight.w800,color:theme.colorScheme.onSurface)),
                const SizedBox(height:4),
                Text('${_allReports.length} گزارش ثبت‌شده',style:TextStyle(fontFamily:'Peyda',fontSize:12,color:theme.colorScheme.onSurfaceVariant)),
              ])),
              Container(width:48,height:48,decoration:BoxDecoration(color:AppColors.primary.withOpacity(.10),borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.inventory_2_outlined,color:AppColors.primary,size:25)),
            ]),
            const SizedBox(height:14),
            TextField(
              controller:_searchController,
              onChanged:(_)=>setState((){}),
              style:const TextStyle(fontFamily:'Peyda',fontSize:13),
              decoration:InputDecoration(
                hintText:'جستجو در نوع گزارش، نام طرفین، خودرو...',
                hintStyle:const TextStyle(fontFamily:'Peyda',fontSize:12),
                prefixIcon:const Icon(Icons.search_rounded),
                suffixIcon:_searchController.text.isEmpty?null:IconButton(icon:const Icon(Icons.close),onPressed:(){_searchController.clear();setState((){});}),
                filled:true,fillColor:isDark?const Color(0xFF1D2A3D):const Color(0xFFF4F7FB),
                border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),
                contentPadding:const EdgeInsets.symmetric(vertical:13),
              ),
            ),
            const SizedBox(height:12),
            SizedBox(height:38,child:ListView.separated(
              scrollDirection:Axis.horizontal,itemCount:types.length,
              separatorBuilder:(_,__)=>const SizedBox(width:7),
              itemBuilder:(context,index){
                final type=types[index], selected=type==_selectedType;
                return ChoiceChip(
                  label:Text(type,style:const TextStyle(fontFamily:'Peyda',fontSize:11,fontWeight:FontWeight.w700)),
                  selected:selected,onSelected:(_){setState(()=>_selectedType=type);},
                  selectedColor:AppColors.primary.withOpacity(.16),
                  backgroundColor:isDark?const Color(0xFF1D2A3D):const Color(0xFFF4F7FB),
                  side:BorderSide(color:selected?AppColors.primary.withOpacity(.5):Colors.transparent),
                  showCheckmark:false,
                  labelStyle:TextStyle(color:selected?AppColors.primary:theme.colorScheme.onSurfaceVariant),
                  padding:const EdgeInsets.symmetric(horizontal:8),
                );
              },
            )),
          ]),
        ),
        Expanded(child:_isLoading
          ? const Center(child:CircularProgressIndicator(color:AppColors.primary))
          : _allReports.isEmpty
            ? _emptyState(isDark,'هنوز گزارشی ثبت نشده','بعد از ثبت کارشناسی یا مبایعه‌نامه، پرونده‌ها اینجا نمایش داده می‌شوند',Icons.folder_open_rounded)
            : visible.isEmpty
              ? _emptyState(isDark,'نتیجه‌ای پیدا نشد','عبارت جستجو یا فیلتر نوع گزارش را تغییر بده',Icons.search_off_rounded)
              : RefreshIndicator(
                  onRefresh:_fetchAllReports,color:AppColors.primary,
                  child:ListView.builder(
                    padding:const EdgeInsets.fromLTRB(16,16,16,28),
                    itemCount:visible.length,
                    itemBuilder:(context,index){
                      final report=visible[index];
                      final type=(report['type']??'نامشخص').toString();
                      final attachment=report['attachment']??report['letter_id']??'---';
                      final date=report['report_date']??report['created_at']??'---';
                      final id=int.tryParse(report['id'].toString())??0;
                      final expert=(report['expert_signature']??'').toString();
                      final color=_getTypeColor(type);
                      return Container(
                        margin:const EdgeInsets.only(bottom:12),
                        decoration:BoxDecoration(
                          color:isDark?const Color(0xFF142033):Colors.white,
                          borderRadius:BorderRadius.circular(18),
                          border:Border.all(color:isDark?Colors.white10:const Color(0xFFE6ECF3)),
                          boxShadow:[BoxShadow(color:Colors.black.withOpacity(isDark ? .12 : .035),blurRadius:14,offset:const Offset(0,5))],
                        ),
                        child:Theme(
                          data:theme.copyWith(dividerColor:Colors.transparent),
                          child:ExpansionTile(
                            tilePadding:const EdgeInsets.symmetric(horizontal:14,vertical:7),
                            childrenPadding:const EdgeInsets.fromLTRB(14,0,14,14),
                            leading:Container(width:44,height:44,decoration:BoxDecoration(color:color.withOpacity(.11),borderRadius:BorderRadius.circular(13)),child:Icon(_getTypeIcon(type),color:color,size:22)),
                            title:Text(type,style:TextStyle(fontFamily:'Peyda',fontWeight:FontWeight.w800,fontSize:14,color:theme.colorScheme.onSurface)),
                            subtitle:Padding(padding:const EdgeInsets.only(top:5),child:Wrap(spacing:12,runSpacing:4,children:[
                              _meta(Icons.numbers_rounded,'$attachment',theme),
                              _meta(Icons.calendar_today_outlined,'$date',theme),
                            ])),
                            children:[
                              if(expert.isNotEmpty)_buildInfoRow('کارشناس:',expert,isDark),
                              if(type=='مبایعه‌نامه')...[
                                if((report['seller_name']??'').toString().isNotEmpty)_buildInfoRow('فروشنده:',report['seller_name'].toString(),isDark),
                                if((report['buyer_name']??'').toString().isNotEmpty)_buildInfoRow('خریدار:',report['buyer_name'].toString(),isDark),
                                if((report['vehicle_type']??'').toString().isNotEmpty)_buildInfoRow('خودرو:',report['vehicle_type'].toString(),isDark),
                                if((report['police_number']??'').toString().isNotEmpty)_buildInfoRow('پلاک:',report['police_number'].toString(),isDark),
                                if ((report['total_price'] ?? report['totalPriceNum'] ?? '').toString().trim().isNotEmpty)
                                  _buildInfoRow('مبلغ کل معامله:', '${report['total_price'] ?? report['totalPriceNum']} تومان', isDark),
                                if ((report['payment_amount'] ?? '').toString().trim().isNotEmpty)
                                  _buildInfoRow('مبلغ پرداخت:', '${report['payment_amount']} تومان', isDark),
                              ],
                              if(type=='تشخیص رنگ')...[
                                if((report['customer_name']??'').toString().isNotEmpty)_buildInfoRow('مراجعه‌کننده:',report['customer_name'].toString(),isDark),
                                if((report['vehicle_type']??'').toString().isNotEmpty)_buildInfoRow('نوع خودرو:',report['vehicle_type'].toString(),isDark),
                              ],
                              if(type=='خسارت'&&report['vehicle_type']!=null)_buildInfoRow('نوع خودرو:',report['vehicle_type'].toString(),isDark),
                              if(type=='اصالت'&&report['report_title']!=null)_buildInfoRow('عنوان:',report['report_title'].toString(),isDark),
                              if(type=='تصادفات'&&report['address']!=null)_buildInfoRow('آدرس حادثه:',report['address'].toString(),isDark),
                              if(type=='مکاتبات اداری')...[_buildInfoRow('عنوان:',report['title']??'---',isDark),_buildInfoRow('موضوع:',report['subject']??'---',isDark)],
                              const SizedBox(height:10),
                              Wrap(spacing:8,runSpacing:8,children:[
                                _buildActionButton(label:'مشاهده / چاپ',icon:Icons.picture_as_pdf_rounded,color:AppColors.primary,onPressed:()=>_openReportForm(report,true)),
                                if (type != 'مبایعه‌نامه')
                                  _buildActionButton(label:'ویرایش',icon:Icons.edit_rounded,color:Colors.orange,onPressed:()=>_openReportForm(report,false)),
                                _buildActionButton(label:'حذف',icon:Icons.delete_outline_rounded,color:Colors.red,onPressed:()=>_showDeleteDialog(type,id)),
                              ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                )),
      ]),
    );
  }

  Widget _meta(IconData icon,String value,ThemeData theme)=>Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:12,color:theme.colorScheme.onSurfaceVariant),const SizedBox(width:4),Text(value,style:TextStyle(fontFamily:'Peyda',fontSize:10,color:theme.colorScheme.onSurfaceVariant),maxLines:1,overflow:TextOverflow.ellipsis)]);

  Widget _emptyState(bool isDark,String title,String subtitle,IconData icon)=>Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Container(width:76,height:76,decoration:BoxDecoration(color:AppColors.primary.withOpacity(.10),borderRadius:BorderRadius.circular(24)),child:Icon(icon,color:AppColors.primary,size:36)),
    const SizedBox(height:16),Text(title,style:TextStyle(fontFamily:'Peyda',fontSize:16,fontWeight:FontWeight.w800,color:isDark?Colors.white:const Color(0xFF243247))),
    const SizedBox(height:7),Text(subtitle,textAlign:TextAlign.center,style:TextStyle(fontFamily:'Peyda',fontSize:12,height:1.7,color:isDark?Colors.white60:Colors.blueGrey)),
  ])));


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
