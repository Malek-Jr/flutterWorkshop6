import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'queue_provider.dart';
import 'dart:convert';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  bool _handled = false;
  late final MobileScannerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  }

  @override
  Widget build(BuildContext context) {
    final qp = context.read<QueueProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () {
              _controller.toggleTorch();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) async {
              if (_handled) return;
              final barcodes = capture.barcodes;
              if (barcodes.isEmpty) return;
              final value = barcodes.first.rawValue;
              if (value == null) return;
              try {
                final data = jsonDecode(value);
                final clientId = data['clientId']?.toString();
                final roomId = data['roomId']?.toString();
                final expStr = data['exp']?.toString();
                if (clientId == null || roomId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('QR invalide')),
                  );
                  return;
                }
                if (expStr != null) {
                  final exp = DateTime.tryParse(expStr)?.toUtc();
                  final now = DateTime.now().toUtc();
                  const skew = Duration(minutes: 2);
                  if (exp != null && now.isAfter(exp.add(skew))) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('QR expiré')),
                    );
                    return;
                  }
                }
                _handled = true;
                await qp.removeClient(clientId);
                await qp.fetchClientsForRoom(roomId, limit: 20);
                await qp.broadcastClientRemoval(
                  roomId,
                  clientId,
                  data['name']?.toString(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Client supprimé')),
                );
                if (mounted) Navigator.pop(context);
              } catch (_) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lecture du QR échouée')),
                );
              }
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(12),
              color: Colors.black54,
              child: const Text(
                'Cadrez le QR pour valider',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}