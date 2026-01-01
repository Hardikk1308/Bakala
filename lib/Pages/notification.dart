import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/cart.dart';
import 'package:saudi/check/order_history.dart';
import 'package:saudi/home.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<int> cartIds = [];
  double total = 0.0;
  int _selectedIndex = 1; // Notifications tab is selected by default
  String? governorateId;
  String? areaId;
  String? blockId;

  @override
  void initState() {
    super.initState();
    _loadCartFromStorage();
    _loadLocationFilters();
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

  // Load location filters from SharedPreferences
  Future<void> _loadLocationFilters() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      governorateId = prefs.getString('governorate_id');
      areaId = prefs.getString('area_id');
      blockId = prefs.getString('block_id');
    });
  }

  // Handle bottom navigation bar tap
  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 0) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => StorePage(
            governorateId: governorateId,
            areaId: areaId,
            blockId: blockId, 
          ),
        ),
      );
    } else if (index == 1) {}
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isArabic = !languageProvider.isEnglish;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        key: _scaffoldKey,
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
          title: Text(
            isArabic ? 'الإشعارات' : 'Notifications',
            style: const TextStyle(color: Colors.black),
          ),
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu, color: Colors.black),
              onPressed: () => _scaffoldKey.currentState!.openDrawer(),
            ),
          ),
          actions: [
            GestureDetector(
              onTap: () {
                print('Cart icon tapped, cartIds: $cartIds, total: $total');
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CartPage()),
                ).then((_) => _loadCartFromStorage());
              },
              child: Stack(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 30.0, bottom: 10, top: 10),
                    child: Icon(Icons.shopping_cart, color: Colors.black),
                  ),
                  if (cartIds.isNotEmpty)
                    Positioned(
                      left: 20,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        child: Center(
                          child: Text(
                            "${cartIds.length}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (cartIds.isNotEmpty && total > 0)
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        constraints: const BoxConstraints(minHeight: 16),
                        child: Center(
                          child: Text(
                            "${total.toStringAsFixed(1)}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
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
                print('Call icon tapped');
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ContactFormPage()),
                );
              },
              child: const Icon(Icons.call, color: Colors.black),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: () {
                print('Back arrow icon tapped');
                Navigator.pop(context);
              },
              child: const Icon(Icons.arrow_forward, color: Colors.black),
            ),
            const SizedBox(width: 8),
          ],
          elevation: 1,
        ),
        body: Center(
          child: Column(
            children: [
              const SizedBox(height: 10),
              Text(
                isArabic ? 'الإشعارات' : 'Notifications',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    isArabic
                        ? 'قائمة الإشعارات فارغة'
                        : 'Your notification list is empty',
                    style: const TextStyle(
                      color: Colors.lightBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home),
              label: isArabic ? 'الرئيسية' : 'Home',
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.notifications),
              label: isArabic ? 'الإشعارات' : 'Notifications',
            ),
          ],
          selectedItemColor: Colors.blue,
          unselectedItemColor: Colors.grey,
          backgroundColor: Colors.white,
          type: BottomNavigationBarType.fixed,
        ),
      ),
    );
  }
}
