# SyncMe 📍

SyncMe is a real-time location-sharing and group coordination app built with Flutter. It is designed for friends, families, and teams (like trekkers, travelers, or event organizers) to stay connected during trips or events. SyncMe allows users to create groups, initiate active "rooms" (events), and share their live location with room members. 

The project is currently completed up to **Phase 2** (Auth, Groups, Rooms, and Lobbies) and is ready for **Phase 3** (Live Location).

---

## 🚀 Features

### Implemented
- **Google OAuth:** Seamless sign-in using Google accounts (implicit OAuth flow).
- **Profile Management:** Set up your profile with a display name, bio, and avatar.
- **Groups System:**
  - Create groups with descriptions and avatars.
  - Join groups via 6-character alphanumeric invite codes or QR codes.
  - Manage members (Group Owners can remove members).
- **Rooms (Events) System:**
  - Create active rooms within a group (e.g., "Rajmachi Trek Nov 2024").
  - Room lobbies with real-time member join updates.
  - Room status management (`pending` → `active` → `ended`).
- **Realtime Sync:** Uses Supabase Postgres Changes to reflect member join/leave in lobbies instantly.
- **Live Location Sharing:** Real-time GPS location broadcasting to room members via Supabase Realtime (Broadcast channels).
- **Interactive Maps:** Google Maps integration to view member pins and paths.
- **Background Tracking:** Android Foreground Services to keep location sharing active while the app is minimized.
- **SOS Alerts:** Instantly trigger high-priority SOS notifications to all room members via Firebase Cloud Messaging (FCM).
- **Shared Pins & In-Room Chat:** Drop custom pins (e.g., danger, meetup) and chat within the room.

---

## 🛠️ Technology Stack

SyncMe uses a client-heavy architecture, leveraging powerful Backend-as-a-Service tools to minimize server maintenance.

- **Frontend:** Flutter (Dart)
- **State Management:** BLoC / Cubit (`flutter_bloc`), Freezed (for immutable models)
- **Navigation:** GoRouter
- **Backend / Database:** Supabase (PostgreSQL, Auth, Realtime, Storage, Edge Functions)
- **Push Notifications:** Firebase Cloud Messaging (FCM)
- **Maps:** Google Maps SDK (`google_maps_flutter`)
- **Local Storage:** Hive (for offline caching)
- **Location Services:** Geolocator

---

## 📁 Project Structure

The Flutter source code is located in the `syncmeup/` directory.

```text
syncmeup/lib/
├── app.dart                          # Root widget, GoRouter setup, MultiBlocProvider
├── main.dart                         # Initialization: Firebase, Supabase, Hive
├── core/                             # Constants, Theme, Router, and Services
│   ├── constants/                    # Colors, sizes, Supabase table names
│   ├── theme/                        # Material 3 ThemeData
│   ├── router/                       # GoRouter configuration & Auth guards
│   └── services/                     # Supabase, FCM, Location, and Hive services
├── features/                         # Feature-driven modules (BLoC architecture)
│   ├── auth/                         # Authentication & Google Sign-In
│   ├── onboarding/                   # Splash and Onboarding screens
│   ├── home/                         # Home Dashboard (Groups list)
│   ├── profile/                      # User Profile Setup and Management
│   ├── group/                        # Group Creation, Dashboard, Members, Invites
│   ├── room/                         # Room Creation, Lobby, Maps (WIP)
│   └── chat/                         # Room Chat (WIP)
```

---

## ⚙️ Getting Started

### Prerequisites

1. **Flutter SDK** (Version 3.x)
2. **Android Studio** (for Android emulation and build tools)
3. A **Supabase** project configured with the schema outlined in the Technical Requirements Document (TRD).
4. A **Firebase** project for FCM.
5. **Google Maps API Key** configured for Android/iOS.

### Installation

1. Navigate to the Flutter app directory:
   ```bash
   cd syncmeup
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Generate Freezed models (if making changes to models):
   ```bash
   flutter pub run build_runner build --delete-conflicting-outputs
   ```

4. Run the app:
   ```bash
   flutter run
   ```

### Configuration Files Required
You will need to ensure the following configuration files are present and valid:
- `android/app/google-services.json` (Firebase configuration)
- Ensure your Supabase URL and Anon Key are correctly initialized in `main.dart` or via environment variables.

---

## 🔒 Security & Database (Supabase)

- **Row Level Security (RLS):** Enabled on all tables (`users`, `groups`, `group_members`, `rooms`, `room_members`).
- **Infinite Recursion Prevention:** Uses PostgreSQL `SECURITY DEFINER` functions to check membership without recursive policy loops.
- **RPCs:** Invite codes and room status transitions are strictly handled server-side via PostgreSQL RPC functions (e.g., `generate_group_invite`, `transition_room_status`).

---

## 📝 Documentation
- Project constraints and technical specifications are extensively documented in `SyncUp_TRD_v1.0.docx` / `TRD_text.txt`.
- Design constraints and UI specifications can be found in `SyncUp_UI_DesignSystem_v1.0.pdf`.
- Session summaries and architecture decisions are logged in `SYNCUP_SESSION_SUMMARY.md`.
