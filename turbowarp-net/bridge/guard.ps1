$ErrorActionPreference='SilentlyContinue'
$dir='C:\Users\Administrator\Documents\deepseek-harness\default-workspace\turbowarp-net\bridge'
$node='C:\Program Files\nodejs\node.exe'
$logDir=Join-Path $env:LOCALAPPDATA 'TurboWarpNetBridge'
if(-not(Test-Path $logDir)){New-Item -ItemType Directory -Path $logDir -Force|Out-Null}
$log=Join-Path $logDir 'guard.log'
function L($m){try{Add-Content $log ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss')+'  '+$m) -Encoding UTF8}catch{}}
$listen=Get-NetTCPConnection -LocalPort 8767 -State Listen -EA SilentlyContinue
if($listen){exit 0}
try{$p=Invoke-WebRequest 'http://127.0.0.1:8767/status' -UseBasicParsing -TimeoutSec 3;if($p.StatusCode -eq 200){exit 0}}catch{}
L 'network bridge down; starting'
try{Start-Process -FilePath $node -ArgumentList @((Join-Path $dir 'server.js'),'8767') -WorkingDirectory $dir -WindowStyle Hidden}catch{L ('start failed: '+$_.Exception.Message)}