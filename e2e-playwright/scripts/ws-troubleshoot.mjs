#!/usr/bin/env node
// ws-troubleshoot.mjs — Chromium + CDP via Playwright, WebSocket frame capture.
//
// Spuštění:
//   node e2e-playwright/scripts/ws-troubleshoot.mjs \
//     --url=http://localhost:4000 \
//     --paths=/,/home,/admin/error-feed \
//     --duration=30000 \
//     --headed=false
//
// Výstupy do tmp/logs/<ISO>-ws-troubleshoot{,.jsonl,-summary.json}.
// Zachytává: WS handshake, frame sent/received/error/closed, console, page errors,
// failed requests. Truncates payload na 2 KiB pro lidsky-čitelný .log; .jsonl má plné.

import { chromium } from 'playwright';
import { mkdir, writeFile, appendFile } from 'node:fs/promises';
import { createWriteStream } from 'node:fs';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const PROJECT_ROOT = resolve(__dirname, '../..');

function parseArgs(argv) {
  const out = {};
  for (const a of argv) {
    const m = a.match(/^--([^=]+)=(.*)$/);
    if (m) out[m[1]] = m[2];
    else if (a.startsWith('--')) out[a.slice(2)] = 'true';
  }
  return out;
}

const args = parseArgs(process.argv.slice(2));
const BASE_URL = args.url || process.env.BASE_URL || 'http://localhost:4000';
const PATHS = (args.paths || '/,/home,/admin/error-feed').split(',').map(s => s.trim()).filter(Boolean);
const DURATION_MS = Math.max(2000, parseInt(args.duration || '30000', 10));
const HEADED = args.headed === 'true' || process.env.HEADED === '1';
const PER_PATH_MS = Math.max(1000, Math.floor(DURATION_MS / Math.max(PATHS.length, 1)));
const PAYLOAD_TRUNC = 2048;

const ts = new Date().toISOString().replaceAll(':', '-');
const LOG_DIR = join(PROJECT_ROOT, 'tmp', 'logs');
const BASE_NAME = `${ts}-ws-troubleshoot`;
const LOG_FILE = join(LOG_DIR, `${BASE_NAME}.log`);
const JSONL_FILE = join(LOG_DIR, `${BASE_NAME}.jsonl`);
const SUMMARY_FILE = join(LOG_DIR, `${BASE_NAME}-summary.json`);

await mkdir(LOG_DIR, { recursive: true });

const logStream = createWriteStream(LOG_FILE, { flags: 'a' });
const jsonlStream = createWriteStream(JSONL_FILE, { flags: 'a' });

function nowIso() { return new Date().toISOString(); }

function logLine(line) {
  const out = `${nowIso()} ${line}\n`;
  logStream.write(out);
  process.stdout.write(out);
}

function logEvent(kind, data) {
  jsonlStream.write(JSON.stringify({ ts: nowIso(), kind, ...data }) + '\n');
}

const stats = {
  startedAt: nowIso(),
  baseUrl: BASE_URL,
  paths: PATHS,
  durationMs: DURATION_MS,
  perPathMs: PER_PATH_MS,
  ws: {
    created: 0,
    handshakeSent: 0,
    handshakeReceived: 0,
    framesSent: 0,
    framesReceived: 0,
    frameErrors: 0,
    closed: 0,
    byUrl: {},
  },
  console: { log: 0, info: 0, warn: 0, error: 0, debug: 0, other: 0 },
  pageErrors: 0,
  requestFailures: 0,
  navigations: [],
};

const wsBag = new Map(); // requestId -> { url, openedAt }

function bumpUrl(url, key) {
  const u = url || '<unknown>';
  stats.ws.byUrl[u] ||= { created: 0, framesSent: 0, framesReceived: 0, frameErrors: 0, closed: 0, lastStatus: null };
  stats.ws.byUrl[u][key] = (stats.ws.byUrl[u][key] || 0) + 1;
}

function truncate(s) {
  if (typeof s !== 'string') return s;
  if (s.length <= PAYLOAD_TRUNC) return s;
  return s.slice(0, PAYLOAD_TRUNC) + `…<+${s.length - PAYLOAD_TRUNC}B>`;
}

logLine(`[boot] base=${BASE_URL} paths=${PATHS.join('|')} duration=${DURATION_MS}ms perPath=${PER_PATH_MS}ms headed=${HEADED}`);
logLine(`[boot] log=${LOG_FILE}`);
logLine(`[boot] jsonl=${JSONL_FILE}`);

const browser = await chromium.launch({
  headless: !HEADED,
  args: ['--disable-extensions', '--disable-features=ExtensionsToolbarMenu'],
});
const context = await browser.newContext({ ignoreHTTPSErrors: true });
const page = await context.newPage();

// Playwright-native WS event (complementary to CDP — gives lifecycle even pre-CDP).
page.on('websocket', (ws) => {
  logLine(`[pw.ws.open] ${ws.url()}`);
  logEvent('pw.websocket.open', { url: ws.url() });
  ws.on('framesent', (frame) => logEvent('pw.websocket.framesent', { url: ws.url(), bytes: frame.payload?.length || 0 }));
  ws.on('framereceived', (frame) => logEvent('pw.websocket.framereceived', { url: ws.url(), bytes: frame.payload?.length || 0 }));
  ws.on('socketerror', (err) => {
    logLine(`[pw.ws.error] ${ws.url()} ${err}`);
    logEvent('pw.websocket.error', { url: ws.url(), error: String(err) });
  });
  ws.on('close', () => {
    logLine(`[pw.ws.close] ${ws.url()}`);
    logEvent('pw.websocket.close', { url: ws.url() });
  });
});

page.on('console', (msg) => {
  const t = msg.type();
  stats.console[t] = (stats.console[t] || 0) + 1;
  const text = msg.text();
  if (t === 'error' || t === 'warn') {
    logLine(`[console.${t}] ${truncate(text)}`);
  }
  logEvent('console', { type: t, text });
});
page.on('pageerror', (err) => {
  stats.pageErrors++;
  logLine(`[pageerror] ${err.message}`);
  logEvent('pageerror', { message: err.message, stack: err.stack });
});
page.on('requestfailed', (req) => {
  stats.requestFailures++;
  logLine(`[request.failed] ${req.method()} ${req.url()} :: ${req.failure()?.errorText}`);
  logEvent('request.failed', { method: req.method(), url: req.url(), errorText: req.failure()?.errorText });
});

// CDP — raw WebSocket frames.
const cdp = await context.newCDPSession(page);
await cdp.send('Network.enable');
await cdp.send('Page.enable');

cdp.on('Network.webSocketCreated', (e) => {
  stats.ws.created++;
  bumpUrl(e.url, 'created');
  wsBag.set(e.requestId, { url: e.url, openedAt: nowIso() });
  logLine(`[cdp.ws.created] id=${e.requestId} url=${e.url}`);
  logEvent('cdp.webSocketCreated', e);
});
cdp.on('Network.webSocketWillSendHandshakeRequest', (e) => {
  stats.ws.handshakeSent++;
  const meta = wsBag.get(e.requestId);
  logLine(`[cdp.ws.handshake.send] id=${e.requestId} url=${meta?.url}`);
  logEvent('cdp.webSocketWillSendHandshakeRequest', e);
});
cdp.on('Network.webSocketHandshakeResponseReceived', (e) => {
  stats.ws.handshakeReceived++;
  const meta = wsBag.get(e.requestId);
  if (meta) bumpUrl(meta.url, 'handshakeReceived');
  const status = e.response?.status;
  const ok = status === 101;
  if (meta) stats.ws.byUrl[meta.url].lastStatus = status;
  logLine(`[cdp.ws.handshake.recv] id=${e.requestId} status=${status} ${ok ? 'OK' : 'NOT_UPGRADED'} url=${meta?.url}`);
  logEvent('cdp.webSocketHandshakeResponseReceived', e);
});
cdp.on('Network.webSocketFrameSent', (e) => {
  stats.ws.framesSent++;
  const meta = wsBag.get(e.requestId);
  if (meta) bumpUrl(meta.url, 'framesSent');
  const opcode = e.response?.opcode;
  const payload = e.response?.payloadData || '';
  logEvent('cdp.webSocketFrameSent', { requestId: e.requestId, url: meta?.url, opcode, payloadBytes: payload.length, payload });
  // Only log control frames + first 200 bytes of data frames to keep .log readable.
  if (opcode === 1 || opcode === 2) {
    logLine(`[cdp.ws.frame.sent] id=${e.requestId} op=${opcode} ${truncate(payload).slice(0, 200)}`);
  }
});
cdp.on('Network.webSocketFrameReceived', (e) => {
  stats.ws.framesReceived++;
  const meta = wsBag.get(e.requestId);
  if (meta) bumpUrl(meta.url, 'framesReceived');
  const opcode = e.response?.opcode;
  const payload = e.response?.payloadData || '';
  logEvent('cdp.webSocketFrameReceived', { requestId: e.requestId, url: meta?.url, opcode, payloadBytes: payload.length, payload });
  if (opcode === 1 || opcode === 2) {
    logLine(`[cdp.ws.frame.recv] id=${e.requestId} op=${opcode} ${truncate(payload).slice(0, 200)}`);
  }
});
cdp.on('Network.webSocketFrameError', (e) => {
  stats.ws.frameErrors++;
  const meta = wsBag.get(e.requestId);
  if (meta) bumpUrl(meta.url, 'frameErrors');
  logLine(`[cdp.ws.frame.error] id=${e.requestId} url=${meta?.url} err=${e.errorMessage}`);
  logEvent('cdp.webSocketFrameError', e);
});
cdp.on('Network.webSocketClosed', (e) => {
  stats.ws.closed++;
  const meta = wsBag.get(e.requestId);
  if (meta) bumpUrl(meta.url, 'closed');
  logLine(`[cdp.ws.closed] id=${e.requestId} url=${meta?.url}`);
  logEvent('cdp.webSocketClosed', e);
});

// Navigate + dwell.
let earlyExit = false;
const finishBy = Date.now() + DURATION_MS;
const onSig = () => { earlyExit = true; };
process.on('SIGINT', onSig);
process.on('SIGTERM', onSig);

for (const path of PATHS) {
  if (earlyExit || Date.now() >= finishBy) break;
  const url = new URL(path, BASE_URL).toString();
  const navStart = Date.now();
  try {
    logLine(`[nav] -> ${url}`);
    const resp = await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 15000 });
    const status = resp ? resp.status() : null;
    stats.navigations.push({ url, status, ok: resp?.ok() ?? false, ms: Date.now() - navStart });
    logLine(`[nav.ok] ${url} status=${status}`);
  } catch (err) {
    stats.navigations.push({ url, status: null, ok: false, error: String(err), ms: Date.now() - navStart });
    logLine(`[nav.fail] ${url} :: ${err.message}`);
  }
  // Dwell to let WS open + exchange heartbeat frames.
  const dwellEnd = Math.min(Date.now() + PER_PATH_MS, finishBy);
  while (!earlyExit && Date.now() < dwellEnd) {
    await page.waitForTimeout(250);
  }
}

logLine(`[shutdown] earlyExit=${earlyExit} elapsed=${Date.now() - new Date(stats.startedAt).getTime()}ms`);
stats.endedAt = nowIso();

await context.close();
await browser.close();

await new Promise(r => logStream.end(r));
await new Promise(r => jsonlStream.end(r));
await writeFile(SUMMARY_FILE, JSON.stringify(stats, null, 2) + '\n', 'utf8');

// Exit code: 1 if any anomalies (failed handshake, frame errors, page errors, request failures).
const anomalies =
  Object.values(stats.ws.byUrl).some(b => b.lastStatus && b.lastStatus !== 101) ||
  stats.ws.frameErrors > 0 ||
  stats.pageErrors > 0;

console.log(`\n=== summary ===`);
console.log(`ws.created=${stats.ws.created} ws.framesSent=${stats.ws.framesSent} ws.framesReceived=${stats.ws.framesReceived} ws.frameErrors=${stats.ws.frameErrors} ws.closed=${stats.ws.closed}`);
console.log(`console.error=${stats.console.error || 0} console.warn=${stats.console.warn || 0} pageErrors=${stats.pageErrors} requestFailures=${stats.requestFailures}`);
console.log(`summary=${SUMMARY_FILE}`);
console.log(`log=${LOG_FILE}`);
console.log(`jsonl=${JSONL_FILE}`);
console.log(`anomalies=${anomalies}`);

process.exit(anomalies ? 1 : 0);
