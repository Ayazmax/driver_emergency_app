class Place {
  final String displayName;
  final double lat;
  final double lon;
  final String? type;
  final Map<String, dynamic>? address;
  
  Place({
    required this.displayName,
    required this.lat,
    required this.lon,
    this.type,
    this.address,
  });
  
  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      displayName: json['display_name'] as String,
      lat: double.parse(json['lat']),
      lon: double.parse(json['lon']),
      type: json['type'] as String?,
      address: json['address'] as Map<String, dynamic>?,
    );
  }
  
  String get formattedAddress {
    if (address != null) {
      final parts = <String>[];
      
      // Sri Lanka specific address formatting
      if (address!['road'] != null) parts.add(address!['road']);
      if (address!['suburb'] != null) parts.add(address!['suburb']);
      if (address!['city'] != null) parts.add(address!['city']);
      if (address!['state'] != null) parts.add(address!['state']);
      if (address!['state_district'] != null && address!['state'] == null) {
        parts.add(address!['state_district']);
      }
      if (address!['province'] != null && address!['state'] == null) {
        parts.add(address!['province']);
      }
      
      // Add Sri Lanka at the end
      if (address!['country'] != null) {
        parts.add(address!['country']);
      } else {
        parts.add('Sri Lanka');
      }
      
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }
    
    return displayName;
  }
  
  // Get a shorter display name for the list item
  String get shortName {
    if (address != null) {
      // For cities, towns, villages
      if (address!['city'] != null) return address!['city'];
      if (address!['town'] != null) return address!['town'];
      if (address!['village'] != null) return address!['village'];
      if (address!['hamlet'] != null) return address!['hamlet'];
      
      // For roads
      if (address!['road'] != null) {
        String roadName = address!['road'];
        if (address!['suburb'] != null) {
          roadName += ', ${address!['suburb']}';
        } else if (address!['city'] != null) {
          roadName += ', ${address!['city']}';
        } else if (address!['town'] != null) {
          roadName += ', ${address!['town']}';
        }
        return roadName;
      }
      
      // For landmarks
      if (address!['amenity'] != null) return address!['amenity'];
      if (address!['building'] != null) return address!['building'];
    }
    
    // If we can't extract a meaningful short name, use the first part of the display name
    final parts = displayName.split(',');
    return parts.isNotEmpty ? parts[0] : displayName;
  }
} 