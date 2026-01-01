import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:saudi/Pages/land2.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/order_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Enums for language-agnostic values
enum RequestType { immediateOnly, immediateAndScheduled }

enum DeliveryService { free, paid }

class ApplicationPage extends StatefulWidget {
  @override
  _ApplicationPageState createState() => _ApplicationPageState();
}

class _ApplicationPageState extends State<ApplicationPage> {
  final _formKey = GlobalKey<FormState>();
  final _arabicNameController = TextEditingController();
  final _englishNameController = TextEditingController();
  final _arabicAddressController = TextEditingController();
  final _englishAddressController = TextEditingController();
  final _arabicDescriptionController = TextEditingController();
  final _englishDescriptionController = TextEditingController();
  final _taxController = TextEditingController();
  final _minOrderController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _governorate;
  RequestType? _requestType = RequestType.immediateOnly;
  DeliveryService? _deliveryService = DeliveryService.free;
  bool _isLoading = false;
  String _errorMessage = '';

  String? _groceryImageBase64;
  String? _advertisingImageBase64;
  List<DropdownItem> _governorates = [];

  final ImagePicker _picker = ImagePicker();
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _fetchGovernorates();
    // Listen to language changes
    Provider.of<LanguageProvider>(
      context,
      listen: false,
    ).addListener(_onLanguageChanged);
  }

  void _onLanguageChanged() {
    setState(() {
      // Force rebuild to update dropdown display text
    });
  }

  @override
  void dispose() {
    Provider.of<LanguageProvider>(
      context,
      listen: false,
    ).removeListener(_onLanguageChanged);
    _arabicNameController.dispose();
    _englishNameController.dispose();
    _arabicAddressController.dispose();
    _englishAddressController.dispose();
    _arabicDescriptionController.dispose();
    _englishDescriptionController.dispose();
    _taxController.dispose();
    _minOrderController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _fetchGovernorates() async {
    try {
      final fetchedGovernorates = await _apiService.fetchGovernorates();
      setState(() {
        _governorates = fetchedGovernorates;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fetching governorates: $e';
      });
    }
  }

  Future<void> _pickImage(bool isGroceryImage) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      setState(() {
        if (isGroceryImage) {
          _groceryImageBase64 = base64Image;
        } else {
          _advertisingImageBase64 = base64Image;
        }
      });
    }
  }

  Future<void> _sendRequest() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';
      final languageProvider = Provider.of<LanguageProvider>(
        context,
        listen: false,
      );

      final url = Uri.parse(
        'https://baqala.api.socialseller.in/api/joinRequest',
      );
      try {
        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: json.encode({
            'grocery_name_arabic': _arabicNameController.text,
            'grocery_name_english': _englishNameController.text,
            'grocery_address_arabic': _arabicAddressController.text,
            'grocery_address_english': _englishAddressController.text,
            'grocery_description_arabic': _arabicDescriptionController.text,
            'grocery_description_english': _englishDescriptionController.text,
            'tax': _taxController.text,
            'minimum_order_value': _minOrderController.text,
            'phone_number': _phoneController.text,
            'governorate': _governorate,
            'request_type': _requestType == RequestType.immediateOnly
                ? (languageProvider.isEnglish
                      ? 'Immediate requests only'
                      : 'الطلبات الفورية فقط')
                : (languageProvider.isEnglish
                      ? 'Immediate and Scheduled requests'
                      : 'الطلبات الفورية والمجدولة'),
            'delivery_service': _deliveryService == DeliveryService.free
                ? (languageProvider.isEnglish ? 'free delivery' : 'توصيل مجاني')
                : (languageProvider.isEnglish
                      ? 'paid delivery'
                      : 'توصيل مدفوع'),
            'grocery_image': _groceryImageBase64,
            'advertising_image': _advertisingImageBase64,
          }),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                languageProvider.isEnglish
                    ? 'Request sent successfully'
                    : 'تم إرسال الطلب بنجاح',
              ),
            ),
          );
          _clearFields();
        } else {
          throw Exception('Failed to send request: ${response.body}');
        }
      } catch (e) {
        setState(() {
          _errorMessage = languageProvider.isEnglish ? 'Error: $e' : 'خطأ: $e';
        });
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _clearFields() {
    _arabicNameController.clear();
    _englishNameController.clear();
    _arabicAddressController.clear();
    _englishAddressController.clear();
    _arabicDescriptionController.clear();
    _englishDescriptionController.clear();
    _taxController.clear();
    _minOrderController.clear();
    _phoneController.clear();
    setState(() {
      _governorate = null;
      _requestType = RequestType.immediateOnly;
      _deliveryService = DeliveryService.free;
      _groceryImageBase64 = null;
      _advertisingImageBase64 = null;
    });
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
          title: Text(
            isArabic ? 'طلب الانضمام' : 'Request to Join',
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w500,
              fontSize: 20,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu, color: Colors.black),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF5F7FA), Color(0xFFE0E7F0)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic
                          ? 'يرجى ملء معلومات الطلب'
                          : 'Please fill out the application information',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 25),
                    _buildTextField(
                      controller: _arabicNameController,
                      label: isArabic
                          ? 'اسم البقالة بالعربية'
                          : 'Grocery name in Arabic',
                      icon: Icons.store,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _englishNameController,
                      label: isArabic
                          ? 'اسم البقالة بالإنجليزية'
                          : 'Grocery name in English',
                      icon: Icons.store,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _arabicAddressController,
                      label: isArabic
                          ? 'عنوان البقالة بالعربية'
                          : 'Grocery address in Arabic',
                      icon: Icons.location_on,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _englishAddressController,
                      label: isArabic
                          ? 'عنوان البقالة بالإنجليزية'
                          : 'Grocery address in English',
                      icon: Icons.location_on,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _arabicDescriptionController,
                      label: isArabic
                          ? 'وصف البقالة بالعربية'
                          : 'Grocery description in Arabic',
                      icon: Icons.description,
                      maxLines: 3,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _englishDescriptionController,
                      label: isArabic
                          ? 'وصف البقالة بالإنجليزية'
                          : 'Grocery description in English',
                      icon: Icons.description,
                      maxLines: 3,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _taxController,
                      label: isArabic ? 'الضريبة' : 'Tax',
                      icon: Icons.monetization_on,
                      keyboardType: TextInputType.number,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _minOrderController,
                      label: isArabic
                          ? 'الحد الأدنى للطلب'
                          : 'Minimum order value',
                      icon: Icons.attach_money,
                      keyboardType: TextInputType.number,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildTextField(
                      controller: _phoneController,
                      label: isArabic ? 'رقم الهاتف' : 'Phone number',
                      icon: Icons.phone,
                      keyboardType: TextInputType.phone,
                      validator: (value) => value!.isEmpty
                          ? (isArabic ? 'الحقل مطلوب' : 'Field is required')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildDropdownField(
                      label: isArabic ? 'المحافظة' : 'Governorate',
                      value: _governorate,
                      items: _governorates
                          .map(
                            (DropdownItem item) => DropdownMenuItem<String>(
                              value: item.id,
                              child: Text(
                                item.getName(languageProvider.isEnglish),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (newValue) {
                        setState(() {
                          _governorate = newValue;
                        });
                      },
                      validator: (value) => value == null
                          ? (isArabic
                                ? 'يرجى اختيار المحافظة'
                                : 'Please select a governorate')
                          : null,
                    ),
                    const SizedBox(height: 15),
                    _buildDropdownField(
                      label: isArabic ? 'نوع الطلبات' : 'The type of requests',
                      value: _requestType,
                      items: [
                        DropdownMenuItem(
                          value: RequestType.immediateOnly,
                          child: Text(
                            isArabic
                                ? 'الطلبات الفورية فقط'
                                : 'Immediate requests only',
                          ),
                        ),
                        DropdownMenuItem(
                          value: RequestType.immediateAndScheduled,
                          child: Text(
                            isArabic
                                ? 'الطلبات الفورية والمجدولة'
                                : 'Immediate and Scheduled requests',
                          ),
                        ),
                      ],
                      onChanged: (newValue) {
                        setState(() {
                          _requestType = newValue;
                        });
                      },
                    ),
                    const SizedBox(height: 15),
                    _buildDropdownField(
                      label: isArabic ? 'خدمة التوصيل' : 'Delivery Service',
                      value: _deliveryService,
                      items: [
                        DropdownMenuItem(
                          value: DeliveryService.free,
                          child: Text(
                            isArabic ? 'توصيل مجاني' : 'free delivery',
                          ),
                        ),
                        DropdownMenuItem(
                          value: DeliveryService.paid,
                          child: Text(
                            isArabic ? 'توصيل مدفوع' : 'paid delivery',
                          ),
                        ),
                      ],
                      onChanged: (newValue) {
                        setState(() {
                          _deliveryService = newValue;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    _buildImagePicker(
                      label: isArabic ? 'صورة البقالة' : 'Grocery Image',
                      imageBase64: _groceryImageBase64,
                      onTap: () => _pickImage(true),
                    ),
                    const SizedBox(height: 15),
                    _buildImagePicker(
                      label: isArabic ? 'صورة الإعلان' : 'Advertising Image',
                      imageBase64: _advertisingImageBase64,
                      onTap: () => _pickImage(false),
                    ),
                    const SizedBox(height: 20),
                    _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : ElevatedButton(
                            onPressed: _sendRequest,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue[900],
                              padding: const EdgeInsets.symmetric(
                                vertical: 15,
                                horizontal: 100,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 5,
                            ),
                            child: Text(
                              isArabic ? 'إرسال الطلب' : 'Send the request',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                    if (_errorMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 15),
                        child: Text(
                          _errorMessage,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int? maxLines,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.black87),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.black87, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
    String? Function(T?)? validator,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      items: items,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(Icons.location_city, color: Colors.black87),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.black87, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      validator: validator,
    );
  }

  Widget _buildImagePicker({
    required String label,
    required String? imageBase64,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[400]!),
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.2),
              spreadRadius: 2,
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: imageBase64 != null
              ? Image.memory(
                  base64Decode(imageBase64),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                )
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
        ),
      ),
    );
  }
}
