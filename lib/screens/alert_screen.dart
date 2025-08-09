import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../config/app_theme.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'places_screen.dart';

class AlertScreen extends StatefulWidget {
  final AuthService authService;
  
  const AlertScreen({super.key, required this.authService});

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> with SingleTickerProviderStateMixin { 
  int _seconds = 0;
  bool _isCountingDown = true;
  Timer? _timer;
  int _selectedIndex = 1; // Alerts tab is selected by default
  
  // Location data
  Position? _currentPosition;
  String _currentAddress = 'Detecting location...';
  bool _isLoadingLocation = true;
  
  // Non-emergency number that devices will allow apps to dial
  // For a real app, this would be your emergency response center's number
  final String _emergencyNumber = '1800123456';
  
  // Animation controllers for navbar icons
  late AnimationController _animationController;
  int? _animatingIndex;

  @override
  void initState() {
    super.initState();
    
    // Request phone call permission
    _requestCallPermission();
    
    // Get current location
    _getCurrentLocation();
    
    // Start the timer
    _startTimer();
    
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
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });
    
    try {
      // Check and request location permission if needed
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _isLoadingLocation = false;
            _currentAddress = 'Location permission denied';
          });
          return;
        }
      }
      
      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      if (mounted) {
        setState(() {
          _currentPosition = position;
        });
      }
      
      // Get address from coordinates
      await _getAddressFromLatLng();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
          _currentAddress = 'Could not detect location';
        });
        debugPrint('Error getting location: $e');
      }
    }
  }
  
  Future<void> _getAddressFromLatLng() async {
    if (_currentPosition == null) return;
    
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );
      
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        if (mounted) {
          setState(() {
            _currentAddress = '${place.locality}, ${place.administrativeArea}, ${place.country}';
            _isLoadingLocation = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _currentAddress = '${_currentPosition!.latitude}, ${_currentPosition!.longitude}';
            _isLoadingLocation = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currentAddress = '${_currentPosition!.latitude}, ${_currentPosition!.longitude}';
          _isLoadingLocation = false;
        });
        debugPrint('Error getting address: $e');
      }
    }
  }

  Future<void> _requestCallPermission() async {
    // Request phone call permission
    final status = await Permission.phone.request();
    if (status.isDenied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Phone call permission is required for emergency calls'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _seconds++;
        
        // Auto call when reaching 60 seconds
        if (_seconds >= 60) {
          _makePhoneCall();
        }
      });
    });
  }

  Future<void> _makePhoneCall() async {
    _stopTimer();
    
    // Use tel: URI format but don't try to make the call directly
    // This will just open the dialer with the number pre-filled
    final Uri phoneUri = Uri(scheme: 'tel', path: _emergencyNumber);
    
    try {
      // Launch the dialer without making the call
      final bool launched = await launchUrl(
        phoneUri,
        mode: LaunchMode.externalApplication, // Use externalApplication instead
      );
      
      if (!launched) {
        // Show dialog if we couldn't open the dialer
        _showDialerDialog('Could not open phone dialer. Please manually dial $_emergencyNumber.');
      }
    } catch (e) {
      // Handle any exceptions
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open phone dialer: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
        
        _showDialerDialog('Error: $e');
      }
    }
  }
  
  void _showDialerDialog(String message) {
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Emergency Number'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Please call $_emergencyNumber', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(message),
              const SizedBox(height: 16),
              const Text(
                'In an emergency, you can manually open your phone app and dial this number.',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  void _stopTimer() {
    _timer?.cancel();
    setState(() {
      _isCountingDown = false;
    });
  }

  void _onImOkPressed() {
    _stopTimer();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency alert cancelled'),
        backgroundColor: Colors.green,
      ),
    );
    
    // Navigate back to home screen
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(authService: widget.authService),
      ),
    );
  }

  void _onNavItemTapped(int index) {
    // Start animation for the tapped icon
    setState(() {
      _animatingIndex = index;
    });
    _animationController.forward(from: 0.0);
    
    if (index != _selectedIndex) {
      if (index == 0) {
        // Navigate to Home
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(authService: widget.authService),
          ),
        );
      } else if (index == 2) {
        // Navigate to Places
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => PlacesScreen(authService: widget.authService),
          ),
        );
      } else if (index == 3) {
        // Navigate to Profile
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProfileScreen(authService: widget.authService),
          ),
        );
      }
      
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Calculate progress for the circular progress indicator
    final double progress = _seconds / 60; // 60 seconds is the max
    
    return Scaffold(
      backgroundColor: const Color(0xFFFEEAEA), 
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  // Alert header
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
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
                      border: Border.all(
                        color: Colors.red,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/crash_icon.png', 
                          width: 40,
                          height: 40,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.car_crash,
                              size: 40,
                              color: Colors.red,
                            );
                          },
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Car Crash Detected',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1D1E33),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on,
                                    size: 16,
                                    color: Colors.teal,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _isLoadingLocation
                                      ? Row(
                                          children: [
                                            const Text(
                                              'Detecting location',
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          _currentAddress,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Status text
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Calling $_emergencyNumber to report car accident in',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                  
                  // Timer circle
                  Expanded(
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer dashed circle
                          Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                                style: BorderStyle.solid,
                              ),
                            ),
                            child: CustomPaint(
                              painter: DashedCirclePainter(color: Colors.white),
                            ),
                          ),
                          
                          // Progress indicator
                          SizedBox(
                            width: 200,
                            height: 200,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 15,
                              backgroundColor: Colors.white.withOpacity(0.3),
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.red),
                            ),
                          ),
                          
                          // Timer text
                          Text(
                            '$_seconds',
                            style: const TextStyle(
                              fontSize: 72,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Audio wave indicator
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Icon(
                      Icons.graphic_eq,
                      size: 48,
                      color: Colors.red.withOpacity(0.8),
                    ),
                  ),
                  
                  // Action buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Row(
                      children: [
                        // I'm OK button
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _onImOkPressed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            icon: const Icon(Icons.thumb_up),
                            label: const Text(
                              "I'm OK",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Call button
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _makePhoneCall,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            icon: const Icon(Icons.call),
                            label: Text(
                              'Call $_emergencyNumber',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      extendBody: true, 
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16), 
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
                  child: Icon(Icons.person, size: 12, color: AppTheme.primaryColor),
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
}

// Custom painter for dashed circle
class DashedCirclePainter extends CustomPainter {
  final Color color;
  
  DashedCirclePainter({required this.color});
  
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    
    final double radius = size.width / 2;
    final Offset center = Offset(size.width / 2, size.height / 2);
    
    // Draw dashed circle
    final int dashCount = 60;
    final double dashLength = 2 * pi * radius / dashCount;
    final double dashSpace = dashLength / 2;
    
    for (int i = 0; i < dashCount; i++) {
      final double startAngle = i * (dashLength + dashSpace) / radius;
      final double endAngle = startAngle + dashLength / radius;
      
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        endAngle - startAngle,
        false,
        paint,
      );
    }
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
} 