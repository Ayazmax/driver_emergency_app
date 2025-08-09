import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../utils/image_upload_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'profile_image_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  
  // Database references
  late final DatabaseReference _usersRef;
  
  final ProfileImageService _profileImageService = ProfileImageService();
  
  // Initialize the service
  Future<void> initialize() async {
    // Initialize database references
    _usersRef = _database.ref().child(AppConfig.usersPath);
    
    // Set up database persistence for offline capabilities
    // This method doesn't return a Future, so we can't use await
    _database.setPersistenceEnabled(true);
    
    // Keep users data synced
    _usersRef.keepSynced(true);
    
    debugPrint('Auth service initialized');
  }
  
  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  }
  
  // Get current user ID
  String? getCurrentUserId() {
    return _auth.currentUser?.uid;
  }
  
  // Register a new user
  Future<Map<String, dynamic>> registerUser({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      // Create user with email and password
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      // Get the user ID
      final userId = userCredential.user!.uid;
      
      // Create user profile in Realtime Database
      await _usersRef.child(userId).set({
        'id': userId,
        'email': email,
        'name': name,
        'phone': phone,
        'profile_picture': null,
        'created_at': ServerValue.timestamp,
      });
      
      // Send email verification
      await userCredential.user!.sendEmailVerification();
      
      return {
        'success': true,
        'message': 'Registration successful',
        'requiresEmailConfirmation': true,
      };
    } on FirebaseAuthException catch (e) {
      debugPrint('Registration failed: $e');
      String errorMessage;
      
      switch (e.code) {
        case 'email-already-in-use':
          errorMessage = 'The email address is already in use';
          break;
        case 'invalid-email':
          errorMessage = 'The email address is invalid';
          break;
        case 'weak-password':
          errorMessage = 'The password is too weak';
          break;
        default:
          errorMessage = 'Registration failed: ${e.message}';
      }
      
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      debugPrint('Registration failed: $e');
      return {'success': false, 'message': 'Registration failed: $e'};
    }
  }
  
  // Login user
  Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      // Sign in with email and password
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      // Check if email is verified
      if (!userCredential.user!.emailVerified) {
        return {
          'success': false,
          'message': 'Please confirm your email address before logging in. Check your inbox for a confirmation link.',
        };
      }
      
      return {'success': true, 'message': 'Login successful'};
    } on FirebaseAuthException catch (e) {
      debugPrint('Login failed: $e');
      String errorMessage;
      
      switch (e.code) {
        case 'user-not-found':
        case 'wrong-password':
          errorMessage = 'Invalid email or password';
          break;
        case 'user-disabled':
          errorMessage = 'This account has been disabled';
          break;
        default:
          errorMessage = 'Login failed: ${e.message}';
      }
      
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      debugPrint('Login failed: $e');
      return {'success': false, 'message': 'Login failed: $e'};
    }
  }
  
  // Logout user
  Future<void> logoutUser() async {
    await _auth.signOut();
  }
  
  // Get user profile
  Future<Map<String, dynamic>> getUserProfile() async {
    try {
      final userId = getCurrentUserId();
      if (userId == null) throw Exception('User not logged in');
      
      final snapshot = await _usersRef.child(userId).get();
      if (snapshot.exists) {
        final userData = Map<String, dynamic>.from(snapshot.value as Map);
        
        // Get profile image if available
        final profileImage = await _profileImageService.getProfileImage(userId);
        if (profileImage != null) {
          userData['profile_picture'] = profileImage.path;
        }
        
        return userData;
      }
      throw Exception('User data not found');
    } catch (e) {
      debugPrint('Error getting user profile: $e');
      throw e;
    }
  }
  
  // Update user profile
  Future<bool> updateUserProfile(Map<String, dynamic> data) async {
    try {
      final userId = getCurrentUserId();
      if (userId == null) return false;
      
      await _usersRef.child(userId).update(data);
      return true;
    } catch (e) {
      debugPrint('Error updating user profile: $e');
      return false;
    }
  }
  
  // Upload profile picture
  Future<Map<String, dynamic>> uploadProfilePicture(File imageFile) async {
    try {
      final userId = getCurrentUserId();
      if (userId == null) {
        return {
          'success': false,
          'message': 'User not logged in',
        };
      }
      
      // Save profile image using the service
      final imagePath = await _profileImageService.saveProfileImage(userId, imageFile);
      
      if (imagePath != null) {
        return {
          'success': true,
          'message': 'Profile picture updated successfully',
          'profile_picture': imagePath,
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to save profile picture',
        };
      }
    } catch (e) {
      debugPrint('Error uploading profile picture: $e');
      return {
        'success': false,
        'message': 'Error uploading profile picture: $e',
      };
    }
  }
  
  // Send password reset email
  Future<Map<String, dynamic>> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return {
        'success': true,
        'message': 'Password reset email sent. Please check your inbox.',
      };
    } on FirebaseAuthException catch (e) {
      debugPrint('Error sending password reset email: $e');
      String errorMessage;
      
      switch (e.code) {
        case 'user-not-found':
          errorMessage = 'No user found with this email address';
          break;
        case 'invalid-email':
          errorMessage = 'The email address is invalid';
          break;
        default:
          errorMessage = 'Failed to send password reset email: ${e.message}';
      }
      
      return {'success': false, 'message': errorMessage};
    } catch (e) {
      debugPrint('Error sending password reset email: $e');
      return {
        'success': false,
        'message': 'Failed to send password reset email: $e',
      };
    }
  }
} 