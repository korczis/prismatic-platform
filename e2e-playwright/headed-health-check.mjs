// Headed Playwright runtime health check for the live Phoenix app.
// Opens a visible browser, navigates a few key routes, and captures:
//   - console errors/warnings
//   - uncaught page errors
//   - failed network requests
//   - LiveView websocket lifecycle (open/close/error)
// Keeps the window open so the user can watch.
import { chromium } from '@playwright/test';

const BASE = process.env.BASE_URL || 'http://127.0.0.1:4000';
const ROUTES = (process.env.ROUTES || '/,/hub,/blog').split(',');
const HOLD_MS = Number(process.env.HOLD_MS || 20000);

const findings = { consoleErrors: [], consoleWarnings: [], pageErrors: [], failedRequests: [], ws: [] };

const browser = await chromium.launch({ headless: false, slowMo: 250 });
const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
const page = await context.newPage();

page.on('console', (msg) => {
  const t = msg.type();
  const text = `[${t}] ${msg.text()}`;
  if (t === 'error') findings.consoleErrors.push(text);
  else if (t === 'warning') findings.consoleWarnings.push(text);
});
page.on('pageerror', (err) => findings.pageErrors.push(String(err)));
page.on('requestfailed', (req) => {
  const f = req.failure();
  findings.failedRequests.push(`${req.method()} ${req.url()} — ${f ? f.errorText : 'failed'}`);
});
page.on('websocket', (ws) => {
  findings.ws.push(`OPEN  ${ws.url()}`);
  ws.on('socketerror', (e) => findings.ws.push(`ERROR ${ws.url()} — ${e}`));
  ws.on('close', () => findings.ws.push(`CLOSE ${ws.url()}`));
});

for (const route of ROUTES) {
  const url = BASE + route;
  process.stdout.write(`\n→ Navigating ${url}\n`);
  try {
    const resp = await page.goto(url, { waitUntil: 'networkidle', timeout: 30000 });
    process.stdout.write(`  HTTP ${resp ? resp.status() : '??'}\n`);
    // give LiveView time to connect its socket + run hooks
    await page.waitForTimeout(3500);
  } catch (e) {
    findings.pageErrors.push(`navigation ${url}: ${e.message}`);
    process.stdout.write(`  NAV ERROR: ${e.message}\n`);
  }
}

process.stdout.write(`\nHolding browser open ${HOLD_MS}ms for visual inspection...\n`);
await page.waitForTimeout(HOLD_MS);

// Report
const line = (s) => process.stdout.write(s + '\n');
line('\n================ RUNTIME HEALTH REPORT ================');
line(`Base: ${BASE}  Routes: ${ROUTES.join(', ')}`);
line(`Console errors:   ${findings.consoleErrors.length}`);
findings.consoleErrors.slice(0, 20).forEach((e) => line('  ✗ ' + e));
line(`Console warnings: ${findings.consoleWarnings.length}`);
findings.consoleWarnings.slice(0, 10).forEach((e) => line('  ! ' + e));
line(`Page errors:      ${findings.pageErrors.length}`);
findings.pageErrors.slice(0, 20).forEach((e) => line('  ✗ ' + e));
line(`Failed requests:  ${findings.failedRequests.length}`);
findings.failedRequests.slice(0, 20).forEach((e) => line('  ✗ ' + e));
line(`WebSocket events: ${findings.ws.length}`);
findings.ws.slice(0, 20).forEach((e) => line('  • ' + e));

const wsOpened = findings.ws.some((e) => e.startsWith('OPEN'));
const wsErrored = findings.ws.some((e) => e.startsWith('ERROR'));
const clean = findings.consoleErrors.length === 0 && findings.pageErrors.length === 0 && !wsErrored;
line('------------------------------------------------------');
line(`LiveView socket opened: ${wsOpened ? 'YES' : 'NO'}   socket errors: ${wsErrored ? 'YES' : 'NO'}`);
line(`VERDICT: ${clean ? '✅ CLEAN — no console/page/socket errors' : '⚠️ ISSUES FOUND (see above)'}`);
line('======================================================');

await browser.close();
process.exit(clean ? 0 : 1);
