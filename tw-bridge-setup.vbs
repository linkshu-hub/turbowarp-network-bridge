' ============================================================
' TurboWarp Bridge - one-shot setup (with live progress popup)
'
' 1. Elevates to admin (BLE / netsh need it)
' 2. Shows a progress window: which step is running
' 3. Downloads bridge files (mirror fallback + retry)
' 4. Activates WiFi / Bluetooth and starts both bridges, hidden
' 5. Shows "done - you can close this window"
'
' This file is pure ASCII on disk. Chinese UI text is stored as \uXXXX
' escapes and rebuilt at runtime by U() using ChrW, so the script survives
' any mirror, encoding or re-encode - including a direct download from a
' raw.githubusercontent.com URL.
'
' Mirrors tried in order:
'   raw.githubusercontent.com -> cdn.jsdelivr.net -> raw.gitmirror.com -> ghproxy.net
' ============================================================
Option Explicit

' ---------- 1. elevate to admin ----------
If Not WScript.Arguments.Named.Exists("elevated") Then
  Dim shEl
  Set shEl = CreateObject("Shell.Application")
  shEl.ShellExecute "wscript.exe", """" & WScript.ScriptFullName & """ /elevated", "", "runas", 1
  WScript.Quit
End If

Dim shell, fso, root, ps
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
root = shell.ExpandEnvironmentStrings("%USERPROFILE%") & "\TurboWarpBridge"
ps = shell.ExpandEnvironmentStrings("%SystemRoot%") & "\System32\WindowsPowerShell\v1.0\powershell.exe"

' ---------- 2. unicode helper ----------
Function U(s)
  Dim i, n, ch, res
  res = ""
  i = 1
  n = Len(s)
  Do While i <= n
    ch = Mid(s, i, 1)
    If ch = "\" And Mid(s, i + 1, 1) = "u" Then
      res = res & ChrW(CLng("&H" & Mid(s, i + 2, 4)))
      i = i + 6
    Else
      res = res & ch
      i = i + 1
    End If
  Loop
  U = res
End Function

' ---------- 3. mirror list ----------
Dim bases
bases = Array( _
  "https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/", _
  "https://cdn.jsdelivr.net/gh/linkshu-hub/turbowarp-network-bridge@main/", _
  "https://raw.gitmirror.com/linkshu-hub/turbowarp-network-bridge/main/", _
  "https://ghproxy.net/https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/" _
)

' ---------- 4. target files ----------
Dim files, nReq
files = Array( _
  "turbowarp-net/extension.js", _
  "turbowarp-net/bridge/server.js", _
  "turbowarp-net/bridge/worker.js", _
  "turbowarp-net/bridge/worker.ps1", _
  "turbowarp-net/bridge/network.ps1", _
  "turbowarp-net/bridge/guard.ps1", _
  "turbowarp-net/bridge/launcher.vbs", _
  "turbowarp-ble/bridge/server.js", _
  "turbowarp-ble/bridge/worker.js", _
  "turbowarp-ble/bridge/worker.ps1", _
  "turbowarp-ble/bridge/scan.ps1", _
  "turbowarp-ble/bridge/devices.ps1", _
  "turbowarp-ble/bridge/radio-status.ps1", _
  "turbowarp-ble/bridge/radio-on.ps1", _
  "turbowarp-ble/bridge/radio-off.ps1", _
  "turbowarp-ble/bridge/guard.ps1", _
  "turbowarp-ble/bridge/launcher.vbs", _
  "auto-connect-bridges.ps1" _
)
nReq = UBound(files) + 1

' ---------- 5. progress UI ----------
Dim statusFile, htaPath, mshtaPath, useHta, statusFileHta, htaCmd
statusFile = shell.ExpandEnvironmentStrings("%TEMP%") & "\tw-bridge-setup-status.txt"
htaPath    = shell.ExpandEnvironmentStrings("%TEMP%") & "\tw-bridge-setup-progress.hta"
mshtaPath  = shell.ExpandEnvironmentStrings("%SystemRoot%") & "\System32\mshta.exe"
useHta     = fso.FileExists(mshtaPath)
statusFileHta = Replace(statusFile, "\", "/")

Sub WriteStatus(msg)
  On Error Resume Next
  Dim sf
  Set sf = fso.CreateTextFile(statusFile, True, True)
  sf.Write msg
  sf.Close
  On Error GoTo 0
End Sub

Sub WriteProgressHTA()
  On Error Resume Next
  Dim hf
  Set hf = fso.CreateTextFile(htaPath, True, True)
  hf.WriteLine "<!DOCTYPE html>"
  hf.WriteLine "<html>"
  hf.WriteLine "<head>"
  hf.WriteLine "<title>" & U("\u0054\u0075\u0072\u0062\u006f\u0057\u0061\u0072\u0070\u0020\u6865\u63a5\u5b89\u88c5") & "</title>"
  hf.WriteLine "<hta:application id=oHTA applicationname=TurboWarpSetup border=dialog borderstyle=normal caption=yes contextmenu=no innerborder=yes maximizebutton=no minimizebutton=no navigable=no scroll=no selection=no showintaskbar=yes singleinstance=yes sysmenu=yes />"
  hf.WriteLine "<style>"
  hf.WriteLine "body{font-family:'Segoe UI','Microsoft YaHei',sans-serif;background:#f7f9fc;margin:0;padding:18px 22px;color:#1a1a1a;overflow:hidden}"
  hf.WriteLine "h2{margin:0 0 4px;font-size:16px}"
  hf.WriteLine "#sub{color:#666;font-size:12px;margin-bottom:14px}"
  hf.WriteLine "#bar{width:100%;height:14px;background:#e3e8ee;border-radius:7px;overflow:hidden}"
  hf.WriteLine "#fill{width:0%;height:100%;background:#2563eb;border-radius:7px}"
  hf.WriteLine "#pct{text-align:right;font-size:12px;color:#444;margin-top:4px}"
  hf.WriteLine "#status{margin-top:10px;font-size:13px;min-height:44px;word-break:break-all}"
  hf.WriteLine "#done{display:none;margin-top:12px}"
  hf.WriteLine "button{padding:7px 22px;font-size:14px;cursor:pointer;border:1px solid #2563eb;background:#2563eb;color:#fff;border-radius:5px}"
  hf.WriteLine ".ok{color:#16a34a;font-weight:bold;margin-bottom:10px}"
  hf.WriteLine ".err{color:#dc2626}"
  hf.WriteLine "</style>"
  hf.WriteLine "</head>"
  hf.WriteLine "<body>"
  hf.WriteLine "<h2>" & U("\u0054\u0075\u0072\u0062\u006f\u0057\u0061\u0072\u0070\u0020\u6865\u63a5\u0020\u00b7\u0020\u5b89\u88c5\u4e2d") & "</h2>"
  hf.WriteLine "<div id=sub>" & U("\u6b63\u5728\u8fde\u63a5\u955c\u50cf\u5e76\u4e0b\u8f7d\u7ec4\u4ef6\uff0c\u8bf7\u7a0d\u5019\u2026") & "</div>"
  hf.WriteLine "<div id=bar><div id=fill></div></div>"
  hf.WriteLine "<div id=pct>0%</div>"
  hf.WriteLine "<div id=status>" & U("\u51c6\u5907\u4e2d\u2026") & "</div>"
  hf.WriteLine "<div id=done></div>"
  hf.WriteLine "<script>"
  hf.WriteLine "window.resizeTo(460,330);"
  hf.WriteLine "window.moveTo((screen.width-460)/2,(screen.height-330)/2);"
  hf.WriteLine "var SF = '" & statusFileHta & "';"
  hf.WriteLine "var fso = new ActiveXObject('Scripting.FileSystemObject');"
  hf.WriteLine "var finished = false;"
  hf.WriteLine "function poll(){"
  hf.WriteLine "  if(finished) return;"
  hf.WriteLine "  try{"
  hf.WriteLine "    if(fso.FileExists(SF)){"
  hf.WriteLine "      var txt = fso.OpenTextFile(SF,1,false,-1).ReadAll();"
  hf.WriteLine "      var p = txt.split('|');"
  hf.WriteLine "      if(p[0]==='PROG'){"
  hf.WriteLine "        var n=parseInt(p[1],10);"
  hf.WriteLine "        var t=parseInt(p[2],10);"
  hf.WriteLine "        var msg=p.slice(3).join('|');"
  hf.WriteLine "        var pct = (t>0) ? Math.round(n/t*100) : 0;"
  hf.WriteLine "        document.getElementById('fill').style.width = pct + '%';"
  hf.WriteLine "        document.getElementById('pct').innerText = pct + '%';"
  hf.WriteLine "        document.getElementById('status').innerText = msg;"
  hf.WriteLine "      } else if(p[0]==='DONE'){"
  hf.WriteLine "        finished = true;"
  hf.WriteLine "        document.getElementById('fill').style.width='100%';"
  hf.WriteLine "        document.getElementById('pct').innerText='100%';"
  hf.WriteLine "        document.getElementById('status').innerText = p.slice(1).join('|');"
  hf.WriteLine "        var d=document.getElementById('done');"
  hf.WriteLine "        d.style.display='block';"
  hf.WriteLine "        d.innerHTML = '<div class=ok>" & U("\u5b89\u88c5\u5b8c\u6210\uff0c\u53ef\u4ee5\u5173\u95ed\u672c\u7a97\u53e3") & "</div><button onclick=window.close()>" & U("\u786e\u5b9a\uff08\u9000\u51fa\uff09") & "</button>';"
  hf.WriteLine "      } else if(p[0]==='ERROR'){"
  hf.WriteLine "        finished = true;"
  hf.WriteLine "        document.getElementById('status').className='err';"
  hf.WriteLine "        document.getElementById('status').innerText = '" & U("\u5b89\u88c5\u5931\u8d25\uff1a") & "' + p.slice(1).join('|');"
  hf.WriteLine "        var d=document.getElementById('done');"
  hf.WriteLine "        d.style.display='block';"
  hf.WriteLine "        d.innerHTML = '<button onclick=window.close()>" & U("\u5173\u95ed") & "</button>';"
  hf.WriteLine "      }"
  hf.WriteLine "    }"
  hf.WriteLine "  }catch(e){}"
  hf.WriteLine "  if(!finished){ setTimeout(poll, 250); }"
  hf.WriteLine "}"
  hf.WriteLine "setTimeout(poll, 100);"
  hf.WriteLine "</script>"
  hf.WriteLine "</body>"
  hf.WriteLine "</html>"
  hf.Close
  On Error GoTo 0
End Sub

' ---------- 6. helpers ----------
Sub EnsureFolder(p)
  Dim parts, cur, k
  If fso.FolderExists(p) Then Exit Sub
  parts = Split(p, "\")
  cur = parts(0)
  For k = 1 To UBound(parts)
    cur = cur & "\" & parts(k)
    If Not fso.FolderExists(cur) Then fso.CreateFolder cur
  Next
End Sub

Function Fetch(url, dstPath)
  Fetch = False
  Dim http, stm, body
  On Error Resume Next
  Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
  If Err.Number <> 0 Then Err.Clear : Set http = CreateObject("WinHttp.WinHttpRequest.5.1")
  On Error GoTo 0

  On Error Resume Next
  http.setTimeouts 6000, 6000, 12000, 25000
  http.Open "GET", url, False
  http.setRequestHeader "User-Agent", "Mozilla/5.0"
  http.Send
  If Err.Number <> 0 Then
    Err.Clear
    On Error GoTo 0
    Exit Function
  End If
  If http.Status <> 200 Then
    On Error GoTo 0
    Exit Function
  End If
  body = http.ResponseBody
  If IsEmpty(body) Then
    On Error GoTo 0
    Exit Function
  End If

  Set stm = CreateObject("ADODB.Stream")
  stm.Type = 1
  stm.Open
  stm.Write body
  stm.SaveToFile dstPath, 2
  stm.Close
  On Error GoTo 0

  If fso.FileExists(dstPath) Then
    If fso.GetFile(dstPath).Size > 0 Then Fetch = True
  End If
End Function

' ---------- 7. download with fallback ----------
EnsureFolder root

If useHta Then
  WriteProgressHTA
  WriteStatus "PROG|0|" & nReq & "|" & U("\u6b63\u5728\u51c6\u5907\u2026")
  htaCmd = """" & mshtaPath & """" & " " & """" & htaPath & """"
  shell.Run htaCmd, 1, False
  WScript.Sleep 700
End If

Dim i, j, rel, dstPath, url, ok, okCount, failed
okCount = 0
failed = ""

For i = 0 To UBound(files)
  rel = Replace(files(i), "/", "\")
  dstPath = root & "\" & rel
  EnsureFolder fso.GetParentFolderName(dstPath)

  If useHta Then WriteStatus "PROG|" & (i + 1) & "|" & nReq & "|" & U("\u6b63\u5728\u4e0b\u8f7d") & " (" & (i + 1) & "/" & nReq & "): " & files(i)

  ok = False
  For j = 0 To UBound(bases)
    url = bases(j) & files(i)
    If Fetch(url, dstPath) Then
      ok = True
      Exit For
    End If
  Next

  If Not ok Then
    WScript.Sleep 800
    If Fetch(bases(0) & files(i), dstPath) Then ok = True
  End If

  If ok Then
    okCount = okCount + 1
  Else
    failed = failed & "  - " & files(i) & vbCrLf
  End If
Next

' ---------- 8. report / launch ----------
If okCount < nReq Then
  If useHta Then
    WriteStatus "ERROR|" & U("\u4e0b\u8f7d\u4e0d\u5b8c\u6574") & " " & okCount & " / " & nReq & " " & U("\u4e2a\u6587\u4ef6\u3002\u7f3a\u5c11") & ": " & Replace(failed, vbCrLf, " ")
    WScript.Sleep 2500
  Else
    MsgBox U("\u5b89\u88c5\u672a\u5b8c\u6210") & ": " & okCount & " / " & nReq & " " & U("\u4e2a\u6587\u4ef6\u4e0b\u8f7d\u6210\u529f\u3002") & vbCrLf & vbCrLf & _
           U("\u7f3a\u5c11") & ":" & vbCrLf & failed, 48, U("\u0054\u0075\u0072\u0062\u006f\u0057\u0061\u0072\u0070\u0020\u6865\u63a5\u0020\u002d\u0020\u4e0b\u8f7d\u5931\u8d25")
  End If
  WScript.Quit 1
End If

If Not fso.FileExists(root & "\auto-connect-bridges.ps1") Then
  If useHta Then
    WriteStatus "ERROR|" & U("\u7f3a\u5c11\u542f\u52a8\u811a\u672c\u0020\u0061\u0075\u0074\u006f\u002d\u0063\u006f\u006e\u006e\u0065\u0063\u0074\u002d\u0062\u0072\u0069\u0064\u0067\u0065\u0073\u002e\u0070\u0073\u0031")
    WScript.Sleep 2500
  Else
    MsgBox U("\u7f3a\u5c11\u542f\u52a8\u811a\u672c\u0020\u0061\u0075\u0074\u006f\u002d\u0063\u006f\u006e\u006e\u0065\u0063\u0074\u002d\u0062\u0072\u0069\u0064\u0067\u0065\u0073\u002e\u0070\u0073\u0031"), 48, U("\u0054\u0075\u0072\u0062\u006f\u0057\u0061\u0072\u0070\u0020\u6865\u63a5")
  End If
  WScript.Quit 1
End If

shell.CurrentDirectory = root

Dim cmd
cmd = """" & ps & """ -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ _
      & root & "\auto-connect-bridges.ps1"""

If useHta Then WriteStatus "PROG|" & nReq & "|" & nReq & "|" & U("\u6b63\u5728\u6fc0\u6d3b\u0020\u0057\u0069\u0046\u0069\u0020\u002f\u0020\u84dd\u7259\u5e76\u542f\u52a8\u6865\u63a5\u2026")

shell.Run cmd, 0, False

If useHta Then
  WScript.Sleep 4500
  WriteStatus "DONE|" & U("\u5b89\u88c5\u5b8c\u6210\uff01\u6865\u63a5\u6b63\u5728\u540e\u53f0\u8fd0\u884c\uff08\u0042\u004c\u0045\u003a\u0038\u0037\u0036\u0036\u0020\u002f\u0020\u004e\u0045\u0054\u003a\u0038\u0037\u0036\u0037\uff09\u3002")
Else
  MsgBox U("\u5b89\u88c5\u5b8c\u6210\u3002\u6865\u63a5\u6b63\u5728\u540e\u53f0\u8fd0\u884c\uff08\u0042\u004c\u0045\u003a\u0038\u0037\u0036\u0036\u0020\u002f\u0020\u004e\u0045\u0054\u003a\u0038\u0037\u0036\u0037\uff09\u3002"), 64, U("\u0054\u0075\u0072\u0062\u006f\u0057\u0061\u0072\u0070\u0020\u6865\u63a5")
End If
