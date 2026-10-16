#requires -Version 5.1
# Shared config for the Pawsitive Android emulator.
# This file only defines variables -- it changes nothing on disk.
# Every local path resolves from environment variables so these scripts
# work on any machine with Flutter + Android cmdline-tools installed.
# Never hardcode usernames, home directories, device serials, IPs, or URLs here.

$SdkRoot = if ($env:ANDROID_HOME -and (Test-Path $env:ANDROID_HOME)) {
    $env:ANDROID_HOME
} elseif ($env:ANDROID_SDK_ROOT -and (Test-Path $env:ANDROID_SDK_ROOT)) {
    $env:ANDROID_SDK_ROOT
} else {
    Join-Path $env:LOCALAPPDATA "Android\Sdk"
}

$AvdName    = "HealthPlatform"
$ApiLevel   = "36"
$SysImage   = "system-images;android-36;google_apis_playstore;x86_64"
$DeviceName = "pixel_9"

$SdkManager = Join-Path $SdkRoot "cmdline-tools\latest\bin\sdkmanager.bat"
$AvdManager = Join-Path $SdkRoot "cmdline-tools\latest\bin\avdmanager.bat"
$EmulatorExe = Join-Path $SdkRoot "emulator\emulator.exe"
$AdbExe      = Join-Path $SdkRoot "platform-tools\adb.exe"

# Fall back to adb on PATH if the SDK copy is missing.
if (-not (Test-Path $AdbExe)) {
    $adbOnPath = (Get-Command adb -ErrorAction SilentlyContinue).Source
    if ($adbOnPath) { $AdbExe = $adbOnPath }
}

# App root is the parent of this script's directory (App/emulator/ -> App/).
$AppDir = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

function Get-EmulatorSerials {
    # Lists emulator serials from `adb devices` without ever throwing:
    # adb prints daemon-startup chatter to stderr when no server is running,
    # which must not become a terminating error under `Stop` preference.
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $lines = & $AdbExe devices 2>&1 | ForEach-Object { "$_" }
    } finally {
        $ErrorActionPreference = $prevEap
    }
    $lines | Select-String "^(emulator-\d+)\s+(\w+)" | ForEach-Object {
        [pscustomobject]@{ Serial = $_.Matches.Groups[1].Value; State = $_.Matches.Groups[2].Value }
    }
}
