/**
 * Prismatic Playwright Bridge
 *
 * JSON-RPC bridge between Elixir (via Erlang Port with {:packet, 4} framing)
 * and Playwright for browser automation.
 *
 * Protocol: 4-byte big-endian length prefix + JSON payload over stdin/stdout.
 * Each message is: { id: number, method: string, params: object }
 * Each response is: { id: number, result: any } or { id: number, error: { code: number, message: string } }
 *
 * SECURITY: This bridge executes ONLY typed commands from the Elixir adapter.
 * It does NOT evaluate arbitrary JavaScript from page content or planner output.
 */

const { chromium } = require('playwright');

let browser = null;
let contexts = new Map(); // sessionId -> { context, page, events }
let sessionCounter = 0;

// Wire diagnostic event listeners into a Playwright page.
// Events accumulate into session.events until drainEvents is called.
function attachEventCapture(session) {
  const events = session.events;
  const page = session.page;

  page.on('console', (msg) => {
    events.console.push({
      type: msg.type(),
      text: msg.text(),
      location: msg.location(),
      timestamp: new Date().toISOString(),
    });
  });

  page.on('pageerror', (err) => {
    events.page_errors.push({
      message: err.message,
      stack: err.stack || null,
      timestamp: new Date().toISOString(),
    });
  });

  page.on('response', (resp) => {
    const status = resp.status();
    if (status >= 400) {
      events.failed_responses.push({
        url: resp.url(),
        status,
        status_text: resp.statusText(),
        timestamp: new Date().toISOString(),
      });
    }
  });

  page.on('requestfailed', (req) => {
    events.request_failures.push({
      url: req.url(),
      failure: req.failure() && req.failure().errorText,
      timestamp: new Date().toISOString(),
    });
  });
}

function emptyEvents() {
  return { console: [], page_errors: [], failed_responses: [], request_failures: [] };
}

// Read a length-prefixed message from stdin
function readMessage() {
  return new Promise((resolve, reject) => {
    const onReadable = () => {
      // Read 4-byte length header
      const header = process.stdin.read(4);
      if (!header) return; // not enough data yet

      const length = header.readUInt32BE(0);
      if (length === 0) {
        process.stdin.removeListener('readable', onReadable);
        resolve(null);
        return;
      }

      // Read the JSON payload
      let payload = process.stdin.read(length);
      if (!payload) {
        // Need to wait for more data
        const onMoreData = () => {
          payload = process.stdin.read(length);
          if (payload) {
            process.stdin.removeListener('readable', onMoreData);
            process.stdin.removeListener('readable', onReadable);
            try {
              resolve(JSON.parse(payload.toString('utf8')));
            } catch (e) {
              reject(new Error(`Invalid JSON: ${e.message}`));
            }
          }
        };
        process.stdin.on('readable', onMoreData);
        return;
      }

      process.stdin.removeListener('readable', onReadable);
      try {
        resolve(JSON.parse(payload.toString('utf8')));
      } catch (e) {
        reject(new Error(`Invalid JSON: ${e.message}`));
      }
    };

    process.stdin.on('readable', onReadable);
  });
}

// Write a length-prefixed message to stdout
function writeMessage(obj) {
  const json = JSON.stringify(obj);
  const payload = Buffer.from(json, 'utf8');
  const header = Buffer.alloc(4);
  header.writeUInt32BE(payload.length, 0);
  process.stdout.write(header);
  process.stdout.write(payload);
}

// Send response
function respond(id, result) {
  writeMessage({ id, result });
}

// Send error
function respondError(id, code, message) {
  writeMessage({ id, error: { code, message } });
}

// Build a snapshot from the current page state
async function buildSnapshot(page) {
  const [url, title, text] = await Promise.all([
    page.url(),
    page.title(),
    page.innerText('body').catch(() => ''),
  ]);

  const summary = text.substring(0, 2000);
  const hash = Buffer.from(summary).toString('base64').substring(0, 32);

  return {
    url,
    title,
    visible_text_summary: summary,
    visible_text_hash: hash,
    timestamp: new Date().toISOString(),
  };
}

// Resolve a target to a Playwright locator
function resolveLocator(page, target) {
  if (!target) throw new Error('No target specified');

  switch (target.strategy) {
    case 'css':
      return page.locator(target.value);
    case 'text':
      return page.getByText(target.value);
    case 'role':
      return page.getByRole(target.value, target.role_name ? { name: target.role_name } : {});
    case 'test_id':
      return page.getByTestId(target.value);
    default:
      throw new Error(`Unknown target strategy: ${target.strategy}`);
  }
}

// Handle RPC methods
const handlers = {
  async startSession(params) {
    if (!browser) {
      // Mode resolution:
      // - explicit params.mode wins
      // - else if cdp_url provided -> cdp
      // - else launch
      const cdpUrl = params.cdp_url || process.env.PRISMATIC_BROWSER_CDP_URL;
      const mode = params.mode || (cdpUrl ? 'cdp' : 'launch');

      if (mode === 'cdp') {
        if (!cdpUrl) throw new Error('cdp mode requires cdp_url or PRISMATIC_BROWSER_CDP_URL');
        // connectOverCDP attaches to an existing Chromium / Atlas / remote browser.
        // The remote endpoint controls headless-ness; params.headless is ignored.
        browser = await chromium.connectOverCDP(cdpUrl);
      } else {
        browser = await chromium.launch({
          headless: params.headless !== false,
          args: ['--no-sandbox', '--disable-setuid-sandbox'],
        });
      }
    }

    const sessionId = `session_${++sessionCounter}`;
    const contextOpts = {
      viewport: params.viewport || { width: 1280, height: 720 },
      userAgent: params.user_agent || undefined,
    };
    // storage_state_path: load persisted cookies/localStorage (e.g., LinkedIn login session)
    if (params.storage_state_path) {
      contextOpts.storageState = params.storage_state_path;
    }
    const context = await browser.newContext(contextOpts);
    const page = await context.newPage();

    const session = { context, page, events: emptyEvents(), tracing: false };
    if (params.capture_events !== false) {
      attachEventCapture(session);
    }

    contexts.set(sessionId, session);
    return { session_id: sessionId };
  },

  async tracingStart(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    if (session.tracing) return { ok: true, already_started: true };

    await session.context.tracing.start({
      title: params.title || 'prismatic-e2e',
      screenshots: params.screenshots !== false,
      snapshots: params.snapshots !== false,
      sources: params.sources === true,
    });
    session.tracing = true;
    return { ok: true };
  },

  async tracingStop(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    if (!session.tracing) return { ok: true, was_started: false };

    if (!params.path) throw new Error('tracingStop requires :path');

    await session.context.tracing.stop({ path: params.path });
    session.tracing = false;
    return { ok: true, path: params.path };
  },

  async drainEvents(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const drained = session.events;
    session.events = emptyEvents();
    return drained;
  },

  async getDom(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const html = await session.page.content();
    return { html };
  },

  async stopSession(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    await session.context.close();
    contexts.delete(params.session_id);
    return { ok: true };
  },

  async goto(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    await session.page.goto(params.url, { timeout: params.timeout || 30000, waitUntil: 'domcontentloaded' });
    return await buildSnapshot(session.page);
  },

  async snapshot(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    return await buildSnapshot(session.page);
  },

  async click(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const locator = resolveLocator(session.page, params.target);
    await locator.click({ timeout: params.timeout || 10000 });
    await session.page.waitForLoadState('domcontentloaded').catch(() => {});
    return await buildSnapshot(session.page);
  },

  async typeText(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const locator = resolveLocator(session.page, params.target);
    await locator.fill(params.text, { timeout: params.timeout || 10000 });
    return await buildSnapshot(session.page);
  },

  async press(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    await session.page.keyboard.press(params.key);
    return await buildSnapshot(session.page);
  },

  async select(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const locator = resolveLocator(session.page, params.target);
    await locator.selectOption(params.value, { timeout: params.timeout || 10000 });
    return await buildSnapshot(session.page);
  },

  async scroll(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const amount = params.amount || 300;
    const dir = params.direction || 'down';
    const deltaY = (dir === 'up') ? -amount : amount;
    const deltaX = (dir === 'left') ? -amount : (dir === 'right' ? amount : 0);
    await session.page.mouse.wheel(deltaX, deltaY);
    return await buildSnapshot(session.page);
  },

  async waitFor(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const locator = resolveLocator(session.page, params.target);
    await locator.waitFor({ state: 'visible', timeout: params.timeout_ms || 10000 });
    return await buildSnapshot(session.page);
  },

  async extract(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const spec = params.spec || {};

    if (spec.type === 'table' && spec.target) {
      const locator = resolveLocator(session.page, spec.target);
      const rows = await locator.locator('tr').all();
      const data = [];
      for (const row of rows) {
        const cells = await row.locator('td, th').allTextContents();
        data.push(cells);
      }
      return { type: 'table', data };
    }

    if (spec.target) {
      const locator = resolveLocator(session.page, spec.target);
      const text = await locator.textContent();
      return { type: 'text', text };
    }

    const text = await session.page.innerText('body');
    return { type: 'text', text: text.substring(0, 5000) };
  },

  async screenshot(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    const buffer = await session.page.screenshot({ fullPage: params.full_page === true });
    return { png_base64: buffer.toString('base64') };
  },

  async currentUrl(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    return { url: session.page.url() };
  },

  async pageTitle(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);

    return { title: await session.page.title() };
  },

  async saveStorageState(params) {
    const session = contexts.get(params.session_id);
    if (!session) throw new Error(`Session not found: ${params.session_id}`);
    if (!params.path) throw new Error('saveStorageState requires :path');
    await session.context.storageState({ path: params.path });
    return { ok: true, path: params.path };
  },

  async shutdown() {
    for (const [id, session] of contexts) {
      await session.context.close().catch(() => {});
    }
    contexts.clear();
    if (browser) {
      await browser.close().catch(() => {});
      browser = null;
    }
    return { ok: true };
  },
};

// Main loop
async function main() {
  process.stdin.setEncoding(null);
  process.stderr.write('Playwright bridge started\n');

  while (true) {
    let msg;
    try {
      msg = await readMessage();
    } catch (e) {
      process.stderr.write(`Read error: ${e.message}\n`);
      break;
    }

    if (msg === null) break;

    const { id, method, params } = msg;

    if (!handlers[method]) {
      respondError(id, -32601, `Unknown method: ${method}`);
      continue;
    }

    try {
      const result = await handlers[method](params || {});
      respond(id, result);
    } catch (e) {
      respondError(id, -32000, e.message);
    }
  }

  // Cleanup on exit
  if (browser) await browser.close().catch(() => {});
  process.exit(0);
}

// Handle signals
process.on('SIGTERM', async () => {
  if (browser) await browser.close().catch(() => {});
  process.exit(0);
});

process.on('SIGINT', async () => {
  if (browser) await browser.close().catch(() => {});
  process.exit(0);
});

main().catch((e) => {
  process.stderr.write(`Fatal: ${e.message}\n`);
  process.exit(1);
});
