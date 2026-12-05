// Local HTTP bridge for the TurboWarp network extension.
// One long-lived PowerShell worker serves every request, so no process is
// spawned per call (spawning PowerShell is what flashes a console window).
'use strict';
const http = require('node:http');
const path = require('node:path');
const fs = require('node:fs');
const { Worker } = require('./worker.js');

const PORT = Number(process.argv[2] || 8767);
const HELPER = path.join(__dirname, 'network.ps1');
const WORKER = path.join(__dirname, 'worker.ps1');
const ALLOWED = new Set(['status','wlan','eth','internet','ipv4','quality','wifi-on','wifi-off','enable-wifi','disable-wifi','enable-eth','disable-eth']);
const READ_ONLY = new Set(['status','wlan','eth','internet','ipv4','quality']);

const CACHE = new Map();
const CACHE_TTL = 1500;
const worker = new Worker(WORKER);
worker.start();

function run(action, timeoutMs) {
  if (!ALLOWED.has(action)) return Promise.resolve({ ok: false, reason: 'invalid action' });
  if (!fs.existsSync(HELPER)) return Promise.resolve({ ok: false, reason: 'missing helper' });
  if (READ_ONLY.has(action)) {
    const hit = CACHE.get(action);
    if (hit && (Date.now() - hit.t) < CACHE_TTL) return Promise.resolve(hit.v);
  }
  // Build a one-liner that dot-sources nothing and just calls the helper.
  const cmd = "& '" + HELPER.replace(/'/g, "''") + "' -Action '" + action + "'";
  return worker.exec(cmd, timeoutMs || 30000).then((res) => {
    if (!res.ok) return { ok: false, reason: res.reason };
    const text = String(res.text || '').trim();
    if (!text) return { ok: false, reason: 'no output' };
    let out;
    try {
      const last = text.split(/\r?\n/).filter((l) => l.trim().startsWith('{')).pop() || text;
      out = JSON.parse(last);
    } catch (e) { out = { ok: false, reason: 'unparsable output' }; }
    if (READ_ONLY.has(action)) CACHE.set(action, { t: Date.now(), v: out });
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
    if (route === '/') { send(res, 200, { ok: true, bridge: 'network', pid: process.pid }); return; }
    const action = route.slice(1);
    if (ALLOWED.has(action)) { send(res, 200, await run(action, (action === 'internet' || action === 'status') ? 60000 : 30000)); return; }
    send(res, 404, { ok: false, reason: 'no such route: ' + route });
  } catch (e) { send(res, 500, { ok: false, reason: e && e.message ? e.message : String(e) }); }
}).listen(PORT, '127.0.0.1', () => console.log('tw-net bridge on ' + PORT + ' (persistent worker)'));

process.on('exit', () => worker.stop());
process.on('SIGINT', () => { worker.stop(); process.exit(0); });