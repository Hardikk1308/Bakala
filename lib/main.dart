import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:saudi/Pages/land1.dart';
import 'package:saudi/Pages/land2.dart';
import 'package:saudi/Pages/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialToken = await _getInitialToken();
  runApp(MyApp(initialToken: initialToken));
}

Future<String?> _getInitialToken() async {
  String? token;
  for (int i = 0; i < 3; i++) {
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString('auth_token');
      if (token != null) {
        print('Token retrieved from SharedPreferences: $token');
        break;
      }
    } catch (e) {
      print('Attempt $i failed to retrieve token: $e');
      if (i == 2) {
        print(
          'Falling back to in-memory token: null (no fallback implemented)',
        );
      }
    }
  }
  return token;
}

class MyApp extends StatelessWidget {
  final String? initialToken;

  const MyApp({super.key, this.initialToken});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => LanguageProvider())],
      child: Builder(
        builder: (context) {
          return Consumer<LanguageProvider>(
            builder: (context, languageProvider, child) {
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'بقالة',
                locale: languageProvider.isEnglish
                    ? const Locale('en', 'US')
                    : const Locale('ar', 'SA'),
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [
                  Locale('en', 'US'),
                  Locale('ar', 'SA'),
                ],
                theme: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: Colors.deepPurple,
                  ),
                  fontFamily: languageProvider.isEnglish
                      ? null
                      : 'NotoNastaliqUrdu',
                ),
                home: initialToken != null
                    ? AddressSelectionPage()
                    : LanguageCountrySelector(),
              );
            },
          );
        },
      ),
    );
  }
}
