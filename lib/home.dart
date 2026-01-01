import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:saudi/Pages/RequestToJoinPage.dart';
import 'package:saudi/Pages/category.dart';
import 'package:saudi/Pages/land2.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/Pages/notification.dart';
import 'package:saudi/check/feed.dart';
import 'package:saudi/check/order_history.dart';
import 'package:saudi/check/cart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class Shop {
  final int id;
  final String nameEn;
  final String nameAr;
  final String phone;
  final bool freeDelivery;
  final String image;
  final bool isOpen;
  final int governorateId;
  final int areaId;
  final int blockId;
  final String? openTime;
  final String? closeTime;

  Shop({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.phone,
    required this.freeDelivery,
    required this.image,
    required this.isOpen,
    required this.governorateId,
    required this.areaId,
    required this.blockId,
    this.openTime,
    this.closeTime,
  });

  factory Shop.fromJson(Map<String, dynamic> json) {
    final String genericName = json['name']?.toString() ?? '';
    final String parsedNameEn = json['name_en']?.toString() ?? genericName;
    final String parsedNameAr = json['name_ar']?.toString() ?? genericName;

    // Determine isOpen status from the 'status' field
    final String status =
        json['status']?.toString().trim().toLowerCase() ?? 'closed';
    final bool isOpenStatus = status == 'open';

    return Shop(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      nameEn: parsedNameEn,
      nameAr: parsedNameAr,
      phone: json['phone']?.toString() ?? '',
      freeDelivery: json['freeDelivery'] == true,
      image: json['image']?.toString() ?? '',
      isOpen: isOpenStatus,
      governorateId: json['governorateId'] is int
          ? json['governorateId']
          : int.tryParse(json['governorateId']?.toString() ?? '0') ?? 0,
      areaId: json['areaId'] is int
          ? json['areaId']
          : int.tryParse(json['areaId']?.toString() ?? '0') ?? 0,
      blockId: json['blockId'] is int
          ? json['blockId']
          : int.tryParse(json['blockId']?.toString() ?? '0') ?? 0,
      openTime: json['openTime']?.toString(),
      closeTime: json['closeTime']?.toString(),
    );
  }

  String getName(bool isEnglish) => isEnglish ? nameEn : nameAr;
}

class StorePage extends StatefulWidget {
  final String? governorateId;
  final String? areaId;
  final String? blockId;

  const StorePage({super.key, this.governorateId, this.areaId, this.blockId});

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  late Future<List<Shop>> futureAllShops;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<int> cartIds = [];
  double total = 0.0;
  int _selectedIndex = 0;
  String? _governorateId;
  String? _areaId;
  String? _blockId;

  @override
  void initState() {
    super.initState();
    _loadFiltersAndCart();
  }

  Future<void> _loadFiltersAndCart() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _governorateId = widget.governorateId ?? prefs.getString('governorateId');
      _areaId = widget.areaId ?? prefs.getString('areaId');
      _blockId = widget.blockId ?? prefs.getString('blockId');
      final governorateName = prefs.getString('governorateName') ?? '';
      final areaName = prefs.getString('areaName') ?? '';
      final blockName = prefs.getString('blockName') ?? '';
      if (governorateName.isNotEmpty &&
          areaName.isNotEmpty &&
          blockName.isNotEmpty) {}
      cartIds = prefs.getStringList('cart_ids')?.map(int.parse).toList() ?? [];
      total = prefs.getDouble('cart_total') ?? 0.0;
    });
    print(
      'Loaded filters: governorateId=$_governorateId, areaId=$_areaId, blockId=$_blockId',
    );
    print('Loaded cart: cartIds=$cartIds, total=$total');
    if (_governorateId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => AddressSelectionPage()),
        );
      });
    } else {
      futureAllShops = fetchShops();
    }
  }

  Future<List<Shop>> fetchShops() async {
    if (_governorateId == null) {
      print('No governorateId provided, cannot fetch shops');
      return [];
    }

    List<Shop> allShops = [];

    // Fetch open shops
    try {
      final openShops = await _fetchShopsByStatus('open');
      allShops.addAll(openShops);
      print('Fetched ${openShops.length} open shops');
    } catch (e) {
      print('Error fetching open shops: $e');
    }

    // Fetch closed shops
    try {
      final closedShops = await _fetchShopsByStatus('closed');
      allShops.addAll(closedShops);
      print('Fetched ${closedShops.length} closed shops');
    } catch (e) {
      print('Error fetching closed shops: $e');
      // Don't throw error if closed shops fail, just continue with open shops
    }

    // Sort by open status first, then by name
    allShops.sort((a, b) {
      if (a.isOpen && !b.isOpen) return -1;
      if (!a.isOpen && b.isOpen) return 1;
      return a.nameEn.compareTo(b.nameEn);
    });

    print('Total shops fetched: ${allShops.length}');
    return allShops;
  }

  Future<List<Shop>> _fetchShopsByStatus(String status) async {
    String url = 'https://baqala.api.socialseller.in/api/shop';
    Map<String, String> queryParams = {
      'governorateId': _governorateId!,
      'status': status,
    };

    if (_areaId != null) {
      queryParams['areaId'] = _areaId!;
    }
    if (_blockId != null) {
      queryParams['blockId'] = _blockId!;
    }
    queryParams['limit'] = '1000';

    url += '?' + Uri(queryParameters: queryParams).query;
    print('Fetching $status shops from: $url');

    final response = await http
        .get(Uri.parse(url))
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Request timed out'),
        );
    print('API response status code for $status shops: ${response.statusCode}');

    if (response.statusCode == 200) {
      final dynamic decodedData = json.decode(response.body);

      // Handle different response structures
      List<dynamic> items = [];
      if (decodedData is Map<String, dynamic>) {
        if (decodedData.containsKey('data')) {
          items = decodedData['data'] ?? [];
        } else if (decodedData.containsKey('shops')) {
          items = decodedData['shops'] ?? [];
        }
      } else if (decodedData is List) {
        items = decodedData;
      }

      if (items.isEmpty) {
        print('API returned an empty list for $status shops.');
        return [];
      }

      final shops = items.map((json) => Shop.fromJson(json)).toList();
      return shops;
    } else if (response.statusCode == 404) {
      // No shops found with this status in this area
      print('No $status shops found in this area (404)');
      return [];
    } else {
      throw Exception(
        'Failed to load $status shops: Status code ${response.statusCode}',
      );
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 0) {
      print(
        'Home tab tapped, refreshing shops with filters: '
        'governorateId=$_governorateId, areaId=$_areaId, blockId=$_blockId',
      );
      setState(() {
        futureAllShops = fetchShops();
      });
    } else if (index == 1) {
      print('Notifications tab tapped');
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => NotificationPage()),
      ).then((_) {
        setState(() {
          _selectedIndex = 0;
          futureAllShops = fetchShops();
        });
        print('Returned to Home tab from Notifications, refreshing shops');
      });
    }
  }

  Future<void> _launchPhoneCall(String phoneNumber) async {
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    final bool isEnglish = languageProvider.isEnglish;
    final Uri url = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEnglish ? 'Cannot launch phone call' : 'لا يمكن الاتصال',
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
    final bool isEnglish = languageProvider.isEnglish;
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
            isEnglish
                ? 'WhatsApp not installed or an issue occurred'
                : 'واتساب غير مثبت أو هناك مشكلة',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isEnglish = languageProvider.isEnglish;
    final isArabic = !isEnglish;

    return WillPopScope(
      onWillPop: () async {
        print(
          'System back button pressed, canPop: ${Navigator.canPop(context)}',
        );
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
          return false;
        } else {
          print('No previous screen, navigating to FeedPage');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => FeedPage()),
          );
          return false;
        }
      },
      child: Directionality(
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
                    ).then((_) => _loadFiltersAndCart());
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.group_add),
                  title: Text(isArabic ? 'طلب الانضمام' : 'Request to join'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ApplicationPage(),
                      ),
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
                      MaterialPageRoute(
                        builder: (context) => ContactFormPage(),
                      ),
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
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    (isEnglish ? 'Stores' : 'بقالة'),
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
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
                  ).then((_) => _loadFiltersAndCart());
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
              const SizedBox(width: 5),
              IconButton(
                onPressed: () {
                  print('Address selection icon tapped');
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AddressSelectionPage(),
                    ),
                  ).then((_) {
                    _loadFiltersAndCart();
                    setState(() {
                      futureAllShops = fetchShops();
                    });
                  });
                },
                icon: Icon(
                  isArabic ? Icons.arrow_back : Icons.arrow_forward,
                  color: Colors.black,
                ),
              ),
            ],
            elevation: 1,
          ),
          body: _selectedIndex == 0
              ? RefreshIndicator(
                  onRefresh: () async {
                    setState(() {
                      futureAllShops = fetchShops();
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: FutureBuilder<List<Shop>>(
                      future: futureAllShops,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        } else if (snapshot.hasError) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 64,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  isArabic
                                      ? 'خطأ: ${snapshot.error}'
                                      : 'Error: ${snapshot.error}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () {
                                    setState(() {
                                      futureAllShops = fetchShops();
                                    });
                                  },
                                  child: Text(
                                    isArabic ? 'إعادة المحاولة' : 'Retry',
                                  ),
                                ),
                              ],
                            ),
                          );
                        } else if (!snapshot.hasData ||
                            snapshot.data!.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.store_outlined,
                                  size: 64,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  isArabic
                                      ? 'لا يوجد متاجر حاليًا'
                                      : 'No shops available at this time',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isArabic
                                      ? 'جرب التحديث أو تحقق من الفلاتر'
                                      : 'Try refreshing or check your filters',
                                  style: TextStyle(color: Colors.grey[500]),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.grey[300],
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      futureAllShops = fetchShops();
                                    });
                                  },
                                  child: Text(
                                    isArabic ? 'تحديث' : 'Refresh',
                                    style: TextStyle(color: Colors.black87),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    backgroundColor: Colors.grey[300],
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            AddressSelectionPage(),
                                      ),
                                    ).then((_) {
                                      _loadFiltersAndCart();
                                      setState(() {
                                        futureAllShops = fetchShops();
                                      });
                                    });
                                  },
                                  child: Text(
                                    isArabic
                                        ? 'تغيير العنوان'
                                        : 'Change Address',
                                    style: TextStyle(color: Colors.black87),
                                  ),
                                ),
                              ],
                            ),
                          );
                        } else {
                          final openShops = snapshot.data!
                              .where((shop) => shop.isOpen)
                              .toList();
                          final closedShops = snapshot.data!
                              .where((shop) => !shop.isOpen)
                              .toList();
                          final int openCount = openShops.length;

                          return SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.green[50],
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.green[200]!,
                                    ),
                                  ),
                                  child: Text(
                                    isArabic
                                        ? 'تم العثور على $openCount متاجر مفتوحة'
                                        : 'Found $openCount open shops',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.green[800],
                                    ),
                                  ),
                                ),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        mainAxisSpacing: 8,
                                        crossAxisSpacing: 8,
                                        childAspectRatio: 0.75,
                                      ),
                                  itemCount: openShops.length,
                                  itemBuilder: (context, index) =>
                                      getStore(openShops[index]),
                                ),
                                if (closedShops.isNotEmpty) ...[
                                  const Divider(
                                    height: 32,
                                    thickness: 1,
                                    indent: 8,
                                    endIndent: 8,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8.0,
                                      horizontal: 8.0,
                                    ),
                                    child: Text(
                                      isArabic
                                          ? 'قريباً: ${closedShops.length} متاجر أخرى'
                                          : 'Coming Soon: ${closedShops.length} Other Shops',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          mainAxisSpacing: 8,
                                          crossAxisSpacing: 8,
                                          childAspectRatio: 0.75,
                                        ),
                                    itemCount: closedShops.length,
                                    itemBuilder: (context, index) =>
                                        getStore(closedShops[index]),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }
                      },
                    ),
                  ),
                )
              : Container(),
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
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            items: [
              BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: isEnglish ? 'Home' : 'الرئيسية',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.notifications),
                label: isEnglish ? 'Notifications' : 'الإشعارات',
              ),
            ],
            selectedItemColor: Colors.blue,
            unselectedItemColor: Colors.grey,
            backgroundColor: Colors.white,
            type: BottomNavigationBarType.fixed,
          ),
        ),
      ),
    );
  }

  Widget getStore(Shop shop) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isEnglish = languageProvider.isEnglish;
    final bool isClosed = !shop.isOpen;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: GestureDetector(
        onTap: isClosed
            ? null
            : () {
                print(
                  'Tapped shop: ${shop.getName(isEnglish)} (ID: ${shop.id})',
                );
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => CategoryScreen()),
                ).then((_) => _loadFiltersAndCart());
              },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isClosed ? Colors.grey[200] : Colors.white,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColorFiltered(
                  colorFilter: isClosed
                      ? const ColorFilter.mode(
                          Colors.grey,
                          BlendMode.saturation,
                        )
                      : const ColorFilter.mode(
                          Colors.transparent,
                          BlendMode.saturation,
                        ),
                  child: Image.network(
                    shop.image.isNotEmpty
                        ? shop.image
                        : 'https://via.placeholder.com/150',
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey[200],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                : null,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      print('Image load error for ${shop.image}: $error');
                      return Container(
                        color: Colors.grey[200],
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              'assets/logo.png',
                              width: 60,
                              height: 60,
                              errorBuilder: (context, error, stackTrace) =>
                                  Icon(
                                    Icons.store,
                                    size: 60,
                                    color: Colors.grey[400],
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              shop.getName(isEnglish),
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.3),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withOpacity(isClosed ? 0.9 : 0.8),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isClosed
                            ? Colors.red.withOpacity(0.9)
                            : Colors.green.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, color: Colors.white, size: 8),
                          const SizedBox(width: 4),
                          Text(
                            isClosed
                                ? (isEnglish ? 'Closed' : 'مغلق')
                                : (isEnglish ? 'Open' : 'مفتوح'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        shop.getName(isEnglish),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      if (isClosed)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEnglish
                                  ? 'Shop coming soon'
                                  : 'المتجر قادم قريبا',
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (shop.openTime != null &&
                                shop.closeTime != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.access_time,
                                    color: Colors.red,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isEnglish
                                        ? 'Opens at ${shop.openTime}'
                                        : 'يفتح في ${shop.openTime}',
                                    style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  shop.freeDelivery
                                      ? Icons.local_shipping
                                      : Icons.flash_on,
                                  color: shop.freeDelivery
                                      ? Colors.green
                                      : Colors.orange,
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  shop.freeDelivery
                                      ? (isEnglish
                                            ? 'Free delivery'
                                            : 'توصيل مجاني')
                                      : (isEnglish
                                            ? 'Fast delivery'
                                            : 'توصيل سريع'),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            if (shop.openTime != null &&
                                shop.closeTime != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.access_time,
                                    color: Colors.green,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isEnglish
                                        ? '${shop.openTime} - ${shop.closeTime}'
                                        : '${shop.openTime} - ${shop.closeTime}',
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone, color: Colors.blue, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              shop.phone,
                              style: TextStyle(
                                color: isClosed
                                    ? Colors.grey[400]
                                    : Colors.blue,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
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
}
