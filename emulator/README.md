# Pawsitive — Android emulator

Runs this app (Flutter, `pawsitive`, compileSdk 36) on a local Android emulator.
The scripts only invoke SDK/`flutter` commands — they edit no app source files.

## Prerequisites

- Windows 10/11 x64 with Hyper-V / WHPX enabled
- Flutter + Android SDK cmdline-tools, with `ANDROID_HOME` (or `ANDROID_SDK_ROOT`) set
- ~8 GB free disk for the emulator + system image

## Quick start (run from `App/`)

```powershell
# 1. One-time provisioning: installs emulator + API 36 x86_64 image, creates AVD "HealthPlatform"
powershell -ExecutionPolicy Bypass -File .\emulator\Setup-Emulator.ps1

# 2. Boot it (waits until sys.boot_completed=1)
powershell -ExecutionPolicy Bypass -File .\emulator\Launch-Emulator.ps1

# 3. Run the app on the emulator (boots automatically if needed)
powershell -ExecutionPolicy Bypass -File .\emulator\Run-App.ps1
```

Stop it with:

```powershell
powershell -ExecutionPolicy Bypass -File .\emulator\Stop-Emulator.ps1
```

## What gets created (and where)

| What | Where | Tracked by git? |
|---|---|---|
| Scripts + this README | `App/emulator/` | yes |
| `emulator` binary + `system-images;android-36;google_apis_playstore;x86_64` | `%LOCALAPPDATA%\Android\Sdk\` | no (SDK dir, machine-local) |
| AVD `HealthPlatform` (Pixel 9 profile, 4 GB RAM, 6 GB data) | `%USERPROFILE%\.android\avd\` | no (machine-local) |

## Configuration

See [`config.ps1`](config.ps1). All paths resolve from environment variables —
no machine-specific paths are stored in this repo:

- AVD name: `HealthPlatform`
- Image: `system-images;android-36;google_apis_playstore;x86_64` (matches `compileSdk = 36`)
- Device profile: `pixel_9`, x86_64 ABI for hardware acceleration

## No-emulator fallbacks

```powershell
flutter run -d windows   # native Windows desktop build
flutter run -d chrome    # web build in Chrome
flutter build apk --debug
```

Any attached physical device also works with `flutter run` directly.

## Troubleshooting

- `emulator.exe not found` → run `Setup-Emulator.ps1` (installs the `emulator` package).
- `No booted emulator found` → run `Launch-Emulator.ps1`; first boot takes several minutes.
- Sluggish graphics → close other Hyper-V VMs, or pass `-ColdBoot` to `Launch-Emulator.ps1`.
- If multiple `adb` copies exist on PATH, device detection can get confused — the scripts prefer the SDK copy.
