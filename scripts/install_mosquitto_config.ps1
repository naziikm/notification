# Run as Administrator: right-click PowerShell -> Run as administrator, then:
#   cd d:\Naziya\projects\push_noti
#   .\scripts\install_mosquitto_config.ps1

#Requires -RunAsAdministrator

$ErrorActionPreference = "Stop"
$target = "C:\Program Files\Mosquitto\mosquitto.conf"
$block = @"

# =================================================================
# Push Noti app — local MQTT broker
# =================================================================
listener 1883
allow_anonymous true
"@

if (-not (Test-Path $target)) {
    Write-Error "Mosquitto config not found: $target"
}

$content = Get-Content $target -Raw
if ($content -match '(?m)^\s*listener\s+1883\s*$' -and $content -match '(?m)^\s*allow_anonymous\s+true\s*$') {
    Write-Host "Already configured in $target"
} else {
    Add-Content -Path $target -Value $block -Encoding UTF8
    Write-Host "Added listener 1883 and allow_anonymous true to $target"
}

Write-Host "`nLast lines of mosquitto.conf:"
Get-Content $target -Tail 8

Write-Host "`nRestarting Mosquitto service..."
try {
    Restart-Service Mosquitto -ErrorAction Stop
    Write-Host "Mosquitto service restarted OK."
} catch {
    Write-Host "Could not restart service: $_"
    Write-Host "Try manually: net stop Mosquitto & net start Mosquitto"
    Write-Host "Or run: mosquitto -c `"$target`" -v"
}
