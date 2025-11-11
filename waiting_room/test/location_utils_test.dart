import 'package:flutter_test/flutter_test.dart';
import 'package:waiting_room/location_utils.dart';

void main() {
  group('calculateDistance', () {
    test('calculates distance between two points correctly', () {
      // Paris coordinates
      const double lat1 = 48.8566;
      const double lon1 = 2.3522;
      
      // Lyon coordinates
      const double lat2 = 45.7597;
      const double lon2 = 4.8422;
      
      // Expected distance between Paris and Lyon is approximately 392 km
      // Allow for some margin of error in the calculation
      final double distance = calculateDistance(lat1, lon1, lat2, lon2);
      
      expect(distance, closeTo(392, 10)); // Within 10 km of expected value
    });
    
    test('returns zero for identical coordinates', () {
      const double lat = 48.8566;
      const double lon = 2.3522;
      
      final double distance = calculateDistance(lat, lon, lat, lon);
      
      expect(distance, 0.0);
    });
    
    test('is symmetric (distance A→B equals distance B→A)', () {
      const double lat1 = 48.8566;
      const double lon1 = 2.3522;
      const double lat2 = 45.7597;
      const double lon2 = 4.8422;
      
      final double distanceAB = calculateDistance(lat1, lon1, lat2, lon2);
      final double distanceBA = calculateDistance(lat2, lon2, lat1, lon1);
      
      expect(distanceAB, distanceBA);
    });
    
    test('should calculate correct distance between Paris and London', () {
      // Paris coordinates: 48.8566° N, 2.3522° E
      // London coordinates: 51.5074° N, 0.1278° W
      final distance = calculateDistance(48.8566, 2.3522, 51.5074, -0.1278);
      
      // The actual distance is approximately 344 km
      expect(distance, greaterThan(340));
      expect(distance, lessThan(350));
    });

    test('should calculate correct distance between New York and Los Angeles', () {
      // New York: 40.7128° N, 74.0060° W
      // Los Angeles: 34.0522° N, 118.2437° W
      final distance = calculateDistance(40.7128, -74.0060, 34.0522, -118.2437);
      
      // The actual distance is approximately 3944 km
      expect(distance, greaterThan(3900));
      expect(distance, lessThan(4000));
    });
  });
}

