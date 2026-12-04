// Local HTTP bridge for the TurboWarp BLE extension.
//
// TurboWarp runs as a browser page, so it cannot call WinRT directly. This
// bridge exposes the Windows Bluetooth radio and BLE advertisement APIs over
// 127.0.0.1 so extension blocks can call them with fetch().
//
//   node server.js [port]        (default 8766)
//
// Endpoints (all JSON, CORS-open because TurboWarp loads from file://):
//   GET  /status          -> { ok, radio: {state}, devices: n }
//   GET  /radio/on
//   GET  /radio/off
//   GET  /scan?seconds=5  -> { ok, devices: [{address,name,rssi}] }
//   GET  /devices         -> paired/known BLE devices from Windows
//
// WinRT has no Node binding here, so each call shells out to Windows
// PowerShell 5.1 (pwsh 7 cannot do WinRT interop on this build).

'use strict';

const http = require('node:http');
const { execFile } = require('node:child_process');
const path = require('node:path');
const fs = require('node:fs');

const PORT = Number(process.argv[2] || 8766);
const PS = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe');
const SCRIPT_DIR = __dirname;

/** Run one of the WinRT helper scripts and parse its JSON output. */
function runWinRt(scriptName, timeoutMs) {
  return new Promise((resolve) => {
    const file = path.join(SCRIPT_DIR, scriptName);
    if (!fs.existsSync(file)) {
      resolve({ ok: false, reason: `missing helper: ${scriptName}` });
      return;
    }
    execFile(
      PS,
      ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', file],
      { timeout: timeoutMs || 30000, windowsHide: true, maxBuffer: 4 * 1024 * 1024 },
      (err, stdout, stderr) => {
        const text = String(stdout || '').trim();
        if (!text) {
          resolve({ ok: false, reason: (err && err.message) || String(stderr || 'no output') });
          return;
        }
        // The helper prints one JSON document as its last line.
        const lines = text.split(/\r?\n/).filter((l) => l.trim().startsWith('{'));
        const last = lines.length ? lines[lines.length - 1] : text;
        try {
          resolve(JSON.parse(last));
        } catch {
          resolve({ ok: false, reason: `unparsable output: ${last.slice(0, 200)}` });
        }
      },
    );
  });
}

const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-headers': 'content-type',
  'access-control-allow-methods': 'GET,POST,OPTIONS',
  'cache-control': 'no-store',
};

function send(res, status, body) {
  const text = JSON.stringify(body);
  res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', ...CORS });
  res.end(text);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://127.0.0.1:${PORT}`);
  const route = url.pathname.replace(/\/+$/, '') || '/';

  if (req.method === 'OPTIONS') {
    res.writeHead(204, CORS);
    res.end();
    return;
  }

  try {
    if (route === '/status' || route === '/') {
      const radio = await runWinRt('radio-status.ps1', 15000);
      send(res, 200, { ok: true, bridge: true, radio });
      return;
    }
    if (route === '/radio/on' || route === '/radio/off') {
      const on = route.endsWith('on');
      const out = await runWinRt(on ? 'radio-on.ps1' : 'radio-off.ps1', 20000);
      send(res, 200, out);
      return;
    }
    if (route === '/scan') {
      const seconds = Math.max(1, Math.min(30, Number(url.searchParams.get('seconds') || 5)));
      const out = await runWinRt('scan.ps1', (seconds + 20) * 1000);
      send(res, 200, out);
      return;
    }
    if (route === '/devices') {
      const out = await runWinRt('devices.ps1', 25000);
      send(res, 200, out);
      return;
    }
    send(res, 404, { ok: false, reason: 'no such route: ' + route });
  } catch (error) {
    send(res, 500, { ok: false, reason: error && error.message ? error.message : String(error) });
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`BLE bridge listening on http://127.0.0.1:${PORT}`);
});