# Supabase Setup Instructions

This document provides step-by-step instructions for setting up the Supabase backend for the Waiting Room application.

## Step 1: Create Supabase Project

1. Go to [https://supabase.com](https://supabase.com)
2. Sign in or create an account
3. Create a new project
4. Note your project URL and anon key (you'll need these later)

## Step 2: Create Database Tables

### 2.1 Create `waiting_rooms` Table

Go to the SQL Editor in your Supabase dashboard and run the following SQL:

```sql
-- Create waiting_rooms table
CREATE TABLE waiting_rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  latitude DOUBLE PRECISION NOT NULL,
  longitude DOUBLE PRECISION NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable Row Level Security
ALTER TABLE waiting_rooms ENABLE ROW LEVEL SECURITY;

-- Create policy to allow all operations (for development)
CREATE POLICY "Allow all operations on waiting_rooms" ON waiting_rooms
  FOR ALL USING (true);
```

### 2.2 Create `clients` Table

```sql
-- Create clients table
CREATE TABLE clients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  waiting_room_id UUID NOT NULL REFERENCES waiting_rooms(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable Row Level Security
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;

-- Create policy to allow all operations (for development)
CREATE POLICY "Allow all operations on clients" ON clients
  FOR ALL USING (true);

-- Create index for better query performance
CREATE INDEX idx_clients_waiting_room_id ON clients(waiting_room_id);
CREATE INDEX idx_clients_created_at ON clients(created_at);
```

## Step 3: Seed Sample Data

Insert some sample waiting rooms with realistic coordinates:

```sql
-- Insert sample waiting rooms
INSERT INTO waiting_rooms (name, latitude, longitude) VALUES
  ('Downtown Clinic', 40.7128, -74.0060),      -- New York
  ('Uptown Office', 40.7589, -73.9851),        -- New York (Upper West Side)
  ('Midtown Center', 40.7549, -73.9840),       -- New York (Midtown)
  ('Brooklyn Branch', 40.6782, -73.9442),      -- Brooklyn
  ('Queens Location', 40.7282, -73.7949);      -- Queens

-- Verify the data
SELECT * FROM waiting_rooms;
```

## Step 4: Enable Realtime

1. Go to the Database section in your Supabase dashboard
2. Click on "Replication" in the sidebar
3. Enable replication for the `clients` table
4. This allows real-time updates when clients are added or removed

## Step 5: Configure Flutter App

1. Open `lib/main.dart` in your Flutter project
2. Replace the placeholder values with your actual Supabase credentials:

```dart
const supabaseUrl = 'YOUR_SUPABASE_URL';        // e.g., 'https://xxxxx.supabase.co'
const supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY'; // Your anon/public key
```

You can find these values in your Supabase project settings under "API".

## Step 6: Configure Permissions (Android)

Add the following permissions to `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Internet permission for Supabase -->
    <uses-permission android:name="android.permission.INTERNET"/>
    
    <!-- Location permissions for geolocation -->
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    
    <!-- Network state for connectivity monitoring -->
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    
    <application
        ...
    </application>
</manifest>
```

## Step 7: Configure Permissions (iOS)

Add the following to `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>This app needs access to your location to assign you to the nearest waiting room.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>This app needs access to your location to assign you to the nearest waiting room.</string>
```

## Testing the Setup

1. Run the app: `flutter run`
2. You should see the list of waiting rooms
3. Tap on a room to view its queue
4. Add a client to test the functionality
5. Open the app on another device/emulator to see real-time updates

## Troubleshooting

### Connection Issues
- Verify your Supabase URL and anon key are correct
- Check that your device/emulator has internet access
- Ensure Row Level Security policies are set correctly

### Location Issues
- Make sure location permissions are granted
- Test on a physical device for better location accuracy
- Check that location services are enabled on the device

### Realtime Not Working
- Verify that replication is enabled for the `clients` table
- Check the browser console for any WebSocket errors
- Ensure your Supabase project is not paused

## Additional Resources

- [Supabase Documentation](https://supabase.com/docs)
- [Flutter Supabase Package](https://pub.dev/packages/supabase_flutter)
- [Geolocator Package](https://pub.dev/packages/geolocator)
- [Provider Package](https://pub.dev/packages/provider)

