import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/order_history.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/Pages/language_provider.dart';

class Product {
  final int id;
  final String name;
  final String? name_ar;
  final double price;
  final int categoryId;
  final int stock;
  final String? image;
  final String? description;

  Product({
    required this.id,
    required this.name,
    this.name_ar,
    required this.price,
    required this.categoryId,
    required this.stock,
    this.image,
    this.description,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id:
          json['id'] as int? ??
          int.tryParse(json['id']?.toString() ?? '0') ??
          0,
      name: json['name'] as String? ?? 'Unknown Product',
      name_ar: json['name_ar'] as String?,
      price:
          (json['price'] as num?)?.toDouble() ??
          double.tryParse(json['price']?.toString() ?? '0.0') ??
          0.0,
      categoryId:
          json['category_id'] as int? ??
          json['categoryId'] as int? ??
          int.tryParse(json['category_id']?.toString() ?? '0') ??
          0,
      stock:
          json['stock'] as int? ??
          int.tryParse(json['stock']?.toString() ?? '0') ??
          0,
      image: json['image'] as String?,
      description: json['description'] as String?,
    );
  }
}

class ProductGridPage extends StatefulWidget {
  final int categoryId;
  final int? shopId;
  final String? governorateId;
  final String? areaId;
  final String? blockId;

  const ProductGridPage({
    super.key,
    required this.categoryId,
    this.shopId,
    this.governorateId,
    this.areaId,
    this.blockId,
  });

  @override
  _ProductGridPageState createState() => _ProductGridPageState();
}

class _ProductGridPageState extends State<ProductGridPage> {
  late Future<List<Product>> futureProducts;
  List<Map<String, dynamic>> cartItems = [];
  double total = 0.0;
  String? _token;
  static const String _apiBaseUrl = 'https://baqala.api.socialseller.in';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    futureProducts = fetchProducts();
    _loadCartFromStorage();
    _saveLocationFilters();
    _searchController.addListener(() {
      if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 300), () {
        setState(() {
          _searchQuery = _searchController.text;
        });
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _saveLocationFilters() async {
    final prefs = await SharedPreferences.getInstance();
    if (widget.governorateId != null) {
      await prefs.setString('governorate_id', widget.governorateId!);
    }
    if (widget.areaId != null) {
      await prefs.setString('area_id', widget.areaId!);
    }
    if (widget.blockId != null) {
      await prefs.setString('block_id', widget.blockId!);
    }
  }

  Future<void> _loadCartFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    print('Loaded token: $_token');

    final savedCartItems = prefs.getString('local_cart_items');
    if (savedCartItems != null) {
      try {
        cartItems = (json.decode(savedCartItems) as List)
            .cast<Map<String, dynamic>>()
            .map(
              (item) => {
                'id': item['id']?.toString() ?? 'local_${item['productId']}',
                'productId': item['productId']?.toString() ?? '',
                'name': item['name']?.toString() ?? 'Unknown Product',
                'name_ar': item['name_ar']?.toString() ?? 'غير معروف',
                'price': item['price'] is num
                    ? (item['price'] as num).toDouble()
                    : double.tryParse(item['price']?.toString() ?? '0.0') ??
                          0.0,
                'qty': item['qty'] is int
                    ? item['qty']
                    : int.tryParse(item['qty']?.toString() ?? '1') ?? 1,
                'image': item['image']?.toString() ?? '',
                'stock': item['stock'] is int
                    ? item['stock']
                    : int.tryParse(item['stock']?.toString() ?? '0') ?? 0,
              },
            )
            .toList();
        total = prefs.getDouble('cart_total') ?? 0.0;
        print(
          'Loaded ${cartItems.length} cart items from local storage, total: $total',
        );
        setState(() {});
      } catch (e) {
        print('Error parsing local_cart_items: $e');
      }
    }
  }

  Future<void> _saveCartToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_cart_items', json.encode(cartItems));
    await prefs.setDouble('cart_total', total);
    await prefs.setStringList(
      'cart_ids',
      cartItems.map((item) => item['productId'].toString()).toList(),
    );
    await prefs.setString(
      'product_quantities',
      json.encode(
        Map.fromEntries(
          cartItems.map(
            (item) => MapEntry(item['productId'].toString(), item['qty']),
          ),
        ),
      ),
    );
    print('Saved ${cartItems.length} cart items to storage, total: $total');
  }

  Future<void> _launchPhoneCall(String phoneNumber) async {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final bool isArabic = !languageProvider.isEnglish;

    // Clean the phone number
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri url = Uri(scheme: 'tel', path: cleanNumber);

    try {
      if (await canLaunchUrl(url)) {
        final bool launched = await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );

        if (!launched) {
          _showSnackbar(
            message: isArabic
                ? 'فشل بدء المكالمة. حاول مرة أخرى'
                : 'Failed to initiate call. Please try again',
            isError: true,
          );
        }
      } else {
        try {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } catch (e) {
          _showSnackbar(
            message: isArabic
                ? 'لا يمكن إجراء المكالمات على هذا الجهاز'
                : 'Cannot make calls on this device',
            isError: true,
          );
        }
      }
    } catch (e) {
      print('Error launching phone call: $e');
      _showSnackbar(
        message: isArabic
            ? 'حدث خطأ أثناء محاولة الاتصال'
            : 'An error occurred while trying to call',
        isError: true,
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
    try {
      await launchUrl(
        Uri.parse(whatsappUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      _showSnackbar(
        message: isArabic
            ? 'واتساب غير مثبت أو هناك مشكلة'
            : 'WhatsApp not installed or an issue occurred',
        isError: true,
      );
    }
  }

  Future<void> _clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    _token = null;
    setState(() {});
    print('Token cleared');
  }

  Future<List<Product>> fetchProducts() async {
    try {
      String url = '$_apiBaseUrl/api/products';
      Map<String, String> queryParams = {
        'categoryId': widget.categoryId.toString(),
        'status': 'active',
      };
      if (widget.shopId != null) {
        queryParams['shopId'] = widget.shopId.toString();
      }
      url += '?' + Uri(queryParameters: queryParams).query;

      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      );

      print('API Response Status: ${response.statusCode}');
      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);
        List<dynamic> items = data is Map<String, dynamic>
            ? (data['data'] ?? data['items'] ?? [])
            : (data is List ? data : []);
        final products = items
            .asMap()
            .entries
            .where(
              (entry) =>
                  entry.value != null &&
                  entry.value is Map<String, dynamic> &&
                  entry.value['status']?.toString().toLowerCase() == 'active',
            )
            .map((entry) {
              final item = entry.value as Map<String, dynamic>;
              final cleanedJson = {
                'id': item['id'] is int
                    ? item['id']
                    : int.tryParse(item['id']?.toString() ?? '0') ?? 0,
                'name': item['name']?.toString() ?? 'Unknown Product',
                'name_ar': item['name_ar']?.toString(),
                'price': item['price'] is num
                    ? item['price'].toDouble()
                    : double.tryParse(item['price']?.toString() ?? '0.0') ??
                          0.0,
                'categoryId': item['category_id'] ?? item['categoryId'] is int
                    ? item['category_id'] ?? item['categoryId']
                    : int.tryParse(
                            (item['category_id'] ?? item['categoryId'])
                                    ?.toString() ??
                                '0',
                          ) ??
                          0,
                'stock': item['stock'] is int
                    ? item['stock']
                    : int.tryParse(item['stock']?.toString() ?? '0') ?? 0,
                'image': item['image']?.toString(),
                'description': item['description']?.toString(),
              };
              return Product.fromJson(cleanedJson);
            })
            .toList();
        print('Fetched ${products.length} active products');
        return products;
      } else {
        throw Exception('Failed to load products: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching products: $e');
      rethrow;
    }
  }

  // LOCAL CART ONLY - NO API CALLS
  void updateQty(Product product, int change) async {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final isArabic = !languageProvider.isEnglish;
    final productId = product.id.toString();

    final existingItemIndex = cartItems.indexWhere(
      (item) => item['productId'] == productId,
    );
    final currentQty = existingItemIndex >= 0
        ? cartItems[existingItemIndex]['qty'] as int
        : 0;
    final newQty = currentQty + change;

    if (change > 0 && product.stock <= currentQty) {
      _showSnackbar(
        message: isArabic
            ? 'الكمية المطلوبة تتجاوز المخزون المتاح'
            : 'Requested quantity exceeds available stock',
        isError: true,
      );
      return;
    }
    if (newQty < 0) {
      _showSnackbar(
        message: isArabic ? 'لا يمكن إزالة العنصر' : 'Cannot remove item',
        isError: true,
      );
      return;
    }

    // ONLY UPDATE LOCAL CART - NO API CALLS
    setState(() {
      if (newQty == 0) {
        if (existingItemIndex >= 0) {
          cartItems.removeAt(existingItemIndex);
        }
      } else {
        if (existingItemIndex >= 0) {
          cartItems[existingItemIndex]['qty'] = newQty;
        } else {
          cartItems.add({
            'id': 'local_${product.id}',
            'productId': productId,
            'name': product.name,
            'name_ar': product.name_ar ?? 'غير معروف',
            'price': product.price,
            'qty': newQty,
            'image': product.image ?? '',
            'stock': product.stock,
          });
        }
      }
      total = cartItems.fold(
        0.0,
        (sum, item) => sum + (item['price'] as double) * (item['qty'] as int),
      );
    });

    // Save to local storage only
    await _saveCartToStorage();

    print(
      'Local cart updated - ProductId: $productId, Quantity: $newQty, Total: $total',
    );

    _showSnackbar(
      message: newQty > currentQty
          ? (isArabic ? 'تم إضافة العنصر إلى السلة' : 'Item added to cart')
          : (isArabic ? 'تم تحديث السلة' : 'Cart updated'),
      isError: false,
    );
  }

  void _showSnackbar({required String message, required bool isError}) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<Product> _filterProducts(
    List<Product> products,
    String query,
    bool isEnglish,
  ) {
    if (query.isEmpty) return products;
    return products.where((product) {
      final name = isEnglish ? product.name : (product.name_ar ?? product.name);
      return name.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        floatingActionButton: Padding(
          padding: const EdgeInsets.symmetric(vertical: 50.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton(
                shape: const CircleBorder(),
                onPressed: () => _launchPhoneCall('+96551008911'),
                child: const Icon(Icons.call, color: Colors.white),
                backgroundColor: Colors.black87,
                tooltip: isArabic ? 'اتصل' : 'Call',
              ),
              const SizedBox(height: 14),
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
                  ).then((_) => _loadCartFromStorage());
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
          title: Text(isArabic ? 'المنتجات' : 'Products'),
          actions: [
            GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CartPage()),
                );
                _loadCartFromStorage();
              },
              child: Stack(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 30.0, bottom: 10, top: 10),
                    child: Icon(Icons.shopping_cart),
                  ),
                  if (cartItems.isNotEmpty)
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
                          "${cartItems.length}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  if (cartItems.isNotEmpty)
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
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ContactFormPage()),
                );
              },
              child: const Icon(Icons.call, color: Colors.black),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () => Navigator.pop(context),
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
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Product>>(
                future: futureProducts,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (snapshot.hasError) {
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
                            onPressed: () => setState(
                              () => futureProducts = fetchProducts(),
                            ),
                            child: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
                          ),
                        ],
                      ),
                    );
                  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Text(
                        isArabic
                            ? 'لا توجد منتجات متاحة'
                            : 'No products available',
                      ),
                    );
                  } else {
                    final products = snapshot.data!
                        .where(
                          (product) => product.categoryId == widget.categoryId,
                        )
                        .toList();
                    final filteredProducts = _filterProducts(
                      products,
                      _searchQuery,
                      languageProvider.isEnglish,
                    );

                    if (filteredProducts.isEmpty) {
                      return Center(
                        child: Text(
                          isArabic
                              ? 'لا توجد منتجات في هذه الفئة'
                              : 'No products in this category',
                        ),
                      );
                    }

                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 5,
                            childAspectRatio: 0.52,
                          ),
                      itemCount: filteredProducts.length,
                      itemBuilder: (context, index) {
                        final product = filteredProducts[index];
                        final cartItemIndex = cartItems.indexWhere(
                          (item) => item['productId'] == product.id.toString(),
                        );
                        final currentQty = cartItemIndex >= 0
                            ? cartItems[cartItemIndex]['qty'] as int
                            : 0;

                        return Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(8),
                            ),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Column(
                            children: [
                              // Product Image
                              Expanded(
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                    ),
                                    child:
                                        product.image != null &&
                                            product.image!.isNotEmpty
                                        ? Image.network(
                                            product.image!,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (
                                                  context,
                                                  error,
                                                  stackTrace,
                                                ) => Container(
                                                  color: Colors.grey[300],
                                                  child: const Icon(
                                                    Icons.image_not_supported,
                                                    color: Colors.grey,
                                                    size: 50,
                                                  ),
                                                ),
                                          )
                                        : Container(
                                            color: Colors.grey[300],
                                            child: const Icon(
                                              Icons.image_not_supported,
                                              color: Colors.grey,
                                              size: 50,
                                            ),
                                          ),
                                  ),
                                ),
                              ),

                              // Product Name and Price Section
                              Container(
                                width: double.infinity,
                                constraints: const BoxConstraints(
                                  minHeight: 60,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isArabic
                                          ? (product.name_ar?.isNotEmpty == true
                                                ? product.name_ar!
                                                : 'غير معروف')
                                          : (product.name.isNotEmpty
                                                ? product.name
                                                : 'Unknown'),
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        height: 1.3,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${product.price.toStringAsFixed(3)} KWD',
                                      style: TextStyle(
                                        color: Colors.green[700],
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Quantity Controls
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: const BorderRadius.vertical(
                                    bottom: Radius.circular(8),
                                  ),
                                ),
                                height: 35,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    GestureDetector(
                                      onTap: () => updateQty(product, -1),
                                      child: Container(
                                        height: double.infinity,
                                        width: 40,
                                        decoration: BoxDecoration(
                                          color: currentQty > 0
                                              ? const Color.fromARGB(
                                                  137,
                                                  192,
                                                  190,
                                                  190,
                                                )
                                              : Colors.grey[400],
                                          borderRadius: const BorderRadius.only(
                                            bottomLeft: Radius.circular(8),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.remove,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '$currentQty',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => updateQty(product, 1),
                                      child: Container(
                                        height: double.infinity,
                                        width: 40,
                                        decoration: BoxDecoration(
                                          color: product.stock > currentQty
                                              ? const Color.fromARGB(
                                                  137,
                                                  173,
                                                  172,
                                                  172,
                                                )
                                              : Colors.grey[400],
                                          borderRadius: const BorderRadius.only(
                                            bottomRight: Radius.circular(8),
                                          ),
                                        ),
                                        child: const Icon(Icons.add, size: 16),
                                      ),
                                    ),
                                  ],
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
            if (cartItems.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10.0,
                  vertical: 8.0,
                ),
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isArabic
                          ? 'إجمالي السلة: ${total.toStringAsFixed(3)} د.ك'
                          : 'Cart Total: ${total.toStringAsFixed(3)} KWD',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => CartPage()),
                        ).then((_) => _loadCartFromStorage());
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        isArabic ? 'عرض السلة' : 'View Cart',
                        style: const TextStyle(color: Colors.white),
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
