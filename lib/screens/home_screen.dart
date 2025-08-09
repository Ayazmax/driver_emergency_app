import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../services/places_service.dart';
import '../services/crash_detection_service.dart';
import '../services/flood_detection_service.dart';
import '../models/place.dart';
import '../config/app_theme.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'dart:async';
import 'package:record/record.dart';
import 'places_screen.dart';
import 'alert_screen.dart';
import '../services/driver_monitoring_service.dart';
import '../services/road_sign_detection_service.dart';
import '../models/prediction_model.dart';
import '../widgets/road_sign_notification.dart';
import 'settings_screen.dart';
import '../services/crash_detection_service.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'dart:typed_data';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';

class HomeScreen extends StatefulWidget {
  final AuthService authService;
  final String? initialDestination;
  final LatLng? initialLocation;
  
  const HomeScreen({
    super.key, 
    required this.authService, 
    this.initialDestination,
    this.initialLocation,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final PlacesService _placesService = PlacesService();
  final _focusNode = FocusNode();
  
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;
  String _errorMessage = '';
  int _selectedIndex = 0;
  MapController _mapController = MapController();
  LatLng _currentLocation = LatLng(6.9271, 79.8612); // Default to Colombo, will be updated with GPS
  bool _hasRealLocation = false; // Track if we have actual GPS location
  TextEditingController _destinationController = TextEditingController();
  bool _isDriving = false;
  LatLng? _destinationLocation;
  List<LatLng>? _routePoints;
  List<Place> _searchResults = [];
  bool _isSearching = false;
  bool _showSearchResults = false;
  bool _isLoadingRoute = false;
  
  // Animation controllers for navbar icons
  late AnimationController _animationController;
  int? _animatingIndex;
  
  // Camera variables
  List<CameraDescription>? cameras;
  CameraController? frontCameraController;
  CameraController? rearCameraController;
  bool _isCameraInitialized = false;
  bool _showCameras = false;
  bool _isCameraInitializing = false;
  
  // WebRTC variables
  RTCVideoRenderer _frontRenderer = RTCVideoRenderer();
  RTCVideoRenderer _rearRenderer = RTCVideoRenderer();
  MediaStream? _frontStream;
  MediaStream? _rearStream;
  bool _isWebRTCInitialized = false;
  
  // Audio recording variables
  MediaStream? _audioStream;
  MediaRecorder? _mediaRecorder;
  bool _isRecording = false;
  String? _audioFilePath;
  DateTime? _recordingStartTime;
  Timer? _recordingTimer;
  
  // Record package
  late final _audioRecorder;
  
  // Format recording duration as mm:ss
  String get _recordingDuration {
    if (_recordingStartTime == null) return "00:00";
    
    final duration = DateTime.now().difference(_recordingStartTime!);
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }
  
  // Distance calculation
  double _distanceInKm = 0.0;
  
  // Driver monitoring variables
  DriverMonitoringService? _driverMonitoringService;
  DriverState _currentDriverState = DriverState.normalDriving;
  Timer? _monitoringTimer;
  
  // Text to speech variables
  late FlutterTts _flutterTts;
  DateTime? _lastVoiceAlert;
  static const Duration _minTimeBetweenVoiceAlerts = Duration(seconds: 5);
  bool _isSpeaking = false;
  
  // Crash detection variables
  CrashDetectionService? _crashDetectionService;
  
  // Flood detection variables
  FloodDetectionService? _floodDetectionService;
  FloodRisk _currentFloodRisk = FloodRisk.none;
  String _floodMessage = "";
  DateTime? _lastFloodCheck;
  bool _showFloodWarning = false;
  
  // Road sign detection variables
  RoadSignDetectionService? _roadSignDetectionService;
  OverlayEntry? _roadSignNotificationOverlay;
  
  Future<void> _onSearchChanged() async {
    final query = _destinationController.text;
    print('Search query: "$query"');
    
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _showSearchResults = false;
        _destinationLocation = null;
        _routePoints = null;
        _isDriving = false;
      });
      return;
    }

    // Don't search if we already have a destination selected
    if (_destinationLocation != null) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _showSearchResults = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _showSearchResults = true;
    });
    
    try {
      print('Searching for places with query: "$query"');
      final results = await _placesService.searchPlaces(query);
      print('Search results: ${results.length} places found');
      
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
          // Always show search results if we have any
          _showSearchResults = results.isNotEmpty;
          print('Setting _showSearchResults to: ${results.isNotEmpty}');
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _searchResults = [];
          _showSearchResults = false;
        });
        print('Error searching places: $e');
      }
    }
  }

  void _selectPlace(Place place) {
    setState(() {
      _destinationController.text = place.displayName;
      _destinationLocation = LatLng(place.lat, place.lon);
      _searchResults = [];
      _showSearchResults = false;
      _focusNode.unfocus();
    });
    
    // Calculate distance and update UI (only if we have real GPS location)
    _updateDistanceToDestination();
    
    // Calculate the center point between current location and destination
    final centerLat = (_currentLocation.latitude + place.lat) / 2;
    final centerLon = (_currentLocation.longitude + place.lon) / 2;
    
    // Calculate appropriate zoom level based on distance
    final latDiff = (_currentLocation.latitude - place.lat).abs();
    final lonDiff = (_currentLocation.longitude - place.lon).abs();
    final maxDiff = latDiff > lonDiff ? latDiff : lonDiff;
    final zoom = 14 - (maxDiff * 10); // Adjust zoom based on distance
    
    // Move map to show both points
    _mapController.move(
      LatLng(centerLat, centerLon),
      zoom.clamp(5, 18), // Clamp zoom between 5 and 18
    );
  }

  void _updateDistanceToDestination() {
    if (_destinationLocation != null && _hasRealLocation) {
      // Only calculate distance if we have real GPS location
      final double distanceInKm = _calculateDistance(_currentLocation, _destinationLocation!);
      
      setState(() {
        _distanceInKm = distanceInKm;
      });
    }
  }

  // Calculate distance between two points in kilometers using the same method as PlacesService
  double _calculateDistance(LatLng start, LatLng destination) {
    const double earthRadius = 6371; // Earth's radius in kilometers
    
    final lat1Rad = start.latitude * (math.pi / 180);
    final lat2Rad = destination.latitude * (math.pi / 180);
    final deltaLatRad = (destination.latitude - start.latitude) * (math.pi / 180);
    final deltaLngRad = (destination.longitude - start.longitude) * (math.pi / 180);
    
    final a = math.sin(deltaLatRad / 2) * math.sin(deltaLatRad / 2) +
        math.cos(lat1Rad) * math.cos(lat2Rad) *
        math.sin(deltaLngRad / 2) * math.sin(deltaLngRad / 2);
    final c = 2 * math.asin(math.sqrt(a));
    
    return earthRadius * c;
  }

  Future<void> _startDriving() async {
    setState(() {
      _isLoading = true;
      _isDriving = true;
    });
    
    // Initialize renderers first, then cameras
    await _initializeRenderers();
    
    // Initialize cameras only when starting to drive
    if (!_isCameraInitialized && !_isCameraInitializing) {
      await _initializeWebRTCCameras();
    }
    
    // Start audio recording first
    await _startAudioRecording();
    
    // Start crash detection with a delay to avoid false positives during startup
    Future.delayed(const Duration(seconds: 3), () {
      if (_isDriving && mounted) {
        _startCrashDetection();
      }
    });
    
    // Start flood detection if we have a position
    _startFloodDetection();
    
    // Start driver monitoring
    _startDriverMonitoring();
    
    // Start road sign detection
    _startRoadSignDetection();
    
    try {
      final routePoints = await _placesService.getRoutePoints(
        _currentLocation,
        _destinationLocation!,
      );
      
      if (mounted) {
        if (routePoints.isEmpty) {
          // Handle empty route points
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not find a route to the destination. Please try another destination.'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
            _isDriving = false;
          });
          
          // Stop recording if we couldn't find a route
          await _stopAudioRecording();
          return;
        }
        
        setState(() {
          _routePoints = routePoints;
          _isLoading = false;
          _showCameras = true; // Show cameras after route is loaded
        });
        
        // Calculate the center and zoom level to show the entire route
        if (routePoints.isNotEmpty) {
          double minLat = routePoints[0].latitude;
          double maxLat = routePoints[0].latitude;
          double minLng = routePoints[0].longitude;
          double maxLng = routePoints[0].longitude;
          
          for (var point in routePoints) {
            minLat = point.latitude < minLat ? point.latitude : minLat;
            maxLat = point.latitude > maxLat ? point.latitude : maxLat;
            minLng = point.longitude < minLng ? point.longitude : minLng;
            maxLng = point.longitude > maxLng ? point.longitude : maxLng;
          }
          
          // Calculate center point
          final centerLat = (minLat + maxLat) / 2;
          final centerLng = (minLng + maxLng) / 2;
          
          // Calculate zoom level based on the route bounds
          final latDiff = (maxLat - minLat).abs();
          final lngDiff = (maxLng - minLng).abs();
          final maxDiff = latDiff > lngDiff ? latDiff : lngDiff;
          final zoom = 14 - (maxDiff * 10); // Adjust zoom based on route size
          
          _mapController.move(
            LatLng(centerLat, centerLng),
            zoom.clamp(5, 18), // Clamp zoom between 5 and 18
          );
        }
      }
    } catch (e) {
      print('Error getting route: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isDriving = false;
        });
        
        // Stop recording if there was an error
        await _stopAudioRecording();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to get route: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadUserProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    
    try {
      final userProfile = await widget.authService.getUserProfile();
      
      if (mounted) {
        setState(() {
          _userProfile = userProfile;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load profile: $e';
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _logout() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      await widget.authService.logoutUser();
      
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => LoginScreen(authService: widget.authService),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to logout: $e';
          _isLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to logout: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _updateProfilePicture() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
      
      try {
        final imageFile = File(pickedFile.path);
        final result = await widget.authService.uploadProfilePicture(imageFile);
        
        if (result['success']) {
          await _loadUserProfile();
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile picture updated successfully'),
                backgroundColor: AppTheme.primaryColor,
              ),
            );
          }
        } else {
          if (mounted) {
            setState(() {
              _errorMessage = result['message'];
              _isLoading = false;
            });
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(result['message']),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Failed to update profile picture: $e';
            _isLoading = false;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update profile picture: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
  
  void _showProfileImage() {
    if (_userProfile == null || _userProfile!['profile_picture'] == null) {
      return;
    }
    
    final bool isNetworkImage = _userProfile!['profile_picture'].startsWith('http');
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.topRight,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: isNetworkImage
                    ? Image.network(
                        _userProfile!['profile_picture'],
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded / 
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                              color: AppTheme.primaryColor,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              children: [
                                const Icon(Icons.error, color: Colors.red, size: 48),
                                const SizedBox(height: 8),
                                const Text(
                                  'Failed to load image',
                                  style: TextStyle(color: Colors.red),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'URL: ${_userProfile!['profile_picture']}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Error: $error',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    : Image.file(
                        File(_userProfile!['profile_picture']),
                        errorBuilder: (context, error, stackTrace) {
                          return Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              children: [
                                const Icon(Icons.error, color: Colors.red, size: 48),
                                const SizedBox(height: 8),
                                const Text(
                                  'Failed to load image',
                                  style: TextStyle(color: Colors.red),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Path: ${_userProfile!['profile_picture']}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Error: $error',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return;
        }
      }
      
      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
      });
      _mapController.move(_currentLocation, 14);
    } catch (e) {
      print('Error getting location: $e');
    }
  }

  Future<bool> _requestCameraPermission() async {
    try {
      final status = await Permission.camera.request();
      return status.isGranted;
    } catch (e) {
      print('Error requesting camera permission: $e');
      return false;
    }
  }

  Future<void> _initializeWebRTCCameras() async {
    print("Starting WebRTC camera initialization");
    setState(() {
      _isCameraInitializing = true;
    });
    
    if (!await _requestCameraPermission()) {
      setState(() {
        _isCameraInitializing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Camera permission is required for video features'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      // Initialize renderers
      await _frontRenderer.initialize();
      await _rearRenderer.initialize();
      
      // Get front camera
      final frontConstraints = {
        'audio': false,
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 640},
          'height': {'ideal': 480}
        }
      };
      
      // Get rear camera
      final rearConstraints = {
        'audio': false,
        'video': {
          'facingMode': 'environment',
          'width': {'ideal': 640},
          'height': {'ideal': 480}
        }
      };
      
      // Initialize front camera
      try {
        _frontStream = await navigator.mediaDevices.getUserMedia(frontConstraints);
        _frontRenderer.srcObject = _frontStream;
        print("Front camera initialized with WebRTC");
      } catch (e) {
        print("Error initializing front camera with WebRTC: $e");
        _frontStream = null;
      }
      
      // Add a delay between camera initializations
      await Future.delayed(const Duration(milliseconds: 1000));
      
      // Initialize rear camera
      try {
        _rearStream = await navigator.mediaDevices.getUserMedia(rearConstraints);
        _rearRenderer.srcObject = _rearStream;
        print("Rear camera initialized with WebRTC");
      } catch (e) {
        print("Error initializing rear camera with WebRTC: $e");
        _rearStream = null;
      }
      
      if (mounted) {
        setState(() {
          _isWebRTCInitialized = _frontStream != null || _rearStream != null;
          _isCameraInitialized = _isWebRTCInitialized;
          _isCameraInitializing = false;
          _showCameras = _isCameraInitialized;
        });
        
        if (!_isCameraInitialized) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to initialize cameras. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('Error initializing WebRTC cameras: $e');
      if (mounted) {
        setState(() {
          _isCameraInitializing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to initialize cameras: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _disposeWebRTCCameras() async {
    print("Disposing WebRTC cameras");
    // Dispose front camera
    if (_frontStream != null) {
      _frontStream!.getTracks().forEach((track) {
        track.stop();
      });
      _frontStream!.dispose();
      _frontStream = null;
    }
    
    // Dispose rear camera
    if (_rearStream != null) {
      _rearStream!.getTracks().forEach((track) {
        track.stop();
      });
      _rearStream!.dispose();
      _rearStream = null;
    }
    
    // Dispose renderers
    try {
      await _frontRenderer.dispose();
    } catch (e) {
      print("Error disposing front renderer: $e");
    }
    
    try {
      await _rearRenderer.dispose();
    } catch (e) {
      print("Error disposing rear renderer: $e");
    }
    
    // Create new renderers for future use
    _frontRenderer = RTCVideoRenderer();
    _rearRenderer = RTCVideoRenderer();
    
    setState(() {
      _isWebRTCInitialized = false;
      _isCameraInitialized = false;
    });
    
    print("WebRTC cameras disposed and renderers recreated");
  }

  Future<bool> _requestAudioPermission() async {
    try {
      final status = await Permission.microphone.request();
      return status.isGranted;
    } catch (e) {
      print('Error requesting microphone permission: $e');
      return false;
    }
  }

  Future<void> _startAudioRecording() async {
    if (_isRecording) return;
    
    if (!await _requestAudioPermission()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required for audio recording'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    try {
      // Get temporary directory for storing the recording
      final directory = await path_provider.getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      _audioFilePath = '${directory.path}/recording_$timestamp.m4a';
      
      // Check if the recorder is already initialized
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }
      
      // Configure the recorder with RecordConfig
      await _audioRecorder.start(
        RecordConfig(
          encoder: AudioEncoder.aacLc, // Use AAC encoding for better compatibility
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: _audioFilePath!,
      );
      
      _recordingStartTime = DateTime.now();
      
      // Start a timer to update the recording duration display
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            // Just trigger a rebuild to update the duration display
          });
        }
      });
      
      setState(() {
        _isRecording = true;
      });
      
      print('Started audio recording to: $_audioFilePath');
      
      // Show a snackbar to inform the user
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Audio recording started'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      print('Error starting audio recording: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to start audio recording: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  Future<void> _stopAudioRecording() async {
    if (!_isRecording) return;
    
    try {
      // Cancel the timer
      _recordingTimer?.cancel();
      _recordingTimer = null;
      
      // Stop the recording
      final path = await _audioRecorder.stop();
      
      setState(() {
        _isRecording = false;
        _recordingStartTime = null;
      });
      
      print('Stopped audio recording. File saved at: $path');
      
      // Show a snackbar to inform the user
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Audio recording stopped'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      print('Error stopping audio recording: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to stop audio recording: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _startCrashDetection() async {
    try {
      debugPrint('Initializing crash detection service...');
      
      // Make sure microphone permission is granted
      if (!await _requestAudioPermission()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is required for crash detection'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      
      // Re-initialize the crash detection service if needed
      if (_crashDetectionService == null) {
        _crashDetectionService = CrashDetectionService(
          onCrashDetected: _handleCrashDetection,
        );
      }
      
      await _crashDetectionService?.startMonitoring();
      
      // Verify that monitoring started
      if (_crashDetectionService?.isMonitoring == true) {
        debugPrint('Crash detection started successfully');
      } else {
        throw Exception('Failed to start monitoring');
      }
    } catch (e) {
      debugPrint('Error starting crash detection: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to start crash detection: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _handleCrashDetection() {
    if (!mounted) return;
    
    debugPrint('Crash detected! Navigating to alert screen...');
    
    // Stop driving mode
    _stopDriving();
    
    // Speak crash alert
    _speakAlert("ALERT! Crash detected! Contacting emergency services.");
    
    // Show a notification to the user
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('CRASH DETECTED! Opening emergency alert...'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
      ),
    );
    
    // Navigate to alert screen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AlertScreen(authService: widget.authService),
      ),
    );
  }

  Future<void> _startFloodDetection() async {
    // If service doesn't exist, create it
    if (_floodDetectionService == null) {
      _floodDetectionService = FloodDetectionService(
        onFloodRiskChanged: _handleFloodRiskChanged,
      );
    }
    
    try {
      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      // Start monitoring
      await _floodDetectionService?.startMonitoring(position);
      
      debugPrint('Flood detection started');
    } catch (e) {
      debugPrint('Error starting flood detection: $e');
    }
  }
  
  void _handleFloodRiskChanged(FloodRisk risk, String message) {
    setState(() {
      _currentFloodRisk = risk;
      _floodMessage = message;
      _lastFloodCheck = DateTime.now();
    });
    
    // Always speak the message
    _speakAlert(message);
    
    // Show visual warning for anything other than "none"
    if (risk != FloodRisk.none) {
      _showFloodWarningOverlay(risk, message);
    }
    // Removed notification for "none" flood risk to reduce notification spam
  }

  Future<void> _startRoadSignDetection() async {
    // Initialize road sign detection service if not already done
    if (_roadSignDetectionService == null) {
      _roadSignDetectionService = RoadSignDetectionService(
        onRoadSignDetected: _handleRoadSignDetection,
      );
    }
    
    try {
      // Start detection with rear camera stream
      await _roadSignDetectionService?.startDetection(_rearStream);
      
      debugPrint('Road sign detection started');
    } catch (e) {
      debugPrint('Error starting road sign detection: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to start road sign detection: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  void _stopRoadSignDetection() {
    _roadSignDetectionService?.stopDetection();
    
    // Remove any existing notification overlay
    _roadSignNotificationOverlay?.remove();
    _roadSignNotificationOverlay = null;
    
    debugPrint('Road sign detection stopped');
  }
  
  void _handleRoadSignDetection(PredictionResponse prediction) {
    if (!mounted) return;
    
    debugPrint('Road sign detected in home screen');
    
    // Get voice announcement text
    final voiceText = _roadSignDetectionService?.getVoiceAnnouncementText(prediction);
    if (voiceText != null) {
      _speakAlert(voiceText);
    }
    
    // Show visual notification
    _showRoadSignNotification(prediction);
  }
  
  void _showRoadSignNotification(PredictionResponse prediction) {
    // Remove any existing notification
    _roadSignNotificationOverlay?.remove();
    
    // Create new notification overlay
    _roadSignNotificationOverlay = OverlayEntry(
      builder: (context) => Positioned(
        bottom: 0,
        left: 0,
        right: 0,
        child: RoadSignNotification(
          prediction: prediction,
          onDismiss: () {
            _roadSignNotificationOverlay?.remove();
            _roadSignNotificationOverlay = null;
          },
        ),
      ),
    );
    
    // Insert the overlay
    Overlay.of(context).insert(_roadSignNotificationOverlay!);
  }
  
  void _showFloodWarningOverlay(FloodRisk risk, String message) {
    Color backgroundColor;
    IconData icon;
    
    // Determine color and icon based on risk level
    switch (risk) {
      case FloodRisk.low:
        backgroundColor = Colors.blue;
        icon = Icons.water_drop;
        break;
      case FloodRisk.moderate:
        backgroundColor = Colors.orange;
        icon = Icons.warning_amber;
        break;
      case FloodRisk.high:
        backgroundColor = Colors.red;
        icon = Icons.warning;
        break;
      default:
        backgroundColor = Colors.green;
        icon = Icons.check_circle;
    }
    
    // Show the flood warning overlay
    OverlayState? overlayState = Overlay.of(context);
    OverlayEntry? overlayEntry;
    
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 80, // Below any other notifications
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 500),
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, -50 * (1 - value)),
                child: Opacity(
                  opacity: value,
                  child: child,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: backgroundColor.withOpacity(0.95),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Flood Warning',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () {
                      overlayEntry?.remove();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    overlayState.insert(overlayEntry);

    // Auto-remove the overlay after 8 seconds
    Future.delayed(const Duration(seconds: 8), () {
      if (overlayEntry?.mounted ?? false) {
        overlayEntry?.remove();
      }
    });
  }

  Future<void> _stopDriving() async {
    // Stop crash detection
    await _crashDetectionService?.stopMonitoring();
    
    // Stop flood detection
    _floodDetectionService?.stopMonitoring();
    
    // Stop driver monitoring
    _monitoringTimer?.cancel();
    
    // Stop road sign detection
    _stopRoadSignDetection();
    
    // Stop audio recording
    await _stopAudioRecording();
    
    // Stop and dispose camera streams
    if (_isCameraInitialized || _isWebRTCInitialized) {
      await _disposeWebRTCCameras();
    }
    
    // Clean up renderers to prevent background logging
    await _cleanupRenderers();
    
    setState(() {
      _isDriving = false;
      _routePoints = null;
      _showCameras = false;
      _isCameraInitializing = false;
    });
    
    // Return to current location
    _mapController.move(_currentLocation, 14);
  }

  @override
  void initState() {
    super.initState();
    
    // Get current location immediately with high accuracy
    _getCurrentLocationWithHighAccuracy();
    
    // Load user profile in parallel
    _loadUserProfile();
    
    // Initialize audio recorder
    _audioRecorder = AudioRecorder();
    
    // Remove any existing listeners before adding a new one
    _destinationController.removeListener(_onSearchChanged);
    // We'll use onChanged directly in the TextField instead of a listener
    // _destinationController.addListener(_onSearchChanged);
    
    // Initialize animation controller
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _animationController.reverse();
      }
    });
    
    // Handle initial destination if provided
    if (widget.initialDestination != null && widget.initialLocation != null) {
      // Use Future.delayed to ensure the widget is fully built before setting state
      Future.delayed(Duration.zero, () {
        setState(() {
          _destinationController.text = widget.initialDestination!;
          _destinationLocation = widget.initialLocation;
          
          // Calculate appropriate zoom level
          final latDiff = (_currentLocation.latitude - widget.initialLocation!.latitude).abs();
          final lonDiff = (_currentLocation.longitude - widget.initialLocation!.longitude).abs();
          final maxDiff = latDiff > lonDiff ? latDiff : lonDiff;
          final zoom = 14 - (maxDiff * 10); // Adjust zoom based on distance
          
          // Calculate center point
          final centerLat = (_currentLocation.latitude + widget.initialLocation!.latitude) / 2;
          final centerLon = (_currentLocation.longitude + widget.initialLocation!.longitude) / 2;
          
          // Move map to show both points
          _mapController.move(
            LatLng(centerLat, centerLon),
            zoom.clamp(5, 18), // Clamp zoom between 5 and 18
          );
        });
        
        // Calculate distance after setting the destination
        _updateDistanceToDestination();
      });
    }
    
    // Don't initialize cameras here, wait until needed
    
    // Initialize driver monitoring service
    _driverMonitoringService = DriverMonitoringService();
    
    // Initialize text to speech
    _initTts();
    
    // Initialize crash detection service
    _crashDetectionService = CrashDetectionService(
      onCrashDetected: _handleCrashDetection,
    );
    
    // Initialize flood detection service
    _floodDetectionService = FloodDetectionService(
      onFloodRiskChanged: _handleFloodRiskChanged,
    );
    
    // Initialize road sign detection service
    _roadSignDetectionService = RoadSignDetectionService(
      onRoadSignDetected: _handleRoadSignDetection,
    );
  }

  Future<void> _initTts() async {
    _flutterTts = FlutterTts();
    
    // Configure TTS
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5); // Slower speech rate for clarity
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
    
    // Set up completion listener
    _flutterTts.setCompletionHandler(() {
      _isSpeaking = false;
    });
  }

  Future<void> _speakAlert(String message) async {
    // Check if enough time has passed since last alert
    if (_lastVoiceAlert != null) {
      final timeSinceLastAlert = DateTime.now().difference(_lastVoiceAlert!);
      if (timeSinceLastAlert < _minTimeBetweenVoiceAlerts) {
        return;
      }
    }
    
    // Don't interrupt if already speaking
    if (_isSpeaking) {
      return;
    }
    
    try {
      _isSpeaking = true;
      _lastVoiceAlert = DateTime.now();
      await _flutterTts.speak(message);
    } catch (e) {
      print('Error speaking alert: $e');
      _isSpeaking = false;
    }
  }

  // Helper method to initialize renderers
  Future<void> _initializeRenderers() async {
    try {
      _frontRenderer = RTCVideoRenderer();
      _rearRenderer = RTCVideoRenderer();
      
      await _frontRenderer.initialize();
      await _rearRenderer.initialize();
      
      print("WebRTC renderers initialized in initState");
    } catch (e) {
      print("Error initializing WebRTC renderers: $e");
    }
  }

  Future<void> _getCurrentLocationWithHighAccuracy() async {
    try {
      // Check and request location permission if needed
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location permission is required for this app'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
      }
      
      // Show loading indicator
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }
      
      // Get current position with high accuracy
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );
      
      if (mounted) {
        setState(() {
          _currentLocation = LatLng(position.latitude, position.longitude);
          _hasRealLocation = true; // Mark that we have real GPS location
          _isLoading = false;
        });
        
        // Update distance if we have a destination
        _updateDistanceToDestination();
        
        // Move map to current location with animation
        _mapController.move(_currentLocation, 16);
      }
    } catch (e) {
      print('Error getting high accuracy location: $e');
      
      // If high accuracy fails, try with lower accuracy as fallback
      try {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
        );
        
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(position.latitude, position.longitude);
            _hasRealLocation = true; // Mark that we have real GPS location
            _isLoading = false;
          });
          
          // Update distance if we have a destination
          _updateDistanceToDestination();
          
          _mapController.move(_currentLocation, 14);
        }
      } catch (e) {
        print('Error getting location with fallback: $e');
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to get your location: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    // We're not using a listener anymore, so no need to remove it
    // _destinationController.removeListener(_onSearchChanged);
    _destinationController.dispose();
    _focusNode.dispose();
    _mapController.dispose();
    
    // Dispose camera controllers and WebRTC resources
    _cleanupWebRTCResources();
    
    // Stop recording and dispose timer
    _stopAudioRecording();
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    
    // Dispose animation controller
    _animationController.dispose();
    
    // Dispose driver monitoring resources
    _monitoringTimer?.cancel();
    _driverMonitoringService?.dispose();
    
    // Dispose text to speech resources
    _flutterTts.stop();
    
    // Dispose crash detection service
    _crashDetectionService?.dispose();
    
    // Dispose flood detection service
    _floodDetectionService?.dispose();
    
    // Dispose road sign detection service
    _roadSignDetectionService?.dispose();
    
    // Remove any existing notification overlay
    _roadSignNotificationOverlay?.remove();
    
    super.dispose();
  }
  
  // Helper method to clean up WebRTC resources
  Future<void> _cleanupWebRTCResources() async {
    print("Cleaning up WebRTC resources in dispose");
    
    // Stop and dispose camera streams
    if (_frontStream != null) {
      _frontStream!.getTracks().forEach((track) {
        track.stop();
      });
      _frontStream!.dispose();
      _frontStream = null;
    }
    
    if (_rearStream != null) {
      _rearStream!.getTracks().forEach((track) {
        track.stop();
      });
      _rearStream!.dispose();
      _rearStream = null;
    }
    
    // Dispose renderers
    try {
      await _frontRenderer.dispose();
    } catch (e) {
      print("Error disposing front renderer: $e");
    }
    
    try {
      await _rearRenderer.dispose();
    } catch (e) {
      print("Error disposing rear renderer: $e");
    }
    
    _isWebRTCInitialized = false;
    _isCameraInitialized = false;
    
    print("WebRTC resources cleaned up");
  }

  // New method to clean up renderers
  Future<void> _cleanupRenderers() async {
    try {
      if (_frontRenderer.srcObject != null) {
        _frontRenderer.srcObject = null;
      }
      if (_rearRenderer.srcObject != null) {
        _rearRenderer.srcObject = null;
      }
      
      await _frontRenderer.dispose();
      await _rearRenderer.dispose();
      
      // Set to null to ensure garbage collection
      _frontRenderer = RTCVideoRenderer();
      _rearRenderer = RTCVideoRenderer();
      
      print("WebRTC renderers cleaned up");
    } catch (e) {
      print("Error cleaning up renderers: $e");
    }
  }

  Future<void> _startDriverMonitoring() async {
    if (_monitoringTimer != null) {
      _monitoringTimer!.cancel();
    }

    print("Starting driver monitoring...");

    // Monitor driver state more frequently (every 500ms)
    _monitoringTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      if (_frontStream == null) {
        print("Front stream is null, skipping monitoring");
        return;
      }

      try {
        print("Attempting to get video track...");
        // Get current frame from WebRTC stream
        final videoTrack = _frontStream!.getVideoTracks().first;
        final RTCVideoRenderer renderer = _frontRenderer;
        
        // Get frame dimensions from the renderer
        final width = renderer.videoWidth ?? 640;
        final height = renderer.videoHeight ?? 480;
        
        print("Frame dimensions: ${width}x${height}");
        
        // Capture frame
        final frame = await videoTrack.captureFrame();
        
        if (frame == null) {
          print("Failed to capture frame");
          return;
        }

        final bytes = frame.asUint8List();
        print("Frame captured successfully, size: ${bytes.length} bytes");

        try {
          // Create input image from JPEG data
          final inputImage = InputImage.fromFilePath(
            await _saveFrameToTempFile(bytes)
          );

          print("Created InputImage from JPEG file, attempting face detection...");
          final driverState = await _driverMonitoringService?.analyzeDriverState(inputImage);
          print("Driver state analysis result: $driverState");
          
          if (mounted && driverState != null && driverState != _currentDriverState) {
            setState(() {
              _currentDriverState = driverState;
            });
            
            // Show alert for unsafe driving states
            if (driverState != DriverState.normalDriving) {
              _showDriverAlert(driverState);
            }
          }
        } catch (e) {
          print("Error processing image: $e");
        }
      } catch (e, stackTrace) {
        print('Error in driver monitoring: $e');
        print('Stack trace: $stackTrace');
      }
    });
  }

  Future<String> _saveFrameToTempFile(Uint8List bytes) async {
    final tempDir = await path_provider.getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/frame_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await tempFile.writeAsBytes(bytes);
    return tempFile.path;
  }

  void _showDriverAlert(DriverState state) {
    String message;
    Color color;
    IconData icon;
    String voiceMessage;
    
    switch (state) {
      case DriverState.drowsyDriving:
        message = 'You appear to be drowsy. Please take a break!';
        voiceMessage = 'Warning! You appear to be drowsy. Please take a break!';
        color = Colors.red;
        icon = Icons.bedtime;
        break;
      case DriverState.distractedDriving:
        message = 'Keep your eyes on the road!';
        voiceMessage = 'Warning! Please keep your eyes on the road!';
        color = Colors.orange;
        icon = Icons.warning;
        break;
      case DriverState.aggressiveDriving:
        message = 'Aggressive driving detected. Please drive carefully!';
        voiceMessage = 'Warning! Aggressive driving detected. Please drive carefully!';
        color = Colors.red;
        icon = Icons.dangerous;
        break;
      default:
        return;
    }

    // Play voice alert
    _speakAlert(voiceMessage);

    // Remove any existing notifications
    ScaffoldMessenger.of(context).clearSnackBars();
    
    // Show the warning overlay
    _showWarningOverlay(message, color, icon);
  }

  void _showWarningOverlay(String message, Color color, IconData icon) {
    OverlayState? overlayState = Overlay.of(context);
    OverlayEntry? overlayEntry;
    
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 20,
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 500),
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, -50 * (1 - value)),
                child: Opacity(
                  opacity: value,
                  child: child,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.95),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Driver Warning',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () {
                      overlayEntry?.remove();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    overlayState.insert(overlayEntry);

    // Auto-remove the overlay after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (overlayEntry?.mounted ?? false) {
        overlayEntry?.remove();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // Make the body extend behind the bottom navigation bar
      body: Stack(
        children: [
          // Map takes up the full screen
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentLocation,
              initialZoom: 14,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.driver_emergency_app',
              ),
              if (_routePoints != null && _routePoints!.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints!,
                      color: AppTheme.primaryColor,
                      strokeWidth: 4.0,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _currentLocation,
                    width: 80,
                    height: 80,
                    child: Icon(
                      Icons.location_on,
                      color: AppTheme.primaryColor,
                      size: 40,
                    ),
                  ),
                  if (_destinationLocation != null)
                    Marker(
                      point: _destinationLocation!,
                      width: 80,
                      height: 80,
                      child: const Icon(
                        Icons.place,
                        color: Colors.red,
                        size: 40,
                      ),
                    ),
                ],
              ),
            ],
          ),
          
          // Destination search bar and suggestions
          SafeArea(
            child: Container(
              margin: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _destinationController,
                            focusNode: _focusNode,
                            onChanged: (value) {
                              // Only call _onSearchChanged if we don't have a destination selected
                              if (_destinationLocation == null) {
                                _onSearchChanged();
                                // Don't set _showSearchResults here, let _onSearchChanged handle it
                                print('TextField onChanged: value="$value"');
                              }
                            },
                            decoration: InputDecoration(
                              hintText: 'Enter destination',
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              prefixIcon: const Icon(Icons.search, color: Colors.grey),
                              suffixIcon: _destinationController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _destinationController.clear();
                                        setState(() {
                                          _destinationLocation = null;
                                          _searchResults = [];
                                          _routePoints = null;
                                          _isDriving = false;
                                          _showSearchResults = false;
                                        });
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        // Settings icon
                        if (!_isDriving) // Only show when not driving
                          IconButton(
                            icon: const Icon(Icons.settings, color: Colors.grey),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const SettingsScreen(),
                                ),
                              );
                            },
                            tooltip: 'Road Sign Detection Settings',
                          ),
                      ],
                    ),
                  ),
                  if (_destinationLocation != null && !_isDriving)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Display distance
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
                            child: Text(
                              _hasRealLocation 
                                ? 'Distance: ${_distanceInKm.toStringAsFixed(2)} km'
                                : 'Getting your location...',
                              style: TextStyle(
                                color: _hasRealLocation ? Colors.black87 : Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          // Drive Now button
                          ElevatedButton.icon(
                            onPressed: _isLoading ? null : _startDriving,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                            ),
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.directions_car),
                            label: Text(
                              _isLoading ? 'Getting route...' : 'Drive Now',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_searchResults.isNotEmpty && _showSearchResults) ...[
                    Builder(builder: (context) {
                      print('Rendering search results: count=${_searchResults.length}, _showSearchResults=$_showSearchResults');
                      return Container(
                        margin: const EdgeInsets.only(top: 8),
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _searchResults.length,
                          separatorBuilder: (context, index) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final place = _searchResults[index];
                            return ListTile(
                              title: Text(
                                place.shortName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                place.formattedAddress,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              leading: const Icon(Icons.place),
                              onTap: () => _selectPlace(place),
                            );
                          },
                        ),
                      );
                    }),
                  ],
                  if (_isSearching)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Searching...'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Recenter button
          Positioned(
            right: 16,
            bottom: 100,
            child: FloatingActionButton(
              heroTag: 'recenter',
              onPressed: _getCurrentLocationWithHighAccuracy,
              backgroundColor: Colors.white,
              child: Icon(Icons.my_location, color: AppTheme.primaryColor),
            ),
          ),

          // Camera toggle button
          if (_isDriving)
            Positioned(
              left: 16,
              bottom: 160,
              child: FloatingActionButton(
                heroTag: 'camera_toggle',
                mini: true,
                onPressed: _toggleCameras,
                backgroundColor: Colors.white,
                child: Icon(
                  _showCameras ? Icons.videocam_off : Icons.videocam,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),

          // Test crash detection button (only when driving)
          if (_isDriving)
            Positioned(
              left: 16,
              bottom: 220,
              child: FloatingActionButton(
                heroTag: 'test_crash',
                mini: true,
                onPressed: _toggleTestMode,
                backgroundColor: CrashDetectionService.testMode ? Colors.red : Colors.grey,
                child: Icon(
                  Icons.bug_report,
                  color: Colors.white,
                ),
              ),
            ),

          // Camera views - only show when driving
          if (_isDriving && _showCameras)
            Positioned(
              left: 16,
              bottom: 100,
              child: _buildCameraViews(),
            ),
            
          // Recording indicator
          if (_isDriving && _isRecording)
            Positioned(
              top: 100,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.5),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'REC ${_recordingDuration}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
          // Road sign detection indicator
          if (_isDriving && _roadSignDetectionService?.isDetecting == true)
            Positioned(
              top: 140,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.white.withOpacity(0.5),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'ROAD SIGNS',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
          // Stop driving button
          if (_isDriving)
            Positioned(
              bottom: 160,
              right: 16,
              child: FloatingActionButton(
                heroTag: 'stop_driving',
                backgroundColor: Colors.red,
                onPressed: _stopDriving,
                child: const Icon(Icons.stop, color: Colors.white),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16), // Add margin to create space at bottom
        decoration: BoxDecoration(
          color: const Color(0xFF1995AD),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.home, 'Home'),
                _buildNavItem(1, Icons.notifications_none, 'Alerts'),
                _buildNavItem(2, Icons.place, 'Places'),
                _buildProfileNavItem(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    final isAnimating = _animatingIndex == index;
    
    return GestureDetector(
      onTap: () => _onNavItemTapped(index),
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Transform.scale(
            scale: isAnimating ? 1.0 + (_animationController.value * 0.3) : 1.0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isSelected ? Colors.white : Colors.white.withOpacity(0.6),
                  size: 20,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white.withOpacity(0.6),
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileNavItem(int index) {
    final isSelected = _selectedIndex == index;
    final isAnimating = _animatingIndex == index;
    
    return GestureDetector(
      onTap: () => _onNavItemTapped(index),
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return Transform.scale(
            scale: isAnimating ? 1.0 + (_animationController.value * 0.3) : 1.0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: isSelected ? Colors.white : Colors.white.withOpacity(0.6),
                  backgroundImage: _userProfile?['profile_picture'] != null
                      ? _userProfile!['profile_picture'].startsWith('http')
                          ? NetworkImage(_userProfile!['profile_picture'])
                          : FileImage(File(_userProfile!['profile_picture'])) as ImageProvider
                      : null,
                  child: _userProfile?['profile_picture'] == null
                      ? Icon(Icons.person, size: 12, color: AppTheme.primaryColor)
                      : null,
                ),
                const SizedBox(height: 2),
                Text(
                  'Profile',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white.withOpacity(0.6),
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCameraViews() {
    if (_isCameraInitializing) {
      return Container(
        width: 120,
        height: 160,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 8),
              Text('Loading cameras...', 
                style: TextStyle(color: Colors.white, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    
    if (!_isCameraInitialized || !_showCameras) {
      return const SizedBox.shrink();
    }
    
    // Check if WebRTC renderers are initialized
    bool frontInitialized = _frontStream != null;
    bool rearInitialized = _rearStream != null;
    
    if (!frontInitialized && !rearInitialized) {
      return GestureDetector(
        onTap: _reinitializeCameras,
        child: Container(
          width: 120,
          height: 160,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, color: Colors.white, size: 24),
                SizedBox(height: 8),
                Text(
                  'Camera initialization failed. Tap to retry.',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    return Stack(
      children: [
        Container(
          width: 120,
          height: 160,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              // Front camera view
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      child: frontInitialized
                        ? RTCVideoView(
                            _frontRenderer,
                            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                            mirror: true,
                          )
                        : Container(color: Colors.black54),
                    ),
                    if (!frontInitialized)
                      const Center(
                        child: Icon(Icons.videocam_off, color: Colors.white),
                      ),
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Front',
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const Divider(height: 2, color: Colors.white),
              
              // Rear camera view
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                      child: rearInitialized
                        ? RTCVideoView(
                            _rearRenderer,
                            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                            mirror: false,
                          )
                        : Container(color: Colors.black54),
                    ),
                    if (!rearInitialized)
                      const Center(
                        child: Icon(Icons.videocam_off, color: Colors.white),
                      ),
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Rear',
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Retry button if either camera failed to initialize
        if (!frontInitialized || !rearInitialized)
          Positioned(
            right: 0,
            top: 0,
            child: GestureDetector(
              onTap: _reinitializeCameras,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
                child: const Icon(
                  Icons.refresh,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        
        // Add driver state indicator
        if (_isDriving && _currentDriverState != DriverState.normalDriving)
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _currentDriverState == DriverState.drowsyDriving || 
                       _currentDriverState == DriverState.aggressiveDriving
                    ? Colors.red.withOpacity(0.8)
                    : Colors.orange.withOpacity(0.8),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _currentDriverState.toString().split('.').last,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        
        // Add road sign detection indicator
        if (_isDriving && _roadSignDetectionService?.isDetecting == true)
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.traffic,
                    color: Colors.white,
                    size: 12,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    'DETECTING',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _toggleCameras() {
    if (_isDriving) {
      setState(() {
        _showCameras = !_showCameras;
      });
      return;
    }
    
    if (!_isCameraInitialized && !_isCameraInitializing) {
      _initializeWebRTCCameras();
      setState(() {
        _showCameras = true;
      });
    } else if (_isCameraInitialized) {
      setState(() {
        _showCameras = !_showCameras;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cameras are initializing. Please wait.')),
      );
    }
  }

  Future<void> _reinitializeCameras() async {
    print("Reinitializing cameras");
    // First dispose current cameras
    await _disposeWebRTCCameras();
    
    // Then initialize them again
    await _initializeWebRTCCameras();
  }

  void _toggleTestMode() {
    setState(() {
      CrashDetectionService.testMode = !CrashDetectionService.testMode;
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          CrashDetectionService.testMode 
            ? 'Test mode enabled - Lower crash detection thresholds' 
            : 'Test mode disabled - Normal crash detection thresholds'
        ),
        backgroundColor: CrashDetectionService.testMode ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _onNavItemTapped(int index) {
    // Start animation for the tapped icon
    setState(() {
      _animatingIndex = index;
      _selectedIndex = index;
    });
    _animationController.forward(from: 0.0);
    
    // Handle navigation
    if (index == 2) { // Places tab
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PlacesScreen(authService: widget.authService),
        ),
      );
    } else if (index == 1) { // Alerts tab
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AlertScreen(authService: widget.authService),
        ),
      );
    } else if (index == 3) { // Profile tab
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(authService: widget.authService),
        ),
      ).then((_) {
        // Reload user profile when returning from profile screen
        _loadUserProfile();
      });
    }
  }
} 