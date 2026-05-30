import { test, expect } from '@playwright/test';

const target = process.env.PRISMATIC_TARGET_URL || 'https://prismatic-prod.fly.dev';

test.describe('LiveView WebSocket Stability (Regression Prevention)', () => {
  test('production websocket connectivity and stability', async ({ page }) => {
    const diagnostics = {
      consoleMessages: [] as string[],
      pageErrors: [] as string[],
      failedRequests: [] as string[],
      websockets: [] as string[],
      wsClosed: [] as string[],
      wsErrors: [] as string[],
      cspViolations: [] as string[],
      startTime: Date.now(),
      connectionStable: true,
      reconnectionAttempts: 0
    };

    // Comprehensive event monitoring for regression detection
    page.on('console', msg => {
      const text = `${msg.type()}: ${msg.text()}`;
      diagnostics.consoleMessages.push(text);

      // Track CSP violations that may block WebSocket
      if (text.includes('Content Security Policy') || text.includes('csp-violation')) {
        diagnostics.cspViolations.push(text);
      }

      // Track LiveView/Phoenix reconnection attempts
      if (text.includes('reconnect') || text.includes('LiveView') || text.includes('Phoenix')) {
        diagnostics.reconnectionAttempts++;
        if (diagnostics.reconnectionAttempts > 3) {
          diagnostics.connectionStable = false;
        }
      }
    });

    page.on('pageerror', err => {
      diagnostics.pageErrors.push(String(err));
      // JavaScript errors may indicate WebSocket/LiveView issues
      if (String(err).includes('WebSocket') || String(err).includes('LiveView')) {
        diagnostics.connectionStable = false;
      }
    });

    page.on('requestfailed', req => {
      const failure = `${req.method()} ${req.url()} ${req.failure()?.errorText}`;
      diagnostics.failedRequests.push(failure);

      // Critical asset failures may break LiveView
      if (req.url().includes('/assets/') || req.url().includes('websocket') || req.url().includes('live/')) {
        diagnostics.connectionStable = false;
      }
    });

    page.on('websocket', ws => {
      diagnostics.websockets.push(ws.url());
      console.log(`WebSocket opened: ${ws.url()}`);

      ws.on('close', () => {
        diagnostics.wsClosed.push(ws.url());
        console.log(`WebSocket closed: ${ws.url()}`);

        // Unexpected closure may indicate problems
        const uptime = Date.now() - diagnostics.startTime;
        if (uptime < 20000) { // Closed within 20 seconds
          diagnostics.connectionStable = false;
        }
      });

      ws.on('framereceived', frame => {
        // Monitor WebSocket traffic for error patterns
        const data = frame.payload;
        if (data.includes('error') || data.includes('disconnect')) {
          diagnostics.wsErrors.push(data);
        }
      });

      ws.on('framesent', frame => {
        // Monitor outgoing frames for reconnection patterns
        const data = frame.payload;
        if (data.includes('heartbeat') || data.includes('join')) {
          // Normal traffic - good sign
        }
      });
    });

    // Phase 1: Initial page load and WebSocket establishment
    console.log(`Testing WebSocket stability: ${target}`);
    await page.goto(target, {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });

    // Wait for potential LiveView initialization
    await page.waitForTimeout(5000);

    // Phase 2: Check for immediate connection problems
    const reconnectBanner = await page.locator([
      '#connection-status:visible',
      '.phx-disconnected:visible',
      '[data-phx-main] .reconnecting:visible',
      '.phx-error:visible',
      '[data-phx-error]:visible',
      'text=Reconnecting'
    ].join(', ')).count();

    if (reconnectBanner > 0) {
      diagnostics.connectionStable = false;
      console.log(`WARNING: Reconnection banner visible (${reconnectBanner} elements)`);
    }

    // Phase 3: Extended monitoring with periodic checks
    const monitorDuration = process.env.VALIDATION_MODE === 'true' ? 25000 : 60000;
    const checks = process.env.VALIDATION_MODE === 'true' ? 3 : 6;
    const checkInterval = monitorDuration / checks;

    for (let i = 0; i < checks; i++) {
      await page.waitForTimeout(checkInterval);

      const currentReconnectVisible = await page.locator('text=Reconnecting').isVisible();
      const currentReconnectCount = await page.locator('text=Reconnecting').count();

      console.log(`[${Math.round(i * checkInterval / 1000)}s] Reconnect visible: ${currentReconnectVisible}, count: ${currentReconnectCount}`);
      console.log(`[${Math.round(i * checkInterval / 1000)}s] WebSockets: ${diagnostics.websockets.length} opened, ${diagnostics.wsClosed.length} closed`);

      if (currentReconnectVisible) {
        console.log(`[${Math.round(i * checkInterval / 1000)}s] RECONNECTION DETECTED - early failure`);
        diagnostics.connectionStable = false;
        break;
      }
    }

    // Phase 4: Final stability assessment
    const finalReconnectBanner = await page.locator([
      '#connection-status:visible',
      '.phx-disconnected:visible',
      '[data-phx-main] .reconnecting:visible',
      'text=Reconnecting'
    ].join(', ')).count();

    const bodyClass = await page.locator('body').getAttribute('class');
    const phxMain = await page.locator('[data-phx-main]').count();

    // Phase 5: Critical assertions for regression prevention
    console.log('\n=== WEBSOCKET STABILITY DIAGNOSTIC RESULTS ===');
    console.log(`Duration: ${(Date.now() - diagnostics.startTime) / 1000}s`);
    console.log(`WebSockets opened: ${diagnostics.websockets.length}`);
    console.log(`WebSockets closed: ${diagnostics.wsClosed.length}`);
    console.log(`Reconnection attempts: ${diagnostics.reconnectionAttempts}`);
    console.log(`Connection stable: ${diagnostics.connectionStable}`);
    console.log(`CSP violations: ${diagnostics.cspViolations.length}`);
    console.log(`Failed requests: ${diagnostics.failedRequests.length}`);
    console.log(`Page errors: ${diagnostics.pageErrors.length}`);
    console.log(`LiveView elements: ${phxMain}`);
    console.log(`Body class: ${bodyClass}`);

    // Log critical issues for debugging
    if (diagnostics.cspViolations.length > 0) {
      console.log('CSP Violations:', JSON.stringify(diagnostics.cspViolations));
    }
    if (diagnostics.failedRequests.length > 0) {
      console.log('Failed Requests:', JSON.stringify(diagnostics.failedRequests));
    }
    if (diagnostics.pageErrors.length > 0) {
      console.log('Page Errors:', JSON.stringify(diagnostics.pageErrors));
    }

    // Critical error patterns that indicate regression
    const criticalErrors = diagnostics.consoleMessages.filter(msg =>
      /websocket.*error|liveview.*error|csp.*violation|origin.*refused|connection.*refused/i.test(msg)
    );

    if (criticalErrors.length > 0) {
      console.log('Critical Error Patterns:', JSON.stringify(criticalErrors));
    }

    // REGRESSION PREVENTION ASSERTIONS
    // These assertions MUST pass to prevent deployment of regression

    // 1. Basic connectivity
    expect(diagnostics.websockets.length,
      'WebSocket connection must be established (check origin/CSP/network config)').toBeGreaterThan(0);

    // 2. Connection stability
    expect(diagnostics.connectionStable,
      'WebSocket connection must remain stable (check for reconnection loops)').toBe(true);

    // 3. No critical CSP violations blocking WebSocket
    expect(diagnostics.cspViolations.length,
      'No CSP violations should block WebSocket connections').toBe(0);

    // 4. No reconnection banner visible at end of test
    expect(finalReconnectBanner,
      'No LiveView reconnection banner should be visible after stabilization').toBe(0);

    // 5. Reasonable reconnection attempt count
    expect(diagnostics.reconnectionAttempts,
      'Excessive reconnection attempts indicate configuration problems').toBeLessThan(5);

    // 6. No critical asset failures
    const criticalAssetFailures = diagnostics.failedRequests.filter(req =>
      req.includes('/assets/app.js') || req.includes('/assets/app.css') || req.includes('websocket')
    );
    expect(criticalAssetFailures.length,
      'Critical assets (JS/CSS/WebSocket) must load successfully').toBe(0);

    console.log('✅ WebSocket stability test PASSED - no regression detected');
  });

  test('favicon availability (non-blocking monitoring)', async ({ page }) => {
    // Non-blocking test for favicon - warns but doesn't fail validation
    const response = await page.request.get(`${target}/favicon.ico`);
    const status = response.status();

    console.log(`Favicon check: HTTP ${status}`);

    if (status !== 200) {
      console.log('⚠️  NOTICE: Favicon not available (non-critical for WebSocket stability)');
    } else {
      console.log('✅ Favicon available');
    }

    // Always pass - this is monitoring only
    expect(true).toBe(true);
  });
});

// Increase test timeout for production validation pipeline
test.setTimeout(process.env.VALIDATION_MODE === 'true' ? 60000 : 120000);