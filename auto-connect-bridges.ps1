# TurboWarp one-click: BLE bridge + NET bridge + Bluetooth + WiFi (hidden)
try {
  if (-not ('Win32ConsoleAuto' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win32ConsoleAuto {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
'@
  }
  $h=[Win32ConsoleAuto]::GetConsoleWindow(); if($h -ne [IntPtr]::Zero){[void][Win32ConsoleAuto]::ShowWindow($h,0)}
} catch {}
$ErrorActionPreference='SilentlyContinue'
$root=Join-Path $env:USERPROFILE 'TurboWarpBridge'
$node='C:\Program Files\nodejs\node.exe'
$bleDir=Join-Path $root 'turbowarp-ble\bridge'
$netDir=Join-Path $root 'turbowarp-net\bridge'
$logDir=Join-Path $env:LOCALAPPDATA 'TurboWarpAutoConnect'
if(-not(Test-Path $logDir)){New-Item -ItemType Directory -Path $logDir -Force|Out-Null}
$log=Join-Path $logDir 'auto-connect.log'
function L([string]$m){try{Add-Content $log ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss')+'  '+$m) -Encoding UTF8}catch{}}
function Start-Bridge([string]$dir,[int]$port,[string]$name){
  $srv=Join-Path $dir 'server.js'
  if(-not(Test-Path $node) -or -not(Test-Path $srv)){L "$name failed: node or server.js missing";return}
  $listen=Get-NetTCPConnection -LocalPort $port -State Listen -EA SilentlyContinue
  if($listen){L "$name already running on $port";return}
  Start-Process -FilePath $node -ArgumentList @($srv,"$port") -WorkingDirectory $dir -WindowStyle Hidden
  Start-Sleep -Seconds 2
  L "$name started on $port = $([bool](Get-NetTCPConnection -LocalPort $port -State Listen -EA SilentlyContinue))"
}
function Set-Bluetooth([bool]$on){
  try{
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $g=([System.WindowsRuntimeSystemExtensions].GetMethods()|Where-Object{$_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'})[0]
    [void][Windows.Devices.Radios.Radio,Windows.Devices.Radios,ContentType=WindowsRuntime]
    $op=[Windows.Devices.Radios.Radio]::GetRadiosAsync()
    $task=$g.MakeGenericMethod([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]]).Invoke($null,@($op))
    [void]$task.Wait(10000)
    $bt=$null;foreach($r in $task.Result){if([string]$r.Kind -eq 'Bluetooth'){$bt=$r;break}}
    if($null -eq $bt){L 'bluetooth: no radio found';return}
    $state=if($on){[Windows.Devices.Radios.RadioState]::On}else{[Windows.Devices.Radios.RadioState]::Off}
    $setOp=$bt.SetStateAsync($state)
    $setTask=$g.MakeGenericMethod([Windows.Devices.Radios.RadioAccessStatus]).Invoke($null,@($setOp))
    [void]$setTask.Wait(15000)
    L "bluetooth turned $(if($on){'on'}else{'off'}) state=$($bt.State)"
  }catch{L "bluetooth toggle failed: $($_.Exception.Message)"}
}
function Set-WiFi([bool]$on){
  $wlan=Get-NetAdapter -IncludeHidden -EA SilentlyContinue|Where-Object{$_.PhysicalMediaType -eq 'Native 802.11' -and -not $_.Virtual}|Select-Object -First 1
  if(-not $wlan){L 'wifi: no wireless adapter';return}
  try{
    if($on){Enable-NetAdapter -InputObject $wlan -Confirm:$false -EA Stop}else{Disable-NetAdapter -InputObject $wlan -Confirm:$false -EA Stop}
    Start-Sleep -Milliseconds 800
    L "wifi adapter $(if($on){'enabled'}else{'disabled'}) status=$((Get-NetAdapter -InterfaceIndex $wlan.ifIndex -EA SilentlyContinue).Status)"
  }catch{L "wifi adapter toggle failed: $($_.Exception.Message)"}
}
L '=== auto-connect start ==='
Set-Bluetooth $true
Set-WiFi $true
Start-Bridge $bleDir 8766 'BLE bridge'
Start-Bridge $netDir 8767 'NET bridge'
L '=== auto-connect done ==='