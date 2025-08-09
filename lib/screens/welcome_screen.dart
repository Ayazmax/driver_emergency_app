import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import '../config/app_theme.dart';

class WelcomeScreen extends StatelessWidget {
  final AuthService authService;
  
  const WelcomeScreen({super.key, required this.authService});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.of(context).size.height - 
                    MediaQuery.of(context).padding.top - 
                    MediaQuery.of(context).padding.bottom,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Image section - reduced top padding and flex
                    SizedBox(
                      height: screenHeight * 0.35,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end, // Align to bottom to reduce space
                        children: [
                          Image.asset(
                            'assets/car.png',
                            fit: BoxFit.contain,
                            height: screenHeight * 0.25, // Control image height
                          ),
                          const SizedBox(height: 10), // Reduced space
                          // Pagination dots
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 24,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1995AD),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA1D6E2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA1D6E2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Text content - reduced spacing
                    const SizedBox(height: 10), // Reduced space
                    const Text(
                      'Navigate Smartly\nDrive Safely',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1D1E33),
                      ),
                    ),
                    const SizedBox(height: 12), // Reduced space
                    const Text(
                      'Welcome to Your Personalized Road Safety and Navigation System — Start by Creating Your Profile to Access Real-Time Alerts, Risk-Free Routes, and Enhanced Driving Insights.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        height: 1.5,
                      ),
                    ),
                    
                    // Buttons section
                    const SizedBox(height: 40),
                    
                    // Sign Up button - wider with less rounded corners
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RegisterScreen(authService: authService),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1995AD),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        minimumSize: Size(screenWidth * 0.7, 50), // Control minimum width
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15), // Less rounded corners
                        ),
                      ),
                      child: const Text(
                        'Sign Up',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Already have an account text
                    const Text(
                      'Already have an account?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // Sign In button - wider with less rounded corners
                    OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => LoginScreen(authService: authService),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1995AD),
                        side: const BorderSide(color: Color(0xFF1995AD)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        minimumSize: Size(screenWidth * 0.7, 50), // Control minimum width
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15), // Less rounded corners
                        ),
                      ),
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
} 