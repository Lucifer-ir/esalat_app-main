// lib/screens/knowledge_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';

class KnowledgeScreen extends StatefulWidget {
  final String? initialFilter;

  const KnowledgeScreen({Key? key, this.initialFilter}) : super(key: key);

  @override
  State<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends State<KnowledgeScreen> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';
  
  List<Map<String, dynamic>> _knowledgeList = [];
  List<String> _categories = ['همه'];
  String _selectedCategory = 'همه';
  String _searchQuery = '';
  String _currentFilter = 'all';
  
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalItems = 0;
  final int _limit = 20;
  
  String? _currentUserId;
  bool _isAdmin = false;

  final List<String> _defaultCategories = [
    'عمومی',
    'آموزشی',
    'فنی',
    'قوانین',
    'اخبار',
    'بیمه',
    'خرید و فروش',
    'تعمیرات',
    'ایمنی',
    'تکنولوژی',
  ];

  @override
  void initState() {
    super.initState();
    _currentFilter = widget.initialFilter ?? 'all';
    _loadUserInfo();
    _fetchCategories();
    _fetchKnowledge();
  }

  Future<void> _loadUserInfo() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString('userId');
    String? role = prefs.getString('role');
    _isAdmin = role == 'admin';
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
        if (data['success'] == true && data['data'] != null) {
          List<String> cats = List<String>.from(data['data']);
          if (cats.isNotEmpty) {
            Set<String> allCategories = {..._defaultCategories, ...cats};
            setState(() {
              _categories = ['همه', ...allCategories.toList()..sort()];
            });
            return;
          }
        }
      }
      
      setState(() {
        _categories = ['همه', ..._defaultCategories];
      });
      
    } catch (e) {
      print('Error fetching categories: $e');
      setState(() {
        _categories = ['همه', ..._defaultCategories];
      });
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
      
      if (_currentFilter == 'my') {
        url += '&filter=my';
      }
      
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
          categories: _categories.where((c) => c != 'همه').toList(),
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
          isAdmin: _isAdmin,
          currentUserId: _currentUserId,
        ),
      ),
    );
  }

  void _toggleFilter() {
    setState(() {
      _currentFilter = _currentFilter == 'all' ? 'my' : 'all';
      _currentPage = 1;
    });
    _fetchKnowledge();
  }

  void _showRulesDialog() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '📋 قوانین و مقررات',
                      style: TextStyle(
                        fontFamily: 'B Titr',
                        fontSize: 18,
                        color: Colors.white,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRuleItem(
                        '1',
                        'محتوای مناسب',
                        'همه کاربران موظف به رعایت اخلاق در ثبت مطالب هستند. مطالب نامناسب، توهین‌آمیز یا غیرقانونی حذف خواهند شد.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '2',
                        'دقت در اطلاعات',
                        'اطلاعات ثبت شده باید دقیق و صحیح باشند. کاربران مسئول صحت اطلاعات ثبت شده خود هستند.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '3',
                        'احترام به دیگران',
                        'رعایت احترام به سایر کاربران و پرهیز از هرگونه توهین و بی‌احترامی الزامی است.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '4',
                        'عدم تکثیر مطالب',
                        'کپی‌برداری از مطالب دیگران بدون ذکر منبع ممنوع است و مطالب تکراری حذف خواهند شد.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '5',
                        'حذف توسط ادمین',
                        'ادمین حق حذف هر مطلب نامناسب را بدون اطلاع‌رسانی قبلی دارد.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '6',
                        'لایک و نظرات',
                        'لایک‌ها و نظرات باید با احترام و بدون توهین به دیگران باشند.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '7',
                        'مسئولیت محتوا',
                        'نظرات و مطالب ثبت شده توسط کاربران، بیانگر دیدگاه شخصی آنهاست و مسئولیت آن بر عهده خود کاربر است.',
                        isDark,
                      ),
                      _buildRuleItem(
                        '8',
                        'تغییر قوانین',
                        'اپلیکیشن اصالت خودرو حق تغییر قوانین را بدون اطلاع‌رسانی قبلی دارد.',
                        isDark,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              color: Colors.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'با استفاده از این بخش، شما قوانین و مقررات را پذیرفته‌اید.',
                                style: TextStyle(
                                  fontFamily: 'Peyda',
                                  fontSize: 13,
                                  color: Colors.orange,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text(
                            'متوجه شدم',
                            style: TextStyle(
                              fontFamily: 'Peyda',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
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
    );
  }

  Widget _buildRuleItem(String number, String title, String description, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                number,
                style: TextStyle(
                  fontFamily: 'Peyda',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontFamily: 'Peyda',
                    fontSize: 13,
                    color: isDark ? Colors.white70 : Colors.grey[600],
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);
      
      if (diff.inDays > 0) {
        if (diff.inDays == 1) return 'دیروز';
        return '${diff.inDays} روز پیش';
      } else if (diff.inHours > 0) {
        if (diff.inHours == 1) return 'یک ساعت پیش';
        return '${diff.inHours} ساعت پیش';
      } else if (diff.inMinutes > 0) {
        if (diff.inMinutes == 1) return 'یک دقیقه پیش';
        return '${diff.inMinutes} دقیقه پیش';
      } else {
        return 'همین الان';
      }
    } catch (e) {
      return dateStr;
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
              _currentFilter == 'my' ? Icons.person : Icons.person_outline,
              color: _currentFilter == 'my' ? AppColors.primary : (isDark ? Colors.white : Colors.grey[700]),
            ),
            onPressed: _toggleFilter,
            tooltip: _currentFilter == 'my' ? 'نمایش همه' : 'مقالات من',
          ),
          IconButton(
            icon: Icon(
              Icons.gavel_outlined,
              color: isDark ? Colors.white : Colors.grey[700],
            ),
            onPressed: _showRulesDialog,
            tooltip: 'قوانین و مقررات',
          ),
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
              Row(
                children: [
                  if (_currentFilter == 'my')
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'مقالات من',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 10,
                          color: AppColors.primary,
                        ),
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
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 16, // این Padding را هم افزایش دهید
            ),
            itemCount: _knowledgeList.length,
            itemBuilder: (context, index) {
              final item = _knowledgeList[index];
              return _buildKnowledgeCard(item, isDark, index);
            },
          ),
        ),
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
        // ============================================================
        // ✅ فاصله 80 پیکسل از پایین برای جلوگیری از تداخل با FAB
        // ============================================================
        const SizedBox(height: 80),
      ],
    );
  }
  // ============================================================
  // کارت دانستنی - بدون نام کاربر، بدون تعداد بازدید
  // ============================================================
  Widget _buildKnowledgeCard(Map<String, dynamic> item, bool isDark, int index) {
    final bool isOwner = _currentUserId != null && 
        _currentUserId == item['user_id']?.toString();
    final bool canDelete = isOwner || _isAdmin;
    final int likeCount = item['like_count'] ?? 0;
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
              // ردیف اول: دسته‌بندی و دکمه حذف
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // فقط دسته‌بندی (نام کاربر حذف شد)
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
              
              // عنوان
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
              
              // متن (خلاصه)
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
              
              // ردیف پایین: لایک و تاریخ (بدون بازدید)
              Row(
                children: [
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
              _currentFilter == 'my' ? Icons.person_off : Icons.lightbulb_outline,
              size: 72,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              _currentFilter == 'my' ? 'هیچ مقاله‌ای ثبت نکرده‌اید' : 'هیچ دانستنی وجود ندارد',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _currentFilter == 'my' 
                  ? 'اولین مقاله خود را ثبت کنید!' 
                  : 'اولین دانستنی را خودتان ثبت کنید!',
              style: TextStyle(
                fontFamily: 'Peyda',
                fontSize: 14,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            if (_currentFilter == 'my')
              OutlinedButton.icon(
                onPressed: _toggleFilter,
                icon: const Icon(Icons.arrow_back),
                label: const Text(
                  'نمایش همه دانستنی‌ها',
                  style: TextStyle(fontFamily: 'Peyda'),
                ),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              )
            else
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
  final List<String> categories;

  const _AddKnowledgePage({
    Key? key, 
    required this.onSave,
    required this.categories,
  }) : super(key: key);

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
  final TextEditingController _displayNameController = TextEditingController();
  
  bool _isLoading = false;
  bool _hideName = false;
  List<String> _categories = [];

  @override
  void initState() {
    super.initState();
    _categories = widget.categories;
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
        'user_display_name': _displayNameController.text.trim(),
        'hide_name': _hideName ? 1 : 0,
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

                  const Text(
                    'نام نمایشی (اختیاری)',
                    style: TextStyle(
                      fontFamily: 'Peyda',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _displayNameController,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'نامی که در کنار مقاله نمایش داده شود',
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

                  Row(
                    children: [
                      Checkbox(
                        value: _hideName,
                        onChanged: (value) {
                          setState(() {
                            _hideName = value ?? false;
                            if (_hideName) {
                              _displayNameController.clear();
                            }
                          });
                        },
                        activeColor: AppColors.primary,
                      ),
                      const Text(
                        'نام من نمایش داده نشود (ناشناس)',
                        style: TextStyle(
                          fontFamily: 'Peyda',
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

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
                      value: _categoryController.text.isNotEmpty && _categories.contains(_categoryController.text)
                          ? _categoryController.text
                          : null,
                      hint: const Text(
                        'انتخاب دسته‌بندی',
                        style: TextStyle(fontFamily: 'Peyda'),
                      ),
                      items: _categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(
                            category,
                            style: const TextStyle(fontFamily: 'Peyda'),
                          ),
                        );
                      }).toList(),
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
    _displayNameController.dispose();
    super.dispose();
  }
}

// ============================================================
// صفحه جزئیات دانستنی - بدون تصویر و بدون تعداد بازدید
// ============================================================
class _KnowledgeDetailPage extends StatefulWidget {
  final Map<String, dynamic> knowledge;
  final VoidCallback onDelete;
  final VoidCallback onLike;
  final bool isAdmin;
  final String? currentUserId;

  const _KnowledgeDetailPage({
    Key? key,
    required this.knowledge,
    required this.onDelete,
    required this.onLike,
    required this.isAdmin,
    required this.currentUserId,
  }) : super(key: key);

  @override
  State<_KnowledgeDetailPage> createState() => _KnowledgeDetailPageState();
}

class _KnowledgeDetailPageState extends State<_KnowledgeDetailPage> {
  final String _apiUrl = 'https://esalatcar.ir/api.php';

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);
      
      if (diff.inDays > 0) {
        if (diff.inDays == 1) return 'دیروز';
        return '${diff.inDays} روز پیش';
      } else if (diff.inHours > 0) {
        if (diff.inHours == 1) return 'یک ساعت پیش';
        return '${diff.inHours} ساعت پیش';
      } else if (diff.inMinutes > 0) {
        if (diff.inMinutes == 1) return 'یک دقیقه پیش';
        return '${diff.inMinutes} دقیقه پیش';
      } else {
        return 'همین الان';
      }
    } catch (e) {
      return dateStr;
    }
  }

  bool _isOwner() {
    String? ownerId = widget.knowledge['user_id']?.toString();
    return widget.currentUserId != null && ownerId == widget.currentUserId;
  }

  Future<void> _deleteKnowledge() async {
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
        body: jsonEncode({'id': widget.knowledge['id']}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ دانستنی با موفقیت حذف شد'),
              backgroundColor: Colors.green,
            ),
          );
          widget.onDelete();
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'خطا در حذف'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('خطا در ارتباط با سرور'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final knowledge = widget.knowledge;
    final createdAt = knowledge['created_at'] ?? '';
    final likeCount = knowledge['like_count'] ?? 0;
    final isLiked = (knowledge['user_liked'] ?? 0) == 1;
    final bool canDelete = _isOwner() || widget.isAdmin;

    // تعیین نام نمایشی
    String displayName = 'کاربر ناشناس';
    if (knowledge['hide_name'] == 0) {
      displayName = knowledge['user_display_name']?.isNotEmpty == true 
          ? knowledge['user_display_name'] 
          : (knowledge['user_name'] ?? 'کاربر');
    }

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
        actions: [
          if (canDelete)
            IconButton(
              icon: Icon(
                Icons.delete_outline,
                color: Colors.red.withOpacity(0.7),
              ),
              onPressed: _deleteKnowledge,
              tooltip: 'حذف',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // دسته‌بندی و نویسنده و تاریخ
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
                  'نویسنده: $displayName',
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

            // ✅ تصویر حذف شد

            // متن اصلی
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

            // ✅ فقط لایک - بازدید حذف شد
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  InkWell(
                    onTap: () {
                      widget.onLike();
                      setState(() {});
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}