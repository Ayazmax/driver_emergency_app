import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const String _apiUrlKey = 'api_url';
  static const String _defaultApiUrl = 'https://10c7-206-206-76-224.ngrok-free.app';

  // Get the API URL from SharedPreferences
  static Future<String> getApiUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiUrlKey) ?? _defaultApiUrl;
  }

  // Save the API URL to SharedPreferences
  static Future<bool> setApiUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_apiUrlKey, url);
  }

  // Reset the API URL to default
  static Future<bool> resetApiUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_apiUrlKey, _defaultApiUrl);
  }
} 