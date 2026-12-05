// Persistent PowerShell worker manager.
// Keeps ONE long-lived PowerShell process alive and pipes commands to it,
// so no per-request process spawn (and therefore no console flash).
'use strict';
const { spawn } = require('node:child_process');
const path = require('node:path');
const fs = require('node:fs');
const PS = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe');

class Worker {
  constructor(script) {
    this.script = script;
    this.proc = null;
    this.buf = '';
    this.queue = [];
    this.busy = false;
    this.dead = false;
  }
  start() {
    if (this.proc || this.dead) return;
    const args = ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden',
      '-ExecutionPolicy', 'Bypass', '-File', this.script];
    const p = spawn(PS, args, {
      windowsHide: true,
      detached: false,
      stdio: ['pipe', 'pipe', 'ignore'],
      cwd: path.dirname(this.script)
    });
    this.proc = p;
    this.dead = false;
    p.stdout.setEncoding('utf8');
    p.stdout.on('data', (chunk) => this._onData(chunk));
    p.on('exit', () => { this.proc = null; this.dead = true; this._failAll('worker exited'); });
    p.on('error', () => { this.proc = null; this.dead = true; this._failAll('worker error'); });
  }
  _failAll(reason) {
    const q = this.queue; this.queue = [];
    this.busy = false;
    q.forEach((it) => it.resolve({ ok: false, reason }));
  }
  _onData(chunk) {
    this.buf += chunk;
    let idx;
    while ((idx = this.buf.indexOf('\n')) >= 0) {
      const line = this.buf.slice(0, idx).replace(/\r$/, '');
      this.buf = this.buf.slice(idx + 1);
      if (!line.trim()) continue;
      const item = this.queue.shift();
      this.busy = false;
      if (item) item.resolve({ ok: true, text: line });
      this._pump();
    }
  }
  _pump() {
    if (this.busy || !this.queue.length) return;
    if (!this.proc) { this.start(); }
    if (!this.proc) return;
    const item = this.queue[0];
    this.busy = true;
    try {
      this.proc.stdin.write(item.cmd + '\n');
    } catch (e) {
      this.busy = false;
      this.queue.shift();
      item.resolve({ ok: false, reason: 'write failed' });
      return;
    }
    item.timer = setTimeout(() => {
      const i = this.queue.indexOf(item);
      if (i >= 0) {
        this.queue.splice(i, 1);
        this.busy = false;
        item.resolve({ ok: false, reason: 'timeout' });
        this._pump();
      }
    }, item.timeout || 30000);
  }
  exec(cmd, timeoutMs) {
    if (this.dead) { this.dead = false; this.start(); }
    return new Promise((resolve) => {
      this.queue.push({ cmd, resolve, timeout: timeoutMs || 30000 });
      this._pump();
    });
  }
  stop() {
    try { if (this.proc) { this.proc.stdin.write('__exit__\n'); this.proc.kill(); } } catch (e) {}
    this.proc = null;
  }
}

module.exports = { Worker, PS };