' ============================================================
' TurboWarp one-shot bridge setup (run ONCE, no auto-start, no reboot)
' Downloads all bridge files from GitHub, then starts Bluetooth/WiFi + both bridges.
' Hidden, no console window. Works while the TurboWarp project runs.
' ============================================================
Option Explicit
Dim shell, fso, base, root, files, i, http, stm, dst, dir, ps, script
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
base = "https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/"
root = shell.ExpandEnvironmentStrings("%USERPROFILE%\TurboWarpBridge")

' folder with nested path support
Sub EnsureFolder(path)
  Dim parts, p, cur, k
  If fso.FolderExists(path) Then Exit Sub
  parts = Split(path, "\")
  cur = parts(0)
  For k = 1 To UBound(parts)
    cur = cur & "\" & parts(k)
    If Not fso.FolderExists(cur) Then fso.CreateFolder cur
  Next
End Sub

EnsureFolder root
files = Array( _
  "turbowarp-net/extension.js", _
  "turbowarp-net/bridge/server.js", _
  "turbowarp-net/bridge/network.ps1", _
  "turbowarp-net/bridge/guard.ps1", _
  "turbowarp-net/bridge/launcher.vbs", _
  "turbowarp-ble/bridge/server.js", _
  "turbowarp-ble/bridge/scan.ps1", _
  "turbowarp-ble/bridge/devices.ps1", _
  "turbowarp-ble/bridge/radio-status.ps1", _
  "turbowarp-ble/bridge/radio-on.ps1", _
  "turbowarp-ble/bridge/radio-off.ps1", _
  "auto-connect-bridges.ps1" _
)

For i = 0 To UBound(files)
  dst = root & "\" & Replace(files(i), "/", "\" )
  dst = Replace(dst, "\\", "\" )
  dir = fso.GetParentFolderName(dst)
  EnsureFolder dir
  On Error Resume Next
  Set http = CreateObject("WinHttp.WinHttpRequest.5.1")
  http.Open "GET", base & files(i), False
  http.Send
  If http.Status = 200 Then
    Set stm = CreateObject("ADODB.Stream")
    stm.Type = 1
    stm.Open
    stm.Write http.ResponseBody
    stm.SaveToFile dst, 2
    stm.Close
  End If
  On Error GoTo 0
Next

' run the auto-connect script once, hidden, no scheduled task
ps = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"
script = root & "\auto-connect-bridges.ps1"
shell.Run """" & ps & """ -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & script & """", 0, False