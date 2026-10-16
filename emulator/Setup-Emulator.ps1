#requires -Version 5.1
<#
.SYNOPSIS
  Provisions the Pawsitive Android emulator (idempotent).

.DESCRIPTION
  1. Installs the `emulator` + matching system image via sdkmanager
     (matches App compileSdk 36, x86_64 for Hyper-V/WHPX acceleration).
  2. Creates an AVD named "HealthPlatform" (Pixel 9 profile).
  3. Applies sane defaults (RAM, disk, keyboard, GPU).

  Edits no app source files. Safe to re-run.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\emulator\Setup-Emulator.ps1
#>
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "config.ps1")

Write-Host "SDK root : $SdkRoot"
Write-Host "AVD name : $AvdName"
Write-Host "Image    : $SysImage"
Write-Host "Device   : $DeviceName"
Write-Host "App dir  : $AppDir"
Write-Host ""

if (-not (Test-Path $SdkManager)) { throw "sdkmanager not found: $SdkManager" }
if (-not (Test-Path $AppDir)) { throw "App dir not found: $AppDir" }

# 1. Install emulator + system image (sdkmanager is a no-op if already installed).
Write-Host "==> Installing emulator packages (this downloads ~1-2 GB on first run)..."
& $SdkManager "emulator" $SysImage
if ($LASTEXITCODE -ne 0) { throw "sdkmanager failed with exit code $LASTEXITCODE" }

if (-not (Test-Path $EmulatorExe)) { throw "emulator.exe still missing: $EmulatorExe" }
if (-not (Test-Path $AvdManager)) { throw "avdmanager not found: $AvdManager" }

# 2. Create (or recreate) the AVD. "no" answers the custom-hardware prompt with defaults.
Write-Host ""
Write-Host "==> Creating AVD '$AvdName'..."
"no" | & $AvdManager create avd -n $AvdName -k $SysImage -d $DeviceName --force
if ($LASTEXITCODE -ne 0) { throw "avdmanager create avd failed with exit code $LASTEXITCODE" }

# 3. Tune the AVD config for desktop development.
$AvdConfig = Join-Path $env:USERPROFILE ".android\avd\$AvdName.avd\config.ini"
if (Test-Path $AvdConfig) {
    Write-Host "==> Tuning $AvdConfig ..."
    $text = Get-Content $AvdConfig -Raw
    $tunes = @{
        "hw.ramSize"            = "4096"
        "hw.heapSize"           = "512"
        "disk.dataPartition.size" = "6G"
        "hw.keyboard"           = "yes"
        "hw.gpu.enabled"        = "yes"
        "hw.gpu.mode"           = "auto"
    }
    foreach ($k in $tunes.Keys) {
        if ($text -match "(?m)^\s*$k\s*=") {
            $text = $text -replace "(?m)^\s*$k\s*=.*$", "$k=$($tunes[$k])"
        } else {
            $text += "`r`n$k=$($tunes[$k])"
        }
    }
    # Use a writable copy of the system image, not the read-only SDK image.
    $text = $text -replace "(?m)^\s*system\.image\.readOnly\s*=.*$", "system.image.readOnly=false"
    Set-Content $AvdConfig $text -Encoding ASCII
} else {
    Write-Warning "AVD config not found (expected at $AvdConfig). Skipping tuning."
}

Write-Host ""
Write-Host "==> Verifying..."
& $AvdManager list avd
Write-Host ""
& $EmulatorExe -list-avds
Write-Host ""
Write-Host "Done. Next: powershell -ExecutionPolicy Bypass -File .\emulator\Launch-Emulator.ps1"
