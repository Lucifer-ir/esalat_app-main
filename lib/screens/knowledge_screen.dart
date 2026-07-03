// lib/screens/knowledge_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';

class KnowledgeScreen extends StatefulWidget {
  const KnowledgeScreen({Key? key}) : super(key: key);

  @override
  State<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends State<KnowledgeScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  List<Map<String, dynamic>> _knowledgeList = [];
  List<String> _categories = ['همه'];
  String _selectedCategory = 'همه';
  String _searchQuery = '';
  
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalItems = 0;
  final int _limit = 20;
  
  String? _currentUserId;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _fetchCategories();
    _fetchKnowledge();
  }

  Future<void> _loadUserInfo() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString('userId');
    // برای چک کردن ادمین بودن، می‌توانید از role استفاده کنید
    // _isAdmin = prefs.getString('role') == 'admin';
  }

  Future<void> _fetchCategories() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.get(
        Uri.parse('$_apiUrl?action=get_knowledge_categories'),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          List<String> cats = List<String>.from(data['data'] ?? []);
          setState(() {
            _categories = ['همه', ...cats];
          });
        }
      }
    } catch (e) {
      print('Error fetching categories: $e');
    }
  }

  Future<void> _fetchKnowledge() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = '';
    });

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      String url = '$_apiUrl?action=get_knowledge_list&page=$_currentPage&limit=$_limit';
      
      if (_selectedCategory != 'همه') {
        url += '&category=${Uri.encodeComponent(_selectedCategory)}';
      }
      if (_searchQuery.isNotEmpty) {
        url += '&search=${Uri.encodeComponent(_searchQuery)}';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          setState(() {
            _knowledgeList = List<Map<String, dynamic>>.from(data['data'] ?? []);
            _totalItems = data['total'] ?? 0;
            _totalPages = data['total_pages'] ?? 1;
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
            _hasError = true;
            _errorMessage = data['message'] ?? 'خطا در دریافت اطلاعات';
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
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'خطا در ارتباط با سرور';
      });
    }
  }

  Future<void> _likeKnowledge(int id) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=like_knowledge'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: jsonEncode({'id': id}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          // به‌روزرسانی لیست
          setState(() {
            int index = _knowledgeList.indexWhere((item) => item['id'] == id);
            if (index != -1) {
              _knowledgeList[index]['like_count'] = data['like_count'];
              _knowledgeList[index]['user_liked'] = data['liked'] ? 1 : 0;
            }
          });
        }
      }
    } catch (e) {
      print('Error liking knowledge: $e');
    }
  }

  Future<void> _deleteKnowledge(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف دانستنی',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        content: const Text(
          'آیا از حذف این دانستنی اطمینان دارید؟',
          style: TextStyle(fontFamily: 'Peyda'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'حذف',
              style: TextStyle(fontFamily: 'Peyda', color: Colors.white),
            ),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final response = await http.post(
        Uri.parse('$_apiUrl?action=delete_knowledge'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: jsonEncode({'id': id}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          _showSnackBar('✅ دانستنی با موفقیت حذف شد');
          _fetchKnowledge();
        } else {
          _showSnackBar(data['message'] ?? 'خطا در حذف', isError: true);
        }
      }
    } catch (e) {
      _showSnackBar('خطا در ارتباط با سرور', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Peyda', fontSize: 14),
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _navigateToAddKnowledge() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _AddKnowledgePage(
          onSave: () => _fetchKnowledge(),
        ),
        fullscreenDialog: true,
      ),
    );
  }

  void _showKnowledgeDetail(Map<String, dynamic> knowledge) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _KnowledgeDetailPage(
          knowledge: knowledge,
          onDelete: () => _fetchKnowledge(),
          onLike: () => _likeKnowledge(knowledge['id']),
        ),
      ),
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
          'دانستنی‌ها',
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
            onPressed: _fetchKnowledge,
            tooltip: 'بروزرسانی',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(110),
          child: Column(
            children: [
              _buildSearchBar(isDark),
              const SizedBox(height: 8),
              _buildCategoryFilter(isDark),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: _buildBody(isDark),
      floatingActionButton: _buildFloatingActionButton(isDark),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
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
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
            _currentPage = 1;
            _fetchKnowledge();
          },
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Peyda',
            fontSize: 14,
            color: isDark ? Colors.white : Colors.grey[800],
          ),
          decoration: InputDecoration(
            hintText: 'جستجو در دانستنی‌ها...',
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
                      setState(() {
                        _searchQuery = '';
                      });
                      _currentPage = 1;
                      _fetchKnowledge();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilter(bool isDark) {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = category == _selectedCategory;
          
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                category,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 12,
                  color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.grey[700]),
                ),
              ),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedCategory = category;
                });
                _currentPage = 1;
                _fetchKnowledge();
              },
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              selectedColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? AppColors.primary : (isDark ? Colors.grey[700]! : Colors.grey[300]!),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFloatingActionButton(bool isDark) {
    return FloatingActionButton(
      onPressed: _navigateToAddKnowledge,
      backgroundColor: AppColors.primary,
      child: const Icon(
        Icons.add,
        color: Colors.white,
        size: 30,
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_isLoading) {
      return _buildLoadingState(isDark);
    }

    if (_hasError) {
      return _buildErrorState(isDark);
    }

    if (_knowledgeList.isEmpty) {
      return _buildEmptyState(isDark);
    }

    return Column(
      children: [
        // نمایش تعداد نتایج
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_knowledgeList.length} مورد از $_totalItems',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 12,
                  color: isDark ? Colors.white54 : Colors.grey[600],
                ),
              ),
              if (_searchQuery.isNotEmpty)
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
            padding: const EdgeInsets.all(16),
            itemCount: _knowledgeList.length,
            itemBuilder: (context, index) {
              final item = _knowledgeList[index];
              return _buildKnowledgeCard(item, isDark, index);
            },
          ),
        ),
        // صفحه‌بندی
        if (_totalPages > 1)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_currentPage > 1)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _currentPage--;
                      });
                      _fetchKnowledge();
                    },
                    child: const Text(
                      'قبلی',
                      style: TextStyle(fontFamily: 'Peyda'),
                    ),
                  ),
                const SizedBox(width: 16),
                Text(
                  '$_currentPage از $_totalPages',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    color: isDark ? Colors.white70 : Colors.grey[700],
                  ),
                ),
                const SizedBox(width: 16),
                if (_currentPage < _totalPages)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _currentPage++;
                      });
                      _fetchKnowledge();
                    },
                    child: const Text(
                      'بعدی',
                      style: TextStyle(fontFamily: 'Peyda'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildKnowledgeCard(Map<String, dynamic> item, bool isDark, int index) {
    final bool isOwner = _currentUserId != null && 
        _currentUserId == item['user_id']?.toString();
    final bool canDelete = isOwner || _isAdmin;
    final int likeCount = item['like_count'] ?? 0;
    final int viewCount = item['view_count'] ?? 0;
    final bool isLiked = (item['user_liked'] ?? 0) == 1;
    final String createdAt = item['created_at'] ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showKnowledgeDetail(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            item['category'] ?? 'عمومی',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 10,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item['user_name'] ?? 'کاربر',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canDelete)
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: Colors.red.withOpacity(0.7),
                      ),
                      onPressed: () => _deleteKnowledge(item['id']),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item['title'] ?? 'بدون عنوان',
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
              Text(
                item['content'] ?? '',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  // لایک
                  InkWell(
                    onTap: () => _likeKnowledge(item['id']),
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_border,
                          size: 18,
                          color: isLiked ? Colors.red : (isDark ? Colors.white54 : Colors.grey[500]),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          likeCount.toString(),
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // بازدید
                  Row(
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: isDark ? Colors.white54 : Colors.grey[500],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        viewCount.toString(),
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    _formatDate(createdAt),
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 11,
                      color: isDark ? Colors.white38 : Colors.grey[400],
                    ),
                  ),
                ],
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
      final now = DateTime.now();
      final diff = now.difference(date);
      
      if (diff.inDays > 0) {
        return '${diff.inDays} روز پیش';
      } else if (diff.inHours > 0) {
        return '${diff.inHours} ساعت پیش';
      } else if (diff.inMinutes > 0) {
        return '${diff.inMinutes} دقیقه پیش';
      } else {
        return 'همین الان';
      }
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildLoadingState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 16),
          Text(
            'در حال بارگذاری...',
            style: TextStyle(
              fontFamily: 'Peyda',
              fontSize: 14,
              color: isDark ? Colors.white54 : Colors.grey[600],
            ),
          ),
        ],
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
              _errorMessage,
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _fetchKnowledge,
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
              Icons.lightbulb_outline,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'هیچ دانستنی وجود ندارد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'اولین دانستنی را خودتان ثبت کنید!',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _navigateToAddKnowledge,
              icon: const Icon(Icons.add),
              label: const Text(
                'ثبت دانستنی جدید',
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
}

// ============================================================
// صفحه افزودن دانستنی جدید
// ============================================================
class _AddKnowledgePage extends StatefulWidget {
  final VoidCallback onSave;

  const _AddKnowledgePage({Key? key, required this.onSave}) : super(key: key);

  @override
  State<_AddKnowledgePage> createState() => _AddKnowledgePageState();
}

class _AddKnowledgePageState extends State<_AddKnowledgePage> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  
  bool _isLoading = false;
  List<String> _categories = [];

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  Future<void> _fetchCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$_apiUrl?action=get_knowledge_categories'),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          setState(() {
            _categories = List<String>.from(data['data'] ?? []);
          });
        }
      }
    } catch (e) {
      print('Error: $e');
    }
  }

  Future<void> _saveKnowledge() async {
    if (_titleController.text.trim().isEmpty) {
      _showSnackBar('لطفاً عنوان را وارد کنید', isError: true);
      return;
    }
    if (_contentController.text.trim().isEmpty) {
      _showSnackBar('لطفاً متن دانستنی را وارد کنید', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? sessionId = prefs.getString('PHPSESSID');

      final Map<String, dynamic> data = {
        'title': _titleController.text.trim(),
        'content': _contentController.text.trim(),
        'category': _categoryController.text.trim().isNotEmpty 
            ? _categoryController.text.trim() 
            : 'عمومی',
        'tags': _tagsController.text.trim(),
        'image_url': _imageUrlController.text.trim(),
      };

      final response = await http.post(
        Uri.parse('$_apiUrl?action=save_knowledge'),
        headers: {
          'Content-Type': 'application/json',
          if (sessionId != null) 'Cookie': 'PHPSESSID=$sessionId',
        },
        body: jsonEncode(data),
      );

      final result = jsonDecode(response.body);

      if (result['success'] == true) {
        _showSnackBar('✅ دانستنی با موفقیت ثبت شد');
        widget.onSave();
        Navigator.pop(context);
      } else {
        _showSnackBar(result['message'] ?? 'خطا در ثبت', isError: true);
      }
    } catch (e) {
      _showSnackBar('خطا در ارتباط با سرور', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Peyda', fontSize: 14),
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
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
          'ثبت دانستنی جدید',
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
        actions: [
          if (!_isLoading)
            TextButton(
              onPressed: _saveKnowledge,
              child: const Text(
                'ذخیره',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // عنوان
                  const Text(
                    'عنوان',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleController,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'عنوان دانستنی را وارد کنید',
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

                  // متن
                  const Text(
                    'متن دانستنی',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _contentController,
                    textDirection: TextDirection.rtl,
                    maxLines: 8,
                    decoration: InputDecoration(
                      hintText: 'متن دانستنی را وارد کنید...',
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

                  // دسته‌بندی
                  const Text(
                    'دسته‌بندی',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonFormField<String>(
                      value: _categoryController.text.isNotEmpty 
                          ? _categoryController.text 
                          : null,
                      hint: const Text(
                        'انتخاب دسته‌بندی',
                        style: TextStyle(fontFamily: 'Peyda'),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'عمومی',
                          child: Text('عمومی', style: TextStyle(fontFamily: 'Peyda')),
                        ),
                        ..._categories.map((category) {
                          return DropdownMenuItem(
                            value: category,
                            child: Text(category, style: const TextStyle(fontFamily: 'Peyda')),
                          );
                        }).toList(),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _categoryController.text = value ?? '';
                        });
                      },
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // برچسب‌ها (Tags)
                  const Text(
                    'برچسب‌ها (اختیاری)',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _tagsController,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'مثال: آموزش، فنی، خودرو',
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

                  // لینک تصویر
                  const Text(
                    'لینک تصویر (اختیاری)',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _imageUrlController,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'https://example.com/image.jpg',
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
                  const SizedBox(height: 32),

                  // دکمه ذخیره
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _saveKnowledge,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'ثبت دانستنی',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _categoryController.dispose();
    _tagsController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }
}

// ============================================================
// صفحه جزئیات دانستنی
// ============================================================
class _KnowledgeDetailPage extends StatefulWidget {
  final Map<String, dynamic> knowledge;
  final VoidCallback onDelete;
  final VoidCallback onLike;

  const _KnowledgeDetailPage({
    Key? key,
    required this.knowledge,
    required this.onDelete,
    required this.onLike,
  }) : super(key: key);

  @override
  State<_KnowledgeDetailPage> createState() => _KnowledgeDetailPageState();
}

class _KnowledgeDetailPageState extends State<_KnowledgeDetailPage> {
  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final knowledge = widget.knowledge;
    final createdAt = knowledge['created_at'] ?? '';
    final likeCount = knowledge['like_count'] ?? 0;
    final viewCount = knowledge['view_count'] ?? 0;
    final isLiked = (knowledge['user_liked'] ?? 0) == 1;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'جزئیات دانستنی',
          style: TextStyle(
            fontFamily: 'Peyda',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // دسته‌بندی و اطلاعات
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    knowledge['category'] ?? 'عمومی',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'نویسنده: ${knowledge['user_name'] ?? 'کاربر'}',
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.grey[600],
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDate(createdAt),
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 12,
                    color: isDark ? Colors.white38 : Colors.grey[400],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // عنوان
            Text(
              knowledge['title'] ?? 'بدون عنوان',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 16),

            // برچسب‌ها
            if (knowledge['tags'] != null && knowledge['tags'].toString().isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: knowledge['tags'].toString().split(',').map((tag) {
                  final trimmed = tag.trim();
                  if (trimmed.isEmpty) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '#$trimmed',
                      style: TextStyle(
                        fontFamily: 'Peyda',
                        fontSize: 12,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 16),

            // تصویر
            if (knowledge['image_url'] != null && knowledge['image_url'].toString().isNotEmpty)
              Container(
                width: double.infinity,
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  image: DecorationImage(
                    image: NetworkImage(knowledge['image_url']),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (knowledge['image_url'] != null && knowledge['image_url'].toString().isNotEmpty)
              const SizedBox(height: 16),

            // متن
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                knowledge['content'] ?? '',
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 15,
                  height: 1.8,
                  color: isDark ? Colors.white70 : Colors.grey[700],
                ),
                textAlign: TextAlign.justify,
              ),
            ),
            const SizedBox(height: 16),

            // آمار
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // لایک
                  InkWell(
                    onTap: () {
                      widget.onLike();
                      setState(() {
                        // به‌روزرسانی محلی
                      });
                    },
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_border,
                          color: isLiked ? Colors.red : (isDark ? Colors.white54 : Colors.grey[500]),
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$likeCount',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : Colors.grey[800],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'لایک',
                          style: TextStyle(
                            fontFamily: 'Peyda',
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // بازدید
                  Row(
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        color: isDark ? Colors.white54 : Colors.grey[500],
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$viewCount',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.grey[800],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'بازدید',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);
      
      if (diff.inDays > 0) {
        return '${diff.inDays} روز پیش';
      } else if (diff.inHours > 0) {
        return '${diff.inHours} ساعت پیش';
      } else if (diff.inMinutes > 0) {
        return '${diff.inMinutes} دقیقه پیش';
      } else {
        return 'همین الان';
      }
    } catch (e) {
      return dateStr;
    }
  }
}