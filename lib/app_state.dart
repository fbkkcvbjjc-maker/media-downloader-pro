import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n.dart';

class AppState extends ChangeNotifier {
  SharedPreferences? _prefs;

  String _lang = 'ar';
  ThemeMode _themeMode = ThemeMode.system;
  bool _wifiOnly = false;
  int _maxConcurrent = 2;
  String _defaultQuality = 'أعلى جودة متاحة';
  String _downloadDir = '';

  String get lang => _lang;
  bool get isArabic => _lang == 'ar';
  ThemeMode get themeMode => _themeMode;
  bool get wifiOnly => _wifiOnly;
  int get maxConcurrent => _maxConcurrent;
  String get defaultQuality => _defaultQuality;
  String get downloadDir => _downloadDir;

  Locale get locale => Locale(_lang);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _lang = _prefs!.getString('lang') ?? 'ar';
    L.isAr = _lang == 'ar';
    final theme = _prefs!.getString('theme') ?? 'system';
    _themeMode = theme == 'light'
        ? ThemeMode.light
        : theme == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
    _wifiOnly = _prefs!.getBool('wifiOnly') ?? false;
    _maxConcurrent = _prefs!.getInt('maxConcurrent') ?? 2;
    _defaultQuality = _prefs!.getString('defaultQuality') ?? 'أعلى جودة متاحة';
    _downloadDir = _prefs!.getString('downloadDir') ?? '';
    notifyListeners();
  }

  Future<void> setLang(String v) async {
    _lang = v;
    L.isAr = v == 'ar';
    await _prefs?.setString('lang', v);
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode v) async {
    _themeMode = v;
    await _prefs?.setString('theme', v == ThemeMode.light ? 'light' : v == ThemeMode.dark ? 'dark' : 'system');
    notifyListeners();
  }

  Future<void> setWifiOnly(bool v) async {
    _wifiOnly = v;
    await _prefs?.setBool('wifiOnly', v);
    notifyListeners();
  }

  Future<void> setMaxConcurrent(int v) async {
    _maxConcurrent = v;
    await _prefs?.setInt('maxConcurrent', v);
    notifyListeners();
  }

  Future<void> setDefaultQuality(String v) async {
    _defaultQuality = v;
    await _prefs?.setString('defaultQuality', v);
    notifyListeners();
  }

  Future<void> setDownloadDir(String v) async {
    _downloadDir = v;
    await _prefs?.setString('downloadDir', v);
    notifyListeners();
  }

  Future<void> reset() async {
    _lang = 'ar';
    L.isAr = true;
    _themeMode = ThemeMode.system;
    _wifiOnly = false;
    _maxConcurrent = 2;
    _defaultQuality = 'أعلى جودة متاحة';
    _downloadDir = '';
    await _prefs?.clear();
    notifyListeners();
  }
}
