' Hidden launcher for the TurboWarp BLE bridge watchdog.
'
' The scheduled task used to invoke powershell.exe directly, which flashes a
' console window every minute. wscript.exe is a GUI-subsystem host, so this
' wrapper produces no window at all.
'
' Run by the "TurboWarpBLEBridgeGuard" scheduled task.

Option Explicit

Dim shell, ps, guard
Set shell = CreateObject("WScript.Shell")

ps = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
guard = "C:\Users\Administrator\Documents\deepseek-harness\default-workspace\turbowarp-ble\bridge\guard.ps1"

' 0 = hidden window, False = do not wait for it to finish.
shell.Run """" & ps & """ -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & guard & """", 0, False