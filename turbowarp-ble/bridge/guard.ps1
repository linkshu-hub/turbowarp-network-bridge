# Watchdog for the TurboWarp BLE bridge.
#
# Task Scheduler's own "restart on failure" does not fire when the node process
# is killed from outside, so this guard runs every minute instead: if nothing
# listens on 127.0.0.1:8766 it starts the bridge again.
#
# Registered by the "TurboWarpBLEBridgeGuard" scheduled task.

$ErrorActionPreference = 'SilentlyContinue'

$bridgeDir = 'C:\Users\Administrator\Documents\deepseek-harness\default-workspace\turbowarp-ble\bridge'
$nodeExe = 'C:\Program Files\nodejs\node.exe'
$logDir = Join-Path $env:LOCALAPPDATA 'TurboWarpBLEBridge'
$logFile = Join-Path $logDir 'guard.log'

if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

function Write-GuardLog([string]$message) {
    try {
        Add-Content -Path $logFile -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $message) -Encoding UTF8
    } catch { }
}

# Is anything already listening?
$listening = Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue
if ($listening) { exit 0 }

# Does it answer HTTP even if the socket lookup raced?
try {
    $probe = Invoke-WebRequest -Uri 'http://127.0.0.1:8766/status' -UseBasicParsing -TimeoutSec 3
    if ($probe.StatusCode -eq 200) { exit 0 }
} catch { }

Write-GuardLog 'bridge is down; starting it'

try {
    Start-Process -FilePath $nodeExe `
        -ArgumentList @((Join-Path $bridgeDir 'server.js'), '8766') `
        -WorkingDirectory $bridgeDir `
        -WindowStyle Hidden
} catch {
    Write-GuardLog ('start failed: ' + $_.Exception.Message)
}