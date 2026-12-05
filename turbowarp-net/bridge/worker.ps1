# Persistent PowerShell worker for the TurboWarp bridges.
# Stays alive and executes commands sent over stdin, so the bridge never has to
# spawn a new PowerShell process (each spawn flashes a console window).
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

# Hide the console window this worker lives in.
try {
  if (-not ('Win32ConsoleWorker' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win32ConsoleWorker {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
'@
  }
  $h = [Win32ConsoleWorker]::GetConsoleWindow()
  if ($h -ne [IntPtr]::Zero) { [void][Win32ConsoleWorker]::ShowWindow($h, 0) }
} catch { }

while ($true) {
  $line = [Console]::In.ReadLine()
  if ($null -eq $line) { break }
  $line = $line.Trim()
  if ($line -eq '') { continue }
  if ($line -eq '__exit__') { break }

  $script = $line -replace '\|', '|'
  try {
    $out = Invoke-Expression $script 2>$null
    if ($out -is [array]) { $out = $out -join [char]10 }
    [Console]::Out.WriteLine([string]$out)
  } catch {
    [Console]::Out.WriteLine('')
  }
  [Console]::Out.Flush()
}