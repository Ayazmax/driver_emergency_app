import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

class CrashDetectionService {
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  DateTime? _lastCrashDetection;
  DateTime? _monitoringStartTime;
  bool _isMonitoring = false;
  
  // Callback for when a crash is detected
  final Function()? onCrashDetected;
  
  // Crash detection parameters using accelerometer
  static const double _crashGForceThreshold = 3.5; // G-force threshold for crash (3.5G is significant impact)
  static const double _sustainedImpactThreshold = 2.2; // Sustained impact threshold
  static const Duration _impactDuration = Duration(milliseconds: 300); // Impact duration window
  static const Duration _cooldownPeriod = Duration(seconds: 15); 
  static const int _analysisWindowSize = 10; // Number of samples to analyze
  
  // Test mode for easier testing
  static bool testMode = false;
  
  // Accelerometer data buffers
  final List<double> _accelerationMagnitudes = [];
  final List<DateTime> _impactTimestamps = [];
  
  // Crash pattern detection
  DateTime? _impactStartTime;
  double _maxImpactMagnitude = 0.0;
  int _consecutiveHighImpacts = 0;
  
  final bool _debugMode = true;
  
  CrashDetectionService({this.onCrashDetected});
  
  Future<void> startMonitoring() async {
    if (_isMonitoring) return;
    
    try {
      debugPrint('Starting accelerometer-based crash detection...');
      
      // Clear any previous state
      _accelerationMagnitudes.clear();
      _impactTimestamps.clear();
      _lastCrashDetection = null;
      _consecutiveHighImpacts = 0;
      _impactStartTime = null;
      _maxImpactMagnitude = 0.0;
      
      // Add a delay before starting to avoid initial noise
      await Future.delayed(const Duration(seconds: 2));
      
      _isMonitoring = true;
      _monitoringStartTime = DateTime.now();
      
      // Listen to accelerometer events
      _accelerometerSubscription = accelerometerEventStream().listen(
        (AccelerometerEvent event) {
          _analyzeAcceleration(event);
        },
        onError: (error) {
          debugPrint('Error in accelerometer stream: $error');
          _isMonitoring = false;
          
          // Try to restart monitoring after error
          Future.delayed(const Duration(seconds: 5), () {
            if (!_isMonitoring) {
              startMonitoring();
            }
          });
        },
      );
      
      debugPrint('Accelerometer crash detection started successfully');
      debugPrint('Crash detection threshold: ${_crashGForceThreshold}G');
    } catch (e) {
      debugPrint('Error starting crash detection: $e');
      _isMonitoring = false;
      rethrow;
    }
  }
  
  void _analyzeAcceleration(AccelerometerEvent event) {
    if (!_isMonitoring) return;
    
    try {
      // Calculate acceleration magnitude (total G-force)
      final double magnitude = sqrt(
        event.x * event.x + event.y * event.y + event.z * event.z
      ) / 9.81; // Convert to G-force (9.81 m/s² = 1G)
      
      final DateTime now = DateTime.now();
      
      if (_debugMode && magnitude > 1.5) {
        debugPrint('High acceleration detected: ${magnitude.toStringAsFixed(2)}G');
      }
      
      // Add to magnitude history
      _accelerationMagnitudes.add(magnitude);
      
      // Keep buffer size limited
      if (_accelerationMagnitudes.length > _analysisWindowSize) {
        _accelerationMagnitudes.removeAt(0);
      }
      
      // Only proceed with analysis if we have enough samples
      if (_accelerationMagnitudes.length >= _analysisWindowSize) {
        final bool isCrash = _detectCrashPattern(magnitude, now);
        
        if (isCrash) {
          _handleCrashDetection();
        }
      }
    } catch (e) {
      debugPrint('Error analyzing acceleration: $e');
    }
  }
  
  bool _detectCrashPattern(double currentMagnitude, DateTime timestamp) {
    // Check if we're still in cooldown period
    if (_lastCrashDetection != null) {
      final timeSinceLastCrash = timestamp.difference(_lastCrashDetection!);
      if (timeSinceLastCrash < _cooldownPeriod) {
        return false;
      }
    }
    
    // Don't detect crashes for the first 5 seconds of monitoring (unless in test mode)
    if (_monitoringStartTime != null && !testMode) {
      final timeSinceStart = timestamp.difference(_monitoringStartTime!);
      if (timeSinceStart < const Duration(seconds: 5)) {
        return false;
      }
    }
    
    try {
      // In test mode, use lower thresholds for easier testing
      final double crashThreshold = testMode ? 2.0 : _crashGForceThreshold;
      final double sustainedThreshold = testMode ? 1.5 : _sustainedImpactThreshold;
      
      // Check for high G-force impact
      final bool isHighImpact = currentMagnitude > crashThreshold;
      
      if (isHighImpact) {
        _consecutiveHighImpacts++;
        _impactTimestamps.add(timestamp);
        _maxImpactMagnitude = max(_maxImpactMagnitude, currentMagnitude);
        
        if (_impactStartTime == null) {
          _impactStartTime = timestamp;
        }
        
        if (_debugMode) {
          debugPrint('High impact detected: ${currentMagnitude.toStringAsFixed(2)}G (consecutive: $_consecutiveHighImpacts)');
        }
      } else {
        // Reset if we have a gap in high impacts
        if (_consecutiveHighImpacts > 0) {
          final timeSinceLastImpact = timestamp.difference(_impactTimestamps.last);
          if (timeSinceLastImpact > const Duration(milliseconds: 200)) {
            _resetImpactDetection();
          }
        }
      }
      
      // Clean up old impact timestamps
      _impactTimestamps.removeWhere((impactTime) => 
        timestamp.difference(impactTime) > _impactDuration);
      
      // Check for crash conditions:
      // 1. Very high single impact (>5G in normal mode, >3G in test mode)
      // 2. Sustained high impacts over time
      // 3. Multiple consecutive high impacts
      
      final bool isVeryHighImpact = currentMagnitude > (testMode ? 3.0 : 5.0);
      final bool hasSustainedImpact = _impactTimestamps.length >= 3 && 
                                     _maxImpactMagnitude > sustainedThreshold;
      final bool hasConsecutiveImpacts = _consecutiveHighImpacts >= 2;
      
      // Calculate average magnitude over recent samples
      final double avgMagnitude = _accelerationMagnitudes.reduce((a, b) => a + b) / _accelerationMagnitudes.length;
      final bool hasElevatedBaseline = avgMagnitude > (testMode ? 1.2 : 1.3);
      
      final bool isCrash = isVeryHighImpact || 
                          (hasSustainedImpact && hasElevatedBaseline) ||
                          (hasConsecutiveImpacts && currentMagnitude > sustainedThreshold);
      
      if (_debugMode && (isHighImpact || isCrash)) {
        debugPrint('Crash analysis: veryHigh=$isVeryHighImpact, sustained=$hasSustainedImpact, '
                  'consecutive=$hasConsecutiveImpacts, elevated=$hasElevatedBaseline, '
                  'max=${_maxImpactMagnitude.toStringAsFixed(2)}G, avg=${avgMagnitude.toStringAsFixed(2)}G, isCrash=$isCrash');
      }
      
      return isCrash;
    } catch (e) {
      debugPrint('Error in crash pattern detection: $e');
      return false;
    }
  }
  
  void _resetImpactDetection() {
    _consecutiveHighImpacts = 0;
    _impactStartTime = null;
    _maxImpactMagnitude = 0.0;
    _impactTimestamps.clear();
  }
  
  void _handleCrashDetection() {
    debugPrint('CRASH DETECTED! 🚨 Max impact: ${_maxImpactMagnitude.toStringAsFixed(2)}G');
    _lastCrashDetection = DateTime.now();
    
    // Reset detection state
    _resetImpactDetection();
    
    // Call the callback if provided
    onCrashDetected?.call();
  }
  
  Future<void> stopMonitoring() async {
    debugPrint('Stopping accelerometer crash detection...');
    
    _isMonitoring = false;
    _accelerationMagnitudes.clear();
    _impactTimestamps.clear();
    _monitoringStartTime = null;
    _resetImpactDetection();
    
    // Cancel accelerometer subscription
    await _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
    
    debugPrint('Accelerometer crash detection stopped');
  }
  
  bool get isMonitoring => _isMonitoring;
  
  void dispose() {
    stopMonitoring();
  }
} 