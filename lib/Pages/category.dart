import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/product.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/check/order_history.dart';
import 'package:saudi/models/category_model.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

// Placeholder for the FeedPage widget
class FeedPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Feed')),
      body: Center(child: Text('Feed Page')),
    );
  }
}

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late Future<List<Category>> futureCategories;
  List<int> cartIds = [];
  double total = 0.0;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _debounce;

  // Define shopId (replace with actual logic or fetch from SharedPreferences)
  static const String shopId = '1'; // Example value, adjust as needed

  @override
  void initState() {
    super.initState();
    print('initState called');
    futureCategories = fetchCategories();
    _loadCartFromStorage();
    _searchController.addListener(() {
      if (_debounce?.isActive ?? false) _debounce!.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () {
        setState(() {
          _searchQuery = _searchController.text;
        });
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Load cart data from SharedPreferences
  Future<void> _loadCartFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCartIds = prefs.getStringList('cart_ids');
    final savedTotal = prefs.getDouble('cart_total') ?? 0.0;

    setState(() {
      cartIds = savedCartIds?.map(int.parse).toList() ?? [];
      total = savedTotal;
    });
  }

  Future<List<Category>> fetchCategories() async {
    print('Fetching categories from API');
    String url =
        'https://baqala.api.socialseller.in/api/categories?shopid=$shopId&all=true';
    print('Fetching categories from: $url');

    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              print('API request timed out');
              throw Exception('Request timed out');
            },
          );

      print('API response status code: ${response.statusCode}');
      print('Raw API response: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);

        // Handle different response structures (items, data, or categories)
        final List<dynamic> items =
            responseData['items'] ??
            responseData['data'] ??
            (responseData.containsKey('categories')
                ? responseData['categories']
                : []);

        if (items.isEmpty) {
          print('No categories found in response');
          return [];
        }

        print('Parsed JSON items: $items');

        // Filter out invalid items
        final validData = items
            .asMap()
            .entries
            .where((entry) {
              final json = entry.value;
              if (json == null || json is! Map<String, dynamic>) {
                print('Skipping invalid item at index ${entry.key}: $json');
                return false;
              }
              // Check for required fields (allow null image as fallback)
              if (json['name'] == null || json['id'] == null) {
                print(
                  'Skipping item with missing required fields at index ${entry.key}: $json',
                );
                return false;
              }
              return true;
            })
            .map((entry) => entry.value)
            .toList();

        print('Valid JSON items after filtering: $validData');
        return validData.map((json) {
          print('Processing JSON item: $json');
          return Category.fromJson(json);
        }).toList();
      } else {
        print('Failed to load categories. Status code: ${response.statusCode}');
        throw Exception('Failed to load categories: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching categories: $e');
      throw Exception('Failed to fetch categories: $e');
    }
  }

  Future<void> _launchPhoneCall(String phoneNumber) async {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final bool isArabic = !languageProvider.isEnglish;
    final Uri url = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic ? 'لا يمكن الاتصال' : 'Cannot launch phone call',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _launchWhatsApp(String phoneNumber) async {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final bool isArabic = !languageProvider.isEnglish;
    final String whatsappUrl = 'https://wa.me/$phoneNumber';
    print('Attempting to launch WhatsApp with URL: $whatsappUrl');
    try {
      await launchUrl(
        Uri.parse(whatsappUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      print('Failed to launch WhatsApp: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'واتساب غير مثبت أو هناك مشكلة'
                : 'WhatsApp not installed or an issue occurred',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Filter categories based on search query
  List<Category> _filterCategories(
    List<Category> categories,
    String query,
    bool isEnglish,
  ) {
    print('Filtering categories, query: $query, isEnglish: $isEnglish');
    if (query.isEmpty) return categories;
    return categories.where((category) {
      final name = isEnglish
          ? (category.name.isNotEmpty ? category.name : '')
          : (category.name_ar?.isNotEmpty == true ? category.name_ar! : '');
      print('Checking category: $name');
      return name.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    print('Building CategoryScreen, isArabic: $isArabic');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton(
              shape: const CircleBorder(),
              onPressed: () => _launchPhoneCall('+96551008911'),
              child: const Icon(Icons.call, color: Colors.white),
              backgroundColor: Colors.black87,
              tooltip: isArabic ? 'اتصل' : 'Call',
            ),
            const SizedBox(height: 16),
            FloatingActionButton(
              shape: const CircleBorder(),
              onPressed: () => _launchWhatsApp('+96551008911'),
              child: Image.asset(
                'assets/WhatsApp.png',
                width: 30,
                height: 30,
                color: Colors.white,
              ),
              backgroundColor: Colors.green,
              tooltip: isArabic ? 'واتساب' : 'WhatsApp',
            ),
          ],
        ),
        backgroundColor: Colors.white,
        drawer: Drawer(
          backgroundColor: Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            children: <Widget>[
              DrawerHeader(
                decoration: const BoxDecoration(color: Colors.black),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      width: 100,
                      height: 80,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 100,
                        height: 80,
                        color: Colors.grey[300],
                        child: const Icon(Icons.store, size: 50),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isArabic ? 'بقالة' : 'Baqala',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: Text(isArabic ? 'سجل الطلبات' : 'Order history'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => HistPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.shopping_cart),
                title: Text(isArabic ? 'السلة' : 'Cart'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => CartPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.group_add),
                title: Text(isArabic ? 'طلب الانضمام' : 'Request to join'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ApplicationPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.contact_mail),
                title: Text(isArabic ? 'اتصل بنا' : 'Contact us'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ContactFormPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(isArabic ? 'English' : 'عربي'),
                onTap: () {
                  Navigator.pop(context);
                  languageProvider.toggleLanguage();
                },
              ),
              ListTile(
                leading: const Icon(Icons.exit_to_app),
                title: Text(isArabic ? 'خروج' : 'Exit'),
                onTap: () {
                  Navigator.pop(context);
                  SystemNavigator.pop();
                },
              ),
            ],
          ),
        ),
        appBar: AppBar(
          backgroundColor: Colors.grey[200],
          surfaceTintColor: Colors.grey[200],
          title: Text(isArabic ? 'الفئات' : 'Categories'),
          actions: [
            GestureDetector(
              onTap: () {
                print('Cart icon tapped, cartIds: $cartIds, total: $total');
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CartPage()),
                ).then((_) {
                  // Refresh cart data when returning from CartPage
                  _loadCartFromStorage();
                });
              },
              child: Stack(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 30.0, bottom: 10, top: 10),
                    child: Icon(Icons.shopping_cart),
                  ),
                  if (cartIds.isNotEmpty)
                    Positioned(
                      left: 20,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.grey,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${cartIds.length}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  if (cartIds.isNotEmpty)
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${total.toStringAsFixed(3)}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                print('Back arrow icon tapped');
                Navigator.pop(context);
              },
              child: Icon(
                isArabic ? Icons.arrow_back : Icons.arrow_forward,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 8),
          ],
          elevation: 1,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: TextFormField(
                controller: _searchController,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  labelText: isArabic ? 'بحث' : 'Search',
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.grey[200],
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                ),
                onChanged: (value) {
                  if (_debounce?.isActive ?? false) _debounce!.cancel();
                  _debounce = Timer(const Duration(milliseconds: 300), () {
                    setState(() {
                      _searchQuery = value;
                    });
                  });
                },
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Category>>(
                future: futureCategories,
                builder: (context, snapshot) {
                  print('FutureBuilder state: ${snapshot.connectionState}');
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    print('FutureBuilder: Waiting for data');
                    return const Center(child: CircularProgressIndicator());
                  } else if (snapshot.hasError) {
                    print('FutureBuilder error: ${snapshot.error}');
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isArabic
                                ? 'خطأ: ${snapshot.error}'
                                : 'Error: ${snapshot.error}',
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: () {
                              print('Retry button pressed');
                              setState(() {
                                futureCategories = fetchCategories();
                              });
                            },
                            child: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
                          ),
                        ],
                      ),
                    );
                  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    print('FutureBuilder: No data or empty data');
                    return Center(
                      child: Text(
                        isArabic
                            ? 'لا توجد فئات متاحة'
                            : 'No categories available',
                      ),
                    );
                  } else {
                    final categories = _filterCategories(
                      snapshot.data!,
                      _searchQuery,
                      languageProvider.isEnglish,
                    );
                    print(
                      'FutureBuilder: Categories loaded, count: ${categories.length}',
                    );
                    if (categories.isEmpty) {
                      print('Categories list is empty after filtering');
                      return Center(
                        child: Text(
                          isArabic
                              ? 'لا توجد فئات صالحة'
                              : 'No valid categories available',
                        ),
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 5,
                            childAspectRatio: 1,
                          ),
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final item = categories[index];
                        print(
                          'Building GridView item $index: ${item.name}, ID: ${item.id}, Image: ${item.image}',
                        );
                        return GestureDetector(
                          onTap: () {
                            print(
                              'Tapped category: ${item.name} (ID: ${item.id})',
                            );
                            int parsedId;
                            try {
                              parsedId = int.parse(item.id);
                            } catch (e) {
                              print('Error parsing category ID ${item.id}: $e');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isArabic
                                        ? 'معرف الفئة غير صالح لـ ${item.name}'
                                        : 'Invalid category ID for ${item.name}',
                                  ),
                                ),
                              );
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    ProductGridPage(categoryId: parsedId),
                              ),
                            ).then((_) {
                              // Refresh cart data when returning from ProductGridPage
                              _loadCartFromStorage();
                            });
                          },
                          child: Column(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.black),
                                ),
                                child: Image.network(
                                  item.image.isNotEmpty
                                      ? item.image
                                      : 'https://via.placeholder.com/60',
                                  width: double.infinity,
                                  height: 100,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    print(
                                      'Image load error for ${item.image}: $error',
                                    );
                                    return Container(
                                      color: Colors.grey,
                                      width: double.infinity,
                                      height: 100,
                                      child: const Icon(Icons.error),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isArabic
                                    ? (item.name_ar?.isNotEmpty == true
                                          ? item.name_ar!
                                          : 'غير معروف')
                                    : (item.name.isNotEmpty
                                          ? item.name
                                          : 'Unknown'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
