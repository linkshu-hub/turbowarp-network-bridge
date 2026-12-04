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

# Turn the Bluetooth radio off. Prints one JSON line.
$ErrorActionPreference = 'Continue'
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $g = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    })[0]
    [void][Windows.Devices.Radios.Radio, Windows.Devices.Radios, ContentType = WindowsRuntime]
    $op = [Windows.Devices.Radios.Radio]::GetRadiosAsync()
    $task = $g.MakeGenericMethod([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]]).Invoke($null, @($op))
    [void]$task.Wait(10000)
    $bt = $null
    foreach ($r in $task.Result) { if ([string]$r.Kind -eq 'Bluetooth') { $bt = $r; break } }
    if ($null -eq $bt) { Write-Output '{"ok":false,"reason":"no-bluetooth-radio"}'; exit }
    $setOp = $bt.SetStateAsync([Windows.Devices.Radios.RadioState]::Off)
    $setTask = $g.MakeGenericMethod([Windows.Devices.Radios.RadioAccessStatus]).Invoke($null, @($setOp))
    [void]$setTask.Wait(15000)
    Write-Output ('{"ok":true,"state":"' + $bt.State + '","access":"' + $setTask.Result + '"}')
} catch {
    $m = ([string]$_.Exception.Message) -replace '\\','\\\\' -replace '"','\"'
    Write-Output ('{"ok":false,"reason":"' + $m + '"}')
}