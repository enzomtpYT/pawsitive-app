#requires -Version 5.1
<#
.SYNOPSIS
  Boots the HealthPlatform AVD and waits until Android is ready.

.DESCRIPTION
  Starts emulator.exe detached (window stays open), then waits for the
  *emulator serial specifically* (adb -s emulator-XXXX), so an attached
  physical phone can never satisfy the checks by accident.
  Reuses an already-running emulator instead of starting a second one.
  Fails fast with the raw `adb devices` output if the emulator process
  dies or never appears, instead of polling blindly for 8 minutes.
  Edits no app source files.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\emulator\Launch-Emulator.ps1
#>
param(
    [switch]$ColdBoot,   # pass -ColdBoot for a clean boot (-no-snapshot-load)
    [switch]$NoWindow    # pass -NoWindow for headless CI-style boot
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "config.ps1")

if (-not (Test-Path $EmulatorExe)) {
    throw "emulator.exe not found at $EmulatorExe. Run Setup-Emulator.ps1 first."
}

function Get-EmulatorProcs {
    @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(emulator|qemu-system-x86_64)$' })
}

function Wait-MinutesElapsed {
    param([datetime]$since, [double]$minutes)
    return ((Get-Date) - $since).TotalMinutes -ge $minutes
}

# Emulator lookup comes from config.ps1 (Get-EmulatorSerials) -- robust against
# a down adb daemon and ignores any attached physical devices.
$found = Get-EmulatorSerials | Select-Object -First 1
if ($found -and -not [string]::IsNullOrWhiteSpace($found.Serial) -and -not $ColdBoot) {
    $serial = $found.Serial
    Write-Host "Reusing already-running emulator: $serial"
} else {
    if ($ColdBoot -and $found -and -not [string]::IsNullOrWhiteSpace($found.Serial)) {
        Write-Host "Cold boot requested -- killing $($found.Serial) first..."
        & $AdbExe -s $found.Serial emu kill
        Start-Sleep -Seconds 5
    }
    $beforeIds = @(Get-EmulatorProcs | Select-Object -ExpandProperty Id)
    $emuArgs = @("-avd", $AvdName, "-netdelay", "none", "-netspeed", "full")
    if ($ColdBoot) { $emuArgs += @("-no-snapshot-load", "-no-snapshot-save") }
    if ($NoWindow) { $emuArgs += @("-no-window", "-no-audio") }

    Write-Host "==> Starting emulator '$AvdName' ..."
    Write-Host "    $EmulatorExe $($emuArgs -join ' ')"
    Start-Process -FilePath $EmulatorExe -ArgumentList $emuArgs

    # Fail fast if the emulator process dies on startup instead of polling adb for minutes.
    Start-Sleep -Seconds 10
    $newProcs = @(Get-EmulatorProcs | Where-Object { $beforeIds -notcontains $_.Id })
    if (-not $newProcs) {
        throw "emulator.exe exited within 10s of launch. Try -ColdBoot, or recreate the AVD via Setup-Emulator.ps1."
    }

    # Wait for a new emulator serial to appear in adb (5 min max).
    $serial = $null
    $t0 = Get-Date
    while ([string]::IsNullOrWhiteSpace($serial) -and -not (Wait-MinutesElapsed $t0 5)) {
        Start-Sleep -Seconds 5
        $f = Get-EmulatorSerials | Select-Object -First 1
        if ($f) { $serial = $f.Serial }
    }
    if ([string]::IsNullOrWhiteSpace($serial)) {
        $raw = (& $AdbExe devices 2>&1 | Out-String)
        throw "Emulator did not appear in adb within 5 minutes. adb says:`n$raw"
    }
    Write-Host "Emulator serial: $serial"
}

# Wait until THIS emulator is online (not offline/unauthorized), 8 min max.
Write-Host "==> Waiting for $serial to come online (ignoring any physical devices)..."
$online = $false
$reconnectTried = $false
$lastState = $null
$t0 = Get-Date
while (-not (Wait-MinutesElapsed $t0 8)) {
    $match = Get-EmulatorSerials | Where-Object { $_.Serial -eq $serial } | Select-Object -First 1
    $state = if ($match) { $match.State } else { "" }
    if ($state -ne $lastState) { Write-Host "    ... state: $state ..."; $lastState = $state }
    if ($state -eq "device") { $online = $true; break }
    if ($state -eq "unauthorized") { throw "$serial is 'unauthorized' -- accept the RSA prompt in the emulator window." }
    if (-not (Get-EmulatorProcs)) {
        throw "Emulator process exited while waiting on $serial. Try -ColdBoot, or recreate the AVD via Setup-Emulator.ps1."
    }
    Start-Sleep -Seconds 5
    if (-not $reconnectTried -and ((Get-Date) - $t0).TotalSeconds -ge 90 -and $state -eq "offline") {
        Write-Host "    ... still offline, trying 'adb reconnect offline' ..."
        & $AdbExe reconnect offline 2>$null | Out-Null
        $reconnectTried = $true
    }
}
if (-not $online) {
    $raw = (& $AdbExe devices 2>&1 | Out-String)
    throw "$serial did not come online within 8 minutes. adb says:`n$raw"
}

# Wait for Android to finish booting on THIS emulator.
Write-Host "==> Waiting for sys.boot_completed on $serial ..."
& $AdbExe -s $serial wait-for-device
$boot = ""
$t0 = Get-Date
do {
    Start-Sleep -Seconds 5
    $boot = (& $AdbExe -s $serial shell getprop sys.boot_completed 2>$null | Out-String).Trim()
    if ($boot -ne "1") { Write-Host "    ... still booting ..." }
} while ($boot -ne "1" -and -not (Wait-MinutesElapsed $t0 8))

if ($boot -ne "1") { throw "$serial did not finish booting within 8 minutes. Try -ColdBoot." }

Write-Host ""
& $AdbExe devices
Write-Host "Emulator $serial is ready."
