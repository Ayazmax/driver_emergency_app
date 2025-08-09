import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  // Singleton pattern
  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, 'driver_emergency.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE profile_images (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT UNIQUE,
        image_path TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  // Save profile image path to database
  Future<int> saveProfileImage(String userId, String imagePath) async {
    final db = await database;
    
    // Check if user already has a profile image
    final existingRecord = await db.query(
      'profile_images',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    
    if (existingRecord.isNotEmpty) {
      // Update existing record
      return await db.update(
        'profile_images',
        {
          'image_path': imagePath,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    } else {
      // Insert new record
      return await db.insert(
        'profile_images',
        {
          'user_id': userId,
          'image_path': imagePath,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
      );
    }
  }

  // Get profile image path for a user
  Future<String?> getProfileImagePath(String userId) async {
    final db = await database;
    final result = await db.query(
      'profile_images',
      columns: ['image_path'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    
    if (result.isNotEmpty) {
      return result.first['image_path'] as String?;
    }
    return null;
  }

  // Delete profile image record
  Future<int> deleteProfileImage(String userId) async {
    final db = await database;
    return await db.delete(
      'profile_images',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
} 