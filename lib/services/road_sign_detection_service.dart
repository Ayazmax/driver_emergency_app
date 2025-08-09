import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:path_provider/path_provider.dart';
import '../models/prediction_model.dart';
import 'road_sign_api_service.dart';

class RoadSignDetectionService {
  final RoadSignApiService _apiService = RoadSignApiService();
  Timer? _detectionTimer;
  bool _isDetecting = false;
  bool _isProcessing = false;
  PredictionResponse? _lastPrediction;
  DateTime? _lastDetectionTime;
  
  // Callback for when a road sign is detected
  final Function(PredictionResponse)? onRoadSignDetected;
  
  // Detection settings
  static const Duration _detectionInterval = Duration(milliseconds: 1000); // 1 second
  static const double _confidenceThreshold = 0.75; // 75% confidence
  static const Duration _cooldownPeriod = Duration(seconds: 3); // 3 seconds between same sign detections
  
  RoadSignDetectionService({this.onRoadSignDetected});
  
  bool get isDetecting => _isDetecting;
  bool get isProcessing => _isProcessing;
  PredictionResponse? get lastPrediction => _lastPrediction;
  
  // Check if API is available
  Future<bool> checkApiAvailability() async {
    try {
      // Reload API URL from settings first
      await _apiService.reloadApiUrl();
      return await _apiService.checkApiHealth();
    } catch (e) {
      debugPrint('Error checking API availability: $e');
      return false;
    }
  }
  
  // Start road sign detection
  Future<void> startDetection(MediaStream? rearCameraStream) async {
    if (_isDetecting || rearCameraStream == null) return;
    
    debugPrint('Starting road sign detection...');
    
    // Check API availability first
    final isApiAvailable = await checkApiAvailability();
    if (!isApiAvailable) {
      debugPrint('Road sign detection API is not available');
      return;
    }
    
    _isDetecting = true;
    
    // Start periodic detection
    _detectionTimer = Timer.periodic(_detectionInterval, (timer) async {
      if (!_isDetecting || _isProcessing) return;
      
      await _processFrame(rearCameraStream);
    });
    
    debugPrint('Road sign detection started');
  }
  
  // Stop road sign detection
  void stopDetection() {
    if (!_isDetecting) return;
    
    debugPrint('Stopping road sign detection...');
    
    _detectionTimer?.cancel();
    _detectionTimer = null;
    _isDetecting = false;
    _isProcessing = false;
    
    debugPrint('Road sign detection stopped');
  }
  
  // Process a frame from the rear camera
  Future<void> _processFrame(MediaStream rearCameraStream) async {
    if (_isProcessing) return;
    
    _isProcessing = true;
    
    try {
      // Get video track from the stream
      final videoTracks = rearCameraStream.getVideoTracks();
      if (videoTracks.isEmpty) {
        debugPrint('No video tracks available in rear camera stream');
        return;
      }
      
      final videoTrack = videoTracks.first;
      
      // Capture frame from video track
      final frame = await videoTrack.captureFrame();
      if (frame == null) {
        debugPrint('Failed to capture frame from rear camera');
        return;
      }
      
      // Convert frame to bytes
      final bytes = frame.asUint8List();
      
      // Save frame to temporary file
      final tempFile = await _saveFrameToTempFile(bytes);
      
      // Convert to base64
      final base64Image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      
      // Send for prediction
      final prediction = await _apiService.predictFromBase64(base64Image);
      
      // Clean up temporary file
      await tempFile.delete();
      
      // Process prediction result
      await _processPredictionResult(prediction);
      
    } catch (e) {
      debugPrint('Error processing frame for road sign detection: $e');
    } finally {
      _isProcessing = false;
    }
  }
  
  // Save frame to temporary file
  Future<File> _saveFrameToTempFile(Uint8List bytes) async {
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/road_sign_frame_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await tempFile.writeAsBytes(bytes);
    return tempFile;
  }
  
  // Process prediction result
  Future<void> _processPredictionResult(PredictionResponse prediction) async {
    _lastPrediction = prediction;
    
    if (!prediction.success) {
      debugPrint('Road sign prediction failed: ${prediction.error}');
      return;
    }
    
    // Check if we have any high-confidence predictions
    bool hasHighConfidencePrediction = false;
    
    if (prediction.hasPrediction) {
      for (final pred in prediction.predictions) {
        if (pred.confidence >= _confidenceThreshold) {
          hasHighConfidencePrediction = true;
          break;
        }
      }
    }
    
    // If no high-confidence predictions, check top prediction
    if (!hasHighConfidencePrediction && prediction.topPrediction != null) {
      if (prediction.topPrediction!.confidence >= _confidenceThreshold) {
        hasHighConfidencePrediction = true;
      }
    }
    
    // Only notify if we have a high-confidence prediction and enough time has passed
    if (hasHighConfidencePrediction) {
      final now = DateTime.now();
      
      // Check cooldown period
      if (_lastDetectionTime != null) {
        final timeSinceLastDetection = now.difference(_lastDetectionTime!);
        if (timeSinceLastDetection < _cooldownPeriod) {
          return; // Still in cooldown period
        }
      }
      
      _lastDetectionTime = now;
      
      // Notify about the detection
      onRoadSignDetected?.call(prediction);
      
      debugPrint('Road sign detected: ${_getDetectedSignsText(prediction)}');
    }
  }
  
  // Get text description of detected signs
  String _getDetectedSignsText(PredictionResponse prediction) {
    final List<String> signNames = [];
    
    if (prediction.hasPrediction) {
      for (final pred in prediction.predictions) {
        if (pred.confidence >= _confidenceThreshold) {
          signNames.add('${pred.className} (${(pred.confidence * 100).toStringAsFixed(1)}%)');
        }
      }
    }
    
    if (signNames.isEmpty && prediction.topPrediction != null) {
      final pred = prediction.topPrediction!;
      if (pred.confidence >= _confidenceThreshold) {
        signNames.add('${pred.className} (${(pred.confidence * 100).toStringAsFixed(1)}%)');
      }
    }
    
    return signNames.join(', ');
  }
  
  // Get the most confident prediction for voice announcement
  String? getVoiceAnnouncementText(PredictionResponse prediction) {
    Prediction? bestPrediction;
    
    if (prediction.hasPrediction && prediction.predictions.isNotEmpty) {
      // Find the highest confidence prediction above threshold
      for (final pred in prediction.predictions) {
        if (pred.confidence >= _confidenceThreshold) {
          if (bestPrediction == null || pred.confidence > bestPrediction.confidence) {
            bestPrediction = pred;
          }
        }
      }
    }
    
    // If no high-confidence prediction from the list, check top prediction
    if (bestPrediction == null && prediction.topPrediction != null) {
      if (prediction.topPrediction!.confidence >= _confidenceThreshold) {
        bestPrediction = prediction.topPrediction;
      }
    }
    
    if (bestPrediction != null) {
      return 'Road sign detected: ${bestPrediction.className}';
    }
    
    return null;
  }
  
  // Dispose resources
  void dispose() {
    stopDetection();
  }
} 