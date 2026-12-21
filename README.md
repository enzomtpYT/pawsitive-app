# Pawsitive 🐾 (Mobile App)

[![Flutter](https://img.shields.io/badge/Flutter-3.5+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.5+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Material Design 3](https://img.shields.io/badge/Design-Material%20You%20(M3)-4285F4?logo=google&logoColor=white)](https://m3.material.io)
[![Architecture](https://img.shields.io/badge/Architecture-Local--First%20%2B%20SQLite-003B57?logo=sqlite&logoColor=white)](https://sqlite.org)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline%20%26%20Zero%20Telemetry-2E7D32)](https://github.com/enzomtpYT/pawsitive)
[![License](https://img.shields.io/badge/License-Proprietary-red)]()

> A clean, privacy-first, Material Design 3 daily habit and mood tracking application built for Android. Features a local-first SQLite architecture, rich visual statistics, flexible tag taxonomies, custom color palettes, Zero-Knowledge End-to-End Encryption (E2EE), and optional self-hosted cloud synchronization.

> [!WARNING]
> **AI-Generated ("Vibecoded") Software:** This project has been heavily vibecoded with AI assistance. It has **not** undergone a formal security audit and may contain bugs, architectural flaws, or security vulnerabilities. Use at your own risk and review the code before relying on it in production or with sensitive data.

---

## Table of Contents

- [1. Philosophy & Privacy Guarantees](#1-philosophy--privacy-guarantees)
- [2. Architectural Overview](#2-architectural-overview)
- [3. Feature Showcase](#3-feature-showcase)
- [4. Project Structure & Clean Architecture](#4-project-structure--clean-architecture)
- [5. Data Schema & Persistence](#5-data-schema--persistence)
- [6. Synchronization & Backend Protocol](#6-synchronization--backend-protocol)
- [7. Getting Started & Development Guide](#7-getting-started--development-guide)
- [8. Data Portability & Backup Compatibility](#8-data-portability--backup-compatibility)
- [9. Testing & Quality Verification](#9-testing--quality-verification)
- [Appendix: Local Android Emulator](#appendix-local-android-emulator)

---

## 1. Philosophy & Privacy Guarantees

Pawsitive was designed from first principles as a calm, distraction-free, privacy-respecting daily tracker.

### Zero Bloat, Zero Surveillance
Unlike many commercial mood and habit trackers, Pawsitive guarantees:
- ❌ **No Advertising Networks**: Zero ad SDKs or third-party ad mediation.
- ❌ **No Telemetry or Social Trackers**: Zero surveillance, crash beacons, or user tracking.
- ❌ **No Paywalls or Subscriptions**: All features—custom palettes, unlimited tags, advanced statistics, and cloud sync—are 100% accessible.

### Core Assets & Craftsmanship
- ✅ **Vector SVG Emotion Art**: Clean, expressive vector icons (`assets/emojis/mood1.svg` through `mood5.svg`).
- ✅ **Refined Typography**: Legible variable-weight font (`assets/fonts/DMSans-Variable.ttf`).
- ✅ **Customizable Taxonomies**: Minimal, customizable templates (`assets/tags/templates_en.json`).
- ✅ **Format Compatibility**: Lossless import and export compatibility with standard JSON mood-tracker backup structures.

---

## 2. Architectural Overview

```mermaid
graph TD
    subgraph Client ["Pawsitive Flutter Client (./App)"]
        UI["M3 Presentation Layer (DynamicColor, NavigationBar, Grid, Sheets)"]
        Ctrl["State Controllers & Presentation Logic"]
        Repo["Data Repositories (Tags, Entries, Palettes)"]
        LocalDB[("Local SQLite Database (pawsitive.db)")]
        SyncSvc["Sync Client (Push/Pull with LWW Conflict Resolution)"]
        E2EESvc["E2EE Cryptographic Engine (AES-256-GCM)"]
    end

    subgraph Backend ["Self-Hosted Cloud Sync (./Backend)"]
        FastAPI["FastAPI REST Service"]
        Auth["VoidAuth OIDC / Scoped PAT / Bearer JWT"]
        CloudDB[("Cloud Storage")]
    end

    UI --> Ctrl
    Ctrl --> Repo
    Repo --> LocalDB
    Repo --> SyncSvc
    SyncSvc <-->|"Encrypt / Decrypt Payload"| E2EESvc
    SyncSvc -.->|"Optional Scoped Sync"| FastAPI
    FastAPI --> Auth
    FastAPI --> CloudDB
```

1. **100% Offline-First Single Source of Truth**: All operations (logging mood, creating tags, updating notes, building palettes) write directly to the local SQLite database (`pawsitive.db`). No network connectivity is required.
2. **Zero Surveillance**: No analytics SDKs or remote tracking. Your personal data stays on your device unless you configure your self-hosted sync backend.
3. **Zero-Knowledge End-to-End Encryption**: Optional AES-256-GCM encryption with PBKDF2 passphrase key derivation. Plaintext notes never touch the wire or server.
4. **Material You (Material 3)**: Automatic dynamic color theming extracted from system wallpaper on Android 12+ (`dynamic_color`), with fluid dark and light modes.
5. **Last-Write-Wins (LWW) Synchronization**: Deterministic conflict resolution using client-generated UUIDv4 keys and millisecond UTC timestamps (`updated_at`).
6. **Protocol Handshake & Version Footer**: The Settings screen displays app and server versioning (`v1.2.0`) with live compatibility checking against backend `/health` (`min_client_version`, `protocol_version`), warning users when an update is required. Always update the footer in `settings_screen.dart` and `sync_service.dart` whenever bumping `pubspec.yaml`.

---

## 3. Feature Showcase

### 🎨 Calendar Heatmap Grid & Instant Dual-Calendar
- **Year Matrix View**: High-performance interactive dot-matrix heatmap visualizing an entire calendar year at a glance.
- **Monthly View**: Focused calendar view detailing daily mood ratings and scores.
- **Instant Mode Switching**: Cached layout rendering ensures zero-latency switching between views without frozen frames or scroll resets.

### 📝 Comprehensive Daily Journaling
- **5-Point Mood Scale**:
  - `5` – Rad / Great (Teal / Green)
  - `4` – Good / Happy (Light Green)
  - `3` – Meh / Neutral (Amber / Yellow)
  - `2` – Bad / Sad (Orange)
  - `1` – Awful / Terrible (Deep Red / Purple)
- **Granular Emotions & Activities**: Select chips for specific feelings (e.g. *Calm, Grateful, Anxious*) and activities (*Sport, Work, Reading, Cooking*).
- **Habit Tracking**: Quantitative and boolean habit counters.
- **Journal Notes**: Freeform diary text with full multi-line entry support.

### 🏷️ Dynamic Categories & Tag Management
- **Multi-Category Customization**: Add, edit, or delete categories beyond simple emotions and activities.
- **Template Importer**: Browse and selectively import pre-made categories from the included taxonomy (`templates_en.json`).
- **Cascading Tag Renamer**: Rename any tag in-app; historical entries containing the previous tag name are updated automatically in SQLite.

### 📊 Advanced Visual Analytics & Trends
- **Streaks & Consistency Card**: Real-time calculation of current daily streak, all-time record streak, and yearly completion percentages.
- **Weekday Breakdown**: Vertical bar chart highlighting average ratings across Monday through Sunday.
- **Mood Trajectory Spline**: Smooth Bezier trend curves graphing mood progression across 30-day, 90-day, 1-year, and all-time windows.
- **Mood Impact Correlation**: Identifies which activities and emotions correlate with your highest vs. lowest mood states.

### 🌈 Color Palettes & In-App Custom Palette Builder
- **10 Built-In Designer Palettes**:
  - *Classic*, *Pastel*, *Neon*, *Earth*
  - *Sunset Vibes*, *Forest Mist*, *Lavender Dream*, *Ocean Breeze*, *Warm Autumn*, *Slate Minimal*
- **Custom Palette Builder**: Interactively design your own palettes using an in-app hex/color-grid picker with real-time preview gradients, saved directly to persistent storage.

### 🔐 Zero-Knowledge End-to-End Encryption (E2EE)
- **Client-Side AES-256-GCM**: Encryption keys never leave the phone in plaintext.
- **Passphrase-Protected DEK**: The Data Encryption Key is protected with PBKDF2 key derivation and stored as an encrypted slot on the backend.
- **Multi-Device Sync**: Enrolls desktop/phone devices and decrypts payloads seamlessly without double-encryption.

---

## 4. Project Structure & Clean Architecture

The codebase strictly adheres to Clean Architecture principles, ensuring clear separation of concerns across Domain, Data, and Presentation tiers:

```
App/
├── android/                         # Native Android configuration (SDK 36, Gradle 9.3)
├── assets/
│   ├── emojis/                      # Vector SVG mood icons (mood1..mood5)
│   ├── fonts/                       # DMSans-Variable.ttf
│   └── tags/                        # templates_en.json (Starter emotional & activity taxonomy)
├── emulator/                        # Local Android emulator scripts (Setup/Launch/Run/Stop)
├── lib/
│   ├── core/                        # Infrastructure, shared primitives & database
│   │   ├── database/
│   │   │   └── local_database.dart  # SQLite database instance, schemas, migrations
│   │   ├── network/
│   │   │   └── sync_service.dart    # REST synchronization client (push/pull)
│   │   ├── notifications/
│   │   │   └── reminder_service.dart # Notification scheduling & deep-link dispatch
│   │   ├── security/
│   │   │   ├── app_lock_barrier.dart # Biometric overlay barrier
│   │   │   ├── biometric_service.dart# LocalAuthentication wrapper
│   │   │   └── e2ee_service.dart     # AES-256-GCM & PBKDF2 encryption engine
│   │   └── theme/
│   │       └── app_theme.dart       # Material 3 typography & DynamicColor theming
│   ├── features/
│   │   ├── diary/                   # Chronological reverse feed of logged days
│   │   ├── entry/                   # Core tracking & logging domain
│   │   │   ├── data/
│   │   │   │   ├── datasources/     # Backup, Custom Palettes, Template Loader
│   │   │   │   └── repositories/    # Tag & entry repository implementations
│   │   │   ├── domain/
│   │   │   │   └── models/          # DayEntry, MoodScore, MoodPalette, CategoryItem
│   │   │   └── presentation/
│   │   │       ├── screens/         # DayDetailScreen, CategoriesManagementScreen
│   │   │       └── widgets/         # YearGrid, MonthCalendar, PhotoMemoriesCard
│   │   ├── reminders/               # Daily customizable reminders & edit modal
│   │   ├── settings/                # Settings, sync configuration, E2EE, Palette Builder
│   │   └── stats/                   # Analytical charts (streaks, trends, weekdays)
│   └── main.dart                    # Application entry point & root state management
├── pubspec.yaml                     # Dependencies & asset declarations
└── agents.md                        # Strict agent governance & coding standards
```

---

## 5. Data Schema & Persistence

Local storage is managed by SQLite via `sqflite` inside the internal database file `pawsitive.db`.

### Table: `day_entries`
Stores day entries with offline dirty flags for sync:

| Column | Type | Constraints / Description |
| :--- | :--- | :--- |
| `id` | `TEXT` | Primary Key (`UUIDv4`) |
| `user_id` | `TEXT` | Optional user ID (from cloud sync authentication) |
| `date` | `TEXT` | `NOT NULL UNIQUE` (Format: `YYYY-MM-DD`) |
| `score` | `INTEGER` | Primary mood rating (`1` to `5`) |
| `scores` | `TEXT` | JSON list of multiple mood ratings logged within the day |
| `palette_id` | `TEXT` | Active palette ID when logged |
| `notes` | `TEXT` | Optional diary/journal notes (encrypted if E2EE enabled) |
| `tags` | `TEXT` | JSON array of activity tags (e.g. `["Sport", "Coding"]`) |
| `emotions` | `TEXT` | JSON array of emotion tags (e.g. `["Calm", "Motivated"]`) |
| `habits` | `TEXT` | JSON map of habits |
| `created_at` | `INTEGER` | Epoch timestamp in milliseconds (UTC) |
| `updated_at` | `INTEGER` | Epoch timestamp in milliseconds (UTC) for LWW sync |
| `is_synced` | `INTEGER` | Dirty bit (`0` = pending sync, `1` = synced) |
| `is_deleted` | `INTEGER` | Soft delete flag (`0` = active, `1` = deleted) |

### Table: `categories` & `custom_tags`
Enables dynamic user-defined taxonomy with categorization:
- `categories`: Stores category identifiers, display names, and sorting indices.
- `custom_tags`: Relates individual tag names to their parent `category_id`.

---

## 6. Synchronization & Backend Protocol

Cloud synchronization is 100% optional. The client connects to the FastAPI backend located in `../Backend/`.

### Protocol Endpoints
- **Push**: `POST /api/v1/sync/push` (and `/api/v1/sync/entries/push`)
  - Client sends all entries where `is_synced == 0`.
  - Backend applies Last-Write-Wins (LWW) comparison using `updated_at`.
  - On 200 OK, client marks entries as `is_synced = 1`.
- **Pull**: `GET /api/v1/sync/pull?since={timestamp}`
  - Fetches any records updated after the client's last sync checkpoint.
  - Client upserts records locally if `incoming.updated_at >= local.updated_at`.
- **E2EE Slots**: `GET /api/v1/e2ee/slots` and `PUT /api/v1/e2ee/slots`
  - Registers device and passphrase keys without server-side decryption.
- **Auth**: VoidAuth OIDC (`GET /api/v1/auth/oauth/voidauth/authorize`), PAT (`paw_pat_...`), and token revocation (`POST /oauth2/revoke`).

---

## 7. Getting Started & Development Guide

### Prerequisites
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (`^3.5.0` or higher)
- [Android Studio](https://developer.android.com/studio) or Android Command Line Tools with Android SDK API 36 (compileSdk 36)
- [Java Development Kit (JDK)](https://www.oracle.com/java/technologies/downloads/) (Version 17/21)

### Quick Setup

```sh
# 1. Navigate to the App directory
cd App

# 2. Install Flutter dependencies
flutter pub get

# 3. Verify toolchain and connected devices
flutter doctor
flutter devices
```

### Building & Running

```sh
# Run on a connected Android phone or running emulator in debug mode
flutter run

# Build release APK
flutter build apk --release

# Output path: build/app/outputs/flutter-apk/app-release.apk
```

### Appendix: Local Android Emulator

Ready-made PowerShell scripts in [`emulator/`](emulator/) provision, boot, and run
the app on a local Android virtual device:

```powershell
# One-time provisioning: installs emulator + system image, creates AVD "Pawsitive"
powershell -ExecutionPolicy Bypass -File .\emulator\Setup-Emulator.ps1

# Boot it (waits until sys.boot_completed=1)
powershell -ExecutionPolicy Bypass -File .\emulator\Launch-Emulator.ps1

# Run the app on the emulator (boots automatically if needed)
powershell -ExecutionPolicy Bypass -File .\emulator\Run-App.ps1

# Shut it down cleanly when done
powershell -ExecutionPolicy Bypass -File .\emulator\Stop-Emulator.ps1
```

### Connecting to Local Backend
1. Start the FastAPI backend:
   ```sh
   cd ../Backend
   uv run fastapi dev main.py
   ```
2. In Pawsitive **Settings > Cloud Synchronization**:
   - For **Android Emulator**: Use `http://10.0.2.2:8000`
   - For **Physical Device over Wi-Fi**: Use `http://<YOUR_LOCAL_IP>:8000`

---

## 8. Data Portability & Backup Compatibility

Pawsitive champions complete data sovereignty.

### Exporting Backups
In **Settings > Backup & Restore > Export Backup**:
- Generates a formatted JSON backup file: `PAWSITIVE-BACKUP-YYYY-MM-DD_HH-mm-ss.json`.
- Automatically saves to your device's native `Download/` folder.
- Copies the raw JSON directly to clipboard with in-app preview for instant sharing.

### Importing Backups
- Uses the Android Storage Access Framework (SAF) system file picker (`file_picker`).
- Fully compatible with standard external JSON backup formats.
- Automatically creates missing categories and tags, seamlessly populating your full historical timeline.

---

## 9. Testing & Quality Verification

Run standard Dart and Flutter quality checks before committing:

```sh
# Run static analysis
flutter analyze

# Run unit and widget test suite (28 passing tests)
flutter test -j 1
```
