import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

enum FloodRisk {
  none,
  low,
  moderate,
  high,
}

class FloodDetectionService {
  // Check interval
  static const Duration _checkInterval = Duration(minutes: 5);
  
  // Search radius in km
  static const double _searchRadiusKm = 5.0;
  
  // Rain thresholds (mm per hour)
  static const double _lowRainThreshold = 2.5; // Light rain
  static const double _moderateRainThreshold = 10.0; // Moderate rain
  static const double _heavyRainThreshold = 50.0; // Heavy rain/potential flooding
  
  Timer? _timer;
  DateTime? _lastCheckTime;
  FloodRisk _currentRisk = FloodRisk.none;
  bool _isMonitoring = false;
  
  // API key for OpenWeatherMap
  final String _apiKey = 'd1afd7c2b937fc33e4c97fe5f0fa25af';
  
  // Callback for when flood risk changes
  final Function(FloodRisk, String)? onFloodRiskChanged;
  
  FloodDetectionService({
    required this.onFloodRiskChanged,
  });
  
  Future<void> startMonitoring(Position currentPosition) async {
    if (_isMonitoring) return;
    
    _isMonitoring = true;
    
    // Check immediately on start
    await _checkFloodRisk(currentPosition);
    
    // Set up timer for periodic checks
    _timer = Timer.periodic(_checkInterval, (timer) async {
      await _checkFloodRisk(currentPosition);
    });
    
    debugPrint('Flood detection monitoring started');
  }
  
  Future<void> _checkFloodRisk(Position position) async {
    _lastCheckTime = DateTime.now();
    
    try {
      debugPrint('Checking flood risk at ${position.latitude}, ${position.longitude}');
      
      // Call weather API
      final weatherData = await _fetchWeatherData(position.latitude, position.longitude);
      
      // Check for flood conditions
      final floodRisk = _analyzeFloodRisk(weatherData);
      
      if (floodRisk != _currentRisk) {
        _currentRisk = floodRisk;
        
        // Generate message based on risk level
        final message = _generateFloodMessage(floodRisk, weatherData);
        
        // Call the callback with the updated risk and message
        onFloodRiskChanged?.call(floodRisk, message);
      } else {
        // Even if risk level hasn't changed, still notify every check interval
        final message = _generateFloodMessage(floodRisk, weatherData);
        onFloodRiskChanged?.call(floodRisk, message);
      }
    } catch (e) {
      debugPrint('Error checking flood risk: $e');
    }
  }
  
  Future<Map<String, dynamic>> _fetchWeatherData(double latitude, double longitude) async {
    // Construct API URL for current weather
    final currentWeatherUrl = 'https://api.openweathermap.org/data/2.5/weather'
        '?lat=$latitude&lon=$longitude&appid=$_apiKey&units=metric';
    
    // Construct API URL for forecast
    final forecastUrl = 'https://api.openweathermap.org/data/2.5/forecast'
        '?lat=$latitude&lon=$longitude&appid=$_apiKey&units=metric';
    
    try {
      // Get current weather
      final currentWeatherResponse = await http.get(Uri.parse(currentWeatherUrl));
      if (currentWeatherResponse.statusCode != 200) {
        throw Exception('Failed to load weather data: ${currentWeatherResponse.statusCode}');
      }
      final currentWeatherData = json.decode(currentWeatherResponse.body);
      
      // Get forecast
      final forecastResponse = await http.get(Uri.parse(forecastUrl));
      if (forecastResponse.statusCode != 200) {
        throw Exception('Failed to load forecast data: ${forecastResponse.statusCode}');
      }
      final forecastData = json.decode(forecastResponse.body);
      
      // Combine data
      return {
        'current': currentWeatherData,
        'forecast': forecastData,
      };
    } catch (e) {
      debugPrint('Error fetching weather data: $e');
      rethrow;
    }
  }
  
  FloodRisk _analyzeFloodRisk(Map<String, dynamic> weatherData) {
    try {
      // Get current weather conditions
      final currentWeather = weatherData['current'];
      final forecastList = weatherData['forecast']['list'] as List;
      
      // Check current rain if available
      double currentRainAmount = 0.0;
      if (currentWeather.containsKey('rain')) {
        currentRainAmount = currentWeather['rain']['1h']?.toDouble() ?? 0.0;
      }
      
      // Check weather ID for flood-related conditions
      final int weatherId = currentWeather['weather'][0]['id'];
      
      // Check for extreme weather codes
      // 2xx: Thunderstorm, 3xx: Drizzle, 5xx: Rain, 6xx: Snow, 9xx: Extreme
      final bool isExtreme = weatherId >= 900 && weatherId < 910;
      final bool isHeavyRain = (weatherId >= 500 && weatherId < 600) || 
                              (weatherId >= 200 && weatherId < 300);
      
      // Check upcoming forecast for heavy rain (next 24h)
      double maxUpcomingRain = 0.0;
      for (var i = 0; i < min(8, forecastList.length); i++) { // Check next 24h (8 3-hour intervals)
        var forecast = forecastList[i];
        if (forecast.containsKey('rain')) {
          double rainAmount = forecast['rain']['3h']?.toDouble() ?? 0.0;
          maxUpcomingRain = max(maxUpcomingRain, rainAmount / 3); // Convert to hourly rate
        }
      }
      
      // Determine flood risk based on various factors
      if (isExtreme || currentRainAmount > _heavyRainThreshold || maxUpcomingRain > _heavyRainThreshold) {
        return FloodRisk.high;
      } else if (isHeavyRain || currentRainAmount > _moderateRainThreshold || maxUpcomingRain > _moderateRainThreshold) {
        return FloodRisk.moderate;
      } else if (currentRainAmount > _lowRainThreshold || maxUpcomingRain > _lowRainThreshold) {
        return FloodRisk.low;
      } else {
        return FloodRisk.none;
      }
    } catch (e) {
      debugPrint('Error analyzing flood risk: $e');
      return FloodRisk.none; // Default to no risk on error
    }
  }
  
  String _generateFloodMessage(FloodRisk risk, Map<String, dynamic> weatherData) {
    final currentWeather = weatherData['current'];
    final String mainCondition = currentWeather['weather'][0]['main'];
    final String description = currentWeather['weather'][0]['description'];
    
    switch (risk) {
      case FloodRisk.none:
        return "No flood risk detected within 5km. Current conditions: $description.";
      case FloodRisk.low:
        return "Low flood risk detected within 5km. Light rain expected. Current conditions: $description.";
      case FloodRisk.moderate:
        return "Moderate flood risk within 5km! $mainCondition may cause water accumulation. Drive carefully.";
      case FloodRisk.high:
        return "High flood risk within 5km! Heavy $mainCondition detected. Avoid low-lying areas and consider alternative routes.";
    }
  }
  
  void stopMonitoring() {
    _timer?.cancel();
    _timer = null;
    _isMonitoring = false;
    debugPrint('Flood detection monitoring stopped');
  }
  
  void dispose() {
    stopMonitoring();
  }
  
  bool get isMonitoring => _isMonitoring;
  FloodRisk get currentRisk => _currentRisk;
  DateTime? get lastCheckTime => _lastCheckTime;
}

// Helper functions
int min(int a, int b) => a < b ? a : b;
double max(double a, double b) => a > b ? a : b; 