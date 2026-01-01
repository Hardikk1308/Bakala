import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/land2.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/order_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CheckoutPage extends StatefulWidget {
  final List<Map<String, dynamic>> cartItems;
  final double total;

  const CheckoutPage({super.key, required this.cartItems, required this.total});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  String? selectedGovernorateName;
  String? selectedAreaName;
  String? selectedBlockName;
  String? _authToken;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _notesController = TextEditingController();
  final _streetController = TextEditingController();
  final _avenueController = TextEditingController();
  final _buildingController = TextEditingController();
  final _floorController = TextEditingController();
  final _apartmentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _notesController.dispose();
    _streetController.dispose();
    _avenueController.dispose();
    _buildingController.dispose();
    _floorController.dispose();
    _apartmentController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      selectedGovernorateName = prefs.getString('governorateName');
      selectedAreaName = prefs.getString('areaName');
      selectedBlockName = prefs.getString('blockName');
      _authToken = prefs.getString('auth_token');
      _phoneController.text = prefs.getString('auth_phone_number') ?? '';
    });

    print(
      'Loaded address - Governorate: $selectedGovernorateName, Area: $selectedAreaName, Block: $selectedBlockName',
    );
    print('Auth token: $_authToken');

    if (_authToken != null && _authToken!.isNotEmpty) {
      await _fetchUserProfile();
    } else {
      _showSnackBar('Authentication token not found. Please log in.');
    }
  }

  Future<void> _fetchUserProfile() async {
    const String apiUrl = 'https://baqala.api.socialseller.in/api/user/profile';

    try {
      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
      );

      print('GET /api/user/profile response: ${response.statusCode}');
      print('Body: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        setState(() {
          _nameController.text = responseData['name'] ?? '';
          _emailController.text = responseData['email'] ?? '';
        });
      } else if (response.statusCode == 404) {
        print('Profile endpoint not found, using local data');
        final prefs = await SharedPreferences.getInstance();
        setState(() {
          _nameController.text = prefs.getString('user_name') ?? '';
          _emailController.text = prefs.getString('user_email') ?? '';
        });
      } else {
        print('Failed to fetch user profile: ${response.statusCode}');
        _showSnackBar('Failed to load profile. Using default values.');
        final prefs = await SharedPreferences.getInstance();
        setState(() {
          _nameController.text = prefs.getString('user_name') ?? '';
          _emailController.text = prefs.getString('user_email') ?? '';
        });
      }
    } catch (e) {
      print('Error fetching user profile: $e');
      _showSnackBar('Error loading profile. Using default values.');
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _nameController.text = prefs.getString('user_name') ?? '';
        _emailController.text = prefs.getString('user_email') ?? '';
      });
    }
  }

  Future<void> _purchaseConfirmation() async {
    if (_authToken == null || _authToken!.isEmpty) {
      _showSnackBar('Authentication token not found. Please log in again.');
      return;
    }

    if (_nameController.text.isEmpty ||
        _phoneController.text.isEmpty ||
        _emailController.text.isEmpty ||
        selectedGovernorateName == null ||
        selectedAreaName == null ||
        selectedBlockName == null) {
      _showSnackBar('Please fill in all required fields.');
      return;
    }

    if (widget.cartItems.isEmpty) {
      _showSnackBar('Cart is empty. Please add items before checking out.');
      return;
    }

    final List<Map<String, dynamic>> itemsToCheckout = widget.cartItems.map((
      item,
    ) {
      if (item['productId'] == null || item['qty'] == null) {
        print('Invalid cart item: $item');
        throw Exception('Invalid cart item data');
      }
      return {'productId': item['productId'], 'quantity': item['qty']};
    }).toList();

    print('Checkout items: $itemsToCheckout');

    final Map<String, dynamic> data = {
      "name": _nameController.text,
      "phone": _phoneController.text,
      "email": _emailController.text,
      "notes": _notesController.text,
      "governorate": selectedGovernorateName,
      "area": selectedAreaName,
      "block": selectedBlockName,
      "street": _streetController.text,
      "avenue": _avenueController.text,
      "building": _buildingController.text,
      "floor": _floorController.text,
      "apartment": _apartmentController.text,
      "items": itemsToCheckout,
    };

    const String apiUrl =
        'https://baqala.api.socialseller.in/api/orders/checkout';

    try {
      print('Sending checkout request: $data');
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
        body: jsonEncode(data),
      );

      print('Checkout response status: ${response.statusCode}');
      print('Checkout response body: ${response.body}');

      if (response.statusCode == 201) {
        final responseData = jsonDecode(response.body);
        final orderId = responseData['orderId'] as int? ?? -1;

        if (orderId == -1) {
          _showSnackBar('Order placed, but ID not received.');
        } else {
          print('✅ Order placed successfully with ID: $orderId');
          print('Response data: $responseData');

          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('local_cart_items');
          await prefs.remove('cart_total');
          await prefs.remove('cart_ids');
          await prefs.remove('local_orders');

          print('✅ Cleared cart and local_orders cache');

          _showSnackBar('Order placed successfully!');

          await Future.delayed(const Duration(milliseconds: 500));

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => OrderSuccessPage(orderId: orderId),
            ),
          );
        }
      } else if (response.statusCode == 400) {
        _showSnackBar('Invalid request data. Please check your input.');
      } else if (response.statusCode == 401) {
        _showSnackBar('Unauthorized. Please log in again.');
      } else if (response.statusCode == 500) {
        _showSnackBar('Server error. Please try again later.');
      } else {
        _showSnackBar(
          'Failed to place order. Status code: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('Error during checkout: $e');
      _showSnackBar('Network error. Please try again.');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.lightGreen,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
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
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => HistPage()),
                    (Route<dynamic> route) => false,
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
                    MaterialPageRoute(builder: (context) => const CartPage()),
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
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () {
                Scaffold.of(context).openDrawer();
              },
            ),
          ),
          title: const Center(child: Icon(Icons.account_circle, size: 32)),
          actions: [
            IconButton(
              icon: const Icon(Icons.arrow_forward),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isArabic ? 'مفتوح' : 'Open',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                isArabic
                    ? 'يرجى إكمال معلوماتك'
                    : 'Please complete your information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 24),
              _buildFormSection(
                context,
                children: [
                  _buildTextFieldRow(
                    context,
                    icon: Icons.person_outline,
                    label: isArabic ? 'الاسم' : 'Name',
                    hintText: isArabic ? 'الاسم' : 'Name',
                    controller: _nameController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.phone_outlined,
                    label: isArabic ? 'رقم الهاتف' : 'Phone number',
                    hintText: 'Phone number',
                    controller: _phoneController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.email_outlined,
                    label: isArabic ? 'البريد الإلكتروني' : 'E-mail',
                    hintText: 'E-mail',
                    controller: _emailController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.list_alt,
                    label: isArabic ? 'ملاحظات' : 'Notes',
                    hintText: '',
                    isNotes: true,
                    controller: _notesController,
                  ),
                  _buildInfoRow(
                    context,
                    icon: Icons.location_city_outlined,
                    title: isArabic ? 'المحافظة' : 'Governorate',
                    value: selectedGovernorateName ?? 'N/A',
                  ),
                  const Divider(color: Colors.grey, height: 1),
                  _buildInfoRow(
                    context,
                    icon: Icons.home_outlined,
                    title: isArabic ? 'المنطقة' : 'Area',
                    value: selectedAreaName ?? 'N/A',
                  ),
                  const Divider(color: Colors.grey, height: 1),
                  _buildInfoRow(
                    context,
                    icon: Icons.business_outlined,
                    title: isArabic ? 'القطعة' : 'Block',
                    value: selectedBlockName ?? 'N/A',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Align(
                      alignment: isArabic
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const AddressSelectionPage(),
                            ),
                          ).then((_) => _loadData());
                        },
                        child: Text(
                          isArabic ? 'تغيير العنوان' : 'Edit Address',
                        ),
                      ),
                    ),
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.alt_route,
                    label: isArabic ? 'الشارع' : 'Street',
                    hintText: 'Street',
                    controller: _streetController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.alt_route,
                    label: isArabic ? 'الجادة' : 'Avenue',
                    hintText: 'Avenue',
                    controller: _avenueController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.apartment_outlined,
                    label: isArabic ? 'المبنى' : 'Building',
                    hintText: 'Building',
                    controller: _buildingController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.layers_outlined,
                    label: isArabic ? 'الطابق' : 'Floor',
                    hintText: 'Floor',
                    controller: _floorController,
                  ),
                  _buildTextFieldRow(
                    context,
                    icon: Icons.holiday_village_outlined,
                    label: isArabic ? 'الشقة' : 'Apartment',
                    hintText: 'Apartment',
                    controller: _apartmentController,
                  ),
                ],
              ),
            
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: [Color(0xFFFDD835), Color(0xFFFFB300)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: ElevatedButton(
                  onPressed: _purchaseConfirmation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isArabic ? 'تأكيد الشراء' : 'Purchase confirmation',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormSection(
    BuildContext context, {
    required List<Widget> children,
  }) {
    return Card(
      color: Colors.white,
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildTextFieldRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String hintText,
    bool isNotes = false,
    TextEditingController? controller,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.black),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: isNotes ? 5 : 1,
          decoration: InputDecoration(
            hintText: hintText,
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            isDense: true,
          ),
          style: const TextStyle(fontSize: 16),
        ),
        const Divider(color: Colors.grey, height: 1),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, color: Colors.black),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OrderSuccessPage extends StatelessWidget {
  final int orderId;
  const OrderSuccessPage({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Order Placed'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 100,
            ),
            const SizedBox(height: 20),
            const Text(
              'Your order Request have been sent!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text('Order ID: $orderId', style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => HistPage()),
                  (Route<dynamic> route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'View Order Details',
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
