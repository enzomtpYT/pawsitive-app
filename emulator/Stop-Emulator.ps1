#requires -Version 5.1
<#
.SYNOPSIS
  Stops the booted emulator (adb emu kill). Touches nothing else.
#>
$ErrorActionPreference = "Continue"
. (Join-Path $PSScriptRoot "config.ps1")

$serial = (Get-EmulatorSerials | Where-Object { $_.State -eq "device" } | Select-Object -First 1).Serial
if (-not $serial) {
    Write-Host "No booted emulator found -- nothing to stop."
    exit 0
}
Write-Host "==> Killing $serial ..."
& $AdbExe -s $serial emu kill
Write-Host "Done."
