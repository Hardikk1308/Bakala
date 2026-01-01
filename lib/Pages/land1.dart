import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart'; // Import the provider
import 'land2.dart'; // Your AddressSelectionPage

class LanguageCountrySelector extends StatefulWidget {
  const LanguageCountrySelector({super.key});

  @override
  _LanguageCountrySelectorState createState() =>
      _LanguageCountrySelectorState();
}

class _LanguageCountrySelectorState extends State<LanguageCountrySelector> {
  String? selectedCountryKey;

  // Country translations (only Kuwait)
  final Map<String, Map<String, String>> countryNames = {
    "Kuwait": {"en": "kuwait", "ar": "الكويت"},
  };

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);

    return Directionality(
      textDirection: languageProvider.isEnglish
          ? TextDirection.ltr
          : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            children: [
              // Language toggle
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const Icon(Icons.language, size: 28),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        languageProvider.toggleLanguage();
                      },
                      child: Text(
                        languageProvider.isEnglish ? "العربية" : "English",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Country Dropdown
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.only(right: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          itemHeight: 55,
                          value: selectedCountryKey,
                          hint: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              languageProvider.isEnglish
                                  ? "Select your country"
                                  : "اختر دولتك",
                            ),
                          ),
                          icon: const Icon(Icons.arrow_drop_down),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                          dropdownColor: Colors.white,
                          onChanged: (value) {
                            setState(() {
                              selectedCountryKey = value;
                            });
                          },
                          items: countryNames.keys.map((key) {
                            return DropdownMenuItem(
                              value: key,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    height: 55,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.asset(
                                        'assets/logo.png',
                                        height: double.infinity,
                                        width: 80,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Container(
                                                  color: Colors.grey[300],
                                                  child: const Icon(
                                                    Icons.store,
                                                    size: 30,
                                                  ),
                                                ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 15),
                                  Text(
                                    countryNames[key]![languageProvider
                                            .isEnglish
                                        ? "en"
                                        : "ar"]!,
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Next Button
                  if (selectedCountryKey != null)
                    Center(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => AddressSelectionPage(),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(width: 2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(2),
                          child: const Icon(
                            Icons.exit_to_app_outlined,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
