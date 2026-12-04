' Hidden launcher
Option Explicit
Dim shell, ps, script
Set shell = CreateObject("WScript.Shell")
ps = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
script = shell.ExpandEnvironmentStrings("%USERPROFILE%\TurboWarpBridge\auto-connect-bridges.ps1")
shell.Run """" & ps & """ -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & script & """", 0, False