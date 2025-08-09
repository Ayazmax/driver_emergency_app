import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/prediction_model.dart';
import '../services/road_sign_api_service.dart';

class DetectionProvider extends ChangeNotifier {
  final RoadSignApiService _apiService = RoadSignApiService();
  
  bool _isLoading = false;
  PredictionResponse? _lastPrediction;
  bool _isApiAvailable = false;
  String? _errorMessage;

  // Getters
  bool get isLoading => _isLoading;
  PredictionResponse? get lastPrediction => _lastPrediction;
  bool get isApiAvailable => _isApiAvailable;
  String? get errorMessage => _errorMessage;

  // Check API availability
  Future<void> checkApiAvailability() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _isApiAvailable = await _apiService.checkApiHealth();
      if (!_isApiAvailable) {
        _errorMessage = 'API server is not responding or model is not loaded';
      }
    } catch (e) {
      _errorMessage = 'Failed to connect to API: $e';
      _isApiAvailable = false;
    }

    _isLoading = false;
    notifyListeners();
  }

  // Predict from image file
  Future<void> predictFromImage(File imageFile) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lastPrediction = await _apiService.predictFromImage(imageFile);
    } catch (e) {
      _errorMessage = 'Error processing image: $e';
      _lastPrediction = PredictionResponse.error(_errorMessage!);
    }

    _isLoading = false;
    notifyListeners();
  }

  // Predict from base64 image
  Future<void> predictFromBase64(String base64Image) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lastPrediction = await _apiService.predictFromBase64(base64Image);
    } catch (e) {
      _errorMessage = 'Error processing image: $e';
      _lastPrediction = PredictionResponse.error(_errorMessage!);
    }

    _isLoading = false;
    notifyListeners();
  }

  // Reset state
  void reset() {
    _lastPrediction = null;
    _errorMessage = null;
    notifyListeners();
  }
  
  // Reload API settings when URL is changed in settings
  Future<void> reloadApiSettings() async {
    await _apiService.reloadApiUrl();
    notifyListeners();
  }
} 