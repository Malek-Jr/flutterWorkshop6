// test/connectivity_widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waiting_room/connectivity_service.dart';
import 'package:waiting_room/waiting_room_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

@GenerateMocks([ConnectivityService])
import 'connectivity_widget_test.mocks.dart';

void main() {
  late MockConnectivityService mockConnectivityService;

  setUp(() {
    mockConnectivityService = MockConnectivityService();
  });

  testWidgets('Offline Banner appears when offline and disappears when online',
      (WidgetTester tester) async {
    // Setup mock connectivity service
    when(mockConnectivityService.isOnline).thenReturn(true);

    // Build our widget tree with the mock service
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<ConnectivityService>.value(
          value: mockConnectivityService,
          child: const Scaffold(
            body: OfflineBanner(),
          ),
        ),
      ),
    );

    // Initially online, banner should not be visible
    expect(find.text('Vous êtes hors ligne'), findsNothing);

    // Change to offline
    when(mockConnectivityService.isOnline).thenReturn(false);
    mockConnectivityService.notifyListeners();
    await tester.pump();

    // Banner should now be visible
    expect(find.text('Vous êtes hors ligne'), findsOneWidget);

    // Change back to online
    when(mockConnectivityService.isOnline).thenReturn(true);
    mockConnectivityService.notifyListeners();
    await tester.pump();

    // Banner should disappear
    expect(find.text('Vous êtes hors ligne'), findsNothing);
  });
}

