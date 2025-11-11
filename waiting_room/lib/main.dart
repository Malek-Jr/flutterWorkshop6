import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'connectivity_service.dart';
import 'geo_service.dart';
import 'queue_provider.dart';
import 'room_list_screen.dart';

// TODO: Replace with your Supabase URL and anon key
const supabaseUrl = "https://sgrodlvknfxcecxnkrbq.supabase.co";
const supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNncm9kbHZrbmZ4Y2VjeG5rcmJxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTkzMzg4OTksImV4cCI6MjA3NDkxNDg5OX0.ECcBqiyC92pscENQ7aQMkydDSYP5XLrPZ0SWDyNSfN4";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Connectivity Service - monitors network status
        ChangeNotifierProvider(
          create: (_) => ConnectivityService(),
        ),
        // Geo Service - handles location
        Provider(
          create: (_) => GeoService(),
        ),
        // Queue Provider - manages waiting room data
        ChangeNotifierProxyProvider<ConnectivityService, QueueProvider>(
          create: (context) => QueueProvider(
            supabase: Supabase.instance.client,
            geoService: context.read<GeoService>(),
            connectivityService: context.read<ConnectivityService>(),
          ),
          update: (context, connectivityService, queueProvider) =>
              queueProvider ??
              QueueProvider(
                supabase: Supabase.instance.client,
                geoService: context.read<GeoService>(),
                connectivityService: connectivityService,
              ),
        ),
      ],
      child: MaterialApp(
        title: 'Waiting Room',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        home: const RoomListScreen(),
      ),
    );
  }
}
