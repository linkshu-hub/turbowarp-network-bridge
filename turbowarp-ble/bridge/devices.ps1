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

# List BLE devices Windows already knows (paired + recently seen AEP entries).
$ErrorActionPreference = 'Continue'
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $g = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    })[0]
    [void][Windows.Devices.Bluetooth.BluetoothLEDevice, Windows.Devices.Bluetooth, ContentType = WindowsRuntime]
    [void][Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType = WindowsRuntime]

    $selector = [Windows.Devices.Bluetooth.BluetoothLEDevice]::GetDeviceSelector()
    $op = [Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync($selector)
    $task = $g.MakeGenericMethod([Windows.Devices.Enumeration.DeviceInformationCollection]).Invoke($null, @($op))
    [void]$task.Wait(20000)

    $parts = @()
    foreach ($d in $task.Result) {
        $n = ([string]$d.Name) -replace '\\','\\\\' -replace '"','\"'
        $id = ([string]$d.Id) -replace '\\','\\\\' -replace '"','\"'
        $paired = 'false'
        try { if ($d.Pairing.IsPaired) { $paired = 'true' } } catch {}
        $parts += '{"id":"' + $id + '","name":"' + $n + '","paired":' + $paired + '}'
    }
    Write-Output ('{"ok":true,"count":' + $parts.Count + ',"devices":[' + ($parts -join ',') + ']}')
} catch {
    $m = ([string]$_.Exception.Message) -replace '\\','\\\\' -replace '"','\"'
    Write-Output ('{"ok":false,"reason":"' + $m + '"}')
}