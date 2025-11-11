// lib/queue_provider.dart
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'geo_service.dart';
import 'location_utils.dart';
import 'connectivity_service.dart';

/// Provider to manage the waiting room queue
class QueueProvider extends ChangeNotifier {
  final SupabaseClient _supabase;
  final GeoService _geoService;
  final ConnectivityService? _connectivityService;

  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _allClients = []; // copie complète pour recherche
  List<Map<String, dynamic>> _localClients = []; // For offline mode

  RealtimeChannel? _subscription;
  bool _wasOffline = false;

  List<Map<String, dynamic>> get rooms => _rooms;
  List<Map<String, dynamic>> get clients => _clients;

  QueueProvider({
    required SupabaseClient supabase,
    required GeoService geoService,
    ConnectivityService? connectivityService,
  })  : _supabase = supabase,
        _geoService = geoService,
        _connectivityService = connectivityService {
    // Listen to connectivity changes
    _connectivityService?.addListener(_onConnectivityChanged);
  }

  void _onConnectivityChanged() {
    final isOnline = _connectivityService?.isOnline ?? true;

    // If we just came back online, sync local data
    if (isOnline && _wasOffline) {
      _syncLocalToRemote();
    }

    _wasOffline = !isOnline;
  }

  /// Fetch all waiting rooms from Supabase
  Future<void> fetchWaitingRooms() async {
    try {
      final response = await _supabase.from('waiting_rooms').select();
      _rooms = List<Map<String, dynamic>>.from(response);
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching waiting rooms: $e');
    }
  }

  /// Ajoute un client à une waiting room spécifique
  Future<void> addClient(String name, {String? roomId}) async {
    try {
      final position = await _geoService.getCurrentPosition();

      await _supabase.from('clients').insert({
        'name': name,
        'waiting_room_id': roomId,
        'latitude': position?.latitude ?? 0.0,
        'longitude': position?.longitude ?? 0.0,
        'created_at': DateTime.now().toIso8601String(),
      });

      if (roomId != null) {
        await fetchClientsForRoom(roomId);
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error adding client: $e');
    }
  }

  /// Ajoute un client à la waiting room la plus proche
  Future<void> addClientToNearestRoom(String name) async {
    try {
      final position = await _geoService.getCurrentPosition();

      if (_rooms.isEmpty) {
        await fetchWaitingRooms();
      }

      Map<String, dynamic>? nearestRoom;
      double minDistance = double.infinity;

      for (final room in _rooms) {
        final roomLat = (room['latitude'] as num?)?.toDouble() ?? 0.0;
        final roomLng = (room['longitude'] as num?)?.toDouble() ?? 0.0;

        final distance = _geoService.calculateDistance(
          position?.latitude ?? 0.0,
          position?.longitude ?? 0.0,
          roomLat,
          roomLng,
        );

        if (distance < minDistance) {
          minDistance = distance;
          nearestRoom = room;
        }
      }

      if (nearestRoom != null) {
        final roomId = nearestRoom['id'].toString();

        await _supabase.from('clients').insert({
          'name': name,
          'waiting_room_id': roomId,
          'latitude': position?.latitude ?? 0.0,
          'longitude': position?.longitude ?? 0.0,
          'created_at': DateTime.now().toIso8601String(),
        });

        await fetchClientsForRoom(roomId);
      }
    } catch (e) {
      debugPrint('Error adding client to nearest room: $e');
    }
  }

  /// Supprime un client de la base de données (et localement)
  Future<void> removeClient(String clientId) async {
    try {
      await _supabase.from('clients').delete().eq('id', clientId);

      // Supprimer localement pour mise à jour instantanée
      _clients.removeWhere((client) => client['id'].toString() == clientId);
      _allClients.removeWhere((client) => client['id'].toString() == clientId);

      notifyListeners(); // ✅ Rafraîchit la liste immédiatement
    } catch (e) {
      debugPrint('Error removing client: $e');
    }
  }

  /// Récupère les clients pour une salle spécifique
  Future<void> fetchClientsForRoom(String roomId,
      {int limit = 20, int offset = 0}) async {
    try {
      final response = await _supabase
          .from('clients')
          .select()
          .eq('waiting_room_id', roomId)
          .order('created_at', ascending: true)
          .limit(limit)
          .range(offset, offset + limit - 1);

      _clients = List<Map<String, dynamic>>.from(response);
      _allClients = List<Map<String, dynamic>>.from(response);

      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching clients: $e');
    }
  }

  /// 🔍 Filtrer les clients par nom
  void filterClients(String query) {
    if (query.isEmpty) {
      _clients = List.from(_allClients);
    } else {
      _clients = _allClients
          .where((client) => (client['name'] as String)
          .toLowerCase()
          .contains(query.toLowerCase()))
          .toList();
    }
    notifyListeners();
  }

  /// ↕️ Trier les clients (par nom ou date)
  void sortClientsBy(String criteria) {
    if (criteria == 'name') {
      _clients.sort((a, b) => a['name'].compareTo(b['name']));
    } else if (criteria == 'recent') {
      _clients.sort((a, b) =>
          DateTime.parse(b['created_at']).compareTo(DateTime.parse(a['created_at'])));
    }
    notifyListeners();
  }

  /// Souscription temps réel
  void subscribeToRoom(String roomId) {
    _subscription?.unsubscribe();

    if (_connectivityService?.isOnline ?? true) {
      _subscription = _supabase.channel('public:clients').subscribe((status, [error]) {
        debugPrint('Realtime subscription status: $status');
      });
    }
  }

  /// Sync local clients to remote when connection is restored
  Future<void> _syncLocalToRemote() async {
    if (_localClients.isEmpty) return;

    final clientsToSync = List<Map<String, dynamic>>.from(_localClients);
    _localClients.clear();

    for (var client in clientsToSync) {
      try {
        final clientData = Map<String, dynamic>.from(client);
        clientData.remove('is_local');
        await _supabase.from('clients').insert(clientData);
      } catch (e) {
        debugPrint('Error syncing client: $e');
        _localClients.add(client);
      }
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    _connectivityService?.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
