import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/place.dart';

class PlacesService {
  static const String _baseUrl = 'https://nominatim.openstreetmap.org';
  static const String _routeUrl = 'https://router.project-osrm.org/route/v1/driving';
  
  Future<List<Place>> searchPlaces(String query) async {
    if (query.isEmpty) return [];
    
    // Add a delay to avoid too many requests while typing
    await Future.delayed(const Duration(milliseconds: 300));
    
    // Encode the query to handle special characters
    final encodedQuery = Uri.encodeComponent(query);
    
    // Use more parameters to get better results - specifically for Sri Lanka
    final url = Uri.parse('$_baseUrl/search?format=json&q=$encodedQuery+Sri+Lanka&limit=10&addressdetails=1&countrycodes=lk&accept-language=en');
    
    try {
      final response = await http.get(
        url,
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'DriverEmergencyApp/1.0'
        },
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);
        print('Raw API response: ${response.body}');
        
        // Filter to ensure only Sri Lanka results
        final sriLankaResults = results.where((item) {
          // Check if country code is 'lk' or country is 'Sri Lanka'
          final address = item['address'] as Map<String, dynamic>?;
          if (address == null) return false;
          
          return address['country_code'] == 'lk' || 
                 address['country'] == 'Sri Lanka' ||
                 address['country'] == 'ශ්‍රී ලංකාව';
        }).toList();
        
        final places = sriLankaResults.map((json) => Place.fromJson(json)).toList();
        
        // If we got results from the API, return them
        if (places.isNotEmpty) {
          return places;
        }
        
        // If no results from API, try the fallback
        return _getFallbackSriLankanPlaces(query);
      } else {
        print('Places API error: ${response.statusCode} - ${response.body}');
        // If API error, use fallback
        return _getFallbackSriLankanPlaces(query);
      }
    } catch (e) {
      print('Error searching places: $e');
      // If exception, use fallback
      return _getFallbackSriLankanPlaces(query);
    }
  }
  
  // Fallback method with hardcoded major Sri Lankan cities and locations
  List<Place> _getFallbackSriLankanPlaces(String query) {
    print('Using fallback search for Sri Lankan places');
    
    // List of major Sri Lankan cities and locations with coordinates
    final sriLankanPlaces = [
      {
        'name': 'Colombo',
        'lat': 6.9271,
        'lon': 79.8612,
        'province': 'Western Province'
      },
      {
        'name': 'Kandy',
        'lat': 7.2906,
        'lon': 80.6337,
        'province': 'Central Province'
      },
      {
        'name': 'Galle',
        'lat': 6.0535,
        'lon': 80.2210,
        'province': 'Southern Province'
      },
      {
        'name': 'Jaffna',
        'lat': 9.6615,
        'lon': 80.0255,
        'province': 'Northern Province'
      },
      {
        'name': 'Anuradhapura',
        'lat': 8.3114,
        'lon': 80.4037,
        'province': 'North Central Province'
      },
      {
        'name': 'Trincomalee',
        'lat': 8.5874,
        'lon': 81.2152,
        'province': 'Eastern Province'
      },
      {
        'name': 'Batticaloa',
        'lat': 7.7170,
        'lon': 81.7000,
        'province': 'Eastern Province'
      },
      {
        'name': 'Negombo',
        'lat': 7.2083,
        'lon': 79.8358,
        'province': 'Western Province'
      },
      {
        'name': 'Ratnapura',
        'lat': 6.6980,
        'lon': 80.3984,
        'province': 'Sabaragamuwa Province'
      },
      {
        'name': 'Matara',
        'lat': 5.9485,
        'lon': 80.5353,
        'province': 'Southern Province'
      },
      {
        'name': 'Kurunegala',
        'lat': 7.4867,
        'lon': 80.3647,
        'province': 'North Western Province'
      },
      {
        'name': 'Badulla',
        'lat': 6.9934,
        'lon': 81.0550,
        'province': 'Uva Province'
      },
      {
        'name': 'Polonnaruwa',
        'lat': 7.9403,
        'lon': 81.0188,
        'province': 'North Central Province'
      },
      {
        'name': 'Nuwara Eliya',
        'lat': 6.9497,
        'lon': 80.7891,
        'province': 'Central Province'
      },
      {
        'name': 'Kalmunai',
        'lat': 7.4167,
        'lon': 81.8167,
        'province': 'Eastern Province'
      }
    ];
    
    // Filter places based on the query
    final lowercaseQuery = query.toLowerCase();
    final filteredPlaces = sriLankanPlaces.where((place) {
      return (place['name'] as String).toLowerCase().contains(lowercaseQuery) ||
             (place['province'] as String).toLowerCase().contains(lowercaseQuery);
    }).toList();
    
    // Convert to Place objects
    return filteredPlaces.map((place) {
      final address = <String, dynamic>{
        'city': place['name'],
        'state': place['province'],
        'country': 'Sri Lanka',
        'country_code': 'lk'
      };
      
      return Place(
        displayName: '${place['name']}, ${place['province']}, Sri Lanka',
        lat: place['lat'] as double,
        lon: place['lon'] as double,
        address: address,
      );
    }).toList();
  }

  Future<List<LatLng>> getRoutePoints(LatLng start, LatLng destination) async {
    try {
      print('Getting route from ${start.latitude},${start.longitude} to ${destination.latitude},${destination.longitude}');
      
      // Create a better fallback route with intermediate points for Sri Lanka
      final fallbackRoute = _createFallbackRoute(start, destination);
      
      // Try to get route from OSRM
      final url = Uri.parse(
        '$_routeUrl/${start.longitude},${start.latitude};'
        '${destination.longitude},${destination.latitude}'
        '?overview=full&geometries=geojson&steps=true'
      );

      try {
        final response = await http.get(url).timeout(const Duration(seconds: 15));
        print('Route API response status: ${response.statusCode}');
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          print('Route API response: ${data['code']}');
          
          if (data['code'] == 'Ok' && data['routes'].isNotEmpty) {
            final route = data['routes'][0];
            final coordinates = route['geometry']['coordinates'] as List;
            print('Found ${coordinates.length} route points');
            
            // Check if the route distance is reasonable (less than 2000km for Sri Lanka)
            final distance = route['distance'] as num? ?? 0;
            final distanceKm = distance / 1000;
            print('Route distance: ${distanceKm.toStringAsFixed(2)} km');
            
            if (coordinates.isEmpty || distanceKm > 2000) {
              print('Route is too long or empty, using fallback route');
              return fallbackRoute;
            }
            
            final routePoints = coordinates.map((coord) {
              // OSRM returns coordinates as [longitude, latitude]
              return LatLng(coord[1].toDouble(), coord[0].toDouble());
            }).toList();
            
            // Validate that all points are within reasonable bounds for Sri Lanka
            if (_validateRoutePoints(routePoints)) {
              return routePoints;
            } else {
              print('Route points are outside Sri Lanka bounds, using fallback');
              return fallbackRoute;
            }
          } else {
            print('No routes found or invalid response code: ${data['code']}');
            if (data['message'] != null) {
              print('Error message: ${data['message']}');
            }
            print('Using fallback route');
            return fallbackRoute;
          }
        } else {
          print('Failed to get route, status code: ${response.statusCode}');
          print('Response body: ${response.body}');
          print('Using fallback route');
          return fallbackRoute;
        }
      } catch (e) {
        print('Error getting route from API: $e');
        print('Using fallback route');
        return fallbackRoute;
      }
    } catch (e) {
      print('Error in getRoutePoints: $e');
      // Return a simple fallback route
      return _createFallbackRoute(start, destination);
    }
  }

  // Create a better fallback route with multiple intermediate points
  List<LatLng> _createFallbackRoute(LatLng start, LatLng destination) {
    final points = <LatLng>[start];
    
    // Calculate the number of intermediate points based on distance
    final distance = _calculateDistance(start, destination);
    final numPoints = (distance / 50).round().clamp(1, 10); // One point every 50km, max 10 points
    
    for (int i = 1; i < numPoints; i++) {
      final ratio = i / numPoints;
      final lat = start.latitude + (destination.latitude - start.latitude) * ratio;
      final lng = start.longitude + (destination.longitude - start.longitude) * ratio;
      points.add(LatLng(lat, lng));
    }
    
    points.add(destination);
    return points;
  }

  // Calculate distance between two points in kilometers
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

  // Validate that route points are within reasonable bounds for Sri Lanka
  bool _validateRoutePoints(List<LatLng> points) {
    // Sri Lanka bounds (approximate)
    const double minLat = 5.5;
    const double maxLat = 10.0;
    const double minLng = 79.0;
    const double maxLng = 82.0;
    
    for (final point in points) {
      if (point.latitude < minLat || point.latitude > maxLat ||
          point.longitude < minLng || point.longitude > maxLng) {
        print('Point outside Sri Lanka bounds: ${point.latitude}, ${point.longitude}');
        return false;
      }
    }
    return true;
  }
} 