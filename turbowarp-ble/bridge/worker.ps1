# Persistent PowerShell worker for the TurboWarp BLE bridge.
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
try {
  if (-not ('Win32ConsoleBleWorker' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win32ConsoleBleWorker {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
'@
  }
  $h = [Win32ConsoleBleWorker]::GetConsoleWindow()
  if ($h -ne [IntPtr]::Zero) { [void][Win32ConsoleBleWorker]::ShowWindow($h, 0) }
} catch { }
while ($true) {
  $line = [Console]::In.ReadLine()
  if ($null -eq $line) { break }
  $line = $line.Trim()
  if ($line -eq '') { continue }
  if ($line -eq '__exit__') { break }
  try {
    $out = Invoke-Expression $line 2>$null
    if ($out -is [array]) { $out = $out -join [char]10 }
    [Console]::Out.WriteLine([string]$out)
  } catch {
    [Console]::Out.WriteLine('')
  }
  [Console]::Out.Flush()
}