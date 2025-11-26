// lib/queue_provider.dart
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  RealtimeChannel? _roomChannel;
  bool _wasOffline = false;

  String? _selfClientId;
  String? _selfRoomId;
  String? _selfName;
  double? _selfRoomLat;
  double? _selfRoomLng;
  bool _selfArrived = false;
  StreamSubscription? _positionSub;
  String? _lastRemovalMessage;
  String? _lastRemovalId;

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
    Future.microtask(() => _restoreSelfFromStorage());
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
        final inserted = await _supabase
            .from('clients')
            .insert({
              'name': name,
              'waiting_room_id': roomId,
              'latitude': position?.latitude ?? 0.0,
              'longitude': position?.longitude ?? 0.0,
              'created_at': DateTime.now().toIso8601String(),
            })
            .select()
            .limit(1)
            .maybeSingle();

        _selfClientId = inserted?['id']?.toString();
        _selfRoomId = roomId;
        _selfName = name;
        _selfRoomLat = (nearestRoom['latitude'] as num?)?.toDouble();
        _selfRoomLng = (nearestRoom['longitude'] as num?)?.toDouble();
        _selfArrived = false;

        await fetchClientsForRoom(roomId);
        _startSelfGeoMonitoring();
        await _saveSelfToStorage();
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

      notifyListeners();
      if (_selfClientId == clientId) {
        _selfClientId = null;
        _selfRoomId = null;
        _selfName = null;
        _selfRoomLat = null;
        _selfRoomLng = null;
        _selfArrived = false;
        _positionSub?.cancel();
        await _clearSelfFromStorage();
      }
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
      final channel = _supabase.channel('public:clients')
        ..onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'clients',
          callback: (payload) {
            final newRec = payload.newRecord;
            if (newRec == null) return;
            if (newRec['waiting_room_id']?.toString() != roomId) return;
            _clients.add(Map<String, dynamic>.from(newRec));
            _allClients.add(Map<String, dynamic>.from(newRec));
            notifyListeners();
          },
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'clients',
          callback: (payload) {
            final oldRec = payload.oldRecord;
            if (oldRec == null) return;
            if (oldRec['waiting_room_id']?.toString() != roomId) return;
            final id = oldRec['id']?.toString();
            if (id != null) {
              _clients.removeWhere((c) => c['id']?.toString() == id);
              _allClients.removeWhere((c) => c['id']?.toString() == id);
              _lastRemovalMessage = "${oldRec['name'] ?? 'Client'} supprimé";
              _lastRemovalId = id;
              notifyListeners();
            }
          },
        );
      channel.subscribe();
      _subscription = channel;
    }
  }

  /// Souscription aux messages broadcast de la salle (notif suppression)
  void subscribeToRoomBroadcast(String roomId) {
    _roomChannel?.unsubscribe();
    _roomChannel = _supabase.channel('room:$roomId')
      ..onBroadcast(
        event: 'client_removed',
        callback: (payload) {
          final id = payload['id']?.toString();
          final name = payload['name']?.toString();
          if (id == null) return;
          _clients.removeWhere((c) => c['id']?.toString() == id);
          _allClients.removeWhere((c) => c['id']?.toString() == id);
          _lastRemovalMessage = "${name ?? 'Client'} supprimé";
          _lastRemovalId = id;
          notifyListeners();
          // Ensure list stays consistent
          fetchClientsForRoom(roomId);
        },
      );
    _roomChannel?.subscribe();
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

  Future<void> _saveSelfToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    if (_selfClientId != null) {
      await prefs.setString('selfClientId', _selfClientId!);
    }
    if (_selfRoomId != null) {
      await prefs.setString('selfRoomId', _selfRoomId!);
    }
    if (_selfName != null) {
      await prefs.setString('selfName', _selfName!);
    }
    if (_selfRoomLat != null) {
      await prefs.setDouble('selfRoomLat', _selfRoomLat!);
    }
    if (_selfRoomLng != null) {
      await prefs.setDouble('selfRoomLng', _selfRoomLng!);
    }
  }

  Future<void> _restoreSelfFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final cid = prefs.getString('selfClientId');
    final rid = prefs.getString('selfRoomId');
    final nm = prefs.getString('selfName');
    final lat = prefs.getDouble('selfRoomLat');
    final lng = prefs.getDouble('selfRoomLng');
    if (cid != null && rid != null && lat != null && lng != null) {
      _selfClientId = cid;
      _selfRoomId = rid;
      _selfName = nm;
      _selfRoomLat = lat;
      _selfRoomLng = lng;
      _selfArrived = false;
      _startSelfGeoMonitoring();
      notifyListeners();
    }
  }

  Future<void> _clearSelfFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('selfClientId');
    await prefs.remove('selfRoomId');
    await prefs.remove('selfName');
    await prefs.remove('selfRoomLat');
    await prefs.remove('selfRoomLng');
  }

  void _startSelfGeoMonitoring() {
    _positionSub?.cancel();
    if (_selfRoomLat == null || _selfRoomLng == null) return;
    _positionSub = _geoService.positionStream().listen((p) {
      final d = _geoService.calculateDistance(
        p.latitude,
        p.longitude,
        _selfRoomLat ?? 0.0,
        _selfRoomLng ?? 0.0,
      );
      final arrived = d <= 0.05;
      if (arrived != _selfArrived) {
        _selfArrived = arrived;
        notifyListeners();
      }
    });
  }

  String? get selfClientId => _selfClientId;
  String? get selfRoomId => _selfRoomId;
  String? get selfName => _selfName;
  bool get selfArrived => _selfArrived;
  String? get lastRemovalMessage => _lastRemovalMessage;
  String? get lastRemovalId => _lastRemovalId;
  void consumeLastRemovalMessage() {
    _lastRemovalMessage = null;
    _lastRemovalId = null;
  }

  Future<bool> clientExists(String clientId) async {
    try {
      final res = await _supabase
          .from('clients')
          .select('id')
          .eq('id', clientId)
          .limit(1)
          .maybeSingle();
      return res != null;
    } catch (_) {
      return true;
    }
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    _roomChannel?.unsubscribe();
    _connectivityService?.removeListener(_onConnectivityChanged);
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> broadcastClientRemoval(String roomId, String clientId, String? name) async {
    try {
      final channel = _supabase.channel('room:$roomId');
      await channel.sendBroadcastMessage(
        event: 'client_removed',
        payload: {
          'id': clientId,
          'name': name,
        },
      );
    } catch (_) {}
  }
}
