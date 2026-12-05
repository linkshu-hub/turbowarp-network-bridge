// Local HTTP bridge for the TurboWarp BLE extension.
// One long-lived PowerShell worker serves every request, so no PowerShell
// process is spawned per call (spawning PowerShell flashes a console window).
'use strict';
const http = require('node:http');
const path = require('node:path');
const fs = require('node:fs');
const { Worker } = require('./worker.js');

const PORT = Number(process.argv[2] || 8766);
const SCRIPT_DIR = __dirname;
const WORKER = path.join(SCRIPT_DIR, 'worker.ps1');
const READ_ONLY = new Set(['radio-status.ps1', 'devices.ps1']);
const CACHE = new Map();
const CACHE_TTL = 1500;

const worker = new Worker(WORKER);
worker.start();

function runWinRt(scriptName, timeoutMs) {
  if (!READ_ONLY.has(scriptName)) {
    const file = path.join(SCRIPT_DIR, scriptName);
    if (!fs.existsSync(file)) return Promise.resolve({ ok: false, reason: 'missing helper: ' + scriptName });
  } else {
    const hit = CACHE.get(scriptName);
    if (hit && (Date.now() - hit.t) < CACHE_TTL) return Promise.resolve(hit.v);
  }
  const file = path.join(SCRIPT_DIR, scriptName);
  if (!fs.existsSync(file)) return Promise.resolve({ ok: false, reason: 'missing helper: ' + scriptName });
  const cmd = "& '" + file.replace(/'/g, "''") + "'";
  return worker.exec(cmd, timeoutMs || 30000).then((res) => {
    if (!res.ok) return { ok: false, reason: res.reason };
    const text = String(res.text || '').trim();
    if (!text) return { ok: false, reason: 'no output' };
    let out;
    try {
      const lines = text.split(/\r?\n/).filter((l) => l.trim().startsWith('{'));
      const last = lines.length ? lines[lines.length - 1] : text;
      out = JSON.parse(last);
    } catch (e) { out = { ok: false, reason: 'unparsable output' }; }
    if (READ_ONLY.has(scriptName)) CACHE.set(scriptName, { t: Date.now(), v: out });
    return out;
  });
}

const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type', 'access-control-allow-methods': 'GET,POST,OPTIONS', 'cache-control': 'no-store' };
function send(res, status, body) { res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', ...CORS }); res.end(JSON.stringify(body)); }

http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', 'http://127.0.0.1:' + PORT);
  if (req.method === 'OPTIONS') { res.writeHead(204, CORS); res.end(); return; }
  const route = url.pathname.replace(/\/+$/, '') || '/';
  try {
    if (route === '/status' || route === '/') {
      const radio = await runWinRt('radio-status.ps1', 15000);
      send(res, 200, { ok: true, bridge: true, radio });
      return;
    }
    if (route === '/radio/on' || route === '/radio/off') {
      const on = route.endsWith('on');
      send(res, 200, await runWinRt(on ? 'radio-on.ps1' : 'radio-off.ps1', 20000));
      return;
    }
    if (route === '/scan') {
      const seconds = Math.max(1, Math.min(30, Number(url.searchParams.get('seconds') || 5)));
      send(res, 200, await runWinRt('scan.ps1', (seconds + 20) * 1000));
      return;
    }
    if (route === '/devices') {
      send(res, 200, await runWinRt('devices.ps1', 25000));
      return;
    }
    send(res, 404, { ok: false, reason: 'no such route: ' + route });
  } catch (e) { send(res, 500, { ok: false, reason: e && e.message ? e.message : String(e) }); }
}).listen(PORT, '127.0.0.1', () => console.log('BLE bridge on ' + PORT + ' (persistent worker)'));

process.on('exit', () => worker.stop());
process.on('SIGINT', () => { worker.stop(); process.exit(0); });