param([string]$Action)
$ErrorActionPreference='SilentlyContinue'
try {
  if (-not ('Win32ConsoleNet' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Win32ConsoleNet {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
'@
  }
  $h=[Win32ConsoleNet]::GetConsoleWindow()
  if ($h -ne [IntPtr]::Zero) { [Win32ConsoleNet]::ShowWindow($h,0)|Out-Null }
} catch {}
function J($o){ $o|ConvertTo-Json -Depth 6 -Compress }
function EthA { Get-NetAdapter -IncludeHidden -EA SilentlyContinue | Where-Object {$_.PhysicalMediaType -eq '802.3' -and -not $_.Virtual -and $_.InterfaceDescription -notmatch 'Kernel Debug|WAN Miniport'} | Select-Object -First 1 }
function WlanA { Get-NetAdapter -IncludeHidden -EA SilentlyContinue | Where-Object {$_.PhysicalMediaType -eq 'Native 802.11' -and -not $_.Virtual -and $_.InterfaceDescription -notmatch 'WAN Miniport'} | Select-Object -First 1 }
function Speed($t){ if(-not $t){return 0}; $m=[regex]::Match([string]$t,'([0-9\.]+)\s*(K|M|G)?','IgnoreCase'); if(-not $m.Success){return 0}; $n=[double]::Parse($m.Groups[1].Value,[Globalization.CultureInfo]::InvariantCulture); switch($m.Groups[2].Value.ToUpper()){'K'{$n=$n*0.001}'G'{$n=$n*1000}}; [math]::Round($n,2) }
function IPv4Of($a){ if(-not $a){return ''}; Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -EA SilentlyContinue | Where-Object {$_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*'} | Select-Object -First 1 -EA SilentlyContinue | ForEach-Object {$_.IPAddress} }
function GW { Get-NetRoute -DestinationPrefix '0.0.0.0/0' -EA SilentlyContinue | Where-Object {$_.NextHop -ne '0.0.0.0'} | Sort-Object RouteMetric | Select-Object -First 1 -EA SilentlyContinue | ForEach-Object {$_.NextHop} }
function DHCPOf($a){ if(-not $a){return $false}; $c=Get-NetIPConfiguration -InterfaceIndex $a.ifIndex -EA SilentlyContinue; [bool]($c.IPv4Settings -and $c.IPv4Settings.PrefixOrigin -eq 'Dhcp') }
function DNSOf($a){ if(-not $a){return @()}; @(Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -EA SilentlyContinue | ForEach-Object {$_.ServerAddresses}) }
function Wlan {
  $w=WlanA
  $r=[ordered]@{present=[bool]$w;adapter='';radioHardware='off';radioSoftware='off';state='unknown';ssid='';bssid='';channel=0;radioType='';auth='';signal=0;rxMbps=0;txMbps=0;profile='';ipv4='';error=''}
  if(-not $w){$r.error='no wireless adapter';return $r}
  $r.adapter=$w.Name
  $r.ipv4=IPv4Of $w
  $r.rxMbps=Speed $w.LinkSpeed
  $r.txMbps=$r.rxMbps
  $r.state=if($w.Status -eq 'Up'){'connected'}else{$w.Status}
  $prof=Get-NetConnectionProfile -InterfaceIndex $w.ifIndex -EA SilentlyContinue
  if($prof){$r.ssid=$prof.Name;$r.profile=$prof.Name}
  $r.radioHardware='on';$r.radioSoftware='on'
  $oldcp = chcp 437 2>&1 | Out-String
  $raw = netsh wlan show interfaces 2>&1 | Out-String
  if($oldcp -match '[0-9]+'){ $cpnum=($oldcp -replace '[^0-9]',''); if($cpnum){ chcp $cpnum 2>&1 | Out-Null } }
  if($raw -match 'not running|not found|WWANCFG'){$r.error='WLAN AutoConfig service not running';return $r}
  foreach($line in ($raw -split [char]10)){
    if($line -match 'Signal\s*:\s*([0-9]+)%'){$r.signal=[int]$matches[1]}
    elseif($line -match 'BSSID\s*:\s*([0-9a-fA-F:]+)'){$r.bssid=$matches[1]}
    elseif($line -match 'Channel\s*:\s*([0-9]+)'){$r.channel=[int]$matches[1]}
    elseif($line -match 'Radio type\s*:\s*(.+)'){$r.radioType=$matches[1].Trim()}
    elseif($line -match 'Authentication\s*:\s*(.+)'){$r.auth=$matches[1].Trim()}
    elseif($line -match 'Hardware On'){$r.radioHardware='on'}
    elseif($line -match 'Hardware Off'){$r.radioHardware='off'}
    elseif($line -match 'Software On'){$r.radioSoftware='on'}
    elseif($line -match 'Software Off'){$r.radioSoftware='off'}
  }
  return $r
}

function Eth {
  $e=EthA
  $r=[ordered]@{present=[bool]$e;adapter='';description='';state='unknown';linkMbps=0;duplex='';mac='';ipv4='';dhcp=$false;dns=@();sentBytes=0;receivedBytes=0;packetErrors=0;discarded=0;error=''}
  if(-not $e){$r.error='no ethernet adapter';return $r}
  $r.adapter=$e.Name;$r.description=$e.InterfaceDescription;$r.state=$e.Status;$r.linkMbps=Speed $e.LinkSpeed;$r.mac=$e.MacAddress;$r.ipv4=IPv4Of $e;$r.dhcp=DHCPOf $e;$r.dns=DNSOf $e
  $st=Get-NetAdapterStatistics -Name $e.Name -EA SilentlyContinue
  if($st){$r.sentBytes=[int64]$st.SentBytes;$r.receivedBytes=[int64]$st.ReceivedBytes;$r.packetErrors=[int64]($st.OutboundPacketErrors+$st.ReceivedPacketErrors);$r.discarded=[int64]($st.OutboundDiscardedPackets+$st.ReceivedDiscardedPackets)}
  $adv=Get-NetAdapterAdvancedProperty -Name $e.Name -DisplayName 'Duplex' -EA SilentlyContinue
  if($adv){$r.duplex=$adv.DisplayValue}
  return $r
}
function Internet {
  $g=GW; $gw=$false
  if($g){$gw=Test-Connection -ComputerName $g -Count 1 -Quiet -EA SilentlyContinue}
  $dns=$false
  try{$dns=(Resolve-DnsName -Name 'www.microsoft.com' -Type A -EA Stop | Select-Object -First 1) -ne $null}catch{}
  $net=$false
  try{$net=Test-NetConnection -ComputerName 'www.microsoft.com' -Port 80 -InformationLevel Quiet -WarningAction SilentlyContinue -EA Stop}catch{}
  return [ordered]@{hasInternet=[bool]$net;gateway=$g;gatewayReachable=[bool]$gw;dnsWorking=$dns;method='gateway ICMP + DNS resolve + TCP:80'}
}
function SetAdapter($which,$on){
  $a=if($which -eq 'wifi'){WlanA}else{EthA}
  if(-not $a){return [ordered]@{ok=$false;reason="no adapter for $which"}}
  try{
    if($on){Enable-NetAdapter -InputObject $a -Confirm:$false -EA Stop}else{Disable-NetAdapter -InputObject $a -Confirm:$false -EA Stop}
    Start-Sleep -Milliseconds 800
    $now=Get-NetAdapter -InterfaceIndex $a.ifIndex -EA SilentlyContinue
    return [ordered]@{ok=$true;adapter=$a.Name;enabled=[bool]($now.Status -ne 'Disabled')}
  }catch{return [ordered]@{ok=$false;reason=$_.Exception.Message}}
}
function SetRadio($on){
  if(-not (WlanA)){return [ordered]@{ok=$false;reason='no wireless adapter'}}
  try{
    $t=[Windows.Devices.Radios.Radio,Windows.Foundation,ContentType=WindowsRuntime]
    $all=$t::GetRadiosAsync().AsTask().GetAwaiter().GetResult()
    $radio=$all|Where-Object {$_.Kind -eq 1}|Select-Object -First 1
    if($radio){
      $s=if($on){[Windows.Devices.Radios.RadioState,Windows.Foundation,ContentType=WindowsRuntime]::On}else{[Windows.Devices.Radios.RadioState,Windows.Foundation,ContentType=WindowsRuntime]::Off}
      $radio.SetStateAsync($s).AsTask().GetAwaiter().GetResult()
      return [ordered]@{ok=$true;method='WinRT';state=if($on){'on'}else{'off'}}
    }
  }catch{}
  try{
    $v=if($on){'yes'}else{'no'}
    $o=netsh wlan set radiostate $v 2>&1|Out-String
    if($o -match 'not found|error|fail'){return [ordered]@{ok=$false;reason=$o.Trim()}}
    return [ordered]@{ok=$true;method='netsh';state=if($on){'on'}else{'off'}}
  }catch{return [ordered]@{ok=$false;reason=$_.Exception.Message}}
}
switch(($Action -join '').ToLowerInvariant()){
  'wlan'{J (Wlan)}
  'eth'{J (Eth)}
  'internet'{J (Internet)}
  'ipv4'{
    $all=@()
    Get-NetIPAddress -AddressFamily IPv4 -EA SilentlyContinue|Where-Object {$_.IPAddress -ne '127.0.0.1'}|ForEach-Object {$all+=[ordered]@{address=$_.IPAddress;prefix=$_.PrefixLength;adapter=$_.InterfaceAlias}}
    J ([ordered]@{addresses=$all;gateway=(GW);dns=(DNSOf (EthA))})
  }
  'quality'{
    $w=Wlan;$e=Eth
    $sq=if($w.signal -ge 80){'excellent'}elseif($w.signal -ge 60){'good'}elseif($w.signal -ge 40){'fair'}elseif($w.signal -gt 0){'poor'}else{'none'}
    $eq=if($e.state -ne 'Up'){'down'}elseif($e.linkMbps -ge 900 -and $e.packetErrors -eq 0){'excellent'}elseif($e.linkMbps -ge 90 -and $e.packetErrors -eq 0){'good'}elseif($e.linkMbps -ge 10){'fair'}else{'poor'}
    J ([ordered]@{wifi=$sq;wifiSignal=$w.signal;wifiRx=$w.rxMbps;wifiTx=$w.txMbps;ethernet=$eq;ethLink=$e.linkMbps;ethErrors=$e.packetErrors})
  }
  'enable-wifi'{J (SetAdapter 'wifi' $true)}
  'disable-wifi'{J (SetAdapter 'wifi' $false)}
  'enable-eth'{J (SetAdapter 'eth' $true)}
  'disable-eth'{J (SetAdapter 'eth' $false)}
  'wifi-on'{J (SetRadio $true)}
  'wifi-off'{J (SetRadio $false)}
  'status'{
    $w=Wlan;$e=Eth;$i=Internet
    $ips=@(Get-NetIPAddress -AddressFamily IPv4 -EA SilentlyContinue|Where-Object {$_.IPAddress -ne '127.0.0.1'}|ForEach-Object {$_.IPAddress})
    J ([ordered]@{ok=$true;wifi=[ordered]@{present=$w.present;enabled=($w.state -ne 'unknown' -and $w.error -eq '');connected=($w.state -eq 'connected');ssid=$w.ssid;signal=$w.signal;ipv4=$w.ipv4;radio=($w.radioHardware -eq 'on' -and $w.radioSoftware -eq 'on')};ethernet=[ordered]@{present=$e.present;connected=($e.state -eq 'Up');linkMbps=$e.linkMbps;ipv4=$e.ipv4};internet=[ordered]@{hasInternet=$i.hasInternet;gateway=$i.gateway;dnsWorking=$i.dnsWorking};ipv4=$ips})
  }
  default{J ([ordered]@{ok=$false;reason="unknown action: $Action"})}
}