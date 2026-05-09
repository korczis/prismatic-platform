#!/usr/bin/env node
// ws-navbar-dd-click.mjs — interaktivní scénář:
//   1) navigace na landing (/)
//   2) klik "Platform" button v top navbaru → Alpine.js dropdown
//   3) klik "Due Diligence" → /hub/dd  (cross live_session :landing → :hub)
//   4) zachyt všech `Network.webSocket*` přechodů + console + page errors
//
// Cíl: zviditelnit jakékoliv socket erroy / handshake failures při přechodu
// mezi live_session bloky. Cross-session přechod vynucuje full WS close + reconnect.
//
// Spuštění:
//   node e2e-playwright/scripts/ws-navbar-dd-click.mjs \
//     --url=http://127.0.0.1:4000 --duration=45000 --headed=false

import { chromium } from 'playwright';
import { mkdir, writeFile } from 'node:fs/promises';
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
const BASE_URL = args.url || process.env.BASE_URL || 'http://127.0.0.1:4000';
const DURATION_MS = Math.max(15000, parseInt(args.duration || '45000', 10));
const HEADED = args.headed === 'true' || process.env.HEADED === '1';
const DROPDOWN_TRIGGER = args.trigger || 'Platform';
const TARGET_LINK = args.target || 'Due Diligence';
const TARGET_PATH = args['target-path'] || '/hub/dd';
const PAYLOAD_TRUNC = 4096;

const ts = new Date().toISOString().replaceAll(':', '-');
const LOG_DIR = join(PROJECT_ROOT, 'tmp', 'logs');
const BASE_NAME = `${ts}-ws-navbar-dd-click`;
const LOG_FILE = join(LOG_DIR, `${BASE_NAME}.log`);
const JSONL_FILE = join(LOG_DIR, `${BASE_NAME}.jsonl`);
const SUMMARY_FILE = join(LOG_DIR, `${BASE_NAME}-summary.json`);

await mkdir(LOG_DIR, { recursive: true });
const logStream = createWriteStream(LOG_FILE, { flags: 'a' });
const jsonlStream = createWriteStream(JSONL_FILE, { flags: 'a' });

function nowIso() { return new Date().toISOString(); }
function log(line) {
  const out = `${nowIso()} ${line}\n`;
  logStream.write(out);
  process.stdout.write(out);
}
function jsonl(kind, data) {
  jsonlStream.write(JSON.stringify({ ts: nowIso(), kind, ...data }) + '\n');
}
function trunc(s) {
  if (typeof s !== 'string') return s;
  return s.length <= PAYLOAD_TRUNC ? s : s.slice(0, PAYLOAD_TRUNC) + `…<+${s.length - PAYLOAD_TRUNC}B>`;
}

const phaseTimestamps = {};
const markPhase = (name) => {
  phaseTimestamps[name] = nowIso();
  log(`[phase] ${name}`);
};

const stats = {
  startedAt: nowIso(),
  baseUrl: BASE_URL,
  scenario: { trigger: DROPDOWN_TRIGGER, target: TARGET_LINK, targetPath: TARGET_PATH },
  phases: phaseTimestamps,
  navigations: [],
  errors: [],
  ws: {
    connections: {}, // requestId → { url, openedAt, closedAt, lastStatus, framesSent, framesReceived, frameErrors, phxErrorReplies, openDuringPhase: { initial, afterClick } }
    sequence: [],    // ordered list of {ts, requestId, url, event}
  },
  console: { log: 0, info: 0, warn: 0, error: 0, debug: 0, other: 0 },
  pageErrors: 0,
  requestFailures: 0,
  outcome: null, // populated at end
};

let currentPhase = 'init';

const browser = await chromium.launch({
  headless: !HEADED,
  args: ['--disable-extensions'],
});
const context = await browser.newContext({ ignoreHTTPSErrors: true });
const page = await context.newPage();

page.on('console', (msg) => {
  const t = msg.type();
  stats.console[t] = (stats.console[t] || 0) + 1;
  if (t === 'error' || t === 'warn') {
    log(`[console.${t}] ${trunc(msg.text())}`);
    stats.errors.push({ source: `console.${t}`, phase: currentPhase, text: msg.text(), at: nowIso() });
  }
  jsonl('console', { type: t, phase: currentPhase, text: msg.text() });
});
page.on('pageerror', (err) => {
  stats.pageErrors++;
  log(`[pageerror] ${err.message}`);
  stats.errors.push({ source: 'pageerror', phase: currentPhase, text: err.message, stack: err.stack, at: nowIso() });
  jsonl('pageerror', { phase: currentPhase, message: err.message, stack: err.stack });
});
page.on('requestfailed', (req) => {
  // Filter out unrelated noise (favicon, analytics, image 404s).
  if (req.resourceType() === 'image' || req.url().endsWith('favicon.ico')) return;
  stats.requestFailures++;
  log(`[request.failed] ${req.method()} ${req.url()} :: ${req.failure()?.errorText}`);
  stats.errors.push({ source: 'request.failed', phase: currentPhase, url: req.url(), errorText: req.failure()?.errorText, at: nowIso() });
  jsonl('request.failed', { phase: currentPhase, method: req.method(), url: req.url(), errorText: req.failure()?.errorText });
});

const cdp = await context.newCDPSession(page);
await cdp.send('Network.enable');
await cdp.send('Page.enable');

function ensureConn(rid, url) {
  if (!stats.ws.connections[rid]) {
    stats.ws.connections[rid] = {
      url: url || null,
      openedAt: null, closedAt: null,
      handshakeStatus: null,
      framesSent: 0, framesReceived: 0,
      frameErrors: 0, phxErrorReplies: 0,
      openedInPhase: null, closedInPhase: null,
    };
  }
  return stats.ws.connections[rid];
}

cdp.on('Network.webSocketCreated', (e) => {
  const c = ensureConn(e.requestId, e.url);
  c.url = e.url;
  c.openedAt = nowIso();
  c.openedInPhase = currentPhase;
  log(`[ws.created] phase=${currentPhase} id=${e.requestId} url=${e.url}`);
  stats.ws.sequence.push({ ts: nowIso(), phase: currentPhase, requestId: e.requestId, event: 'created', url: e.url });
  jsonl('ws.created', { phase: currentPhase, ...e });
});
cdp.on('Network.webSocketWillSendHandshakeRequest', (e) => {
  jsonl('ws.handshake.send', { phase: currentPhase, ...e });
});
cdp.on('Network.webSocketHandshakeResponseReceived', (e) => {
  const c = ensureConn(e.requestId);
  c.handshakeStatus = e.response?.status;
  const ok = e.response?.status === 101;
  log(`[ws.handshake.recv] phase=${currentPhase} id=${e.requestId} status=${e.response?.status} ${ok ? 'OK' : 'NOT_UPGRADED'}`);
  stats.ws.sequence.push({ ts: nowIso(), phase: currentPhase, requestId: e.requestId, event: 'handshake', status: e.response?.status });
  jsonl('ws.handshake.recv', { phase: currentPhase, ...e });
});
cdp.on('Network.webSocketFrameSent', (e) => {
  const c = ensureConn(e.requestId);
  c.framesSent++;
  const payload = e.response?.payloadData || '';
  jsonl('ws.frame.sent', { phase: currentPhase, requestId: e.requestId, opcode: e.response?.opcode, payload });
  if ((e.response?.opcode === 1 || e.response?.opcode === 2) && payload.includes('phx_join')) {
    log(`[ws.join.send] phase=${currentPhase} id=${e.requestId} ${trunc(payload).slice(0, 240)}`);
  }
});
cdp.on('Network.webSocketFrameReceived', (e) => {
  const c = ensureConn(e.requestId);
  c.framesReceived++;
  const payload = e.response?.payloadData || '';
  jsonl('ws.frame.recv', { phase: currentPhase, requestId: e.requestId, opcode: e.response?.opcode, payload });
  if (typeof payload === 'string') {
    if (payload.includes('"phx_error"') || (payload.includes('phx_reply') && payload.includes('"status":"error"'))) {
      c.phxErrorReplies++;
      log(`[ws.phx_error] phase=${currentPhase} id=${e.requestId} ${trunc(payload).slice(0, 480)}`);
      stats.errors.push({ source: 'phx.error', phase: currentPhase, requestId: e.requestId, payload: trunc(payload), at: nowIso() });
    }
    // Surface phx_join phx_reply (mount confirmation/refusal).
    if (payload.includes('phx_join_response') || (payload.includes('phx_reply') && payload.includes('"rendered"'))) {
      log(`[ws.join.ok] phase=${currentPhase} id=${e.requestId} (rendered payload, ${payload.length}B)`);
    }
  }
});
cdp.on('Network.webSocketFrameError', (e) => {
  const c = ensureConn(e.requestId);
  c.frameErrors++;
  log(`[ws.frame.error] phase=${currentPhase} id=${e.requestId} err=${e.errorMessage}`);
  stats.errors.push({ source: 'ws.frame.error', phase: currentPhase, requestId: e.requestId, error: e.errorMessage, at: nowIso() });
  stats.ws.sequence.push({ ts: nowIso(), phase: currentPhase, requestId: e.requestId, event: 'frame.error', error: e.errorMessage });
  jsonl('ws.frame.error', { phase: currentPhase, ...e });
});
cdp.on('Network.webSocketClosed', (e) => {
  const c = ensureConn(e.requestId);
  c.closedAt = nowIso();
  c.closedInPhase = currentPhase;
  log(`[ws.closed] phase=${currentPhase} id=${e.requestId} url=${c.url}`);
  stats.ws.sequence.push({ ts: nowIso(), phase: currentPhase, requestId: e.requestId, event: 'closed' });
  jsonl('ws.closed', { phase: currentPhase, ...e });
});

const finishBy = Date.now() + DURATION_MS;
const timeRemain = () => Math.max(0, finishBy - Date.now());
let earlyExit = false;
process.on('SIGINT', () => { earlyExit = true; });
process.on('SIGTERM', () => { earlyExit = true; });

try {
  // ── Phase 1: landing ────────────────────────────────────────────────
  currentPhase = 'landing.nav';
  markPhase(currentPhase);
  const landingUrl = new URL('/', BASE_URL).toString();
  log(`[nav] -> ${landingUrl}`);
  const resp = await page.goto(landingUrl, { waitUntil: 'domcontentloaded', timeout: 45000 });
  stats.navigations.push({ phase: currentPhase, url: landingUrl, status: resp?.status(), ok: resp?.ok() ?? false });
  log(`[nav.ok] status=${resp?.status()}`);

  // ── Phase 2: dwell on landing — let WS open + heartbeat ─────────────
  currentPhase = 'landing.dwell';
  markPhase(currentPhase);
  await page.waitForTimeout(Math.min(5000, timeRemain()));
  const titleA = await page.title();
  log(`[landing.title] ${titleA}`);

  // ── Phase 3: open Platform dropdown ─────────────────────────────────
  currentPhase = 'dropdown.open';
  markPhase(currentPhase);
  log(`[click] button:has-text("${DROPDOWN_TRIGGER}")`);
  // First button matching the trigger text in the visible navbar.
  const trigger = page.locator(`button:has-text("${DROPDOWN_TRIGGER}")`).first();
  await trigger.waitFor({ state: 'visible', timeout: 5000 });
  await trigger.click();
  // Alpine.js x-transition enter is 100ms — wait for the dropdown to render.
  await page.waitForTimeout(400);

  // ── Phase 4: click "Due Diligence" ──────────────────────────────────
  currentPhase = 'click.target';
  markPhase(currentPhase);
  log(`[click] a:has-text("${TARGET_LINK}") (or [href="${TARGET_PATH}"])`);
  // Prefer href match (more specific) — fall back to text match.
  let targetClicked = false;
  try {
    await page.locator(`a[href="${TARGET_PATH}"]`).first().click({ timeout: 3000 });
    targetClicked = true;
  } catch (err) {
    log(`[click.fallback] href click failed (${err.message}); trying text match`);
    await page.locator(`a:has-text("${TARGET_LINK}")`).first().click({ timeout: 5000 });
    targetClicked = true;
  }
  log(`[click.ok] targetClicked=${targetClicked}`);

  // ── Phase 5: dwell after click — observe socket transition ──────────
  currentPhase = 'after-click.dwell';
  markPhase(currentPhase);
  // Wait for either a navigation event or LiveView patch settle.
  try {
    await page.waitForLoadState('domcontentloaded', { timeout: 10000 });
  } catch (err) {
    log(`[wait.warn] domcontentloaded timed out: ${err.message}`);
  }
  // Additional dwell to capture handshake + first phx_reply on new socket.
  const dwellMs = Math.min(timeRemain(), 15000);
  log(`[dwell] ${dwellMs}ms`);
  await page.waitForTimeout(dwellMs);

  // ── Phase 6: capture final state ────────────────────────────────────
  currentPhase = 'final';
  markPhase(currentPhase);
  const finalUrl = page.url();
  const finalTitle = await page.title().catch(() => null);
  stats.outcome = {
    finalUrl,
    finalTitle,
    landedOnTarget: finalUrl.includes(TARGET_PATH),
    redirected: finalUrl !== new URL(TARGET_PATH, BASE_URL).toString() && !finalUrl.includes(TARGET_PATH),
  };
  log(`[final] url=${finalUrl} title=${finalTitle}`);
} catch (err) {
  log(`[fatal] phase=${currentPhase} ${err.message}\n${err.stack}`);
  stats.errors.push({ source: 'fatal', phase: currentPhase, message: err.message, stack: err.stack, at: nowIso() });
  stats.outcome = stats.outcome || { fatal: err.message };
} finally {
  stats.endedAt = nowIso();
  await context.close();
  await browser.close();
}

// ── Post-processing ────────────────────────────────────────────────────
const conns = Object.entries(stats.ws.connections).map(([rid, c]) => ({ requestId: rid, ...c }));
const initialConns = conns.filter(c => c.openedInPhase === 'landing.nav' || c.openedInPhase === 'landing.dwell');
const afterClickConns = conns.filter(c => c.openedInPhase === 'after-click.dwell' || c.openedInPhase === 'click.target');
const closedDuringTransition = initialConns.filter(c => c.closedInPhase === 'click.target' || c.closedInPhase === 'after-click.dwell');

const verdict = {
  initialSocketCount: initialConns.length,
  initialAllHandshakeOk: initialConns.every(c => c.handshakeStatus === 101),
  afterClickSocketCount: afterClickConns.length,
  afterClickAllHandshakeOk: afterClickConns.every(c => c.handshakeStatus === 101),
  initialSocketsClosedAfterClick: closedDuringTransition.length,
  totalPhxErrorReplies: conns.reduce((s, c) => s + c.phxErrorReplies, 0),
  totalFrameErrors: conns.reduce((s, c) => s + c.frameErrors, 0),
  totalConsoleErrors: stats.console.error || 0,
  pageErrors: stats.pageErrors,
  requestFailures: stats.requestFailures,
};
verdict.healthy =
  verdict.initialAllHandshakeOk &&
  verdict.afterClickAllHandshakeOk &&
  verdict.totalPhxErrorReplies === 0 &&
  verdict.totalFrameErrors === 0 &&
  verdict.pageErrors === 0;
stats.verdict = verdict;

await new Promise(r => logStream.end(r));
await new Promise(r => jsonlStream.end(r));
await writeFile(SUMMARY_FILE, JSON.stringify(stats, null, 2) + '\n', 'utf8');

console.log(`\n=== verdict ===`);
console.log(`landing.sockets=${verdict.initialSocketCount} all101=${verdict.initialAllHandshakeOk}`);
console.log(`afterClick.sockets=${verdict.afterClickSocketCount} all101=${verdict.afterClickAllHandshakeOk}`);
console.log(`initialSocketsClosedAfterClick=${verdict.initialSocketsClosedAfterClick}`);
console.log(`phxErrorReplies=${verdict.totalPhxErrorReplies} frameErrors=${verdict.totalFrameErrors}`);
console.log(`consoleError=${verdict.totalConsoleErrors} pageError=${verdict.pageErrors} requestFail=${verdict.requestFailures}`);
console.log(`finalUrl=${stats.outcome?.finalUrl} landedOnTarget=${stats.outcome?.landedOnTarget}`);
console.log(`HEALTHY=${verdict.healthy}`);
console.log(`log=${LOG_FILE}`);
console.log(`jsonl=${JSONL_FILE}`);
console.log(`summary=${SUMMARY_FILE}`);

process.exit(verdict.healthy ? 0 : 1);
