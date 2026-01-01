import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:saudi/check/order_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/Pages/language_provider.dart';

class PhoneAuthScreen extends StatefulWidget {
  @override
  _PhoneAuthScreenState createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  String countryCode = "+965";
  String phoneNumber = "";
  List<Map<String, dynamic>> cartItems = [];
  List<String> cartIds = [];
  double total = 0.0;
  bool isLoading = false;

  final String apiEndpoint =
      'https://baqala.api.socialseller.in/api/user/auth/phone';

  @override
  void initState() {
    super.initState();
    _loadCartFromStorage();
  }

  Future<void> _loadCartFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCartItems = prefs.getString('local_cart_items');
    if (savedCartItems != null) {
      try {
        setState(() {
          cartItems = (json.decode(savedCartItems) as List)
              .cast<Map<String, dynamic>>()
              .map(
                (item) => {
                  'id': item['id']?.toString() ?? 'local_${item['productId']}',
                  'productId': item['productId']?.toString() ?? '',
                  'name': item['name']?.toString() ?? 'Unknown Product',
                  'price': item['price'] is num
                      ? (item['price'] as num).toDouble()
                      : double.tryParse(item['price']?.toString() ?? '0.0') ?? 0.0,
                  'qty': item['qty'] is int
                      ? item['qty']
                      : int.tryParse(item['qty']?.toString() ?? '1') ?? 1,
                  'image': item['image']?.toString() ?? '',
                },
              )
              .toList();
          total = prefs.getDouble('cart_total') ?? 0.0;
          cartIds = cartItems
              .map((item) => item['id']?.toString() ?? '')
              .toList()
              .cast<String>();
        });
      } catch (e) {
        print('Error parsing local_cart_items: $e');
      }
    }
  }

  Future<void> _postPhoneNumber() async {
    if (isLoading || !_formKey.currentState!.validate()) return;

    _formKey.currentState!.save();
    final fullPhoneNumber = countryCode + phoneNumber;

    if (!RegExp(r'^\+965\d{8}$').hasMatch(fullPhoneNumber)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Please enter a valid Kuwaiti phone number (e.g., +96599123456).",
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse(apiEndpoint),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{'phone': fullPhoneNumber}),
      );

      print('API Request:');
      print('URL: $apiEndpoint');
      print(
        'Headers: ${jsonEncode({'Content-Type': 'application/json; charset=UTF-8'})}',
      );
      print('Body: ${jsonEncode({'phone': fullPhoneNumber})}');
      print('API Response Status: ${response.statusCode}');
      print('API Response Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final String? token = responseData['token'];

        await _saveToLocalStorage(fullPhoneNumber, token ?? '');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Authentication successful!"),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HistPage(),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Failed to authenticate. Status code: ${response.statusCode}. ${response.body}",
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: "Retry",
              textColor: Colors.white,
              onPressed: () => _postPhoneNumber(),
            ),
          ),
        );
      }
    } catch (e) {
      print('Error during authentication: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: "Retry",
            textColor: Colors.white,
            onPressed: () => _postPhoneNumber(),
          ),
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _saveToLocalStorage(String phone, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_phone_number', phone);
    await prefs.setString('auth_token', token);
    print("Phone number and token saved to local storage.");
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;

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
                  // Navigator.push(
                  //   context,
                  //   MaterialPageRoute(builder: (context) => ContactFormPage()),
                  // );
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
          title: Text(
            isArabic ? 'المصادقة عبر الهاتف' : 'Phone Authentication',
            style: const TextStyle(color: Colors.black, fontSize: 14),
          ),
          actions: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CartPage()),
                );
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
                // Navigator.push(
                //   context,
                //   MaterialPageRoute(builder: (context) => ContactFormPage()),
                // );
              },
              child: const Icon(Icons.call, color: Colors.black),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
              },
              child: const Icon(Icons.arrow_forward, color: Colors.black),
            ),
            const SizedBox(width: 8),
          ],
          elevation: 1,
        ),
        body: Column(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    Text(
                      isArabic
                          ? "يرجى إدخال رقم الهاتف للمصادقة"
                          : "Please enter the authentication phone number",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          width: 70,
                          child: TextFormField(
                            initialValue: countryCode,
                            decoration: InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.red.shade100,
                              labelText: isArabic ? "الرمز" : "Code",
                            ),
                            onChanged: (val) => countryCode = val,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            decoration: InputDecoration(
                              hintText: isArabic
                                  ? "رقم الهاتف"
                                  : "Authentication phone number",
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.red.shade100,
                            ),
                            keyboardType: TextInputType.phone,
                            validator: (val) =>
                                val == null || val.isEmpty ? "Required" : null,
                            onSaved: (val) => phoneNumber = val ?? "",
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 30),
                    isLoading
                        ? CircularProgressIndicator()
                        : ElevatedButton(
                            onPressed: _postPhoneNumber,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              minimumSize: Size(double.infinity, 45),
                            ),
                            child: Text(
                              isArabic ? "تأكيد" : "Confirm",
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}