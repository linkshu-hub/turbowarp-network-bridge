' Hidden launcher for the TurboWarp network bridge watchdog.
Option Explicit
Dim shell, ps, guard
Set shell = CreateObject("WScript.Shell")
ps = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
guard = "C:\Users\Administrator\Documents\deepseek-harness\default-workspace\turbowarp-net\bridge\guard.ps1"
shell.Run """" & ps & """ -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & guard & """", 0, False