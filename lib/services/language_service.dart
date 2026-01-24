import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageService extends ChangeNotifier {
  Locale _locale = const Locale('en');
  bool _isFirstTime = true;

  Locale get locale => _locale;
  bool get isFirstTime => _isFirstTime;

  Future<void> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('language');
    _isFirstTime = code == null;
    _locale = Locale(code ?? 'en');
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    _locale = Locale(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', code);
    _isFirstTime = false;
    notifyListeners();
  }
}
