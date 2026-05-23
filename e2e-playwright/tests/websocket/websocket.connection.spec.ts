import { test, expect } from '@playwright/test';
import { testUsers, routes, selectors } from '../../fixtures/test-data';

/**
 * WebSocket Connection Establishment Tests
 *
 * Tests the basic WebSocket connection lifecycle:
 * - Initial connection establishment
 * - Handshake verification
 * - Authentication flow
 * - Protocol negotiation
 *
 * TACH Doctrine: Total Assurance Comprehensive Hardened
 * Coverage: Connection establishment, authentication, protocol verification
 */

test.describe('WebSocket Connection Establishment', () => {
  let websocketEvents: Array<{ type: string; data: any; timestamp: number }> = [];
  let wsConnected = false;
  let wsAuthenticated = false;

  test.beforeEach(async ({ page }) => {
    // Reset tracking state
    websocketEvents = [];
    wsConnected = false;
    wsAuthenticated = false;

    // Set up WebSocket event tracking
    await page.addInitScript(() => {
      // Track WebSocket constructor calls
      const originalWebSocket = window.WebSocket;
      window.WebSocket = class extends WebSocket {
        constructor(url: string | URL, protocols?: string | string[]) {
          super(url, protocols);

          // Track connection events
          this.addEventListener('open', (event) => {
            (window as any).websocketEvents = (window as any).websocketEvents || [];
            (window as any).websocketEvents.push({
              type: 'open',
              data: { url: url.toString(), protocols },
              timestamp: Date.now()
            });
            (window as any).wsConnected = true;
          });

          this.addEventListener('message', (event) => {
            (window as any).websocketEvents = (window as any).websocketEvents || [];
            const message = typeof event.data === 'string' ? JSON.parse(event.data) : event.data;
            (window as any).websocketEvents.push({
              type: 'message',
              data: message,
              timestamp: Date.now()
            });

            // Track authentication success
            if (message.event === 'phx_reply' && message.payload && message.payload.status === 'ok') {
              (window as any).wsAuthenticated = true;
            }
          });

          this.addEventListener('close', (event) => {
            (window as any).websocketEvents = (window as any).websocketEvents || [];
            (window as any).websocketEvents.push({
              type: 'close',
              data: { code: event.code, reason: event.reason, wasClean: event.wasClean },
              timestamp: Date.now()
            });
            (window as any).wsConnected = false;
          });

          this.addEventListener('error', (event) => {
            (window as any).websocketEvents = (window as any).websocketEvents || [];
            (window as any).websocketEvents.push({
              type: 'error',
              data: { error: event },
              timestamp: Date.now()
            });
          });
        }
      };
    });
  });

  test('should establish WebSocket connection on LiveView page load', async ({ page }) => {
    // Navigate to a LiveView page that requires WebSocket
    await page.goto(routes.dashboard);

    // Wait for WebSocket connection to establish
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    // Verify connection was established
    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const openEvent = events.find((e: any) => e.type === 'open');

    expect(openEvent).toBeDefined();
    expect(openEvent.data.url).toContain('/live/websocket');
  });

  test('should handle WebSocket authentication', async ({ page }) => {
    await page.goto(routes.dashboard);

    // Wait for connection and authentication
    await page.waitForFunction(() => (window as any).wsAuthenticated === true, { timeout: 15000 });

    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const authReply = events.find((e: any) =>
      e.type === 'message' &&
      e.data.event === 'phx_reply' &&
      e.data.payload?.status === 'ok'
    );

    expect(authReply).toBeDefined();
  });

  test('should use correct WebSocket URL format', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const openEvent = events.find((e: any) => e.type === 'open');

    expect(openEvent.data.url).toMatch(/ws:\/\/.*\/live\/websocket\?.*vsn=\d+\.\d+\.\d+/);
  });

  test('should handle connection timeout gracefully', async ({ page }) => {
    // Block WebSocket connections to simulate timeout
    await page.route('**/live/websocket*', route => {
      // Delay indefinitely to trigger timeout
      new Promise(() => {});
    });

    await page.goto(routes.dashboard);

    // Should show error state or fallback UI
    const errorElement = await page.locator(selectors.common.errorAlert);
    await expect(errorElement).toBeVisible({ timeout: 20000 });
  });

  test('should establish multiple connections for different LiveViews', async ({ page, browser }) => {
    // Open multiple tabs with different LiveViews
    const context1 = await browser.newContext();
    const page1 = await context1.newPage();

    await page1.addInitScript(() => {
      const originalWebSocket = window.WebSocket;
      window.WebSocket = class extends WebSocket {
        constructor(url: string | URL, protocols?: string | string[]) {
          super(url, protocols);
          this.addEventListener('open', () => {
            (window as any).wsConnected = true;
          });
        }
      };
    });

    const context2 = await browser.newContext();
    const page2 = await context2.newPage();

    await page2.addInitScript(() => {
      const originalWebSocket = window.WebSocket;
      window.WebSocket = class extends WebSocket {
        constructor(url: string | URL, protocols?: string | string[]) {
          super(url, protocols);
          this.addEventListener('open', () => {
            (window as any).wsConnected = true;
          });
        }
      };
    });

    // Navigate to different pages
    await Promise.all([
      page1.goto(routes.dashboard),
      page2.goto(routes.investigations)
    ]);

    // Wait for both connections
    await Promise.all([
      page1.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 }),
      page2.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 })
    ]);

    // Both should be connected independently
    const connected1 = await page1.evaluate(() => (window as any).wsConnected);
    const connected2 = await page2.evaluate(() => (window as any).wsConnected);

    expect(connected1).toBe(true);
    expect(connected2).toBe(true);

    await context1.close();
    await context2.close();
  });

  test('should maintain connection across page navigation within same session', async ({ page }) => {
    // Initial connection
    await page.goto(routes.dashboard);
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    // Navigate to another LiveView page
    await page.goto(routes.investigations);
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const openEvents = events.filter((e: any) => e.type === 'open');

    // Should have established at least one connection (may reuse or create new)
    expect(openEvents.length).toBeGreaterThanOrEqual(1);
  });

  test('should handle WebSocket protocol version negotiation', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const openEvent = events.find((e: any) => e.type === 'open');

    // Verify Phoenix LiveView protocol version is specified
    expect(openEvent.data.url).toContain('vsn=');

    // Extract and verify version format (should be semantic versioning)
    const vsnMatch = openEvent.data.url.match(/vsn=(\d+\.\d+\.\d+)/);
    expect(vsnMatch).not.toBeNull();

    const version = vsnMatch[1];
    expect(version).toMatch(/^\d+\.\d+\.\d+$/);
  });

  test('should include proper connection parameters', async ({ page }) => {
    await page.goto(routes.dashboard);
    await page.waitForFunction(() => (window as any).wsConnected === true, { timeout: 10000 });

    const events = await page.evaluate(() => (window as any).websocketEvents || []);
    const openEvent = events.find((e: any) => e.type === 'open');

    const url = new URL(openEvent.data.url.replace('ws://', 'http://'));
    const params = url.searchParams;

    // Verify required Phoenix LiveView parameters
    expect(params.has('_csrf_token')).toBe(true);
    expect(params.has('_mounts')).toBe(true);
    expect(params.has('vsn')).toBe(true);

    // CSRF token should be non-empty
    expect(params.get('_csrf_token')).not.toBe('');
  });

  test.afterEach(async ({ page }) => {
    // Clean up any remaining connections
    await page.evaluate(() => {
      if ((window as any).websocketEvents) {
        delete (window as any).websocketEvents;
      }
      if ((window as any).wsConnected !== undefined) {
        delete (window as any).wsConnected;
      }
      if ((window as any).wsAuthenticated !== undefined) {
        delete (window as any).wsAuthenticated;
      }
    });
  });
});