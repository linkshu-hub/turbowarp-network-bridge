// Local HTTP bridge for the TurboWarp network extension.
// TurboWarp runs in a browser sandbox; this bridge exposes Windows network
// state/control over 127.0.0.1:8767 via a hidden PowerShell helper.
'use strict';
const http=require('node:http');
const {execFile}=require('node:child_process');
const path=require('node:path');
const fs=require('node:fs');
const PORT=Number(process.argv[2]||8767);
const PS=path.join(process.env.SystemRoot||'C:\\Windows','System32','WindowsPowerShell','v1.0','powershell.exe');
const HELPER=path.join(__dirname,'network.ps1');
const ALLOWED=new Set(['status','wlan','eth','internet','ipv4','quality','wifi-on','wifi-off','enable-wifi','disable-wifi','enable-eth','disable-eth']);
function run(action,timeoutMs){
  return new Promise((resolve)=>{
    if(!ALLOWED.has(action)){resolve({ok:false,reason:'invalid action'});return}
    if(!fs.existsSync(HELPER)){resolve({ok:false,reason:'missing helper'});return}
    execFile(PS,['-NoProfile','-NonInteractive','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',HELPER,'-Action',action],
      {timeout:timeoutMs||30000,windowsHide:true,maxBuffer:4*1024*1024},
      (err,stdout,stderr)=>{
        const text=String(stdout||'').trim();
        if(!text){resolve({ok:false,reason:(err&&err.message)||String(stderr||'no output')});return}
        try{const last=text.split(/\r?\n/).filter(l=>l.trim().startsWith('{')).pop()||text;resolve(JSON.parse(last))}
        catch{resolve({ok:false,reason:'unparsable output'})}
      });
  });
}
const CORS={'access-control-allow-origin':'*','access-control-allow-headers':'content-type','access-control-allow-methods':'GET,POST,OPTIONS','cache-control':'no-store'};
function send(res,status,body){res.writeHead(status,{'content-type':'application/json; charset=utf-8',...CORS});res.end(JSON.stringify(body))}
http.createServer(async(req,res)=>{
  const url=new URL(req.url||'/',`http://127.0.0.1:${PORT}`);
  if(req.method==='OPTIONS'){res.writeHead(204,CORS);res.end();return}
  const route=url.pathname.replace(/\/+$/,'')||'/';
  try{
    if(route==='/'||route==='/status'){send(res,200,{ok:true,bridge:'network',...await run('status')});return}
    const action=route.replace(/^\//,'');
    if(ALLOWED.has(action)){send(res,200,await run(action,(action==='internet'||action==='status')?60000:30000));return}
    send(res,404,{ok:false,reason:'no such route: '+route});
  }catch(e){send(res,500,{ok:false,reason:e.message||String(e)})}
}).listen(PORT,'127.0.0.1',()=>console.log('Network bridge listening on http://127.0.0.1:'+PORT));