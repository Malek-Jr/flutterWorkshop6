// lib/waiting_room_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'queue_provider.dart';
import 'connectivity_service.dart';
import 'qr_scanner_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'dart:async';

/// Widget to display offline status banner
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.red.shade800,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off, color: Colors.white),
          SizedBox(width: 8),
          Text(
            'Vous êtes hors ligne',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// Screen to display clients in a specific waiting room
class WaitingRoomScreen extends StatefulWidget {
  final String roomId;
  final String roomName;

  const WaitingRoomScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _currentOffset = 0;
  static const int _pageSize = 20;
  bool _isLoadingMore = false;
  final GlobalKey _selfTileKey = GlobalKey();
  bool _didEnsureSelfVisible = false;
  bool _didShowArrivalSnack = false;
  String? _qrDialogOpenForClientId;
  Timer? _qrPollTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final queueProvider = context.read<QueueProvider>();
      queueProvider.fetchClientsForRoom(widget.roomId, limit: _pageSize);
      queueProvider.subscribeToRoom(widget.roomId);
      queueProvider.subscribeToRoomBroadcast(widget.roomId);
    });

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent * 0.8) {
      _loadMoreClients();
    }
  }

  Future<void> _loadMoreClients() async {
    if (_isLoadingMore) return;

    setState(() {
      _isLoadingMore = true;
    });

    _currentOffset += _pageSize;
    await context.read<QueueProvider>().fetchClientsForRoom(
      widget.roomId,
      limit: _pageSize,
      offset: _currentOffset,
    );

    setState(() {
      _isLoadingMore = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _qrPollTimer?.cancel();
    super.dispose();
  }

  void _showAddClientDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Client to Queue'),
        content: TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Client Name',
            hintText: 'Enter client name',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _nameController.clear();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_nameController.text.trim().isNotEmpty) {
                context.read<QueueProvider>().addClient(_nameController.text.trim());
                Navigator.pop(context);
                _nameController.clear();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Client ajouté à la file')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomName),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const QRScannerScreen(),
                ),
              );
              await context.read<QueueProvider>().fetchClientsForRoom(widget.roomId, limit: _pageSize);
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (value) {
              context.read<QueueProvider>().sortClientsBy(value);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'name',
                child: Text('Trier par nom'),
              ),
              const PopupMenuItem(
                value: 'recent',
                child: Text('Trier par date récente'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Offline banner
          Consumer<ConnectivityService>(
            builder: (context, connectivityService, _) {
              return connectivityService.isOnline
                  ? const SizedBox.shrink()
                  : const OfflineBanner();
            },
          ),

          // 🔍 Barre de recherche
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Rechercher un client...',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                context.read<QueueProvider>().filterClients(value);
              },
            ),
          ),

          // Liste des clients
          Expanded(
            child: Consumer<QueueProvider>(
              builder: (context, queueProvider, child) {
                final clients = queueProvider.clients;
                final msg = queueProvider.lastRemovalMessage;
                if (msg != null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      final removedId = queueProvider.lastRemovalId;
                      queueProvider.consumeLastRemovalMessage();
                      if (_qrDialogOpenForClientId != null && removedId == _qrDialogOpenForClientId) {
                        Navigator.of(context, rootNavigator: true).pop();
                        _qrPollTimer?.cancel();
                        _qrPollTimer = null;
                        _qrDialogOpenForClientId = null;
                      }
                    }
                  });
                }

                if (clients.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.people_outline, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text(
                          'No clients in queue',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Add a client to get started',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  itemCount: clients.length + (_isLoadingMore ? 1 : 0),
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    if (index == clients.length) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    final client = clients[index];
                    final clientName = client['name'] as String;
                    final clientId = client['id']?.toString();
                    final isLocal = client['is_local'] == true;
                    final position = index + 1;
                    final isSelf = clientId != null && clientId == context.read<QueueProvider>().selfClientId;

                    if (!_didEnsureSelfVisible && isSelf) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_selfTileKey.currentContext != null) {
                          Scrollable.ensureVisible(_selfTileKey.currentContext!, duration: const Duration(milliseconds: 400));
                          _didEnsureSelfVisible = true;
                        }
                      });
                    }

                    if (isSelf && context.read<QueueProvider>().selfArrived && !_didShowArrivalSnack) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Vous êtes arrivé près de la salle')),
                          );
                          _didShowArrivalSnack = true;
                        }
                      });
                    }

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                      elevation: 1,
                      child: ListTile(
                        key: isSelf ? _selfTileKey : null,
                        leading: CircleAvatar(
                          backgroundColor: isLocal
                              ? Colors.orange
                              : Theme.of(context).colorScheme.secondary,
                          child: Text(
                            '$position',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          clientName,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isLocal)
                              const Text(
                                'Pending sync...',
                                style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 12,
                                ),
                              ),
                            if (isSelf)
                              Consumer<QueueProvider>(
                                builder: (context, qp, _) {
                                  return Text(
                                    qp.selfArrived ? 'Arrivé' : 'En route',
                                    style: TextStyle(
                                      color: qp.selfArrived ? Colors.green : Colors.blue,
                                      fontSize: 12,
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSelf && clientId != null)
                              IconButton(
                                icon: const Icon(Icons.qr_code),
                                onPressed: () {
                                  _showQRDialog(clientId, widget.roomId, clientName);
                                },
                              ),
                            if (clientId != null)
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('Remove Client'),
                                      content: Text('Remove $clientName from the queue?'),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(context),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () async {
                                            await context.read<QueueProvider>().removeClient(clientId);
                                            await context
                                                .read<QueueProvider>()
                                                .fetchClientsForRoom(widget.roomId, limit: _pageSize);
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('$clientName supprimé.')),
                                              );
                                            }
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.red,
                                          ),
                                          child: const Text('Remove'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),

    );
  }

  void _showQRDialog(String clientId, String roomId, String name) {
    _qrDialogOpenForClientId = clientId;
    _qrPollTimer?.cancel();
    _qrPollTimer = Timer.periodic(const Duration(seconds: 2), (t) async {
      final exists = await context.read<QueueProvider>().clientExists(clientId);
      if (!exists) {
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name supprimé')));
          await context.read<QueueProvider>().fetchClientsForRoom(roomId, limit: _pageSize);
        }
        t.cancel();
        _qrPollTimer = null;
        _qrDialogOpenForClientId = null;
      }
    });
    showDialog(
      context: context,
      builder: (context) {
        final payload = {
          'clientId': clientId,
          'roomId': roomId,
          'name': name,
          'exp': DateTime.now().toUtc().add(const Duration(minutes: 10)).toIso8601String(),
        };
        return AlertDialog(
          title: const Text('Mon ticket'),
          content: SizedBox(
            width: 240,
            height: 240,
            child: QrImageView(
              data: jsonEncode(payload),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }
}
