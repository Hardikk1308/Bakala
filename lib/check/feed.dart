import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/language_provider.dart' as lang;
import 'package:saudi/check/cart.dart';
import 'package:saudi/check/order_history.dart';
import 'package:saudi/cate/model.dart';

class ContactFormPage extends StatefulWidget {
  @override
  _ContactFormPageState createState() => _ContactFormPageState();
}

class _ContactFormPageState extends State<ContactFormPage> {
  final _formKey = GlobalKey<FormState>();
  String? name, email, message, address;
  String countryCode = "+965";
  String phone = "";
  bool _isLoading = false;

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      setState(() => _isLoading = true);

      final url = Uri.parse('https://baqala.api.socialseller.in/api/contactus');
      final headers = {'Content-Type': 'application/json'};
      final body = jsonEncode({
        'name': name,
        'phone': '$countryCode$phone',
        'email': email,
        'message': message,
        'address': address,
      });

      try {
        final response = await http.post(url, headers: headers, body: body);
        if (response.statusCode == 200 || response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Form submitted successfully')),
          );
          _formKey.currentState!.reset();
        } else if (response.statusCode == 500) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Server error. Please try again later.')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to submit. Error: ${response.statusCode}'),
            ),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('An error occurred: $e')));
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<lang.LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;
    final direction = isArabic ? TextDirection.rtl : TextDirection.ltr;

    return Directionality(
      textDirection: direction,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        drawer: Drawer(
          backgroundColor: Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            children: <Widget>[
              DrawerHeader(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black, Colors.grey[800]!],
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
          elevation: 0,
          title: Text(''),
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
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Icon(Icons.shopping_cart, size: 30),
                  ),
                  if (cartIds.length != 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          "${cartIds.length}",
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                  if (cartIds.length != 0)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.grey,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "${total.toStringAsFixed(3)}",
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ContactFormPage()),
                );
              },
              child: Icon(Icons.call, size: 30),
            ),
            SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
              },
              child: Icon(Icons.arrow_back, size: 30),
            ),
            SizedBox(width: 8),
          ],
        ),
        body: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.of(context).size.width * 0.05,
            vertical: MediaQuery.of(context).size.height * 0.02,
          ),
          child: Form(
            key: _formKey,
            child: ListView(
              children: [
                Center(
                  child: Text(
                    isArabic
                        ? 'يرجى ملء معلومات الاتصال'
                        : 'Please fill in the contact information',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Colors.black87,
                    ),
                  ),
                ),
                SizedBox(height: 20),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: isArabic ? 'الاسم' : 'Name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[200],
                    prefixIcon: Icon(Icons.person, color: Colors.black),
                  ),
                  validator: (value) => value!.isEmpty
                      ? (isArabic ? 'يرجى إدخال الاسم' : 'Please enter name')
                      : null,
                  onSaved: (value) => name = value,
                ),
                SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        initialValue: countryCode,
                        decoration: InputDecoration(
                          labelText: isArabic ? 'رمز الدولة' : 'Country Code',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey[200],
                          prefixIcon: Icon(Icons.flag, color: Colors.black),
                        ),
                        onChanged: (val) {
                          countryCode = val;
                        },
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: TextFormField(
                        decoration: InputDecoration(
                          labelText: isArabic ? 'رقم الهاتف' : 'Phone',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey[200],
                          prefixIcon: Icon(Icons.phone, color: Colors.black),
                        ),
                        validator: (val) => val!.isEmpty
                            ? (isArabic
                                  ? 'يرجى إدخال رقم الهاتف'
                                  : 'Enter phone number')
                            : null,
                        onSaved: (val) => phone = val!,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 15),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: isArabic ? 'البريد الإلكتروني' : 'E-mail',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[200],
                    prefixIcon: Icon(Icons.email, color: Colors.black),
                  ),
                  validator: (value) => value!.isEmpty || !value.contains('@')
                      ? (isArabic
                            ? 'يرجى إدخال بريد إلكتروني صحيح'
                            : 'Please enter a valid email')
                      : null,
                  onSaved: (val) => email = val,
                ),
                SizedBox(height: 15),
                TextFormField(
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: isArabic ? 'الرسالة' : 'Message',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[200],
                    prefixIcon: Icon(Icons.message, color: Colors.black),
                  ),
                  validator: (val) => val!.isEmpty
                      ? (isArabic
                            ? 'يرجى إدخال الرسالة'
                            : 'Please enter message')
                      : null,
                  onSaved: (val) => message = val,
                ),
                SizedBox(height: 15),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: isArabic ? 'العنوان' : 'Address',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[200],
                    prefixIcon: Icon(Icons.location_on, color: Colors.black),
                  ),
                  validator: (val) => val!.isEmpty
                      ? (isArabic
                            ? 'يرجى إدخال العنوان'
                            : 'Please enter address')
                      : null,
                  onSaved: (val) => address = val,
                ),
                SizedBox(height: 25),
                _isLoading
                    ? Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _submitForm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[900],
                          padding: EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.send, color: Colors.white),
                            SizedBox(width: 10),
                            Text(
                              isArabic ? 'إرسال' : 'Send',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
