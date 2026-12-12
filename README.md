# TurboWarp Network Bridge
# Just me use if you want use please change the code for use

TurboWarp network extension + local Windows bridge installer.

## Load extension in TurboWarp (URL)

In TurboWarp: + -> Custom Extension -> URL, paste:

```
https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/turbowarp-net/extension.js
```

Tick "Run extension without sandbox" -> Load. A green "网络管理" category appears.

## One-click install the whole bridge bundle on a user's PC (recommended)

On the user's Windows PC, run in an Administrator PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/install.ps1 | iex"
```

This downloads all files to `%USERPROFILE%\TurboWarpBridge\`, registers auto-start task `TurboWarpAutoConnect` (logon + every 5 min), and starts Bluetooth, WiFi, and both bridges (ports 8766/8767).

## Direct file URLs

- extension.js: https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/turbowarp-net/extension.js
- install.ps1: https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/install.ps1
- auto-connect-bridges.ps1: https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/auto-connect-bridges.ps1
- auto-connect-bridges.vbs: https://raw.githubusercontent.com/linkshu-hub/turbowarp-network-bridge/main/auto-connect-bridges.vbs

## Requirements

- Windows 10/11 with Node.js at `C:\Program Files\nodejs\node.exe`
- Run installer as admin to register the scheduled task
- Extension must run unsandboxed to reach the local bridge

## Uninstall

```powershell
Unregister-ScheduledTask -TaskName TurboWarpAutoConnect -Confirm:$false
Remove-Item "$env:USERPROFILE\TurboWarpBridge" -Recurse -Force
```
