#requires -Version 5.1
<#
.SYNOPSIS
  Boots the emulator if needed, then runs the Flutter app on it.

.DESCRIPTION
  - Ensures the HealthPlatform AVD exists and is booted (calls Launch-Emulator.ps1).
  - Runs `flutter pub get` + `flutter run` with the App directory as working directory.
  - Edits no app source files (only standard flutter build outputs under build/).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\emulator\Run-App.ps1
  powershell -ExecutionPolicy Bypass -File .\emulator\Run-App.ps1 -FlutterArgs @("--debug")
#>
param(
    [string[]]$FlutterArgs = @()
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "config.ps1")

if (-not (Test-Path $EmulatorExe)) {
    Write-Host "Emulator package missing -- running one-time setup first..."
    & (Join-Path $PSScriptRoot "Setup-Emulator.ps1")
}

$avds = & $EmulatorExe -list-avds 2>$null
if ($avds -notcontains $AvdName) {
    Write-Host "AVD '$AvdName' missing -- creating it now..."
    & (Join-Path $PSScriptRoot "Setup-Emulator.ps1")
}

& (Join-Path $PSScriptRoot "Launch-Emulator.ps1")

# Pick the booted emulator serial (e.g. emulator-5554).
$serial = (Get-EmulatorSerials | Where-Object { $_.State -eq "device" } | Select-Object -First 1).Serial
if (-not $serial) { throw "No booted emulator found in `adb devices`. See Launch-Emulator output." }
Write-Host "Target device: $serial"

Write-Host "==> flutter pub get (in $AppDir)..."
Push-Location $AppDir
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }

    $args = @("run", "-d", $serial) + $FlutterArgs
    Write-Host "==> flutter $($args -join ' ')  (Ctrl+C / 'q' to quit, app source is not modified)"
    flutter @args
} finally {
    Pop-Location
}
