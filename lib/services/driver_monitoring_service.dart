import 'dart:async';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:flutter/foundation.dart';

enum DriverState {
  normalDriving,
  aggressiveDriving,
  drowsyDriving,
  distractedDriving
}

class DriverMonitoringService {
  final FaceDetector _faceDetector;
  Timer? _drowsinessTimer;
  DateTime? _lastEyesOpenTime;
  DateTime? _lastFaceForwardTime;
  DateTime? _lastWarningTime;
  
  // Thresholds for different behaviors - camera is below driver, looking away from camera = looking at road
  static const double _headRotationThreshold = 45.0; // Allow checking mirrors/blind spots
  static const double _lookingAtCameraThreshold = 15.0; // Looking directly at camera (phone) - distraction
  static const double _lookingAtRoadThreshold = 20.0; // Looking away from camera (at road) - normal
  static const double _eyeOpenThreshold = 0.3; // Keep same for drowsiness detection
  static const Duration _drowsinessThreshold = Duration(milliseconds: 2000); // Slightly increased
  static const Duration _distractionThreshold = Duration(milliseconds: 3000); // Time looking at phone before warning
  static const Duration _minTimeBetweenWarnings = Duration(milliseconds: 3000); // Prevent too frequent warnings
  
  DriverMonitoringService() : _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      enableClassification: true,
      enableTracking: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  Future<DriverState> analyzeDriverState(InputImage image) async {
    try {
      print("Starting face detection analysis...");
      print("Image size: ${image.metadata?.size}, format: ${image.metadata?.format}");
      
      // Check if enough time has passed since last warning
      if (_lastWarningTime != null) {
        final timeSinceLastWarning = DateTime.now().difference(_lastWarningTime!);
        if (timeSinceLastWarning < _minTimeBetweenWarnings) {
          print("Skipping analysis - too soon since last warning");
          return DriverState.normalDriving;
        }
      }

      final faces = await _faceDetector.processImage(image);
      print("Face detection completed. Found ${faces.length} faces.");
      
      if (faces.isEmpty) {
        print("No faces detected");
        _updateLastWarningTime();
        return DriverState.distractedDriving;
      }

      final face = faces.first;
      
      // Check head rotation (left/right)
      final headEulerAngleY = face.headEulerAngleY ?? 0;
      // Check head rotation (up/down)
      final headEulerAngleX = face.headEulerAngleX ?? 0;
      
      print("Head rotation - X: $headEulerAngleX°, Y: $headEulerAngleY°");
      
      // Get eye open probability
      final leftEyeOpen = face.leftEyeOpenProbability ?? 0;
      final rightEyeOpen = face.rightEyeOpenProbability ?? 0;
      final averageEyeOpen = (leftEyeOpen + rightEyeOpen) / 2;
      
      print("Eye openness - Left: $leftEyeOpen, Right: $rightEyeOpen, Average: $averageEyeOpen");

      // Update timestamps for drowsiness detection
      if (averageEyeOpen > _eyeOpenThreshold) {
        _lastEyesOpenTime = DateTime.now();
        print("Eyes detected as open");
      } else {
        print("Eyes detected as closed");
      }
      
      // Update face forward timestamp - camera is below driver, so looking away from camera = looking at road
      // Positive X angle = looking up/away from camera = looking at road (GOOD)
      // Negative X angle = looking down at camera = looking at phone (BAD)
      
      // More forgiving logic: assume driver is looking at road unless clearly looking at phone
      final bool isLookingAtPhone = headEulerAngleY.abs() < _lookingAtCameraThreshold && 
                                    headEulerAngleX.abs() < _lookingAtCameraThreshold;
      final bool isLookingAtRoad = headEulerAngleX > _lookingAtRoadThreshold || 
                                   (headEulerAngleY.abs() < _headRotationThreshold && headEulerAngleX > 0);
      final bool isCheckingMirrors = headEulerAngleY.abs() > _headRotationThreshold;
      
      if (isLookingAtRoad || isCheckingMirrors) {
        _lastFaceForwardTime = DateTime.now();
        if (isCheckingMirrors) {
          print("Driver checking mirrors/blind spots (Y: $headEulerAngleY°) - NORMAL");
        } else {
          print("Driver looking at road (X: $headEulerAngleX°, Y: $headEulerAngleY°) - GOOD");
        }
      } else if (isLookingAtPhone) {
        print("Driver looking at phone/camera (X: $headEulerAngleX°, Y: $headEulerAngleY°) - DISTRACTION");
        // Don't update _lastFaceForwardTime - this is distraction
      } else {
        // Default to normal driving for unclear positions
        _lastFaceForwardTime = DateTime.now();
        print("Driver head position unclear, assuming normal driving (X: $headEulerAngleX°, Y: $headEulerAngleY°)");
      }

      // Check for drowsy driving
      if (_lastEyesOpenTime != null) {
        final timeSinceLastEyesOpen = DateTime.now().difference(_lastEyesOpenTime!);
        if (timeSinceLastEyesOpen > _drowsinessThreshold) {
          print("Drowsy driving detected - Eyes closed for ${timeSinceLastEyesOpen.inMilliseconds}ms");
          _updateLastWarningTime();
          return DriverState.drowsyDriving;
        }
      }

      // Check for distracted driving - only if looking away from road for extended time
      if (_lastFaceForwardTime != null) {
        final timeSinceLastFaceForward = DateTime.now().difference(_lastFaceForwardTime!);
        if (timeSinceLastFaceForward > _distractionThreshold) {
          print("Distracted driving detected - Not focused on road for ${timeSinceLastFaceForward.inMilliseconds}ms");
          _updateLastWarningTime();
          return DriverState.distractedDriving;
        }
      }

      // Check for aggressive driving based on rapid head movements
      // Only trigger on extreme lateral movements
      if (headEulerAngleY.abs() > _headRotationThreshold * 1.5) {
        print("Aggressive driving detected - Extreme head movement");
        _updateLastWarningTime();
        return DriverState.aggressiveDriving;
      }

      print("Normal driving state detected");
      return DriverState.normalDriving;
    } catch (e, stackTrace) {
      print('Error in face detection: $e');
      print('Stack trace: $stackTrace');
      return DriverState.normalDriving;
    }
  }

  void _updateLastWarningTime() {
    _lastWarningTime = DateTime.now();
  }

  void dispose() {
    _faceDetector.close();
    _drowsinessTimer?.cancel();
  }
} 