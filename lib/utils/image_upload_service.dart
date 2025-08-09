import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class ImageUploadService {
  // Upload image to ImgBB
  static Future<Map<String, dynamic>> uploadImage(File imageFile) async {
    try {
      // Create a multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.imgbb.com/1/upload?key=${AppConfig.imgbbApiKey}'),
      );
      
      // Add the file to the request
      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
        ),
      );
      
      // Send the request
      var response = await request.send();
      
      // Check if the upload was successful
      if (response.statusCode == 200) {
        // Parse the response
        var responseData = await response.stream.bytesToString();
        var parsedResponse = jsonDecode(responseData);
        
        if (parsedResponse['success'] == true) {
          // Get the URL of the uploaded image
          final imageUrl = parsedResponse['data']['url'];
          
          return {
            'success': true,
            'message': 'Image uploaded successfully',
            'url': imageUrl,
          };
        } else {
          return {
            'success': false,
            'message': 'Failed to upload image: ${parsedResponse['error']['message']}',
          };
        }
      } else {
        return {
          'success': false,
          'message': 'Failed to upload image: HTTP ${response.statusCode}',
        };
      }
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return {
        'success': false,
        'message': 'Failed to upload image: $e',
      };
    }
  }
  
  // Alternative method using a mock service for testing
  static Future<Map<String, dynamic>> mockUploadImage(File imageFile) async {
    try {
      // Simulate network delay
      await Future.delayed(const Duration(seconds: 2));
      
      // Generate a random image URL
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final mockUrl = 'https://picsum.photos/200/300?random=$timestamp';
      
      return {
        'success': true,
        'message': 'Image uploaded successfully (mock)',
        'url': mockUrl,
      };
    } catch (e) {
      debugPrint('Error in mock upload: $e');
      return {
        'success': false,
        'message': 'Failed to upload image (mock): $e',
      };
    }
  }
} 