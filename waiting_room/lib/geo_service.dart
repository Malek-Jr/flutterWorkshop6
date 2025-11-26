// lib/geo_service.dart
import 'package:geolocator/geolocator.dart';

/// Service to handle geolocation operations
class GeoService {
  /// Get the current position of the device
  /// 
  /// Returns null if location services are disabled or permission is denied
  Future<Position?> getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled, return null
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied, return null
        return null;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever, return null
      return null;
    } 

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
    } catch (e) {
      // Handle any errors that might occur
      return null;
    }
  }

  /// Get the last known position of the device
  /// 
  /// This is faster than getCurrentPosition but may be less accurate
  Future<Position?> getLastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (e) {
      return null;
    }
  }
  
  /// Calculate distance between two points in kilometers
  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    // Formule simplifiée pour calculer la distance
    // Retourne une valeur approximative basée sur la différence de coordonnées
    const double earthRadius = 6371; // Rayon de la terre en km
    
    // Convertir en radians
    final lat1Rad = lat1 * (3.141592653589793 / 180);
    final lon1Rad = lon1 * (3.141592653589793 / 180);
    final lat2Rad = lat2 * (3.141592653589793 / 180);
    final lon2Rad = lon2 * (3.141592653589793 / 180);
    
    // Calcul de la distance
    final dLat = lat2Rad - lat1Rad;
    final dLon = lon2Rad - lon1Rad;
    
    // Formule simplifiée
    final double result = earthRadius * 2 * 
        (dLat * dLat + dLon * dLon);
    return result;
  }

  Stream<Position> positionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }
}

