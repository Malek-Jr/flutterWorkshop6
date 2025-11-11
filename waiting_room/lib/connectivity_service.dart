// lib/connectivity_service.dart
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Service to monitor network connectivity
class ConnectivityService extends ChangeNotifier {
  bool _isOnline = true;
  final Connectivity _connectivity = Connectivity();

  bool get isOnline => _isOnline;

  ConnectivityService() {
    _initConnectivity();
    _setupConnectivityListener();
  }

  // Setup connectivity listener
  void _setupConnectivityListener() {
    _connectivity.onConnectivityChanged.listen((result) {
      if (result is List<ConnectivityResult>) {
        _updateConnectionStatus(result.isNotEmpty ? result.first : ConnectivityResult.none);
      } else {
        _updateConnectionStatus(result as ConnectivityResult);
      }
    });
  }

  // Initialize connectivity
  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      if (result is List<ConnectivityResult>) {
        _updateConnectionStatus(result.isNotEmpty ? result.first : ConnectivityResult.none);
      } else {
        _updateConnectionStatus(result as ConnectivityResult);
      }
    } catch (e) {
      debugPrint('Could not check connectivity status: $e');
    }
  }

  // Update connection status based on connectivity result
  void _updateConnectionStatus(ConnectivityResult result) {
    // Consider the device online if it has any connection
    _isOnline = result != ConnectivityResult.none;
    notifyListeners();
  }
}

