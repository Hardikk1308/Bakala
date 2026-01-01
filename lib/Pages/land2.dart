import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:saudi/Pages/land1.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:saudi/home.dart';

class DropdownItem {
  final String id;
  final String nameEn;
  final String nameAr;

  DropdownItem({required this.id, required this.nameEn, required this.nameAr});

  factory DropdownItem.fromJson(Map<String, dynamic> json) {
    return DropdownItem(
      id: json['id'].toString(),
      nameEn:
          json['name_en']?.toString() ?? json['name']?.toString() ?? 'Unknown',
      nameAr:
          json['name_ar']?.toString() ??
          json['name']?.toString() ??
          'غير معروف',
    );
  }

  String getName(bool isEnglish) {
    return isEnglish ? nameEn : nameAr;
  }
}

class ApiService {
  static const String baseUrl = 'https://baqala.api.socialseller.in';

  Future<List<DropdownItem>> fetchGovernorates() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/location/governorates'),
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => DropdownItem.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load governorates: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to load governorates: $e');
    }
  }

  Future<List<DropdownItem>> fetchCities(String governorateId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/location/governorates/$governorateId/areas'),
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> responseBody = json.decode(response.body);
        final List<dynamic> data = responseBody['data'] ?? [];
        return data.map((json) => DropdownItem.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load cities: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to load cities: $e');
    }
  }

  Future<List<DropdownItem>> fetchBlocks(String cityId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/location/areas/$cityId/blocks'),
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> responseBody = json.decode(response.body);
        final List<dynamic> data = responseBody['blocks'] ?? [];
        return data.map((json) => DropdownItem.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load blocks: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Failed to load blocks: $e');
    }
  }
}

class AddressSelectionPage extends StatefulWidget {
  const AddressSelectionPage({super.key});

  @override
  _AddressSelectionPageState createState() => _AddressSelectionPageState();
}

class _AddressSelectionPageState extends State<AddressSelectionPage> {
  String? selectedGovernorate;
  String? selectedCity;
  String? selectedBlock;
  String? selectedGovernorateName;
  String? selectedCityName;
  String? selectedBlockName;
  List<DropdownItem> governorates = [];
  List<DropdownItem> cities = [];
  List<DropdownItem> blocks = [];
  bool isLoadingGovernorates = false;
  bool isLoadingCities = false;
  bool isLoadingBlocks = false;
  String? governoratesError;
  String? citiesError;
  String? blocksError;
  String? _displayedAddress;

  final ApiService apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadSavedAddress();
    final languageProvider = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );
    languageProvider.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    Provider.of<LanguageProvider>(
      context,
      listen: false,
    ).removeListener(_onLanguageChanged);
    super.dispose();
  }

  void _onLanguageChanged() {
    setState(() {
      _updateDisplayedAddress();
    });
  }

  Future<void> _fetchGovernorates() async {
    setState(() {
      isLoadingGovernorates = true;
      governoratesError = null;
    });
    try {
      final fetchedGovernorates = await apiService.fetchGovernorates();
      setState(() {
        governorates = fetchedGovernorates;
        isLoadingGovernorates = false;
        if (selectedGovernorate != null) {
          _fetchCities(selectedGovernorate!);
        }
        _updateDisplayedAddress();
      });
    } catch (e) {
      setState(() {
        governoratesError = e.toString();
        isLoadingGovernorates = false;
      });
    }
  }

  Future<void> _fetchCities(String governorateId) async {
    setState(() {
      isLoadingCities = true;
      citiesError = null;
      cities = [];
      selectedCity = null;
      blocks = [];
      selectedBlock = null;
    });
    try {
      final fetchedCities = await apiService.fetchCities(governorateId);
      setState(() {
        cities = fetchedCities;
        isLoadingCities = false;
        if (selectedCityName != null) {
          final savedCity = cities.firstWhere(
            (item) => item.nameEn == selectedCityName,
            orElse: () => DropdownItem(id: '', nameEn: '', nameAr: ''),
          );
          if (savedCity.id.isNotEmpty) {
            selectedCity = savedCity.id;
            _fetchBlocks(selectedCity!);
          }
        }
        _updateDisplayedAddress();
      });
    } catch (e) {
      setState(() {
        citiesError = e.toString();
        isLoadingCities = false;
      });
    }
  }

  Future<void> _fetchBlocks(String cityId) async {
    setState(() {
      isLoadingBlocks = true;
      blocksError = null;
      blocks = [];
      selectedBlock = null;
    });
    try {
      final fetchedBlocks = await apiService.fetchBlocks(cityId);
      setState(() {
        blocks = fetchedBlocks;
        isLoadingBlocks = false;
        if (selectedBlockName != null) {
          final savedBlock = blocks.firstWhere(
            (item) => item.nameEn == selectedBlockName,
            orElse: () => DropdownItem(id: '', nameEn: '', nameAr: ''),
          );
          if (savedBlock.id.isNotEmpty) {
            selectedBlock = savedBlock.id;
          }
        }
        _updateDisplayedAddress();
      });
    } catch (e) {
      setState(() {
        blocksError = e.toString();
        isLoadingBlocks = false;
      });
    }
  }

  Future<void> _loadSavedAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedGovernorateId = prefs.getString('governorateId');
    final savedAreaId = prefs.getString('areaId');
    final savedBlockId = prefs.getString('blockId');
    final savedGovernorateName = prefs.getString('governorateName');
    final savedAreaName = prefs.getString('areaName');
    final savedBlockName = prefs.getString('blockName');

    setState(() {
      selectedGovernorate = savedGovernorateId;
      selectedCity = savedAreaId;
      selectedBlock = savedBlockId;
      selectedGovernorateName = savedGovernorateName;
      selectedCityName = savedAreaName;
      selectedBlockName = savedBlockName;
      _updateDisplayedAddress();
    });

    if (savedGovernorateId != null) {
      _fetchGovernorates();
    } else {
      _fetchGovernorates();
    }
  }

  void _updateDisplayedAddress() {
    final isEnglish = Provider.of<LanguageProvider>(
      context,
      listen: false,
    ).isEnglish;
    String? govName, cityName, blockName;

    if (selectedGovernorate != null) {
      final govItem = governorates.firstWhere(
        (item) => item.id == selectedGovernorate,
        orElse: () => DropdownItem(id: '', nameEn: '', nameAr: ''),
      );
      govName = govItem.id.isNotEmpty ? govItem.getName(isEnglish) : null;
    }

    if (selectedCity != null) {
      final cityItem = cities.firstWhere(
        (item) => item.id == selectedCity,
        orElse: () => DropdownItem(id: '', nameEn: '', nameAr: ''),
      );
      cityName = cityItem.id.isNotEmpty ? cityItem.getName(isEnglish) : null;
    }

    if (selectedBlock != null) {
      final blockItem = blocks.firstWhere(
        (item) => item.id == selectedBlock,
        orElse: () => DropdownItem(id: '', nameEn: '', nameAr: ''),
      );
      blockName = blockItem.id.isNotEmpty ? blockItem.getName(isEnglish) : null;
    }

    if (govName != null && cityName != null && blockName != null) {
      _displayedAddress = isEnglish
          ? "$govName, $cityName, $blockName"
          : "$blockName، $cityName، $govName"; 
    } else {
      _displayedAddress = null;
    }
  }

  Future<void> _saveAndNavigate() async {
    if (selectedGovernorate == null ||
        selectedCity == null ||
        selectedBlock == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Provider.of<LanguageProvider>(context, listen: false).isEnglish
                ? 'Please select a governorate, area, and block.'
                : 'يرجى اختيار محافظة ومنطقة وقطعة.',
          ),
        ),
      );
      return;
    }

    final governorateItem = governorates.firstWhere(
      (item) => item.id == selectedGovernorate,
    );
    final cityItem = cities.firstWhere((item) => item.id == selectedCity);
    final blockItem = blocks.firstWhere((item) => item.id == selectedBlock);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('governorateId', selectedGovernorate!);
    await prefs.setString('areaId', selectedCity!);
    await prefs.setString('blockId', selectedBlock!);
    await prefs.setString('governorateName', governorateItem.nameEn);
    await prefs.setString('areaName', cityItem.nameEn);
    await prefs.setString('blockName', blockItem.nameEn);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => StorePage(
          governorateId: selectedGovernorate,
          areaId: selectedCity,
          blockId: selectedBlock,
        ),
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
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_displayedAddress != null)
                Expanded(
                  child: Text(
                    _displayedAddress!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: isArabic ? TextAlign.right : TextAlign.left,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.5),
                            spreadRadius: 1,
                            blurRadius: 3,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.language, size: 28),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () {
                                  languageProvider.toggleLanguage();
                                },
                                child: Text(
                                  isArabic ? "English" : "العربية",
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const LanguageCountrySelector(),
                                ),
                              );
                            },
                            child: Container(
                              width: 100,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  isArabic ? "الكويت" : "Kuwait",
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  _buildDropdownSection(
                    context,
                    label: isArabic ? "المحافظة" : "Governorate",
                    icon: Icons.business_outlined,
                    items: governorates,
                    selectedValue: selectedGovernorate,
                    isLoading: isLoadingGovernorates,
                    error: governoratesError,
                    onChanged: (value) {
                      setState(() {
                        selectedGovernorate = value;
                        selectedCity = null;
                        selectedBlock = null;
                        cities = [];
                        blocks = [];
                        if (value != null) {
                          _fetchCities(value);
                        }
                        _updateDisplayedAddress();
                      });
                    },
                  ),
                  const SizedBox(height: 15),
                  _buildDropdownSection(
                    context,
                    label: isArabic ? "المنطقة" : "Area",
                    icon: Icons.location_city_outlined,
                    items: cities,
                    selectedValue: selectedCity,
                    isLoading: isLoadingCities,
                    error: citiesError,
                    onChanged: (value) {
                      setState(() {
                        selectedCity = value;
                        selectedBlock = null;
                        blocks = [];
                        if (value != null) {
                          _fetchBlocks(value);
                        }
                        _updateDisplayedAddress();
                      });
                    },
                  ),
                  const SizedBox(height: 15),
                  _buildDropdownSection(
                    context,
                    label: isArabic ? "القطعة" : "Block",
                    icon: Icons.home_outlined,
                    items: blocks,
                    selectedValue: selectedBlock,
                    isLoading: isLoadingBlocks,
                    error: blocksError,
                    onChanged: (value) {
                      setState(() {
                        selectedBlock = value;
                        _updateDisplayedAddress();
                      });
                    },
                  ),
                  const SizedBox(height: 40),
                  GestureDetector(
                    onTap: _saveAndNavigate,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFDD835), Color(0xFFFFB300)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isArabic ? Icons.arrow_back : Icons.arrow_forward,
                            color: Colors.white,
                            size: 30,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isArabic ? "أدخل" : "Enter",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownSection(
    BuildContext context, {
    required String label,
    required IconData icon,
    required List<DropdownItem> items,
    required String? selectedValue,
    required bool isLoading,
    required String? error,
    required Function(String?) onChanged,
  }) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final isEnglish = languageProvider.isEnglish;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.black, size: 24),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(10),
          ),
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : error != null
              ? Center(
                  child: Text(
                    isEnglish ? "Error: $error" : "خطأ: $error",
                    style: const TextStyle(color: Colors.red),
                  ),
                )
              : DropdownButton<String>(
                  hint: Text(
                    isEnglish ? "Select $label" : "اختر $label",
                    style: const TextStyle(color: Colors.grey),
                  ),
                  value: selectedValue,
                  isExpanded: true,
                  underline: const SizedBox(),
                  onChanged: onChanged,
                  items: items.map((item) {
                    return DropdownMenuItem<String>(
                      value: item.id,
                      child: Text(
                        item.getName(isEnglish),
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}
