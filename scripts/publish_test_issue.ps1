# Publish a test MQTT message (no mosquitto_pub required).
# First run once: pip install paho-mqtt

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) { $python = Get-Command py -ErrorAction SilentlyContinue }
if (-not $python) {
    Write-Error "Python not found. Install Python 3 from https://www.python.org/"
}

& $python.Source "$scriptDir\publish_test_issue.py" @args
