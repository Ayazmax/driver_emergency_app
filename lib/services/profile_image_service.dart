import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'package:flutter/material.dart';
import 'database_helper.dart';

class ProfileImageService {
  final DatabaseHelper _databaseHelper = DatabaseHelper();
  
  // Save profile image to local storage and database
  Future<String?> saveProfileImage(String userId, File imageFile) async {
    try {
      // Create a directory for profile images if it doesn't exist
      final directory = await getApplicationDocumentsDirectory();
      final profileImagesDir = Directory('${directory.path}/profile_images');
      if (!await profileImagesDir.exists()) {
        await profileImagesDir.create(recursive: true);
      }
      
      // Generate a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = 'profile_${userId}_$timestamp${extension(imageFile.path)}';
      final localPath = join(profileImagesDir.path, filename);
      
      // Copy the image file to the local storage
      final savedImage = await imageFile.copy(localPath);
      
      // Save the path to the database
      await _databaseHelper.saveProfileImage(userId, localPath);
      
      return localPath;
    } catch (e) {
      debugPrint('Error saving profile image: $e');
      return null;
    }
  }
  
  // Get profile image for a user
  Future<File?> getProfileImage(String userId) async {
    try {
      final imagePath = await _databaseHelper.getProfileImagePath(userId);
      if (imagePath != null) {
        final file = File(imagePath);
        if (await file.exists()) {
          return file;
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error getting profile image: $e');
      return null;
    }
  }
  
  // Delete profile image
  Future<bool> deleteProfileImage(String userId) async {
    try {
      final imagePath = await _databaseHelper.getProfileImagePath(userId);
      if (imagePath != null) {
        final file = File(imagePath);
        if (await file.exists()) {
          await file.delete();
        }
      }
      
      await _databaseHelper.deleteProfileImage(userId);
      return true;
    } catch (e) {
      debugPrint('Error deleting profile image: $e');
      return false;
    }
  }
} 