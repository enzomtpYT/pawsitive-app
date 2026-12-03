# Pawsitive (`App`) – Strict AI Agent Guidelines & Architecture Rules

> **CRITICAL DIRECTIVE FOR ALL AI AGENTS (Gemini, Claude, Copilot, Cursor, etc.)**:
> This document defines the mandatory architectural invariants, security rules, privacy constraints, and coding standards for the `App/` directory. **You must strictly obey every instruction in this file without exception.**

---

## 1. Project Identity & Branding Rules

- **App Name**: The official application name is **Pawsitive**.
- **Neutral Interoperability**: Never refer to commercial legacy apps in user-facing UI or customer-facing strings.
  - When referencing import/export compatibility, use terms such as *"Legacy Backup"*, *"Other App Backup"*, or *"Standard JSON Format"*.
  - Maintain 100% backward compatibility with backup files matching standard JSON format, but keep the codebase cleanly decoupled from proprietary brands.

---

## 2. Absolute Privacy & Zero-Bloat Mandate

Under NO circumstances may an AI agent introduce or suggest any of the following:

1. **NO Ad Networks**: Strictly forbid Google AdMob (`com.google.android.gms.ads`), Unity Ads, AppLovin, PrivacySandbox ads, or any advertising SDKs.
2. **NO Telemetry / Analytics Trackers**: Strictly forbid Facebook SDK (`com.facebook.sdk`, `FacebookAppEvents`), Firebase Analytics, Adjust, AppsFlyer, Mixpanel, or third-party phone-home telemetry.
3. **NO Commercial Paywalls / In-App Billing**: Strictly forbid RevenueCat (`purchases_flutter`), Google Play Billing, or subscription lockers. All features of Pawsitive are 100% free and unlocked.
4. **100% Offline Capability**: The application must remain fully functional with zero internet connection. Network access is strictly restricted to user-configured self-hosted synchronization (`SyncService`).

---

## 3. Local-First, Synchronization & E2EE Architecture

Pawsitive employs a **Hybrid Local-First Architecture** with SQLite as the authoritative local source of truth.

### Persistence Rules (`LocalDatabase`)
- **Primary Keys**: Every database entity (`day_entries`, `categories`, `custom_tags`) must utilize a client-generated **UUIDv4** string (`uuid.v4()`). Never rely on auto-incrementing integer IDs for syncable models.
- **Timestamps**:
  - Store timestamps as **integer milliseconds in UTC**: `DateTime.now().toUtc().millisecondsSinceEpoch`.
  - Every syncable entity must possess `created_at` and `updated_at`.
- **Dirty Bit Tracking**:
  - Any local insertion or mutation must set `is_synced = 0` and update `updated_at`.
  - When cloud sync confirms backend persistence, update `is_synced = 1`.
- **Soft Deletion**: Records must not be abruptly purged if sync is active; set `is_deleted = 1` and update `updated_at` so deletion propagates to other devices during sync.
- **Last-Write-Wins (LWW)**:
  - During pull sync, compare incoming `updated_at` against local `updated_at`.
  - Only overwrite local records when `incoming.updated_at >= local.updated_at`.

### End-to-End Encryption (E2EE) Invariants
- **Client-Side AES-256-GCM**: Encryption and decryption are handled client-side via `e2ee_service.dart`.
- **No Double-Encryption Shield**: Before encrypting, verify that data does not already match ciphertext format (`{"ciphertext":...}`). Never wrap ciphertext inside another layer of encryption.
- **Self-Healing Taxonomy**:
  - Category display names and reminder alarm titles must be sanitized to strip corrupted JSON envelope strings before rendering or scheduling alarms.

### Wear OS Companion Data Layer Invariant
- `App/` (`applicationId = "com.enzomtp.pawsitive"`) and `WatchApp/` (`applicationId = "com.enzomtp.pawsitive"`, Kotlin `namespace = "party.enzomtp.pawsitive.watch"`) MUST share the **exact same `applicationId` and signing keystore** so Play Services Wear OS Data Layer delivers Bluetooth server-URL sync, Auto-Pair, wrist Quick Mood E2EE check-ins, and offline telemetry relay between phone and watch.

### Versioning & Compatibility Handshake Invariants
- **Settings Version Footer**:
  - The bottom of the Settings screen must display the client version and live server compatibility status.
  - Queries backend `/health` on connectivity to check `min_client_version` and `protocol_version`.
  - Warns the user when server mandates an update, preventing protocol drift and data desync.
  - **Version Sync Invariant**: Whenever bumping the app version in `pubspec.yaml`, you MUST update the displayed version string in `settings_screen.dart` (`_buildVersionFooter`, e.g. `Pawsitive App vX.Y.Z (Build N)`) and the internal `clientVersion` constant in `sync_service.dart` (`checkServerCompatibility`).

---

## 4. Design System & Material 3 (Material You)

- **Design Language**: Strict **Material Design 3 (M3)**.
- **Dynamic Theming**:
  - Always support Android 12+ wallpaper color extraction via `dynamic_color`.
  - Derive UI colors from `Theme.of(context).colorScheme` (e.g., `colorScheme.surface`, `colorScheme.primaryContainer`, `colorScheme.onSurfaceVariant`).
  - Do NOT hardcode arbitrary hex colors for standard UI components.
- **Color Palettes**:
  - Mood score colors (1 to 5) are managed through `MoodPalette` presets and custom user palettes (`CustomPaletteService`).
  - Ensure contrast ratios satisfy WCAG AA accessibility standards.
- **Typography**: Primary typeface is configured as `DMSans` (`assets/fonts/DMSans-Variable.ttf`). Never swap default font families without explicit specification.
- **Iconography & Artwork**:
  - Mood SVGs reside exclusively in `assets/emojis/` (`mood1.svg` through `mood5.svg`).
  - Do NOT re-introduce alternative V2 emoji sets or obsolete icon files.
- **Edge-to-Edge & Gesture Navigation**:
  - All scrollable lists and bottom sheets must respect `SafeArea`, keyboard insets, and system navigation bar padding (e.g., `MediaQuery.paddingOf(context).bottom`). Never let FloatingActionButtons or NavigationBars obscure content.

---

## 5. Clean Architecture & Directory Structure

Code in `lib/` is organized strictly by feature with Clean Architecture layers:

```
lib/
├── core/                           # Cross-cutting infrastructure
│   ├── constants/                  # App constants & limits
│   ├── database/                   # SQLite database (LocalDatabase)
│   ├── network/                    # SyncService & HTTP client
│   ├── security/                   # Biometrics, AppLockBarrier, E2EEService
│   └── theme/                      # AppTheme, Typography, M3 styling
└── features/
    ├── auth/                       # VoidAuth & PAT (paw_pat_...) authentication
    ├── diary/                      # Chronological diary timeline
    ├── entry/                      # Mood, Calendar, Matrix & Tag domain
    │   ├── data/
    │   │   ├── datasources/        # BackupService, CustomPaletteService, TemplateLoader
    │   │   └── repositories/       # TagRepository, EntryRepository
    │   ├── domain/
    │   │   └── models/             # DayEntry, MoodScore, MoodPalette, CategoryItem
    │   └── presentation/
    │       ├── controllers/        # State controllers & notifiers
    │       ├── screens/            # DayDetailScreen, CategoriesManagementScreen
    │       └── widgets/            # YearGridWidget, MonthCalendarWidget, MoodLoggerSheet
    ├── reminders/                  # Daily customizable reminders & edit modal
    ├── settings/                   # App settings, sync config, E2EE, Palette Builder
    └── stats/                      # Streaks, MoodTrendChart, WeekdayAnalysisChart
```

### Architectural Boundaries
1. **Domain Layer**: Must be pure Dart. Zero dependencies on UI, Flutter widgets, or SQLite implementation details.
2. **Data Layer**: Responsible for mapping models to SQLite rows, JSON serialization/deserialization, and file I/O.
3. **Presentation Layer**: Widgets and Screens. Keep UI declarative; extract complex calculations and DB operations to services or repositories.

---

## 6. Performance & Rendering Invariants

- **Instant Calendar Navigation**:
  - The calendar view toggling between Month View and Infinite Year Matrix must execute instantaneously with 0ms UI freeze.
  - Retain view state using `IndexedStack` or cached scroll controllers. Never trigger unnecessary full database queries on simple view switches.
- **60 / 120 FPS Rendering**:
  - Custom painters and matrix grids must minimize allocations inside `paint()` loops.
  - Cache reusable `Paint` objects and avoid rebuilding entire widget trees on minute state changes.
- **Tag Cascades**:
  - Renaming tags or categories must be executed inside a single SQLite transaction (`db.transaction`) updating both the taxonomy table and historical JSON arrays in `day_entries`.

---

## 7. Data Portability & Backup Compatibility

- **Universal JSON Schema**:
  - `exportToJson()` must produce clean, indented JSON matching the standard format:
    ```json
    [
      {
        "date": "YYYY-M-D",
        "type": "MOOD",
        "scores": [5],
        "notes": "Journal entry...",
        "tags": [
          { "type": "Activities", "entries": ["Coding", "Workout"] },
          { "type": "Emotions", "entries": ["Happy", "Focused"] }
        ],
        "habits": {}
      }
    ]
    ```
- **Robust Auto-Detection**:
  - During import, the parser must gracefully normalize date formats (`YYYY-M-D` to `YYYY-MM-DD`).
  - Auto-detect and register any unknown category types found in imported tags into the `categories` and `custom_tags` SQLite tables.

---

## 8. Git Submodule & Repository Etiquette

- `App/` is an independent Git submodule wired to `https://github.com/enzomtpYT/pawsitive-app`.
- **Commit Rules**:
  - Always commit inside `App/` first with Conventional Commit formatting (`feat:`, `fix:`, `refactor:`, `docs:`, `perf:`).
  - Update the submodule pointer in the root monorepo afterwards.
- **No Artifact Pollution**:
  - Never commit `build/`, `.dart_tool/`, `.idea/`, `*.iml`, local SQLite `.db` test files, or OS thumbnails.

---

## 9. Verification & Pre-Submission Checklist

Before finalizing any code change in `App/`, the AI Agent MUST verify:

1. [ ] `flutter analyze` runs with **0 errors, 0 warnings, 0 lints**.
2. [ ] `flutter test -j 1` passes all 28 tests cleanly.
3. [ ] All models maintain strict null safety.
4. [ ] All new DB schema changes include explicit migration paths in `local_database.dart` (`onUpgrade`).
5. [ ] No commercial tracker or proprietary branding has been introduced.
6. [ ] Build integrity confirmed via `flutter build apk --debug`.

---

## 10. Local Android Emulator (`emulator/`)

Scripts in `emulator/` provision, boot, and run the app on a local AVD
(`config.ps1`, `Setup-Emulator.ps1`, `Launch-Emulator.ps1`, `Run-App.ps1`, `Stop-Emulator.ps1`).
Usage: `powershell -ExecutionPolicy Bypass -File .\emulator\Run-App.ps1` (from `App/`).
Full guide: [`emulator/README.md`](emulator/README.md).

1. **Machine-Agnostic Mandate**: resolve every local path from environment variables
   (`ANDROID_HOME` / `ANDROID_SDK_ROOT`, `LOCALAPPDATA`, `USERPROFILE`).
   Never hardcode usernames, home directories, device serials, IPs, or URLs in scripts or docs.
2. **Scripts Must Not Edit Source**: they may only invoke SDK/`flutter` commands
   (`sdkmanager`, `avdmanager`, `emulator`, `adb`, `flutter`). Never modify files under `lib/`, `android/`, `assets/`, or `test/`.
3. **Never Commit Machine-Local Artifacts**: SDK packages, system images
   (`%LOCALAPPDATA%\Android\Sdk\`) and AVDs (`%USERPROFILE%\.android\avd\`) stay off git.
   Only `*.ps1` + `README.md` under `emulator/` are tracked.
4. **Keep Docs in Sync**: any script behavior change must update `emulator/README.md`
   and the quick-start snippets in `App/README.md`.
5. **ASCII-Only Scripts**: keep `emulator/*.ps1` pure ASCII (no em-dashes, no smart quotes).
   Windows PowerShell 5.1 reads BOM-less files as ANSI, turning UTF-8 punctuation
   into stray quote characters that break parsing. Verify with the 5.1 parser
   (`powershell`, not just `pwsh`) after editing.

---

## 11. iOS Parity & GitHub Actions Release Pipeline

- **Bundle Identity & Minimum Target**: `ios/` uses `PRODUCT_BUNDLE_IDENTIFIER = com.enzomtp.pawsitive` and `IPHONEOS_DEPLOYMENT_TARGET = 15.0`.
- **1:1 Native Swift Bridges**: All 7 Android `MethodChannel`s (`security`, `files`, `ble`, `health_connect` via Apple HealthKit, `audio` via `AVFoundation` + `Speech`, `widgets` via `WidgetKit` + quick actions, and `wear` no-op) are implemented directly in `ios/Runner/AppDelegate.swift` and `ios/Runner/SceneDelegate.swift` so edits on non-macOS hosts never corrupt `Runner.xcodeproj/project.pbxproj`.
- **HealthKit Entitlement Handling**: `ios/Runner/Runner.entitlements` declares `com.apple.developer.healthkit`, but is NOT wired into `project.pbxproj` by default so unsigned sideload `.ipa` builds install cleanly on free Apple IDs (AltStore / SideStore / Sideloadly / TrollStore). Signed Apple Developer CI builds automatically append `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` to `ios/Flutter/Release.xcconfig`.
- **Tag-Triggered Release Workflow (`.github/workflows/release.yml`)**:
  - Fires on `git tag vX.Y.Z && git push --tags` (and manual `workflow_dispatch`).
  - Parallel 6-variant Android matrix (`arm64-v8a`, `armeabi-v7a`, `x86_64`, `universal`, `playstore.aab`, `debug`) + parallel `macos-latest` iOS `.ipa` build + unified `SHA256SUMS.txt` GitHub Release.
  - Optional GitHub Secrets:
    - Android signing: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (falls back to an ephemeral release keystore if unset; configure the same keystore used by `WatchApp/` to preserve Wear OS Bluetooth Data Layer sync).
    - iOS signing: `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `IOS_EXPORT_OPTIONS_PLIST_BASE64` (falls back to an unsigned sideloadable `.ipa` if unset).
