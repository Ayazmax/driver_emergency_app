import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../config/app_theme.dart';
import '../screens/welcome_screen.dart';
import 'home_screen.dart';
import 'places_screen.dart';
import 'alert_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService authService;
  
  const ProfileScreen({super.key, required this.authService});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  
  bool _isLoading = true;
  bool _isEditing = false;
  String _errorMessage = '';
  Map<String, dynamic>? _userProfile;
  File? _newProfileImage;
  final _picker = ImagePicker();
  int _selectedIndex = 3; // Profile tab is selected by default
  
  // Animation controllers for navbar icons
  late AnimationController _animationController;
  int? _animatingIndex;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    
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

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _animationController.dispose();
    super.dispose();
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
          
          // Initialize text controllers with user data
          _nameController.text = userProfile['name'] ?? '';
          _emailController.text = userProfile['email'] ?? '';
          _phoneController.text = userProfile['phone'] ?? '';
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

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    
    if (pickedFile != null) {
      setState(() {
        _newProfileImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Update profile data
      final result = await widget.authService.updateUserProfile({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
      });

      // Upload new profile picture if selected
      if (_newProfileImage != null) {
        final imageResult = await widget.authService.uploadProfilePicture(_newProfileImage!);
        if (!imageResult['success']) {
          setState(() {
            _errorMessage = 'Profile updated but failed to upload picture: ${imageResult['message']}';
          });
        }
      }

      if (result) {
        await _loadUserProfile();
        
        if (mounted) {
          setState(() {
            _isEditing = false;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully'),
              backgroundColor: AppTheme.primaryColor,
            ),
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Failed to update profile';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error updating profile: $e';
        _isLoading = false;
      });
    }
  }

  void _onNavItemTapped(int index) {
    // Start animation for the tapped icon
    setState(() {
      _animatingIndex = index;
    });
    _animationController.forward(from: 0.0);
    
    if (index != _selectedIndex) {
      if (index == 0) {
        // Set the selected index to 0 before navigating
        setState(() {
          _selectedIndex = 0;
        });
        // Navigate to Home
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(authService: widget.authService),
          ),
        );
      } else if (index == 1) {
        // Navigate to Alerts
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AlertScreen(authService: widget.authService),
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
      } else {
        setState(() {
          _selectedIndex = index;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.transparent,
        foregroundColor: AppTheme.textColor,
        elevation: 0,
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
            ),
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _isEditing = false;
                  // Reset form data
                  if (_userProfile != null) {
                    _nameController.text = _userProfile!['name'] ?? '';
                    _phoneController.text = _userProfile!['phone'] ?? '';
                  }
                  _newProfileImage = null;
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _userProfile == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Failed to load profile'),
                      if (_errorMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            _errorMessage,
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ElevatedButton(
                        onPressed: _loadUserProfile,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: _isEditing ? _pickImage : null,
                                child: Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 60,
                                      backgroundColor: AppTheme.secondaryColor.withOpacity(0.3),
                                      backgroundImage: _newProfileImage != null
                                          ? FileImage(_newProfileImage!)
                                          : _userProfile!['profile_picture'] != null
                                              ? _userProfile!['profile_picture'].startsWith('http')
                                                  ? NetworkImage(_userProfile!['profile_picture'])
                                                  : FileImage(File(_userProfile!['profile_picture'])) as ImageProvider
                                              : null,
                                      child: (_newProfileImage == null && _userProfile!['profile_picture'] == null)
                                          ? const Icon(Icons.person, size: 60, color: AppTheme.primaryColor)
                                          : null,
                                    ),
                                    if (_isEditing)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryColor,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.camera_alt,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              if (!_isEditing) ...[
                                _buildInfoTile('Name', _userProfile!['name'] ?? 'Not set'),
                                _buildInfoTile('Email', _userProfile!['email'] ?? 'Not set'),
                                _buildInfoTile('Phone', _userProfile!['phone'] ?? 'Not set'),
                                const SizedBox(height: 24),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    // Show logout confirmation dialog
                                    showDialog(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Logout'),
                                        content: const Text('Are you sure you want to logout?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () async {
                                              Navigator.pop(context);
                                              await widget.authService.logoutUser();
                                              if (mounted) {
                                                Navigator.of(context).pushAndRemoveUntil(
                                                  MaterialPageRoute(
                                                    builder: (context) => WelcomeScreen(authService: widget.authService),
                                                  ),
                                                  (route) => false,
                                                );
                                              }
                                            },
                                            child: const Text('Logout'),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.logout),
                                  label: const Text('Logout'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                ),
                                const SizedBox(height: 40),
                                // Add the image at the bottom
                                Image.asset(
                                  'assets/in-profile.png',
                                  fit: BoxFit.contain,
                                  width: MediaQuery.of(context).size.width * 0.8,
                                ),
                              ] else ...[
                                TextFormField(
                                  controller: _nameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Name',
                                    prefixIcon: Icon(Icons.person),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Please enter your name';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _emailController,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.email),
                                  ),
                                  readOnly: true, // Email cannot be changed
                                  enabled: false,
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _phoneController,
                                  decoration: const InputDecoration(
                                    labelText: 'Phone',
                                    prefixIcon: Icon(Icons.phone),
                                  ),
                                  keyboardType: TextInputType.phone,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Please enter your phone number';
                                    }
                                    return null;
                                  },
                                ),
                                if (_errorMessage.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    child: Text(
                                      _errorMessage,
                                      style: const TextStyle(color: Colors.red),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                const SizedBox(height: 24),
                                ElevatedButton(
                                  onPressed: _isLoading ? null : _updateProfile,
                                  child: _isLoading
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text('Save Changes'),
                                ),
                                const SizedBox(height: 40),
                                // Add the image at the bottom in edit mode too
                                Image.asset(
                                  'assets/in-profile.png',
                                  fit: BoxFit.contain,
                                  width: MediaQuery.of(context).size.width * 0.8,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
      extendBody: true, // Make the body extend behind the bottom navigation bar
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

  Widget _buildInfoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.lightTextColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
} 