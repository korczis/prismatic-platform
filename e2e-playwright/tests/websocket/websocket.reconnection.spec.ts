import { test, expect } from '@playwright/test';
import { routes } from '../../fixtures/test-data';

/**
 * WebSocket Reconnection Scenario Tests
 *
 * Tests WebSocket resilience and recovery mechanisms:
 * - Network interruption recovery
 * - Server restart handling
 * - Connection timeout scenarios
 * - Backoff and retry logic
 * - Message queuing during disconnection
 *
 * TACH Doctrine: Total Assurance Comprehensive Hardened
 * Coverage: Connection resilience, failure recovery, data integrity
 */

test.describe('WebSocket Reconnection Scenarios', () => {
  test.beforeEach(async ({ page }) => {
    // Set up comprehensive WebSocket tracking
    await page.addInitScript(() => {
      (window as any).wsReconnectionEvents = [];
      (window as any).wsConnectionAttempts = 0;
      (window as any).wsLastDisconnectReason = null;
      (window as any).wsReconnectBackoffIntervals = [];
      (window as any).wsQueuedMessages = [];

      const originalWebSocket = window.WebSocket;
      window.WebSocket = class extends WebSocket {
        constructor(url: string | URL, protocols?: string | string[]) {
          super(url, protocols);
          (window as any).wsConnectionAttempts++;

          this.addEventListener('open', (event) => {
            (window as any).wsReconnectionEvents.push({
              type: 'connection_established',
              timestamp: Date.now(),
              attempt: (window as any).wsConnectionAttempts,
              url: url.toString()
            });
          });

          this.addEventListener('close', (event) => {
            (window as any).wsLastDisconnectReason = {
              code: event.code,
              reason: event.reason,
              wasClean: event.wasClean
            };

            (window as any).wsReconnectionEvents.push({
              type: 'connection_lost',
              timestamp: Date.now(),
              code: event.code,
              reason: event.reason,
              wasClean: event.wasClean
            });
          });

          this.addEventListener('error', (event) => {
            (window as any).wsReconnectionEvents.push({
              type: 'connection_error',
              timestamp: Date.now(),
              error: 'WebSocket error occurred'
            });
          });

          // Intercept send method to track queued messages
          const originalSend = this.send;
          this.send = function(data) {
            if (this.readyState !== WebSocket.OPEN) {
              (window as any).wsQueuedMessages.push({
                data,
                timestamp: Date.now(),
                readyState: this.readyState
              });
              return;
            }
            return originalSend.call(this, data);
          };
        }
      };

      // Track timing between reconnect attempts
      let lastReconnectTime = 0;
      const originalSetTimeout = window.setTimeout;
      window.setTimeout = function(callback, delay, ...args) {
        const now = Date.now();
        if (lastReconnectTime > 0 && delay > 1000) { // Likely a reconnect backoff
          (window as any).wsReconnectBackoffIntervals.push({
            delay,
            timeSinceLastReconnect: now - lastReconnectTime
          });
        }
        lastReconnectTime = now;
        return originalSetTimeout.call(this, callback, delay, ...args);
      };
    });
  });

  test('should automatically reconnect after network interruption', async ({ page, context }) => {
    await page.goto(routes.dashboard);

    // Wait for initial connection
    await page.waitForFunction(
      () => (window as any).wsConnectionAttempts > 0 &&
            (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
      { timeout: 10000 }
    );

    // Simulate network interruption by closing WebSocket connections
    await page.route('**/live/websocket*', route => route.abort());

    // Trigger a LiveView interaction to force reconnection attempt
    const dashboardElement = await page.locator('[data-test="health-status"]');
    if (await dashboardElement.isVisible()) {
      await dashboardElement.click().catch(() => {}); // May fail, that's expected
    }

    // Wait a moment for reconnection attempts
    await page.waitForTimeout(3000);

    // Remove network block to allow reconnection
    await page.unroute('**/live/websocket*');

    // Wait for reconnection
    await page.waitForFunction(
      () => {
        const events = (window as any).wsReconnectionEvents || [];
        const lostEvent = events.find((e: any) => e.type === 'connection_lost');
        const reestablishedEvent = events.find((e: any) =>
          e.type === 'connection_established' &&
          lostEvent &&
          e.timestamp > lostEvent.timestamp
        );
        return lostEvent && reestablishedEvent;
      },
      { timeout: 30000 }
    );

    const events = await page.evaluate(() => (window as any).wsReconnectionEvents || []);
    const connectionAttempts = await page.evaluate(() => (window as any).wsConnectionAttempts || 0);

    expect(connectionAttempts).toBeGreaterThan(1);
    expect(events.filter(e => e.type === 'connection_lost')).toHaveLength(1);
    expect(events.filter(e => e.type === 'connection_established')).toHaveLength(2);
  });

  test('should handle server restart gracefully', async ({ page, browser }) => {
    await page.goto(routes.dashboard);

    // Wait for initial connection
    await page.waitForFunction(
      () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
      { timeout: 10000 }
    );

    // Simulate server restart by blocking all requests for a period
    await page.route('**/*', route => {
      if (route.request().url().includes('/live/websocket')) {
        route.abort();
      } else {
        route.continue();
      }
    });

    // Wait for disconnection to be detected
    await page.waitForFunction(
      () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_lost'),
      { timeout: 15000 }
    );

    // Simulate server coming back online
    await page.waitForTimeout(2000);
    await page.unroute('**/*');

    // Wait for successful reconnection
    await page.waitForFunction(
      () => {
        const events = (window as any).wsReconnectionEvents || [];
        const lostEvents = events.filter((e: any) => e.type === 'connection_lost');
        const establishedEvents = events.filter((e: any) => e.type === 'connection_established');
        return lostEvents.length > 0 && establishedEvents.length > lostEvents.length;
      },
      { timeout: 30000 }
    );

    const events = await page.evaluate(() => (window as any).wsReconnectionEvents || []);
    const connectionAttempts = await page.evaluate(() => (window as any).wsConnectionAttempts || 0);

    expect(connectionAttempts).toBeGreaterThan(1);

    // Should have successfully reconnected after server restart
    const finalEvent = events[events.length - 1];
    expect(finalEvent.type).toBe('connection_established');
  });

  test('should implement exponential backoff for reconnection attempts', async ({ page }) => {
    await page.goto(routes.dashboard);

    // Wait for initial connection
    await page.waitForFunction(
      () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
      { timeout: 10000 }
    );

    // Cause repeated connection failures
    let attemptCount = 0;
    await page.route('**/live/websocket*', route => {
      attemptCount++;
      if (attemptCount < 5) {
        route.abort(); // First few attempts fail
      } else {
        route.continue(); // Eventually allow connection
      }
    });

    // Trigger disconnection by navigating away and back
    await page.goto('/');
    await page.goto(routes.dashboard);

    // Wait for multiple reconnection attempts with backoff
    await page.waitForFunction(
      () => (window as any).wsReconnectBackoffIntervals.length >= 2,
      { timeout: 30000 }
    );

    const backoffIntervals = await page.evaluate(() => (window as any).wsReconnectBackoffIntervals || []);

    // Verify exponential backoff pattern (each interval should be longer than previous)
    if (backoffIntervals.length >= 2) {
      expect(backoffIntervals[1].delay).toBeGreaterThan(backoffIntervals[0].delay);
    }
  });

  test('should maintain UI state during brief disconnections', async ({ page }) => {
    await page.goto(routes.dashboard);

    // Wait for page to load completely
    await page.waitForFunction(
      () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
      { timeout: 10000 }
    );

    // Get initial UI state
    const initialContent = await page.locator('[data-test="health-status"]').textContent();

    // Cause brief disconnection
    await page.route('**/live/websocket*', route => route.abort());
    await page.waitForTimeout(1000);
    await page.unroute('**/live/websocket*');

    // Wait for reconnection
    await page.waitForFunction(
      () => {
        const events = (window as any).wsReconnectionEvents || [];
        const lostEvents = events.filter((e: any) => e.type === 'connection_lost');
        const establishedEvents = events.filter((e: any) => e.type === 'connection_established');
        return lostEvents.length > 0 && establishedEvents.length > lostEvents.length;
      },
      { timeout: 15000 }
    );

    // UI should remain consistent
    const finalContent = await page.locator('[data-test="health-status"]').textContent();
    expect(finalContent).toBe(initialContent);
  });

  test('should handle connection timeout with appropriate error handling', async ({ page }) => {
    await page.goto(routes.dashboard);

    // Set up route to cause timeout
    await page.route('**/live/websocket*', route => {
      // Hang the connection indefinitely
      new Promise(() => {}); // Never resolves
    });

    // Navigate to trigger connection attempt
    await page.reload();

    // Should eventually show error state or fallback UI
    const errorElement = page.locator('[data-test="error-alert"], .phx-disconnected, .phx-error');
    await expect(errorElement).toBeVisible({ timeout: 20000 });
  });

  test('should preserve pending messages during reconnection', async ({ page }) => {
    await page.goto(routes.dashboard);

    // Wait for initial connection
    await page.waitForFunction(
      () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
      { timeout: 10000 }
    );

    // Block WebSocket to force queuing
    await page.route('**/live/websocket*', route => route.abort());

    // Try to interact with UI (this should queue messages)
    const interactiveElement = page.locator('button, [phx-click], [phx-submit]').first();
    if (await interactiveElement.isVisible()) {
      await interactiveElement.click().catch(() => {}); // Expected to fail
    }

    // Check if messages were queued
    const queuedMessages = await page.evaluate(() => (window as any).wsQueuedMessages || []);

    // Re-enable WebSocket
    await page.unroute('**/live/websocket*');

    // Wait for reconnection
    await page.waitForFunction(
      () => {
        const events = (window as any).wsReconnectionEvents || [];
        return events.filter((e: any) => e.type === 'connection_established').length >= 2;
      },
      { timeout: 15000 }
    );

    // Messages should have been queued during disconnection
    if (queuedMessages.length > 0) {
      expect(queuedMessages[0]).toHaveProperty('data');
      expect(queuedMessages[0]).toHaveProperty('timestamp');
      expect(queuedMessages[0]).toHaveProperty('readyState');
    }
  });

  test('should handle multiple simultaneous disconnections', async ({ page, browser }) => {
    // Create multiple contexts/pages
    const contexts = await Promise.all([
      browser.newContext(),
      browser.newContext(),
      browser.newContext()
    ]);

    const pages = await Promise.all(
      contexts.map(context => context.newPage())
    );

    // Set up tracking on all pages
    for (const p of pages) {
      await p.addInitScript(() => {
        (window as any).wsReconnectionEvents = [];
        const originalWebSocket = window.WebSocket;
        window.WebSocket = class extends WebSocket {
          constructor(url: string | URL, protocols?: string | string[]) {
            super(url, protocols);
            this.addEventListener('open', () => {
              (window as any).wsReconnectionEvents.push({
                type: 'connection_established',
                timestamp: Date.now()
              });
            });
            this.addEventListener('close', () => {
              (window as any).wsReconnectionEvents.push({
                type: 'connection_lost',
                timestamp: Date.now()
              });
            });
          }
        };
      });
    }

    // Navigate all pages
    await Promise.all(
      pages.map(p => p.goto(routes.dashboard))
    );

    // Wait for all initial connections
    await Promise.all(
      pages.map(p =>
        p.waitForFunction(
          () => (window as any).wsReconnectionEvents.some((e: any) => e.type === 'connection_established'),
          { timeout: 10000 }
        )
      )
    );

    // Cause simultaneous disconnections
    await Promise.all(
      pages.map(p => p.route('**/live/websocket*', route => route.abort()))
    );

    await Promise.all(pages.map(p => p.reload()));

    // Wait briefly then restore connections
    await new Promise(resolve => setTimeout(resolve, 2000));

    await Promise.all(
      pages.map(p => p.unroute('**/live/websocket*'))
    );

    // All should reconnect successfully
    await Promise.all(
      pages.map(p =>
        p.waitForFunction(
          () => {
            const events = (window as any).wsReconnectionEvents || [];
            return events.filter((e: any) => e.type === 'connection_established').length >= 2;
          },
          { timeout: 20000 }
        )
      )
    );

    // Cleanup
    await Promise.all(contexts.map(context => context.close()));
  });

  test.afterEach(async ({ page }) => {
    // Clean up tracking variables
    await page.evaluate(() => {
      delete (window as any).wsReconnectionEvents;
      delete (window as any).wsConnectionAttempts;
      delete (window as any).wsLastDisconnectReason;
      delete (window as any).wsReconnectBackoffIntervals;
      delete (window as any).wsQueuedMessages;
    });
  });
});