/**
 * Network extension for TurboWarp (unsandboxed).
 * Blocks expose Windows network state/control via the local bridge at 127.0.0.1:8767.
 * Install: + -> Custom Extension -> File -> select this file -> tick "Run extension without sandbox".
 */
(function (Scratch) {
  'use strict';
  if (!Scratch.extensions.unsandboxed) {
    throw new Error('Network extension must run without sandbox. Tick "Run extension without sandbox".');
  }
  var BRIDGE='http://127.0.0.1:8767';
  var cache={};
  var lastError='';

  function call(action){
    var ctrl=typeof AbortController!=='undefined'?new AbortController():null;
    var opts={cache:'no-store'};
    var timer=null;
    if(ctrl){opts.signal=ctrl.signal;timer=setTimeout(function(){ctrl.abort()},70000)}
    return fetch(BRIDGE+'/'+action,opts).then(function(r){
      if(timer)clearTimeout(timer);
      if(!r.ok)throw new Error('bridge HTTP '+r.status);
      return r.json();
    }).catch(function(e){if(timer)clearTimeout(timer);lastError=(e&&e.message)||String(e);throw e});
  }
  function refresh(field){
    return call(field==='status'?'status':field).then(function(d){cache[field]=d;return d});
  }
  function val(field,key,def){
    var d=cache[field]||{};
    if(key.indexOf('.')>=0){var p=key.split('.');var v=d;for(var i=0;i<p.length;i++){v=v&&v[p[i]]}return v===undefined||v===null?def:v}
    var x=d[key];return x===undefined||x===null?def:x;
  }
  function yn(v){return v?'开':'关'}
  function bool(v){return v===true||v==='true'||v===1||v==='on'}
  function str(v){return v===undefined||v===null?'':String(v)}
  function num(v){var n=Number(v);return isNaN(n)?0:n}

  class NetExtension {
    getInfo(){
      return {
        id:'windowsnet',name:'网络管理 (v2)',color1:'#1a8f5a',color2:'#147047',color3:'#0e5235',
        blocks:[
          {opcode:'bridgeOk',blockType:Scratch.BlockType.BOOLEAN,text:'网络桥已连接?'},
          {opcode:'refresh',blockType:Scratch.BlockType.COMMAND,text:'刷新网络状态'},

          {opcode:'internetOn',blockType:Scratch.BlockType.BOOLEAN,text:'已连接互联网?'},
          {opcode:'gateway',blockType:Scratch.BlockType.REPORTER,text:'默认网关'},
          {opcode:'dnsOk',blockType:Scratch.BlockType.BOOLEAN,text:'DNS 可用?'},

          {opcode:'wifiPresent',blockType:Scratch.BlockType.BOOLEAN,text:'存在无线网卡?'},
          {opcode:'wifiRadio',blockType:Scratch.BlockType.BOOLEAN,text:'WiFi 开关已开?'},
          {opcode:'wifiConnected',blockType:Scratch.BlockType.BOOLEAN,text:'WiFi 已连接?'},
          {opcode:'wifiOn',blockType:Scratch.BlockType.COMMAND,text:'打开 WiFi 开关'},
          {opcode:'wifiOff',blockType:Scratch.BlockType.COMMAND,text:'关闭 WiFi 开关'},
          {opcode:'wifiEnable',blockType:Scratch.BlockType.COMMAND,text:'启用无线网卡'},
          {opcode:'wifiDisable',blockType:Scratch.BlockType.COMMAND,text:'禁用无线网卡'},
          {opcode:'wifiSsid',blockType:Scratch.BlockType.REPORTER,text:'当前 WiFi 名称(SSID)'},
          {opcode:'wifiSignal',blockType:Scratch.BlockType.REPORTER,text:'WiFi 信号强度 (%)'},
          {opcode:'wifiQuality',blockType:Scratch.BlockType.REPORTER,text:'WiFi 质量'},
          {opcode:'wifiIp',blockType:Scratch.BlockType.REPORTER,text:'WiFi IPv4 地址'},

          {opcode:'ethPresent',blockType:Scratch.BlockType.BOOLEAN,text:'存在以太网?'},
          {opcode:'ethConnected',blockType:Scratch.BlockType.BOOLEAN,text:'以太网已连接?'},
          {opcode:'ethEnable',blockType:Scratch.BlockType.COMMAND,text:'启用以太网'},
          {opcode:'ethDisable',blockType:Scratch.BlockType.COMMAND,text:'禁用以太网'},
          {opcode:'ethQuality',blockType:Scratch.BlockType.REPORTER,text:'以太网质量'},
          {opcode:'ethLink',blockType:Scratch.BlockType.REPORTER,text:'以太网链路速度 (Mbps)'},
          {opcode:'ethIp',blockType:Scratch.BlockType.REPORTER,text:'以太网 IPv4 地址'},

          {opcode:'ipv4List',blockType:Scratch.BlockType.REPORTER,text:'所有 IPv4 地址'},
          {opcode:'ipv4At',blockType:Scratch.BlockType.REPORTER,text:'第 [N] 个 IPv4 地址',arguments:{N:{type:Scratch.ArgumentType.NUMBER,defaultValue:1}}},
          {opcode:'ipv4Count',blockType:Scratch.BlockType.REPORTER,text:'IPv4 地址数量'},
          {opcode:'lastError',blockType:Scratch.BlockType.REPORTER,text:'网络插件最后错误'}
        ]
      };
    }
    bridgeOk(){
      var now=Date.now();
      if(cache.__okAt&&(now-cache.__okAt)<1500)return cache.__okVal;
      return call('status').then(function(d){
        cache.status=d;cache.__okAt=Date.now();cache.__okVal=bool(d&&d.ok);return cache.__okVal;
      }).catch(function(e){
        lastError=(e&&e.message)||String(e);
        cache.__okAt=Date.now();cache.__okVal=false;return false;
      });
    }
    refresh(){
      cache.__okAt=0;
      return refresh('status').then(function(){cache.__okAt=Date.now();cache.__okVal=true;return true}).catch(function(){return false});
    }
    internetOn(){return bool(val('status','internet.hasInternet',false))}
    gateway(){return str(val('status','internet.gateway',''))}
    dnsOk(){return bool(val('status','internet.dnsWorking',false))}
    wifiPresent(){return bool(val('status','wifi.present',false))}
    wifiRadio(){return bool(val('status','wifi.radio',false))}
    wifiConnected(){return bool(val('status','wifi.connected',false))}
    wifiOn(){return call('wifi-on').then(function(){return refresh('status')}).catch(function(){})}
    wifiOff(){return call('wifi-off').then(function(){return refresh('status')}).catch(function(){})}
    wifiEnable(){return call('enable-wifi').then(function(){return refresh('status')}).catch(function(){})}
    wifiDisable(){return call('disable-wifi').then(function(){return refresh('status')}).catch(function(){})}
    wifiSsid(){return str(val('status','wifi.ssid',''))}
    wifiSignal(){return num(val('status','wifi.signal',0))}
    wifiQuality(){return refresh('quality').then(function(d){return str(d.wifi||'unknown')}).catch(function(){return 'error'})}
    wifiIp(){return str(val('status','wifi.ipv4',''))}
    ethPresent(){return bool(val('status','ethernet.present',false))}
    ethConnected(){return bool(val('status','ethernet.connected',false))}
    ethEnable(){return call('enable-eth').then(function(){return refresh('status')}).catch(function(){})}
    ethDisable(){return call('disable-eth').then(function(){return refresh('status')}).catch(function(){})}
    ethQuality(){return refresh('quality').then(function(d){return str(d.ethernet||'unknown')}).catch(function(){return 'error'})}
    ethLink(){return num(val('status','ethernet.linkMbps',0))}
    ethIp(){return str(val('status','ethernet.ipv4',''))}
    ipv4List(){var a=cache.status&&cache.status.ipv4||[];return a.join('\n')}
    ipv4At(args){var a=cache.status&&cache.status.ipv4||[];var i=Math.max(1,num(args.N))-1;return str(a[i])}
    ipv4Count(){var a=cache.status&&cache.status.ipv4||[];return a.length}
    lastError(){return lastError}
  }
  Scratch.extensions.register(new NetExtension());
})(Scratch);