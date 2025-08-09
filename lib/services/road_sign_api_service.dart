import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/prediction_model.dart';
import 'settings_service.dart';

class RoadSignApiService {
  String? _baseUrl;
  final String _fallbackUrl = 'http://10.0.2.2:5000';
  
  // Initialize with default URL, will be updated from settings
  RoadSignApiService() {
    _loadApiUrl();
  }
  
  // Load API URL from settings
  Future<void> _loadApiUrl() async {
    _baseUrl = await SettingsService.getApiUrl();
  }
  
  // Reload API URL from settings (called when URL is changed)
  Future<void> reloadApiUrl() async {
    _baseUrl = await SettingsService.getApiUrl();
  }
  
  // Get current base URL or use fallback
  String get baseUrl => _baseUrl ?? _fallbackUrl;

  // Check if the API is available
  Future<bool> checkApiHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/health'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['status'] == 'ok' && data['model_loaded'] == true;
      }
      return false;
    } catch (e) {
      print('API health check error: $e');
      return false;
    }
  }

  // Predict from image file
  Future<PredictionResponse> predictFromImage(File imageFile) async {
    try {
      // Create multipart request
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/predict'),
      );

      // Add file to request
      request.files.add(
        await http.MultipartFile.fromPath('image', imageFile.path),
      );

      // Send request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      // Handle response
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return PredictionResponse.fromJson(data);
      } else {
        return PredictionResponse.error(
          'Server error: ${response.statusCode}',
        );
      }
    } catch (e) {
      return PredictionResponse.error('Network error: $e');
    }
  }

  // Predict from base64 image (for real-time camera feed)
  Future<PredictionResponse> predictFromBase64(String base64Image) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/predict_webcam'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'image': base64Image}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return PredictionResponse.fromJson(data);
      } else {
        return PredictionResponse.error(
          'Server error: ${response.statusCode}',
        );
      }
    } catch (e) {
      return PredictionResponse.error('Network error: $e');
    }
  }

  // Convert image file to base64
  Future<String> imageToBase64(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return base64Encode(bytes);
  }

  // Convert image bytes to base64
  String bytesToBase64(Uint8List bytes) {
    return base64Encode(bytes);
  }
} 