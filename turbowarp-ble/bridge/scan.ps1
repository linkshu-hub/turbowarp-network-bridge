# Hide this process's console window immediately (prevents visible PowerShell flashes).
try {
  if (-not ('Win32Console' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win32Console {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
'@
  }
  $h = [Win32Console]::GetConsoleWindow()
  if ($h -ne [IntPtr]::Zero) { [void][Win32Console]::ShowWindow($h, 0) }
} catch { }

# Scan for nearby BLE devices and print one JSON line.
#
# The advertisement watcher needs a WinRT event handler, which PowerShell 5.1
# cannot subscribe to ("Windows PowerShell cannot subscribe to Windows RT
# events"). Instead this uses DeviceInformation.FindAllAsync against the
# AssociationEndpoint AEP selector with IssueInquiry, which makes Windows run
# the inquiry itself and return whatever answered — no event plumbing needed.
#
# Usage: scan.ps1 [-Seconds 12]
param([int]$Seconds = 12)

$ErrorActionPreference = 'Continue'

function Esc([string]$s) {
    if ($null -eq $s) { return '' }
    return ($s -replace '\\', '\\\\' -replace '"', '\"' -replace "`r", ' ' -replace "`n", ' ')
}

try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $g = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    })[0]

    [void][Windows.Devices.Bluetooth.BluetoothLEDevice, Windows.Devices.Bluetooth, ContentType = WindowsRuntime]
    [void][Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType = WindowsRuntime]
    [void][Windows.Devices.Enumeration.DeviceInformationKind, Windows.Devices.Enumeration, ContentType = WindowsRuntime]

    $selector = [Windows.Devices.Bluetooth.BluetoothLEDevice]::GetDeviceSelectorFromPairingState($false)

    $props = New-Object 'System.Collections.Generic.List[string]'
    $props.Add('System.Devices.Aep.SignalStrength')
    $props.Add('System.Devices.Aep.IsPaired')
    $props.Add('System.Devices.Aep.DeviceAddress')

    $started = Get-Date
    $op = [Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync(
        $selector, $props, [Windows.Devices.Enumeration.DeviceInformationKind]::AssociationEndpoint)
    $task = $g.MakeGenericMethod([Windows.Devices.Enumeration.DeviceInformationCollection]).Invoke($null, @($op))
    [void]$task.Wait([Math]::Max(20000, $Seconds * 1000))

    $elapsed = [int]((Get-Date) - $started).TotalSeconds

    $parts = @()
    $seen = @{}
    foreach ($d in $task.Result) {
        if ($seen.ContainsKey($d.Id)) { continue }
        $seen[$d.Id] = $true
        $name = Esc ([string]$d.Name)
        $id = Esc ([string]$d.Id)
        $addr = ''
        $rssi = 0
        try {
            if ($d.Properties.ContainsKey('System.Devices.Aep.DeviceAddress')) {
                $addr = Esc ([string]$d.Properties['System.Devices.Aep.DeviceAddress'])
            }
            if ($d.Properties.ContainsKey('System.Devices.Aep.SignalStrength')) {
                $rssi = [int]$d.Properties['System.Devices.Aep.SignalStrength']
            }
        } catch {}
        $parts += '{"address":"' + $addr + '","id":"' + $id + '","name":"' + $name + '","rssi":' + $rssi + '}'
    }

    Write-Output ('{"ok":true,"count":' + $parts.Count + ',"seconds":' + $elapsed + ',"devices":[' + ($parts -join ',') + ']}')
} catch {
    $m = Esc ([string]$_.Exception.Message)
    Write-Output ('{"ok":false,"reason":"' + $m + '"}')
}