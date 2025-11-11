# Waiting Room - Distributed Queue Management System

A Flutter application for managing distributed waiting rooms with real-time updates, offline support, and location-based room assignment.

## 📋 Features

### Part 1: Distributed Data Model & Nearest Room Logic
- ✅ **Multi-Room Support**: Multiple waiting rooms with geographic coordinates
- ✅ **Auto-Assignment**: Clients are automatically assigned to the nearest room based on their location
- ✅ **Distance Calculation**: Haversine formula implementation for accurate geographic distance
- ✅ **Geolocation**: Real-time location tracking using device GPS

### Part 2: Connectivity Awareness
- ✅ **Network Monitoring**: Real-time connectivity status tracking
- ✅ **Offline Mode**: Full offline support with local data storage
- ✅ **Auto-Sync**: Automatic synchronization when connection is restored
- ✅ **Visual Feedback**: Offline banner to inform users of connection status

### Part 3: Scalable UI & Realtime Channels
- ✅ **Room Selection Screen**: Browse and select from available waiting rooms
- ✅ **Waiting Room Screen**: View and manage clients in a specific room
- ✅ **Real-time Updates**: Live updates using Supabase Realtime
- ✅ **Pagination**: Efficient list rendering with lazy loading
- ✅ **Optimized Subscriptions**: Room-specific realtime channels to reduce overhead

## 🏗️ Architecture

### Tech Stack
- **Frontend**: Flutter/Dart
- **Backend**: Supabase (PostgreSQL + Realtime)
- **State Management**: Provider
- **Location Services**: Geolocator
- **Connectivity**: connectivity_plus

### Project Structure
```
lib/
├── main.dart                    # App entry point with providers setup
├── connectivity_service.dart    # Network connectivity monitoring
├── geo_service.dart            # Geolocation handling
├── location_utils.dart         # Distance calculation utilities
├── queue_provider.dart         # Queue management and data sync
├── room_list_screen.dart       # Room selection UI
└── waiting_room_screen.dart    # Individual room queue UI

test/
├── location_utils_test.dart         # Unit tests for distance calculation
└── connectivity_widget_test.dart    # Widget tests for connectivity banner
```

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (3.9.2 or higher)
- Dart SDK
- A Supabase account and project

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd waiting_room
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Supabase**
   - Follow the instructions in [SUPABASE_SETUP.md](SUPABASE_SETUP.md)
   - Update `lib/main.dart` with your Supabase credentials:
     ```dart
     const supabaseUrl = 'YOUR_SUPABASE_URL';
     const supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
     ```

4. **Run the app**
   ```bash
   flutter run
   ```

### Running Tests

```bash
# Run all tests
flutter test

# Run specific test file
flutter test test/location_utils_test.dart
flutter test test/connectivity_widget_test.dart
```

## 📱 Usage

1. **Launch the app** - You'll see a list of available waiting rooms
2. **Select a room** - Tap on any room to view its queue
3. **Add a client** - Click the "Add Client" button and enter a name
4. **Real-time updates** - Watch as clients are added/removed in real-time
5. **Offline mode** - The app works offline and syncs when reconnected

## 🧪 Testing

The project includes comprehensive tests:

### Unit Tests
- **Location Utils**: Tests for Haversine distance calculation
  - Distance between same coordinates
  - Distance between Paris and London
  - Distance between New York and Los Angeles
  - Handling of negative coordinates (Southern/Western hemispheres)

### Widget Tests
- **Connectivity Banner**: Tests for offline mode UI
  - Banner visibility when offline
  - Banner hidden when online
  - Banner toggle on connectivity changes

## 📊 Database Schema

### `waiting_rooms` Table
| Column    | Type              | Description                    |
|-----------|-------------------|--------------------------------|
| id        | UUID (PK)         | Unique room identifier         |
| name      | TEXT              | Room name                      |
| latitude  | DOUBLE PRECISION  | Geographic latitude            |
| longitude | DOUBLE PRECISION  | Geographic longitude           |
| created_at| TIMESTAMP         | Creation timestamp             |

### `clients` Table
| Column           | Type              | Description                    |
|------------------|-------------------|--------------------------------|
| id               | UUID (PK)         | Unique client identifier       |
| name             | TEXT              | Client name                    |
| lat              | DOUBLE PRECISION  | Client latitude                |
| lng              | DOUBLE PRECISION  | Client longitude               |
| waiting_room_id  | UUID (FK)         | Reference to waiting_rooms     |
| created_at       | TIMESTAMP         | Creation timestamp             |

## 🔧 Configuration

### Android Permissions
The following permissions are configured in `android/app/src/main/AndroidManifest.xml`:
- `INTERNET` - For Supabase connectivity
- `ACCESS_FINE_LOCATION` - For precise location
- `ACCESS_COARSE_LOCATION` - For approximate location
- `ACCESS_NETWORK_STATE` - For connectivity monitoring

### iOS Permissions
Location permissions are configured in `ios/Runner/Info.plist`:
- `NSLocationWhenInUseUsageDescription`
- `NSLocationAlwaysAndWhenInUseUsageDescription`

## 📚 Key Concepts

### TDD Approach
This project follows Test-Driven Development:
1. Write failing tests first (Red)
2. Implement minimal code to pass (Green)
3. Refactor while keeping tests green

### Offline-First Architecture
- Local data storage for offline operations
- Automatic sync when connectivity is restored
- Visual feedback for connection status

### Scalable UI
- ListView.builder for efficient rendering
- Pagination support for large datasets
- Room-specific realtime subscriptions

## 🤝 Contributing

This project was built as part of Workshop 6 - Distributed Waiting Rooms.

## 📄 License

This project is part of an educational workshop.

## 🔗 Resources

- [Flutter Documentation](https://docs.flutter.dev/)
- [Supabase Documentation](https://supabase.com/docs)
- [Provider Package](https://pub.dev/packages/provider)
- [Geolocator Package](https://pub.dev/packages/geolocator)
- [Connectivity Plus Package](https://pub.dev/packages/connectivity_plus)
