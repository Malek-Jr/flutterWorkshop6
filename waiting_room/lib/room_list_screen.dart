// lib/room_list_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'queue_provider.dart';
import 'waiting_room_screen.dart';
import 'connectivity_service.dart';

/// Screen to display and select from available waiting rooms
class RoomListScreen extends StatefulWidget {
  const RoomListScreen({super.key});

  @override
  State<RoomListScreen> createState() => _RoomListScreenState();
}

class _RoomListScreenState extends State<RoomListScreen> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Fetch rooms when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<QueueProvider>().fetchWaitingRooms();
    });
  }
  
  // Affiche un dialogue pour ajouter un nouveau client
  void _showAddClientDialog(BuildContext context) {
    _nameController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ajouter un client'),
        content: TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Nom du client',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_nameController.text.trim().isNotEmpty) {
                _addClient(_nameController.text.trim());
                Navigator.pop(context);
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }
  
  // Ajoute un client à la waiting room la plus proche
  void _addClient(String name) async {
    final queueProvider = context.read<QueueProvider>();
    await queueProvider.addClientToNearestRoom(name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Client $name ajouté à la salle d\'attente la plus proche')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Waiting Rooms'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          // Offline banner that shows when connectivity is lost
          Consumer<ConnectivityService>(
            builder: (context, connectivityService, _) {
              return connectivityService.isOnline 
                  ? const SizedBox.shrink() 
                  : const OfflineBanner();
            },
          ),
          // Main content
          Expanded(
            child: Consumer<QueueProvider>(
              builder: (context, queueProvider, child) {
                final rooms = queueProvider.rooms;

                if (rooms.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Loading waiting rooms...'),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: rooms.length,
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    final room = rooms[index];
                    final roomName = room['name']?.toString() ?? 'Unnamed Room';
                    final roomId = room['id']?.toString() ?? '';
                    final latitude = (room['latitude'] as num?)?.toDouble() ?? 0.0;
                    final longitude = (room['longitude'] as num?)?.toDouble() ?? 0.0;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      elevation: 2,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          child: const Icon(
                            Icons.meeting_room,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          roomName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Text(
                          'Location: ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () {
                          // Navigate to the waiting room screen for this room
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => WaitingRoomScreen(
                                roomId: roomId,
                                roomName: roomName,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            onPressed: () {
              _showAddClientDialog(context);
            },
            heroTag: 'addClient',
            tooltip: 'Add Client',
            child: const Icon(Icons.person_add),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            onPressed: () {
              // Refresh the list of rooms
              context.read<QueueProvider>().fetchWaitingRooms();
            },
            heroTag: 'refresh',
            tooltip: 'Refresh Rooms',
            child: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }
}

