import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:async'; // Added for Timer in simulator logic

// Replace 'package:saudi/...' with your actual file paths
import 'package:saudi/check/Phoneauth.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/Pages/language_provider.dart';

// --- DATA MODELS (WITH LOCAL ID UTILITY) ---

class OrderWithItems {
  final int id;
  final int userId;
  final double totalAmount;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final User user;
  final List<OrderItem> items;
  final String? customerName;
  final String? customerPhone;
  final String? customerArea;
  final String? customerAddress;

  // 💡 NEW: Utility to generate a temporary unique ID for local orders
  static int generateTemporaryId() {
    // Use a negative timestamp to ensure uniqueness and non-conflict with server IDs
    // We divide by 1000 to keep the number smaller, improving readability of logs/UI for temporary IDs
    return -(DateTime.now().millisecondsSinceEpoch ~/ 1000);
  }

  OrderWithItems({
    required this.id,
    required this.userId,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.user,
    required this.items,
    this.customerName,
    this.customerPhone,
    this.customerArea,
    this.customerAddress,
  });

  factory OrderWithItems.fromJson(Map<String, dynamic> json) {
    // 💡 IMPROVEMENT: Use 0 or a temporary ID if 'id' is missing/null (common in local draft data)
    final int orderId = json['id'] is int && json['id'] != 0
        ? json['id']
        : OrderWithItems.generateTemporaryId();

    return OrderWithItems(
      id: orderId,
      userId: json['userId'] ?? 0,
      totalAmount:
          double.tryParse(json['totalAmount']?.toString() ?? '0') ?? 0.0,
      // 💡 IMPROVEMENT: Set a clear status for unsynced local orders
      status:
          json['status'] ??
          (orderId <= 0 ? 'Pending (Local Draft)' : 'Unknown'),
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] ?? '') ?? DateTime.now(),
      user: User.fromJson(json['user'] ?? {}),
      items:
          (json['items'] as List<dynamic>?)
              ?.map((item) => OrderItem.fromJson(item))
              .toList() ??
          [],
      customerName: json['name'],
      customerPhone: json['phone'],
      customerArea: json['area'],
      customerAddress: [
        json['street'],
        json['block'],
        json['avenue'],
        json['building'],
        json['floor'],
        json['apartment'],
      ].where((e) => e != null && e.toString().isNotEmpty).join(', '),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'totalAmount': totalAmount,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'user': user.toJson(),
      'items': items.map((item) => item.toJson()).toList(),
      'name': customerName,
      'phone': customerPhone,
      'area': customerArea,
      // Include individual address components for accurate saving (as inferred from fromJson logic)
      'street': (customerAddress?.split(', ') ?? []).isNotEmpty
          ? customerAddress!.split(', ')[0]
          : null,
      'block': (customerAddress?.split(', ') ?? []).length > 1
          ? customerAddress!.split(', ')[1]
          : null,
      // ... and so on, if you need to fully re-hydrate the address fields
    };
  }
}

// User class remains unchanged
class User {
  final int id;
  final String name;
  final String email;
  final String? phone;
  final String? address;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.address,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'],
      address: json['address'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
    };
  }
}

// OrderItem class remains unchanged
class OrderItem {
  final int orderId;
  final int? productId;
  final double price;
  final int quantity;
  final Product? product;

  OrderItem({
    required this.orderId,
    this.productId,
    required this.price,
    required this.quantity,
    this.product,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      orderId: json['orderId'] ?? 0,
      productId: json['productId'],
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      quantity: json['quantity'] ?? 0,
      product: json['product'] != null
          ? Product.fromJson(json['product'])
          : Product(
              id: json['productId'] ?? 0,
              name: json['productName'] ?? 'Unknown Product',
              slug:
                  json['productName']?.toString().toLowerCase().replaceAll(
                    ' ',
                    '-',
                  ) ??
                  '',
              price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
              stock: 0,
              createdAt:
                  DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
              updatedAt:
                  DateTime.tryParse(json['updatedAt'] ?? '') ?? DateTime.now(),
            ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'productId': productId,
      'price': price,
      'quantity': quantity,
      'product': product?.toJson(),
    };
  }
}

// Product class remains unchanged
class Product {
  final int id;
  final String name;
  final String slug;
  final String? description;
  final double price;
  final int stock;
  final int? categoryId;
  final String? image;
  final int? menuId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ProductCategory? category;

  Product({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    required this.price,
    required this.stock,
    this.categoryId,
    this.image,
    this.menuId,
    required this.createdAt,
    required this.updatedAt,
    this.category,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      slug: json['slug'] ?? '',
      description: json['description'],
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      stock: json['stock'] ?? 0,
      categoryId: json['categoryId'],
      image: json['image'],
      menuId: json['menuId'],
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] ?? '') ?? DateTime.now(),
      category: json['category'] != null
          ? ProductCategory.fromJson(json['category'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'description': description,
      'price': price,
      'stock': stock,
      'categoryId': categoryId,
      'image': image,
      'menuId': menuId,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'category': category?.toJson(),
    };
  }
}

// ProductCategory class remains unchanged
class ProductCategory {
  final int id;
  final String name;
  final String slug;
  final String? image;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? shopId;

  ProductCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.image,
    required this.createdAt,
    required this.updatedAt,
    this.shopId,
  });

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      slug: json['slug'] ?? '',
      image: json['image'],
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] ?? '') ?? DateTime.now(),
      shopId: json['shopId'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'image': image,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'shopId': shopId,
    };
  }
}

// ----------------------------------------------------------------------
// 🚨 CRITICAL MISSING PIECE SIMULATOR 🚨
// This class is a placeholder for your actual checkout/order placement logic.
// You must integrate the _saveOrderLocally method into your CartPage
// to see unsynced orders in HistPage immediately.
// ----------------------------------------------------------------------
class CheckoutSimulator {
  static Future<void> _saveOrderLocally(OrderWithItems newOrder) async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedLocalOrdersJson = prefs.getString('local_orders');
    List<Map<String, dynamic>> localOrders = [];

    if (savedLocalOrdersJson != null && savedLocalOrdersJson.isNotEmpty) {
      try {
        localOrders = (json.decode(savedLocalOrdersJson) as List)
            .cast<Map<String, dynamic>>();
      } catch (e) {
        print('Error parsing existing local orders: $e. Clearing local cache.');
        await prefs.remove('local_orders');
      }
    }

    // Ensure the new order uses a unique temporary ID (negative ID)
    final temporaryId = OrderWithItems.generateTemporaryId();
    final Map<String, dynamic> newOrderJson = newOrder.toJson();
    newOrderJson['id'] = temporaryId;
    newOrderJson['status'] = 'Pending (Local Draft)';
    newOrderJson['createdAt'] = DateTime.now().toIso8601String();

    localOrders.add(newOrderJson);

    await prefs.setString('local_orders', json.encode(localOrders));
    print(
      '✅ CheckoutSimulator: Saved new local order with temporary ID: $temporaryId',
    );
  }

  // Example call from your CartPage.checkout() method:
  //
  // Future<void> simulateSuccessfulCheckout() async {
  //   // 1. Create OrderWithItems object (using current cart contents)
  //   final currentItems = [/* items from cart */];
  //   final newLocalOrder = OrderWithItems(
  //     id: 0, // Temporarily set to 0, it will be updated by _saveOrderLocally
  //     userId: 1, // Get actual user ID from prefs
  //     totalAmount: 12.500, // Get actual total
  //     status: 'Pending (Local Draft)',
  //     createdAt: DateTime.now(),
  //     updatedAt: DateTime.now(),
  //     user: User(id: 1, name: 'Customer', email: 'test@example.com'),
  //     items: currentItems,
  //     customerName: 'Customer',
  //     customerPhone: '5551234',
  //     customerArea: 'Area A',
  //     customerAddress: 'Block 1, Street 2',
  //   );
  //
  //   // 2. Save locally BEFORE making the slow API call
  //   await _saveOrderLocally(newLocalOrder);
  //
  //   // 3. Make API call...
  //   // 4. If API succeeds, update local_orders to remove the draft and add the server order.
  // }
}
// ----------------------------------------------------------------------

// --- HIST PAGE WIDGET ---

class HistPage extends StatefulWidget {
  final int? orderId;
  const HistPage({super.key, this.orderId});

  @override
  State<HistPage> createState() => _HistPageState();
}

class _HistPageState extends State<HistPage> with TickerProviderStateMixin {
  Future<List<OrderWithItems>>? futureOrders;
  bool _isInitializing = true;
  late AnimationController _animationController;
  List<int> cartIds = [];
  double total = 0.0;

  final String _baseUrl = 'https://baqala.api.socialseller.in';
  final String _fallbackImageUrl = 'https://via.placeholder.com/150';

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _checkAuthenticationAndInitialize();
    _loadCartData();
  }

  // ... (rest of initState, _checkAuthenticationAndInitialize, _loadCartData, dispose remain unchanged) ...

  Future<void> _checkAuthenticationAndInitialize() async {
    final prefs = await SharedPreferences.getInstance();
    final String? authToken = prefs.getString('auth_token');
    final String? phoneNumber = prefs.getString('auth_phone_number');

    print('Stored phone number: $phoneNumber');
    print('Current local_orders: ${prefs.getString('local_orders')}');

    if (authToken == null ||
        authToken.isEmpty ||
        phoneNumber == null ||
        phoneNumber.isEmpty) {
      if (mounted) {
        print('No authentication found, redirecting to login');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => PhoneAuthScreen()),
        );
      }
      return;
    }

    await _initializeOrderHistory();
  }

  Future<void> _loadCartData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCartIds = prefs.getStringList('cart_ids') ?? [];
    final savedTotal = prefs.getDouble('cart_total') ?? 0.0;

    if (mounted) {
      setState(() {
        cartIds = savedCartIds.map(int.parse).toList();
        total = savedTotal;
      });
    }

    print('Loaded cart data for AppBar:');
    print('cart_ids: $cartIds');
    print('cart_total: $total');
  }

  @override
  void dispose() {
    _animationController.dispose();
    print('Disposing _HistPageState');
    super.dispose();
  }

  Future<void> _initializeOrderHistory() async {
    try {
      if (mounted) {
        setState(() {
          futureOrders = fetchOrders(widget.orderId);
          _isInitializing = false;
        });
      }
      _animationController.forward();
    } catch (e) {
      print('Error initializing order history: $e');
      if (mounted) {
        setState(() {
          _isInitializing = false;
          futureOrders = Future.error('Failed to initialize: $e');
        });
      }
    }
  }

  // Add this method to your _HistPageState class

  // Modified fetchOrders that doesn't rely on local_orders for synced orders
  Future<List<OrderWithItems>> fetchOrders(int? orderId) async {
    final prefs = await SharedPreferences.getInstance();
    final String? authToken = prefs.getString('auth_token');
    final String? fullPhoneNumber = prefs.getString('auth_phone_number');
    List<OrderWithItems> orders = [];

    print('Auth token: $authToken, Phone number: $fullPhoneNumber');

    // Check if user is authenticated
    if (authToken == null ||
        authToken.isEmpty ||
        fullPhoneNumber == null ||
        fullPhoneNumber.isEmpty) {
      // Unauthenticated - redirect to login
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Authentication required. Please log in.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Login',
              textColor: Colors.white,
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => PhoneAuthScreen()),
                );
              },
            ),
          ),
        );
      }
      return [];
    }

    // Clean phone number for API request
    String cleanedPhoneNumber = fullPhoneNumber.replaceAll(RegExp(r'^\+'), '');
    if (cleanedPhoneNumber.startsWith('965')) {
      cleanedPhoneNumber = cleanedPhoneNumber.substring(3);
    }

    final requestUrl =
        'https://baqala.api.socialseller.in/api/orders/contact?phone=$cleanedPhoneNumber';

    print('Fetching orders from: $requestUrl (Phone: $cleanedPhoneNumber)');

    try {
      final response = await http
          .get(
            Uri.parse(requestUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $authToken',
            },
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      print('API response status code: ${response.statusCode}');
      print('API response body: ${response.body}');

      if (response.statusCode == 200) {
        final dynamic apiOrdersJson = json.decode(response.body);
        List<OrderWithItems> apiOrders = [];

        if (apiOrdersJson is List) {
          apiOrders = apiOrdersJson
              .cast<Map<String, dynamic>>()
              .map((order) => OrderWithItems.fromJson(order))
              .toList();
        } else if (apiOrdersJson is Map<String, dynamic>) {
          final dynamic data = apiOrdersJson['data'];
          if (data is List) {
            apiOrders = data
                .cast<Map<String, dynamic>>()
                .map((order) => OrderWithItems.fromJson(order))
                .toList();
          } else if (orderId != null) {
            apiOrders = [OrderWithItems.fromJson(apiOrdersJson)];
          }
        }

        // Sort orders by creation date (newest first)
        apiOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        print('Successfully fetched ${apiOrders.length} orders from API');

        // Save to local cache for offline access
        final List<Map<String, dynamic>> ordersAsMaps = apiOrders
            .map((o) => o.toJson())
            .toList();
        await prefs.setString('local_orders', json.encode(ordersAsMaps));
        await prefs.setString(
          'local_orders_last_sync',
          DateTime.now().toIso8601String(),
        );

        return apiOrders;
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        // Authentication failed
        await prefs.remove('auth_token');
        await prefs.remove('auth_phone_number');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Session expired. Please log in again.'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
              action: SnackBarAction(
                label: 'Login',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => PhoneAuthScreen()),
                  );
                },
              ),
            ),
          );
        }
        return [];
      } else {
        print('Failed to fetch orders from API: ${response.statusCode}');

        // Try to load from local cache as fallback
        final String? savedLocalOrdersJson = prefs.getString('local_orders');
        if (savedLocalOrdersJson != null && savedLocalOrdersJson.isNotEmpty) {
          try {
            final dynamic decodedData = json.decode(savedLocalOrdersJson);
            if (decodedData is List) {
              orders = decodedData
                  .whereType<Map<String, dynamic>>()
                  .map((order) => OrderWithItems.fromJson(order))
                  .toList();

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Showing cached orders. Server unavailable.'),
                    backgroundColor: Colors.orange,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          } catch (e) {
            print('Error parsing local cache: $e');
          }
        }
        return orders;
      }
    } catch (e) {
      print('Error fetching orders from API: $e');

      // Try to load from local cache on network error
      final String? savedLocalOrdersJson = prefs.getString('local_orders');
      if (savedLocalOrdersJson != null && savedLocalOrdersJson.isNotEmpty) {
        try {
          final dynamic decodedData = json.decode(savedLocalOrdersJson);
          if (decodedData is List) {
            orders = decodedData
                .whereType<Map<String, dynamic>>()
                .map((order) => OrderWithItems.fromJson(order))
                .toList();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Network error. Showing cached orders.'),
                  backgroundColor: Colors.orange,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          }
        } catch (e) {
          print('Error parsing local cache: $e');
        }
      }
      return orders;
    }
  }


  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final screenWidth = MediaQuery.of(context).size.width;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.white,
        // ... (Drawer remains mostly unchanged) ...
        drawer: Drawer(
          backgroundColor: Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black, Colors.grey.shade800],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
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
                    SizedBox(height: screenWidth * 0.02),
                    Text(
                      isArabic ? 'بقالة' : 'Baqala',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: Icon(Icons.history, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'سجل الطلبات' : 'Order history',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.shopping_cart, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'السلة' : 'Cart',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const CartPage()),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.group_add, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'طلب الانضمام' : 'Request to join',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ApplicationPage()),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.contact_mail, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'اتصل بنا' : 'Contact us',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                  // Navigator.push(context, MaterialPageRoute(builder: (context) => ContactFormPage()));
                },
              ),
              ListTile(
                leading: Icon(Icons.language, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'English' : 'عربي',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                  languageProvider.toggleLanguage();
                },
              ),
              ListTile(
                leading: Icon(Icons.exit_to_app, color: Colors.grey[800]),
                title: Text(
                  isArabic ? 'خروج' : 'Exit',
                  style: TextStyle(fontSize: screenWidth * 0.04),
                ),
                onTap: () {
                  Navigator.pop(context);
                  SystemNavigator.pop();
                },
              ),
            ],
          ),
        ),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 2,
          shadowColor: Colors.grey.withOpacity(0.2),
          title: Text(
            isArabic ? 'سجل الطلبات' : 'Order History',
            style: TextStyle(
              fontSize: screenWidth * 0.05,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          actions: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CartPage()),
                );
              },
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      left: screenWidth * 0.08,
                      bottom: screenWidth * 0.03,
                      top: screenWidth * 0.03,
                    ),
                    child: Icon(Icons.shopping_cart, color: Colors.black87),
                  ),
                  if (cartIds.isNotEmpty)
                    Positioned(
                      left: screenWidth * 0.05,
                      top: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.015,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${cartIds.length}",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.03,
                          ),
                        ),
                      ),
                    ),
                  if (cartIds.isNotEmpty)
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.015,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${total.toStringAsFixed(3)}",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenWidth * 0.03,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: screenWidth * 0.04),
            GestureDetector(
              onTap: () {
                // Navigator.push(context, MaterialPageRoute(builder: (context) => ContactFormPage()));
              },
              child: Icon(Icons.call, color: Colors.black87),
            ),
            SizedBox(width: screenWidth * 0.04),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
              },
              child: Icon(Icons.arrow_forward, color: Colors.black87),
            ),
            SizedBox(width: screenWidth * 0.02),
          ],
        ),
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.grey.shade50, Colors.white],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: _isInitializing
              ? Center(
                  child: CircularProgressIndicator(
                    color: Colors.green.shade600,
                  ),
                )
              : FutureBuilder<List<OrderWithItems>>(
                  future: futureOrders,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: Colors.green.shade600,
                        ),
                      );
                    } else if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: screenWidth * 0.15,
                              color: Colors.grey[400],
                            ),
                            SizedBox(height: screenWidth * 0.04),
                            Text(
                              isArabic
                                  ? 'خطأ: ${snapshot.error}'
                                  : 'Error: ${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: screenWidth * 0.045,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(height: screenWidth * 0.04),
                            ElevatedButton(
                              onPressed: () {
                                if (mounted) {
                                  setState(() {
                                    _isInitializing = true;
                                    _initializeOrderHistory();
                                  });
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.05,
                                  vertical: screenWidth * 0.03,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                isArabic ? 'إعادة المحاولة' : 'Retry',
                                style: TextStyle(
                                  fontSize: screenWidth * 0.04,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.history,
                              size: screenWidth * 0.15,
                              color: Colors.grey[400],
                            ),
                            SizedBox(height: screenWidth * 0.04),
                            Text(
                              isArabic
                                  ? 'لا توجد طلبات في السجل. قد لا تكون هناك طلبات مرتبطة برقم هاتفك أو قد يكون هناك مشكلة في الاتصال بالخادم.'
                                  : 'No orders in history. There may be no orders associated with your phone number, or there might be a server issue.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: screenWidth * 0.05,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(height: screenWidth * 0.04),
                            ElevatedButton(
                              onPressed: () {
                                if (mounted) {
                                  setState(() {
                                    _isInitializing = true;
                                    _initializeOrderHistory();
                                  });
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.05,
                                  vertical: screenWidth * 0.03,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                isArabic ? 'إعادة المحاولة' : 'Retry',
                                style: TextStyle(
                                  fontSize: screenWidth * 0.04,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    } else {
                      final orders = snapshot.data!;
                      return ListView.builder(
                        padding: EdgeInsets.all(screenWidth * 0.04),
                        itemCount: orders.length,
                        itemBuilder: (context, index) {
                          return AnimatedOpacity(
                            opacity: 1.0,
                            duration: Duration(
                              milliseconds: 300 + (index * 100),
                            ),
                            child: _buildOrderCard(orders[index]),
                          );
                        },
                      );
                    }
                  },
                ),
        ),
      ),
    );
  }

  // 💡 MODIFIED: Highlighting local unsynced orders
  Widget _buildOrderCard(OrderWithItems order) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final screenWidth = MediaQuery.of(context).size.width;

    // Check if the order ID is negative (a temporary local ID)
    final bool isLocalUnsynced = order.id <= 0;

    // Determine the display title and color based on sync status
    final String orderTitle = isArabic
        ? (isLocalUnsynced ? 'طلب محلي (غير متزامن)' : 'طلب #${order.id}')
        : (isLocalUnsynced ? 'Local Order (Unsynced)' : 'Order #${order.id}');

    Color statusColor;
    if (isLocalUnsynced) {
      statusColor = Colors.orange.shade700;
    } else if (order.status.toLowerCase() == 'delivered') {
      statusColor = Colors.green.shade600;
    } else {
      statusColor = Colors.blue.shade600;
    }

    return Card(
      color: Colors.white,
      elevation: 5,
      shadowColor: Colors.grey.withOpacity(0.2),
      margin: EdgeInsets.symmetric(
        vertical: screenWidth * 0.02,
        horizontal: screenWidth * 0.01,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.05,
            vertical: screenWidth * 0.02,
          ),
          title: Text(
            orderTitle,
            style: TextStyle(
              fontSize: screenWidth * 0.045,
              fontWeight: FontWeight.w700,
              color: isLocalUnsynced ? Colors.orange.shade700 : Colors.black87,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: screenWidth * 0.01),
              Row(
                children: [
                  Icon(
                    Icons.access_time,
                    size: screenWidth * 0.04,
                    color: Colors.grey[600],
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Text(
                    isArabic
                        ? 'الوقت: ${order.createdAt.toString().substring(11, 16)}'
                        : 'Time: ${order.createdAt.toString().substring(11, 16)}',
                    style: TextStyle(
                      fontSize: screenWidth * 0.035,
                      color: Colors.grey[700],
                    ),
                  ),
                ],
              ),
              SizedBox(height: screenWidth * 0.01),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: screenWidth * 0.04,
                    color: Colors.grey[600],
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Text(
                    isArabic
                        ? 'التاريخ: ${order.createdAt.toString().substring(0, 10)}'
                        : 'Date: ${order.createdAt.toString().substring(0, 10)}',
                    style: TextStyle(
                      fontSize: screenWidth * 0.035,
                      color: Colors.grey[700],
                    ),
                  ),
                ],
              ),
              SizedBox(height: screenWidth * 0.01),
              // Status Row
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: screenWidth * 0.04,
                    color: statusColor,
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Text(
                    isArabic
                        ? 'الحالة: ${order.status}'
                        : 'Status: ${order.status}',
                    style: TextStyle(
                      fontSize: screenWidth * 0.035,
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.05,
                vertical: screenWidth * 0.02,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow(
                    context,
                    isArabic ? 'الاسم' : 'Name',
                    order.customerName ?? 'N/A',
                    Icons.person_outline,
                  ),
                  _buildDetailRow(
                    context,
                    isArabic ? 'رقم الجوال' : 'Mobile',
                    order.customerPhone ?? 'N/A',
                    Icons.phone,
                  ),
                  _buildDetailRow(
                    context,
                    isArabic ? 'المنطقة' : 'Area',
                    order.customerArea ?? 'N/A',
                    Icons.location_city_outlined,
                  ),
                  _buildDetailRow(
                    context,
                    isArabic ? 'العنوان' : 'Address',
                    order.customerAddress ?? 'N/A',
                    Icons.location_on_outlined,
                  ),
                  _buildDetailRow(
                    context,
                    isArabic ? 'المجموع' : 'Total',
                    '${order.totalAmount.toStringAsFixed(3)} KWD',
                    Icons.monetization_on_outlined,
                  ),
                  Divider(height: screenWidth * 0.06, color: Colors.grey[300]),
                  Text(
                    isArabic ? 'المنتجات' : 'Products',
                    style: TextStyle(
                      fontSize: screenWidth * 0.04,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: screenWidth * 0.02),
                  ...order.items.map((item) => _buildOrderItem(item)).toList(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ... (rest of helper widgets remain unchanged) ...

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final screenWidth = MediaQuery.of(context).size.width;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenWidth * 0.01),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: screenWidth * 0.045, color: Colors.black54),
          SizedBox(width: screenWidth * 0.03),
          Text(
            '$label:',
            style: TextStyle(
              fontSize: screenWidth * 0.04,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          SizedBox(width: screenWidth * 0.02),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: screenWidth * 0.04,
                color: Colors.grey[700],
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final screenWidth = MediaQuery.of(context).size.width;

    final String? rawImage = item.product?.image;
    print('Raw image for product ${item.product?.name}: $rawImage');

    String imageUrl = _fallbackImageUrl;
    if (rawImage != null && rawImage.isNotEmpty) {
      if (rawImage.startsWith('http')) {
        imageUrl = rawImage;
      } else {
        final cleanedImagePath = rawImage.startsWith('/')
            ? rawImage.substring(1)
            : rawImage;
        imageUrl = '$_baseUrl/$cleanedImagePath';
      }
    }
    print('Constructed image URL for product ${item.product?.name}: $imageUrl');

    return Padding(
      padding: EdgeInsets.symmetric(vertical: screenWidth * 0.015),
      child: Row(
        children: [
          Container(
            width: screenWidth * 0.18,
            height: screenWidth * 0.18,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                                (loadingProgress.expectedTotalBytes ?? 1)
                          : null,
                      color: Colors.green.shade600,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  print('Image load error for $imageUrl: $error');
                  return Container(
                    color: Colors.grey[100],
                    child: Icon(
                      Icons.image_not_supported,
                      color: Colors.grey,
                      size: screenWidth * 0.08,
                    ),
                  );
                },
              ),
            ),
          ),
          SizedBox(width: screenWidth * 0.04),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product?.name ?? 'Unknown Product',
                  style: TextStyle(
                    fontSize: screenWidth * 0.045,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: screenWidth * 0.01),
                Text(
                  isArabic
                      ? 'الكمية: ${item.quantity}'
                      : 'Quantity: ${item.quantity}',
                  style: TextStyle(
                    fontSize: screenWidth * 0.035,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: screenWidth * 0.01),
                Text(
                  isArabic
                      ? 'السعر: ${item.price.toStringAsFixed(3)} د.ك'
                      : 'Price: ${item.price.toStringAsFixed(3)} KWD',
                  style: TextStyle(
                    fontSize: screenWidth * 0.035,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
