import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../services/places_service.dart';
import 'package:latlong2/latlong.dart';
import 'home_screen.dart';
import '../services/auth_service.dart';
import 'profile_screen.dart';
import 'alert_screen.dart';

class PlacesScreen extends StatefulWidget {
  final AuthService authService;
  
  const PlacesScreen({super.key, required this.authService});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> with SingleTickerProviderStateMixin {
  final List<Map<String, dynamic>> _popularPlaces = [
    {
      'name': 'Sigiriya',
      'image': 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e6/Sigiriya_%28141688197%29.jpeg/640px-Sigiriya_%28141688197%29.jpeg',
      'description': 'Known as the "Lion Rock," Sigiriya is an ancient rock fortress and palace ruin situated in the central Matale District of Sri Lanka. Rising dramatically 200 meters above the surrounding plains, this UNESCO World Heritage site features stunning frescoes, an ancient citadel, and elaborate water gardens. Built by King Kassapa I (477–495 CE), it\'s considered one of the best-preserved examples of ancient urban planning.',
      'location': LatLng(7.9570, 80.7603),
    },
    {
      'name': 'Ruwanweliseya',
      'image': 'https://media.istockphoto.com/id/1440695465/photo/ruwanweliseya-stupa-at-anuradhapura.jpg?s=612x612&w=0&k=20&c=w2aPjVNJUMqsiY6k2cNC5uNcoTQFCXMSybQdpE7votU=',
      'description': 'Ruwanweliseya is a sacred stupa and a significant place of worship in the ancient city of Anuradhapura, Sri Lanka. Built by King Dutugemunu around 140 BCE, this massive white dome rises to a height of 103 meters (338 ft). The stupa is surrounded by a wall decorated with 1,900 figures of elephants—a truly magnificent sight. As one of the world\'s oldest Buddhist stupas still in use, it remains an important pilgrimage site.',
      'location': LatLng(8.3500, 80.3964),
    },
    {
      'name': 'Kala Wewa',
      'image': 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQks7odToEnpalwUykcbdsJc2j5UOsKBtmSPA&s',
      'description': 'Kala Wewa is an ancient man-made reservoir (tank) in Sri Lanka, built by King Dhatusena in the 5th century CE. This engineering marvel spans over 3,500 acres and was designed as part of an advanced irrigation system. The lake is connected to the famous Yoda Ela (Giant Canal), which carries water for 54 miles with a gradient of just one foot per mile—a remarkable feat of ancient engineering. Today, it\'s both an important water source and a scenic attraction.',
      'location': LatLng(8.0292, 80.5022),
    },
    {
      'name': 'Gregory Lake',
      'image': 'https://media.tacdn.com/media/attractions-splice-spp-674x446/0b/39/a0/e9.jpg',
      'description': 'Gregory Lake is a picturesque man-made lake located in Nuwara Eliya, often called "Little England" for its cool climate and colonial architecture. Created in 1873 by Governor Sir William Gregory, the lake offers stunning views of the surrounding tea plantations and mountains. Visitors can enjoy boating, jet skiing, and horse riding around the lake. The area is particularly beautiful when mist settles over the water in the early morning or at sunset.',
      'location': LatLng(6.9497, 80.7891),
    },
    {
      'name': 'Diyaluma Falls',
      'image': 'https://media-cdn.tripadvisor.com/media/attractions-splice-spp-674x446/12/6e/f0/29.jpg',
      'description': 'Diyaluma Falls is the second-highest waterfall in Sri Lanka, cascading from a height of 220 meters (720 feet). Located near Koslanda in the Badulla District, the name "Diyaluma" means "rapid flow of water" or "liquid light." According to local legend, a young chieftain was banished and his lover jumped to her death from the mountain, with her tears forming the waterfall. The upper pools of Diyaluma offer breathtaking views and natural infinity pools for the adventurous traveler.',
      'location': LatLng(6.7329, 81.0359),
    },
    {
      'name': 'Horton Plains',
      'image': 'https://www.visitceylon.net/wp-content/uploads/2024/12/Horton-Plains-1-of-1.jpg',
      'description': 'Horton Plains National Park is a protected area in the central highlands of Sri Lanka and a UNESCO World Heritage Site. This misty grassland plateau ends abruptly at World\'s End, a stunning escarpment with a 880-meter (2,890 ft) drop. The park is home to unique flora and fauna, including many endemic species like the purple-faced langur and the Sri Lankan sambar deer. Baker\'s Falls, a picturesque waterfall, is another highlight of this ecological treasure.',
      'location': LatLng(6.8019, 80.8354),
    },
  ];
  
  int _selectedIndex = 2; // Places tab is selected by default
  
  // Animation controllers for navbar icons
  late AnimationController _animationController;
  int? _animatingIndex;

  @override
  void initState() {
    super.initState();
    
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
    _animationController.dispose();
    super.dispose();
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
      } else if (index == 1) {
        // Navigate to AlertScreen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AlertScreen(authService: widget.authService),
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore Sri Lanka'),
        backgroundColor: Colors.transparent,
        foregroundColor: AppTheme.textColor,
        elevation: 0,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _popularPlaces.length,
        itemBuilder: (context, index) {
          final place = _popularPlaces[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PlaceDetailScreen(
                    place: place,
                    authService: widget.authService,
                  ),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    // Image
                    Image.network(
                      place['image'],
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 200,
                          width: double.infinity,
                          color: Colors.grey[300],
                          child: const Center(
                            child: Icon(Icons.error, size: 40),
                          ),
                        );
                      },
                    ),
                    // Gradient overlay
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.7),
                            ],
                            stops: const [0.6, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Place name
                    Positioned(
                      bottom: 16,
                      left: 16,
                      right: 16,
                      child: Text(
                        place['name'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              offset: Offset(1, 1),
                              blurRadius: 3,
                              color: Colors.black,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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

class PlaceDetailScreen extends StatefulWidget {
  final Map<String, dynamic> place;
  final AuthService authService;

  const PlaceDetailScreen({
    super.key,
    required this.place,
    required this.authService,
  });

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> with SingleTickerProviderStateMixin {
  int _selectedIndex = 2; // Places tab is selected by default
  
  // Animation controllers for navbar icons
  late AnimationController _animationController;
  int? _animatingIndex;

  @override
  void initState() {
    super.initState();
    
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
    _animationController.dispose();
    super.dispose();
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
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(authService: widget.authService),
          ),
          (route) => false,
        );
      } else if (index == 1) {
        // Navigate to Alerts
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => AlertScreen(authService: widget.authService),
          ),
          (route) => false,
        );
      } else if (index == 3) {
        // Navigate to Profile
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProfileScreen(authService: widget.authService),
          ),
        );
      } else if (index == 2) {
        // Go back to places list
        Navigator.pop(context);
      }
      
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App bar with image
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.place['name'],
                style: const TextStyle(
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      offset: Offset(1, 1),
                      blurRadius: 3,
                      color: Colors.black,
                    ),
                  ],
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.place['image'],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey[300],
                        child: const Center(
                          child: Icon(Icons.error, size: 40),
                        ),
                      );
                    },
                  ),
                  // Gradient overlay for better text visibility
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.7),
                        ],
                        stops: const [0.7, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'About',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.place['description'],
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () {
                      _navigateToLocation(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 24,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    icon: const Icon(Icons.map),
                    label: const Text(
                      'Track Location',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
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

  void _navigateToLocation(BuildContext context) {
    // Navigate to HomeScreen with the location data
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(
          authService: widget.authService,
          initialDestination: widget.place['name'],
          initialLocation: widget.place['location'],
        ),
      ),
      (route) => false, // Remove all previous routes
    );
  }
} 