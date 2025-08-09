import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'providers/detection_provider.dart';
import 'screens/welcome_screen.dart';
import 'config/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Configure Firebase Realtime Database
  // This method doesn't return a Future, so we can't use await
  FirebaseDatabase.instance.setPersistenceEnabled(true);
  
  // Initialize authentication service
  final authService = AuthService();
  
  // Run the app
  runApp(MyApp(authService: authService));
  
  // Try to initialize auth service in the background
  try {
    await authService.initialize();
  } catch (e) {
    debugPrint('Error initializing auth service: $e');
    // We'll handle the error in the UI
  }
}

class MyApp extends StatelessWidget {
  final AuthService authService;
  
  const MyApp({super.key, required this.authService});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DetectionProvider(),
      child: MaterialApp(
        title: 'Driver Emergency App',
        theme: AppTheme.theme,
        home: WelcomeScreen(authService: authService),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
