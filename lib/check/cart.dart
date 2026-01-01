import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:saudi/Pages/Purchase.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/check/Phoneauth.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/order_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  _CartPageState createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  Map<String, dynamic>? cartData;
  String? errorMessage;
  bool _isInitializing = true;
  String? _token;
  static const String _apiBaseUrl = 'https://baqala.api.socialseller.in';

  @override
  void initState() {
    super.initState();
    _initializeCartPage();
  }

  // ONLY LOAD FROM LOCAL STORAGE - NO API FETCH
  Future<void> _initializeCartPage() async {
    setState(() {
      _isInitializing = true;
      errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString('auth_token');
      print('Initializing cart, token: $_token');

      List<Map<String, dynamic>> items = [];
      double total = 0.0;

      // ONLY load from local storage - DO NOT fetch from API
      final savedItems = prefs.getString('local_cart_items');
      if (savedItems != null) {
        try {
          items = (json.decode(savedItems) as List)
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
          total = items.fold(
            0.0,
            (sum, item) => sum + (item['price'] as double) * (item['qty'] as int),
          );
          print('Loaded ${items.length} items from local storage, total: $total');
        } catch (e) {
          print('Error parsing local_cart_items: $e');
          errorMessage = 'Failed to parse local cart items: $e';
        }
      } else {
        print('No local cart items found');
      }

      setState(() {
        cartData = {
          'id': null,
          'userId': null,
          'totalItems': items.length,
          'totalPrice': total,
          'items': items,
        };
        _isInitializing = false;
      });
    } catch (e) {
      print('Initialization error: $e');
      setState(() {
        errorMessage = 'Failed to initialize cart: $e';
        _isInitializing = false;
      });
    }
  }

  Future<void> _saveLocalCart(
    List<Map<String, dynamic>> items,
    double total,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_cart_items', json.encode(items));
    await prefs.setDouble('cart_total', total);
    await prefs.setStringList(
      'cart_ids',
      items.map((item) => item['productId'].toString()).toList(),
    );
    await prefs.setString(
      'product_quantities',
      json.encode(
        Map.fromEntries(
          items.map(
            (item) => MapEntry(item['productId'].toString(), item['qty']),
          ),
        ),
      ),
    );
    print('Saved ${items.length} cart items to storage, total: $total');
  }

  Future<void> _clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    _token = null;
    setState(() {});
    print('Token cleared');
  }

  void _updateLocalCartItem(
    String productId,
    int quantity,
    String? currentItemId,
    bool updateUI,
  ) {
    final List<Map<String, dynamic>> items = List.from(
      (cartData?['items'] as List<Map<String, dynamic>>?) ?? [],
    );

    final existingItemIndex = items.indexWhere(
      (item) => item['productId'] == productId,
    );

    if (quantity <= 0) {
      if (existingItemIndex >= 0) {
        items.removeAt(existingItemIndex);
      }
    } else {
      if (existingItemIndex >= 0) {
        items[existingItemIndex]['qty'] = quantity;
      }
    }

    final total = items.fold(
      0.0,
      (sum, item) => sum + (item['price'] as double) * (item['qty'] as int),
    );

    if (updateUI) {
      setState(() {
        cartData = {
          'id': cartData?['id'],
          'userId': cartData?['userId'],
          'totalItems': items.length,
          'totalPrice': total,
          'items': items,
        };
      });
      _saveLocalCart(items, total);
    }
  }

  void _deleteItem(String itemId, String productId) {
    _updateLocalCartItem(productId, 0, itemId, true);
  }

  void _handleQuantityChange(
    String itemId,
    String productId,
    int currentQuantity,
    int delta,
  ) async {
    final newQuantity = currentQuantity + delta;
    if (newQuantity < 0) return;

    final itemIndex = (cartData?['items'] as List<Map<String, dynamic>>?)
        ?.indexWhere((item) => item['productId'] == productId);
    if (itemIndex != null && itemIndex >= 0) {
      final stock = cartData!['items'][itemIndex]['stock'] as int? ?? 0;
      if (newQuantity > stock) {
        _showErrorSnackbar(
          Provider.of<LanguageProvider>(context, listen: false).isEnglish
              ? 'Requested quantity exceeds available stock.'
              : 'الكمية المطلوبة تتجاوز المخزون المتاح.',
        );
        return;
      }
    }

    _updateLocalCartItem(productId, newQuantity, itemId, true);
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        elevation: 6,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showPhoneAuthAndProceed() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PhoneAuthScreen()),
    );

    if (result == true) {
      await _proceedToCheckout();
    }
  }

  // SYNC CART TO API ONLY AT CHECKOUT
  Future<void> _proceedToCheckout() async {
    if (cartData == null || cartData!['items']?.isEmpty) {
      _showErrorSnackbar(
        Provider.of<LanguageProvider>(context, listen: false).isEnglish
            ? 'Cart is empty. Cannot proceed.'
            : 'السلة فارغة. لا يمكن المتابعة.',
      );
      return;
    }

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  Provider.of<LanguageProvider>(context, listen: false).isEnglish
                      ? 'Preparing your order...'
                      : 'جاري تجهيز طلبك...',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // Sync local cart to server ONLY NOW
      if (_token != null && _token!.isNotEmpty) {
        print('=== STARTING CART SYNC ===');
        print('Local cart items: ${cartData!['items'].length}');
        
        // Step 1: Get current cart from server
        try {
          final getCartResponse = await http.get(
            Uri.parse('$_apiBaseUrl/api/cart'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
          );
          print('Current server cart status: ${getCartResponse.statusCode}');
          if (getCartResponse.statusCode == 200) {
            final serverCart = json.decode(getCartResponse.body);
            final serverItems = serverCart['items'] as List?;
            print('Server cart has ${serverItems?.length ?? 0} items before clear');
          }
        } catch (e) {
          print('Error fetching current cart: $e');
        }
        
        // Step 2: Delete all items individually from server cart
        try {
          final getCartResponse = await http.get(
            Uri.parse('$_apiBaseUrl/api/cart'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
          );
          
          if (getCartResponse.statusCode == 200) {
            final serverCart = json.decode(getCartResponse.body);
            final serverItems = serverCart['items'] as List? ?? [];
            
            print('Deleting ${serverItems.length} items from server cart...');
            
            for (var serverItem in serverItems) {
              final itemId = serverItem['id']?.toString();
              if (itemId != null) {
                try {
                  // Try first delete endpoint
                  var deleteResponse = await http.delete(
                    Uri.parse('$_apiBaseUrl/api/cart/items/$itemId'),
                    headers: {
                      'Content-Type': 'application/json',
                      'Authorization': 'Bearer $_token',
                    },
                  );
                  
                  print('Delete item $itemId (items/$itemId): ${deleteResponse.statusCode}');
                  
                  // If first endpoint fails, try alternative
                  if (deleteResponse.statusCode != 200 && deleteResponse.statusCode != 204) {
                    deleteResponse = await http.delete(
                      Uri.parse('$_apiBaseUrl/api/cart/$itemId'),
                      headers: {
                        'Content-Type': 'application/json',
                        'Authorization': 'Bearer $_token',
                      },
                    );
                    print('Delete item $itemId (cart/$itemId): ${deleteResponse.statusCode}');
                  }
                  
                  await Future.delayed(const Duration(milliseconds: 100));
                } catch (e) {
                  print('Error deleting item $itemId: $e');
                }
              }
            }
          }
        } catch (e) {
          print('Error during cart clearing: $e');
        }
        
        // Step 3: Try bulk clear endpoint as backup
        try {
          final clearResponse = await http.delete(
            Uri.parse('$_apiBaseUrl/api/cart/clear'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
          );
          print('Bulk clear cart response: ${clearResponse.statusCode}');
        } catch (e) {
          print('Bulk clear error: $e');
        }
        
        // Wait for all deletions to complete
        await Future.delayed(const Duration(milliseconds: 500));
        
        // Step 4: Verify cart is empty
        try {
          final verifyResponse = await http.get(
            Uri.parse('$_apiBaseUrl/api/cart'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
          );
          
          if (verifyResponse.statusCode == 200) {
            final verifyCart = json.decode(verifyResponse.body);
            final remainingItems = verifyCart['items'] as List? ?? [];
            print('After clear, server cart has ${remainingItems.length} items');
            
            if (remainingItems.isNotEmpty) {
              print('WARNING: Cart not fully cleared! Remaining items: $remainingItems');
            }
          }
        } catch (e) {
          print('Error verifying empty cart: $e');
        }
        
        // Step 5: Add each item to server with correct quantity
        print('=== ADDING ITEMS TO SERVER ===');
        final items = cartData!['items'] as List<Map<String, dynamic>>;
        for (var item in items) {
          final productId = item['productId'].toString();
          final quantity = item['qty'] as int;
          
          print('POST /api/cart/items - ProductId: $productId, Quantity: $quantity');
          
          final response = await http.post(
            Uri.parse('$_apiBaseUrl/api/cart/items'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
            body: json.encode({
              'productId': productId,
              'quantity': quantity,
            }),
          );

          print('Response: ${response.statusCode} - Body: ${response.body}');
          
          if (response.statusCode == 200 || response.statusCode == 201) {
            final responseData = json.decode(response.body);
            final serverQty = responseData['quantity'];
            print('Server confirmed quantity: $serverQty for product $productId');
            
            if (serverQty != quantity) {
              print('ERROR: Quantity mismatch! Sent: $quantity, Server returned: $serverQty');
            }
          } else {
            throw Exception('Failed to add item $productId: ${response.body}');
          }
          
          await Future.delayed(const Duration(milliseconds: 200));
        }
        
        // Step 6: Final verification
        try {
          final finalResponse = await http.get(
            Uri.parse('$_apiBaseUrl/api/cart'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
          );
          
          if (finalResponse.statusCode == 200) {
            final finalCart = json.decode(finalResponse.body);
            final finalItems = finalCart['items'] as List? ?? [];
            print('=== FINAL CART VERIFICATION ===');
            print('Server cart has ${finalItems.length} items');
            for (var serverItem in finalItems) {
              print('  - Product ${serverItem['product']?['id']}: Qty ${serverItem['quantity']}');
            }
          }
        } catch (e) {
          print('Error in final verification: $e');
        }

        print('=== CART SYNC COMPLETED ===');
      }

      // Close loading dialog
      Navigator.pop(context);

      // Proceed to checkout
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CheckoutPage(
            cartItems: cartData!['items'] as List<Map<String, dynamic>>,
            total: cartData!['totalPrice'] as double,
          ),
        ),
      );

      if (result != null && result is int) {
        await _saveLocalCart([], 0.0);
        await _initializeCartPage();
      }
    } catch (e) {
      // Close loading dialog
      Navigator.pop(context);
      
      print('Error during checkout: $e');
      _showErrorSnackbar(
        Provider.of<LanguageProvider>(context, listen: false).isEnglish
            ? 'Failed to prepare order. Please try again.'
            : 'فشل تجهيز الطلب. حاول مرة أخرى.',
      );
    }
  }

  Widget _buildCartItem(Map<String, dynamic> item, int index) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final screenWidth = MediaQuery.of(context).size.width;

    final itemId = item['id']?.toString() ?? '';
    final productId = item['productId']?.toString() ?? '';
    final name = item['name']?.toString() ?? 'Unknown Product';
    final nameAr = item['name_ar']?.toString() ?? 'غير معروف';
    final price = (item['price'] is num ? item['price'].toDouble() : 0.0);
    final quantity = (item['qty'] is int ? item['qty'] : 1) as int;
    final image = item['image']?.toString() ?? '';

    return AnimatedOpacity(
      opacity: 1.0,
      duration: Duration(milliseconds: 300 + (index * 100)),
      child: Card(
        color: Colors.white,
        elevation: 4,
        shadowColor: Colors.grey.withOpacity(0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.04,
          vertical: screenWidth * 0.02,
        ),
        child: Padding(
          padding: EdgeInsets.all(screenWidth * 0.03),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: screenWidth * 0.2,
                height: screenWidth * 0.3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                  image: image.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(image),
                          fit: BoxFit.cover,
                          onError: (error, stackTrace) =>
                              print('Image error: $error'),
                        )
                      : null,
                  color: image.isEmpty ? Colors.grey[100] : null,
                ),
                child: image.isEmpty
                    ? Icon(
                        Icons.image_not_supported,
                        color: Colors.grey,
                        size: screenWidth * 0.1,
                      )
                    : null,
              ),
              SizedBox(width: screenWidth * 0.04),
              Expanded(
                child: Column(
                  crossAxisAlignment: isArabic
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic
                          ? (nameAr.isNotEmpty ? nameAr : 'غير معروف')
                          : (name.isNotEmpty ? name : 'Unknown Product'),
                      style: TextStyle(
                        fontSize: screenWidth * 0.045,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: screenWidth * 0.02),
                    Text(
                      '${price.toStringAsFixed(3)} KWD',
                      style: TextStyle(
                        fontSize: screenWidth * 0.04,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: screenWidth * 0.02),
                    Row(
                      mainAxisAlignment: isArabic
                          ? MainAxisAlignment.end
                          : MainAxisAlignment.start,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.remove_circle_outline,
                            size: screenWidth * 0.06,
                            color: Colors.grey[800],
                          ),
                          onPressed: () {
                            if (quantity > 0) {
                              _handleQuantityChange(
                                itemId,
                                productId,
                                quantity,
                                -1,
                              );
                            }
                          },
                        ),
                        Text(
                          '$quantity',
                          style: TextStyle(
                            fontSize: screenWidth * 0.045,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.add_circle_outline,
                            size: screenWidth * 0.06,
                            color: Colors.grey[800],
                          ),
                          onPressed: () => _handleQuantityChange(
                            itemId,
                            productId,
                            quantity,
                            1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                  size: screenWidth * 0.06,
                ),
                onPressed: () => _deleteItem(itemId, productId),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckoutButton() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final screenWidth = MediaQuery.of(context).size.width;

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.07,
        vertical: screenWidth * 0.08,
      ),
      width: double.infinity,
      child: AnimatedScaleButton(
        child: ElevatedButton(
          onPressed: cartData?['items']?.isEmpty ?? true
              ? null
              : () async {
                  final prefs = await SharedPreferences.getInstance();
                  final authToken = prefs.getString('auth_token');
                  if (authToken == null || authToken.isEmpty) {
                    await _showPhoneAuthAndProceed();
                  } else {
                    await _proceedToCheckout();
                  }
                },
          style: ElevatedButton.styleFrom(
            padding: EdgeInsets.symmetric(
              vertical: screenWidth * 0.05,
              horizontal: screenWidth * 0.02,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: (cartData?['items']?.isEmpty ?? true)
                ? Colors.grey
                : Colors.green.shade600,
          ),
          child: Center(
            child: Text(
              isArabic ? 'إتمام الشراء' : 'Proceed to Checkout',
              style: TextStyle(
                color: Colors.white,
                fontSize: screenWidth * 0.05,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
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
                    MaterialPageRoute(builder: (context) => const HistPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.shopping_cart),
                title: Text(isArabic ? 'السلة' : 'Cart'),
                onTap: () {
                  Navigator.pop(context);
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
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 2,
          shadowColor: Colors.grey.withOpacity(0.2),
          title: Text(
            isArabic ? 'سلة التسوق' : 'Shopping Cart',
            style: TextStyle(
              fontSize: screenWidth * 0.05,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          actions: [
            IconButton(
              icon: Icon(
                isArabic ? Icons.arrow_back : Icons.arrow_forward,
                color: Colors.black,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.black),
              onPressed: _initializeCartPage,
              tooltip: isArabic ? 'تحديث' : 'Refresh',
            ),
            const SizedBox(width: 8),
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
              : errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isArabic
                            ? 'خطأ: $errorMessage'
                            : 'Error: $errorMessage',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: screenWidth * 0.045,
                          color: Colors.red.shade700,
                        ),
                      ),
                      SizedBox(height: screenWidth * 0.03),
                      ElevatedButton(
                        onPressed: _initializeCartPage,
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
                )
              : (cartData?['items']?.isEmpty ?? true)
              ? Center(
                  child: Text(
                    isArabic ? 'السلة فارغة' : 'Your cart is empty',
                    style: TextStyle(
                      fontSize: screenWidth * 0.05,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: EdgeInsets.only(top: screenWidth * 0.02),
                        itemCount: (cartData?['items'] as List?)?.length ?? 0,
                        itemBuilder: (context, index) {
                          final item =
                              (cartData!['items'] as List)[index]
                                  as Map<String, dynamic>;
                          return _buildCartItem(item, index);
                        },
                      ),
                    ),
                    Text(
                      isArabic
                          ? 'الإجمالي: ${(cartData?['totalPrice'] as double?)?.toStringAsFixed(3) ?? '0.000'} د.ك'
                          : 'Total: ${(cartData?['totalPrice'] as double?)?.toStringAsFixed(3) ?? '0.000'} KWD',
                      style: TextStyle(
                        fontSize: screenWidth * 0.055,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    _buildCheckoutButton(),
                  ],
                ),
        ),
      ),
    );
  }
}

class AnimatedScaleButton extends StatefulWidget {
  final Widget child;

  const AnimatedScaleButton({super.key, required this.child});

  @override
  _AnimatedScaleButtonState createState() => _AnimatedScaleButtonState();
}

class _AnimatedScaleButtonState extends State<AnimatedScaleButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(scale: _scaleAnimation, child: widget.child),
    );
  }
}