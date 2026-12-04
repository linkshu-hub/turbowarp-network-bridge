# TurboWarp Bridge installer - downloads and installs full bundle to this PC.
# Usage: powershell -ExecutionPolicy Bypass -File install.ps1
$ErrorActionPreference='Stop'
$base='https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main'
$root=Join-Path $env:USERPROFILE 'TurboWarpBridge'
Write-Host "Installing TurboWarp Bridge to $root ..."
New-Item -ItemType Directory -Path $root -Force | Out-Null
$files=@(
  'turbowarp-net/extension.js',
  'turbowarp-net/bridge/server.js',
  'turbowarp-net/bridge/network.ps1',
  'turbowarp-net/bridge/guard.ps1',
  'turbowarp-net/bridge/launcher.vbs',
  'turbowarp-ble/bridge/server.js',
  'turbowarp-ble/bridge/scan.ps1',
  'turbowarp-ble/bridge/devices.ps1',
  'turbowarp-ble/bridge/radio-status.ps1',
  'turbowarp-ble/bridge/radio-on.ps1',
  'turbowarp-ble/bridge/radio-off.ps1',
  'auto-connect-bridges.ps1',
  'auto-connect-bridges.vbs'
)
foreach($f in $files){
  $dst=Join-Path $root ($f -replace '/','\')
  $dir=Split-Path $dst -Parent
  if(-not(Test-Path $dir)){New-Item -ItemType Directory -Path $dir -Force|Out-Null}
  try{
    Invoke-WebRequest "$base/$f" -OutFile $dst -UseBasicParsing -TimeoutSec 30
    Write-Host "  downloaded: $f"
  }catch{ Write-Host "  FAILED: $f - $($_.Exception.Message)" -ForegroundColor Red }
}
# Register auto-start scheduled task
$launcher=Join-Path $root 'auto-connect-bridges.vbs'
$uid=[System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$principal=New-ScheduledTaskPrincipal -UserId $uid -LogonType Interactive -RunLevel Limited
$tri1=New-ScheduledTaskTrigger -AtLogOn -User $uid
$tri2=New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
$set=New-ScheduledTaskSettingsSet -Hidden -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
$act=New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"'+$launcher+'"')
try{
  Register-ScheduledTask -TaskName 'TurboWarpAutoConnect' -TaskPath '\' -Action $act -Trigger @($tri1,$tri2) -Settings $set -Principal $principal -Description 'Auto-connect TurboWarp bridges, Bluetooth and WiFi' -Force | Out-Null
  Write-Host 'Auto-start task registered: TurboWarpAutoConnect' -ForegroundColor Green
}catch{ Write-Host "Task registration failed (run as admin): $($_.Exception.Message)" -ForegroundColor Yellow }
# Launch now
try{ Start-Process -FilePath 'wscript.exe' -ArgumentList ('"'+$launcher+'"') -WindowStyle Hidden; Write-Host 'Started now.' -ForegroundColor Green }catch{}
Write-Host ''
Write-Host 'DONE. In TurboWarp add custom extension from URL:' -ForegroundColor Cyan
Write-Host "  $base/turbowarp-net/extension.js" -ForegroundColor Cyan
Write-Host 'Tick "Run extension without sandbox".'