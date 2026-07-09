// lib/screens/document_screen.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../core/app_theme.dart';

class DocumentScreen extends StatefulWidget {
  final bool isAppPurchased;
  final bool hasSubscription;

  const DocumentScreen({
    Key? key,
    required this.isAppPurchased,
    required this.hasSubscription,
  }) : super(key: key);

  @override
  State<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends State<DocumentScreen> {
  List<Map<String, dynamic>> _documents = [];
  List<Map<String, dynamic>> _filteredDocuments = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  String _searchQuery = '';
  
  String? _currentUserId;

  final String _apiUrl = 'https://esalatcar.ir/api.php';

  @override
  void initState() {
    super.initState();
    _getCurrentUserId();
    _checkAccessAndFetch();
  }

  Future<void> _getCurrentUserId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString('userId');
    print('📱 Current User ID: $_currentUserId');
  }

  void _checkAccessAndFetch() {
    if (!widget.isAppPurchased && !widget.hasSubscription) {
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'برای مشاهده مستندات تصویری نیاز به خرید اپلیکیشن یا اشتراک فعال دارید';
      });
      return;
    }
    _fetchDocuments();
  }

  Future<void> _fetchDocuments() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = '';
    });

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=getGallery'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      print('📱 getGallery Response: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            List<Map<String, dynamic>> docs = List<Map<String, dynamic>>.from(data['data'] ?? []);
            
            // ✅ فیلتر بر اساس دسترسی:
            // - اگر کاربر ادمین است: همه تصاویر را ببیند
            // - اگر کاربر عادی است: فقط تصاویر عمومی (is_public=1) یا تصاویر خودش را ببیند
            if (!_isAdmin()) {
              docs = docs.where((doc) {
                bool isPublic = doc['is_public'] == 1 || doc['is_public'] == true || doc['is_public'] == '1';
                bool isOwner = _isOwner(doc);
                return isPublic || isOwner;
              }).toList();
            }
            
            docs.sort((a, b) {
              String? dateA = a['created_at']?.toString();
              String? dateB = b['created_at']?.toString();
              if (dateA != null && dateB != null) {
                return dateB.compareTo(dateA);
              }
              int idA = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
              int idB = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
              return idB.compareTo(idA);
            });
            _documents = docs;
            _filteredDocuments = docs;
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
            _hasError = true;
            _errorMessage = data['message'] ?? 'خطا در دریافت مستندات';
          });
        }
      } else {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = 'خطا در ارتباط با سرور';
        });
      }
    } catch (e) {
      debugPrint("Error fetching documents: $e");
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'خطا در ارتباط با سرور';
      });
    }
  }

  void _filterDocuments(String query) {
    setState(() {
      _searchQuery = query;
      if (query.trim().isEmpty) {
        _filteredDocuments = _documents;
      } else {
        final lowerQuery = query.trim().toLowerCase();
        _filteredDocuments = _documents.where((doc) {
          final vehicleName = doc['vehicle_name']?.toString().toLowerCase() ?? '';
          final description = doc['description']?.toString().toLowerCase() ?? '';
          return vehicleName.contains(lowerQuery) || description.contains(lowerQuery);
        }).toList();
      }
    });
  }

  bool _isOwner(Map<String, dynamic> doc) {
    if (_currentUserId == null) return false;
    dynamic createdBy = doc['created_by'];
    if (createdBy == null) return false;
    String createdByStr = createdBy.toString();
    String currentUserIdStr = _currentUserId.toString();
    return createdByStr == currentUserIdStr;
  }

  bool _isAdmin() {
    // شما می‌توانید این را بر اساس نقش کاربر تنظیم کنید
    // اگر از SharedPreferences استفاده می‌کنید:
    // return prefs.getString('role') == 'admin';
    return false;
  }

  void _navigateToUploadPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _UploadPage(
          onUploadComplete: () {
            _fetchDocuments();
          },
        ),
        fullscreenDialog: true,
      ),
    );
  }

  void _launchImageUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          _showSnackBar('خطا در باز کردن تصویر', isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('خطا: $e', isError: true);
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Peyda', fontSize: 14),
        ),
        backgroundColor: isError ? AppColors.danger : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _shareDocument(Map<String, dynamic> doc) async {
    String? imagePath = doc['file_path']?.toString();
    
    if (imagePath == null || imagePath.isEmpty) {
      _showSnackBar('تصویر موجود نیست', isError: true);
      return;
    }

    String fullImageUrl = imagePath.startsWith('http') 
        ? imagePath 
        : 'https://esalatcar.ir$imagePath';

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      final dio = Dio();
      final response = await dio.get(
        fullImageUrl,
        options: Options(responseType: ResponseType.bytes),
      );

      if (!mounted) {
        Navigator.pop(context);
        return;
      }

      Navigator.pop(context);

      if (response.statusCode == 200) {
        final tempDir = await getTemporaryDirectory();
        final fileName = 'document_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final filePath = '${tempDir.path}/$fileName';
        
        final file = File(filePath);
        await file.writeAsBytes(response.data as List<int>);

        String vehicleName = doc['vehicle_name'] ?? 'بدون نام';
        String description = doc['description'] ?? '';
        
        String shareText = '📸 مستند تصویری\n━━━━━━━━━━━━━━━━━━\n';
        shareText += '🚗 خودرو: $vehicleName\n';
        if (description.isNotEmpty) {
          shareText += '📝 توضیحات: $description\n';
        }
        shareText += '━━━━━━━━━━━━━━━━━━\n📎 ارسال شده از اپلیکیشن اصالت خودرو';

        await Share.shareXFiles(
          [
            XFile(filePath, mimeType: 'image/jpeg'),
          ],
          text: shareText,
        );
        
        try {
          await file.delete();
        } catch (e) {
          // ignore
        }
      } else {
        _showSnackBar('خطا در دانلود تصویر', isError: true);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showSnackBar('خطا در اشتراک‌گذاری: $e', isError: true);
      }
      debugPrint('❌ Error sharing image: $e');
    }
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
          'مستندات تصویری',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh,
              color: isDark ? Colors.white : Colors.grey[700],
            ),
            onPressed: _checkAccessAndFetch,
            tooltip: 'بروزرسانی',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _buildSearchBar(isDark),
          ),
        ),
      ),
      body: _buildBody(isDark),
      floatingActionButton: _buildFloatingActionButton(isDark),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        onChanged: _filterDocuments,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: 'Peyda',
          fontSize: 14,
          color: isDark ? Colors.white : Colors.grey[800],
        ),
        decoration: InputDecoration(
          hintText: 'جستجو در مستندات...',
          hintStyle: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 13,
            color: isDark ? Colors.white38 : Colors.grey[400],
          ),
          prefixIcon: Icon(
            Icons.search,
            color: isDark ? Colors.white38 : Colors.grey[400],
            size: 22,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear,
                    color: isDark ? Colors.white38 : Colors.grey[400],
                    size: 20,
                  ),
                  onPressed: () {
                    _filterDocuments('');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildFloatingActionButton(bool isDark) {
    if (!widget.isAppPurchased && !widget.hasSubscription) {
      return const SizedBox.shrink();
    }
    
    return FloatingActionButton(
      onPressed: _navigateToUploadPage,
      backgroundColor: AppColors.primary,
      child: const Icon(
        Icons.add,
        color: Colors.white,
        size: 30,
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (!widget.isAppPurchased && !widget.hasSubscription) {
      return _buildAccessDeniedState(isDark);
    }

    if (_isLoading) {
      return _buildSkeletonLoading(isDark);
    }

    if (_hasError) {
      return _buildErrorState(isDark);
    }

    if (_documents.isEmpty) {
      return _buildEmptyState(isDark);
    }

    if (_filteredDocuments.isEmpty && _searchQuery.isNotEmpty) {
      return _buildNoResultState(isDark);
    }

    return _buildDocumentList(isDark);
  }

  Widget _buildSkeletonLoading(bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Shimmer.fromColors(
          baseColor: isDark ? Colors.grey[800]! : Colors.grey[200]!,
          highlightColor: isDark ? Colors.grey[700]! : Colors.white,
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[800] : Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 140,
                  height: 140,
                  decoration: const BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 18,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: MediaQuery.of(context).size.width * 0.5,
                          height: 14,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: MediaQuery.of(context).size.width * 0.3,
                          height: 12,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccessDeniedState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline,
              size: 80,
              color: Colors.orange.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text(
              'دسترسی محدود',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'برای مشاهده مستندات تصویری نیاز به خرید اپلیکیشن یا اشتراک فعال دارید',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white70 : Colors.grey[600],
                height: 1.6,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'بازگشت به صفحه اصلی',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'خطا در بارگذاری',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage.isNotEmpty ? _errorMessage : 'لطفاً دوباره تلاش کنید',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _checkAccessAndFetch,
              icon: const Icon(Icons.refresh),
              label: const Text(
                'تلاش مجدد',
                style: TextStyle(fontFamily: 'Peyda'),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'هیچ مستند تصویری وجود ندارد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'با کلیک روی دکمه + در پایین صفحه، تصویر جدید اضافه کنید',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoResultState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_outlined,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'نتیجه‌ای یافت نشد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'هیچ مستند تصویری با عبارت "$_searchQuery" یافت نشد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                _filterDocuments('');
              },
              icon: const Icon(Icons.clear),
              label: const Text(
                'پاک کردن جستجو',
                style: TextStyle(fontFamily: 'Peyda'),
              ),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentList(bool isDark) {
    return Column(
      children: [
        if (_searchQuery.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_filteredDocuments.length} نتیجه',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.grey[600],
                  ),
                ),
                Text(
                  'جستجو: "$_searchQuery"',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.grey[600],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 80),
            itemCount: _filteredDocuments.length,
            itemBuilder: (context, index) {
              final doc = _filteredDocuments[index];
              return Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _buildDocumentCard(doc, isDark),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentCard(Map<String, dynamic> doc, bool isDark) {
    final String vehicleName = doc['vehicle_name'] ?? 'بدون نام';
    final String? description = doc['description'];
    final String? imageUrl = doc['file_path'];
    final String? createdAt = doc['created_at'];
    final bool isOwner = _isOwner(doc);
    final bool isPublic = doc['is_public'] == 1 || doc['is_public'] == true || doc['is_public'] == '1';

    String fullImageUrl = imageUrl ?? '';
    if (fullImageUrl.isNotEmpty && !fullImageUrl.startsWith('http')) {
      fullImageUrl = 'https://esalatcar.ir$fullImageUrl';
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _showImageViewer(fullImageUrl.isNotEmpty ? fullImageUrl : ''),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
              child: Stack(
                children: [
                  fullImageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: fullImageUrl,
                          width: 140,
                          height: 140,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            width: 140,
                            height: 140,
                            color: isDark ? Colors.grey[800] : Colors.grey[200],
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            width: 140,
                            height: 140,
                            color: isDark ? Colors.grey[800] : Colors.grey[200],
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.broken_image,
                                  size: 32,
                                  color: isDark ? Colors.grey[600] : Colors.grey[400],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'خطا',
                                  style: TextStyle(
                                    fontFamily: 'Peyda',
                                    fontSize: 10,
                                    color: isDark ? Colors.grey[600] : Colors.grey[400],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Container(
                          width: 140,
                          height: 140,
                          color: isDark ? Colors.grey[800] : Colors.grey[200],
                          child: Icon(
                            Icons.image_outlined,
                            size: 40,
                            color: isDark ? Colors.grey[600] : Colors.grey[400],
                          ),
                        ),
                  // ✅ نشانگر عمومی/محرمانه
                  if (!isPublic)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 12,
                              color: Colors.white,
                            ),
                            SizedBox(width: 2),
                            Text(
                              'محرمانه',
                              style: TextStyle(
                                fontFamily: 'Peyda',
                                fontSize: 8,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicleName,
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.grey[800],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  if (description != null && description.isNotEmpty) ...[
                    Text(
                      description,
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 13,
                        color: isDark ? Colors.white70 : Colors.grey[600],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (createdAt != null && createdAt.isNotEmpty)
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 12,
                          color: isDark ? Colors.white38 : Colors.grey[500],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(createdAt),
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            color: isDark ? Colors.white38 : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildActionButton(
                        label: 'اشتراک',
                        icon: Icons.share_outlined,
                        color: const Color(0xFF2457A8),
                        isDark: isDark,
                        onTap: () => _shareDocument(doc),
                      ),
                      if (fullImageUrl.isNotEmpty)
                        _buildActionButton(
                          label: 'مشاهده',
                          icon: Icons.visibility,
                          color: AppColors.primary,
                          isDark: isDark,
                          onTap: () => _showImageViewer(fullImageUrl),
                        ),
                      if (isOwner)
                        _buildActionButton(
                          label: 'حذف',
                          icon: Icons.delete_outline,
                          color: Colors.red,
                          isDark: isDark,
                          onTap: () => _deleteImage(doc['id']),
                        ),
                      if (!isPublic && !isOwner)
                        _buildActionButton(
                          label: 'محرمانه',
                          icon: Icons.lock_outline,
                          color: Colors.orange,
                          isDark: isDark,
                          onTap: () {},
                        ),
                    ],
                  ),
                ],
              ),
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
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: color.withOpacity(0.3),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateStr;
    }
  }

  Future<void> _deleteImage(int id) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف تصویر',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        content: const Text(
          'آیا از حذف این تصویر اطمینان دارید؟',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'انصراف',
              style: TextStyle(fontFamily: 'Peyda'),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _confirmDeleteImage(id);
            },
            child: const Text(
              'حذف',
              style: TextStyle(fontFamily: 'Peyda', color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteImage(int id) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=deleteImage'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {'id': id.toString()},
      );

      final data = jsonDecode(response.body);

      if (data['success'] == true) {
        _showSnackBar('✅ تصویر با موفقیت حذف شد', isError: false);
        _fetchDocuments();
      } else {
        _showSnackBar(data['message'] ?? 'خطا در حذف تصویر', isError: true);
      }
    } catch (e) {
      print('❌ Error deleting image: $e');
      _showSnackBar('خطا در ارتباط با سرور', isError: true);
    }
  }

  void _showImageViewer(String imageUrl) {
    if (imageUrl.isEmpty) {
      _showSnackBar('تصویر موجود نیست', isError: true);
      return;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'مشاهده تصویر',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.grey[800],
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => _launchImageUrl(imageUrl),
                          icon: Icon(
                            Icons.open_in_new,
                            color: isDark ? Colors.white : Colors.grey[600],
                            size: 22,
                          ),
                          tooltip: 'باز کردن در مرورگر',
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(
                            Icons.close,
                            color: isDark ? Colors.white : Colors.grey[600],
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                panEnabled: true,
                scaleEnabled: true,
                boundaryMargin: const EdgeInsets.all(20),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  height: MediaQuery.of(context).size.height * 0.6,
                  width: double.infinity,
                  placeholder: (context, url) => Container(
                    height: MediaQuery.of(context).size.height * 0.6,
                    color: isDark ? Colors.grey[800] : Colors.grey[200],
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: MediaQuery.of(context).size.height * 0.6,
                    color: isDark ? Colors.grey[800] : Colors.grey[200],
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.broken_image,
                          size: 64,
                          color: isDark ? Colors.grey[600] : Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'خطا در بارگذاری تصویر',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            color: isDark ? Colors.grey[600] : Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}

// ============================================================
// ✅ صفحه آپلود با تغییرات
// ============================================================
class _UploadPage extends StatefulWidget {
  final VoidCallback onUploadComplete;

  const _UploadPage({
    Key? key,
    required this.onUploadComplete,
  }) : super(key: key);

  @override
  State<_UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends State<_UploadPage> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  bool _isUploading = false;
  File? _selectedImage;
  final TextEditingController _vehicleNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  
  // ✅ تغییر محدودیت به 250 کیلوبایت
  static const int _maxFileSize = 250 * 1024; // 250 KB
  
  // ✅ متغیر برای وضعیت چک‌باکس نمایش عمومی
  bool _isPublic = true; // پیش‌فرض: عمومی

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    
    if (image != null) {
      File file = File(image.path);
      int fileSize = await file.length();
      
      print('📱 File size: $fileSize bytes (${(fileSize / 1024).toStringAsFixed(1)} KB)');
      
      // ✅ محدودیت 250 کیلوبایت
      if (fileSize > _maxFileSize) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '❌ حجم تصویر بیشتر از ۲۵۰ کیلوبایت است!\n'
              'لطفاً تصویر را کوچکتر کنید',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        return;
      }
      
      String extension = file.path.split('.').last.toLowerCase();
      List<String> allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      
      if (!allowedExtensions.contains(extension)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '❌ فرمت فایل مجاز نیست.\n'
              'فرمت‌های مجاز: JPEG, PNG, GIF, WEBP',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        return;
      }
      
      setState(() {
        _selectedImage = file;
      });
    }
  }

  Future<void> _uploadImage() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'لطفاً یک تصویر انتخاب کنید',
            style: TextStyle(fontFamily: 'Peyda'),
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
      return;
    }

    if (_vehicleNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'لطفاً نام خودرو را وارد کنید',
            style: TextStyle(fontFamily: 'Peyda'),
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$_apiUrl?action=uploadImage'),
      );

      if (sessionId != null) {
        request.headers['Cookie'] = 'PHPSESSID=$sessionId';
      }

      request.fields['vehicle_name'] = _vehicleNameController.text.trim();
      request.fields['description'] = _descriptionController.text.trim();
      
      // ✅ ارسال مقدار is_public به سرور
      request.fields['is_public'] = _isPublic ? '1' : '0';

      var stream = http.ByteStream(_selectedImage!.openRead());
      var length = await _selectedImage!.length();
      
      var multipartFile = http.MultipartFile(
        'image',
        stream, 
        length, 
        filename: 'doc_${DateTime.now().millisecondsSinceEpoch}.jpg'
      );
      request.files.add(multipartFile);

      var response = await request.send().timeout(const Duration(seconds: 30));
      var responseData = await response.stream.bytesToString();

      print('📱 uploadImage Response: $responseData');

      if (!responseData.trim().startsWith('{')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'خطای سرور: پاسخ نامعتبر',
              style: TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        setState(() => _isUploading = false);
        return;
      }

      final data = jsonDecode(responseData);

      if (data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isPublic 
                ? '✅ تصویر با موفقیت آپلود شد (عمومی)'
                : '✅ تصویر با موفقیت آپلود شد (محرمانه)',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        
        widget.onUploadComplete();
        Navigator.pop(context);
        
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              data['message'] ?? 'خطا در آپلود تصویر',
              style: const TextStyle(fontFamily: 'Peyda'),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        setState(() => _isUploading = false);
      }
    } catch (e) {
      print('❌ Error uploading image: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'خطا در ارتباط با سرور',
            style: TextStyle(fontFamily: 'Peyda'),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
      setState(() => _isUploading = false);
    }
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
          'افزودن مستند تصویری',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.close,
            color: isDark ? Colors.white : Colors.grey[700],
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _isUploading ? null : _pickImage,
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _selectedImage == null
                        ? (isDark ? Colors.white24 : Colors.grey.shade300)
                        : AppColors.primary,
                    width: 2,
                  ),
                ),
                child: _selectedImage != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(
                          _selectedImage!,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cloud_upload_outlined,
                            size: 60,
                            color: isDark ? Colors.white38 : Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'برای انتخاب تصویر لمس کنید',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 16,
                              color: isDark ? Colors.white38 : Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.orange.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 14,
                                  color: Colors.orange,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'حداکثر حجم: ۲۵۰ کیلوبایت',
                                  style: TextStyle(
                                    fontFamily: 'Peyda',
                                    fontSize: 12,
                                    color: Colors.orange,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            
            const SizedBox(height: 24),
            
            const Text(
              'نام خودرو',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _vehicleNameController,
              textDirection: TextDirection.rtl,
              enabled: !_isUploading,
              decoration: InputDecoration(
                hintText: 'مثال: پراید ۱۳۱',
                hintStyle: TextStyle(
                  fontFamily: 'Peyda',
                  color: isDark ? Colors.white38 : Colors.grey.shade400,
                ),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            const Text(
              'توضیحات (اختیاری)',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionController,
              textDirection: TextDirection.rtl,
              enabled: !_isUploading,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'توضیحات مربوط به تصویر...',
                hintStyle: TextStyle(
                  fontFamily: 'Peyda',
                  color: isDark ? Colors.white38 : Colors.grey.shade400,
                ),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            // ✅ چک‌باکس نمایش به همه کاربران
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _isPublic,
                    onChanged: _isUploading ? null : (value) {
                      setState(() {
                        _isPublic = value ?? true;
                      });
                    },
                    activeColor: AppColors.primary,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'نمایش به تمام کاربران',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : Colors.grey[800],
                          ),
                        ),
                        Text(
                          'در صورت فعال بودن، این تصویر برای همه کاربران قابل مشاهده است',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            // نمایش وضعیت محرمانه بودن
            if (!_isPublic)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.red.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 16,
                      color: Colors.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'این تصویر محرمانه ثبت می‌شود و فقط شما و ادمین می‌توانید آن را ببینید',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 12,
                          color: Colors.red[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            
            const SizedBox(height: 32),
            
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isUploading ? null : _uploadImage,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isUploading ? Colors.grey : AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isUploading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'در حال آپلود...',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      )
                    : const Text(
                        'آپلود تصویر',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.grey.shade800.withOpacity(0.3)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: isDark ? Colors.white54 : Colors.grey.shade700,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'راهنما:',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• حداکثر حجم مجاز: ۲۵۰ کیلوبایت\n'
                    '• فرمت‌های مجاز: JPEG, PNG, GIF, WEBP\n'
                    '• پس از آپلود، تصویر در لیست مستندات نمایش داده می‌شود\n'
                    '• تصاویر محرمانه فقط برای شما و ادمین قابل مشاهده است',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.grey.shade600,
                      height: 1.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}