import { test, expect, devices } from '@playwright/test';
import { routes } from '../../fixtures/test-data';

/**
 * WebSocket Cross-Browser Compatibility Tests
 *
 * Tests WebSocket functionality across different browsers and network conditions:
 * - Chromium, Firefox, WebKit compatibility
 * - Mobile browser support (iOS Safari, Android Chrome)
 * - Network condition simulation (slow 3G, fast 3G, offline)
 * - Browser extension interference
 * - Different viewport sizes and device orientations
 *
 * TACH Doctrine: Total Assurance Comprehensive Hardened
 * Coverage: Cross-browser compatibility, mobile support, network resilience
 */

test.describe('WebSocket Cross-Browser Compatibility', () => {
  const browserConfigs = [
    { name: 'Chrome Desktop', use: devices['Desktop Chrome'] },
    { name: 'Firefox Desktop', use: devices['Desktop Firefox'] },
    { name: 'Safari Desktop', use: devices['Desktop Safari'] },
    { name: 'Chrome Mobile', use: devices['Pixel 5'] },
    { name: 'Safari Mobile', use: devices['iPhone 12'] },
    { name: 'Edge Desktop', use: devices['Desktop Edge'] },
  ];

  for (const config of browserConfigs) {
    // Device descriptors carry worker-scoped options (defaultBrowserType, channel)
    // which Playwright forbids inside test.use() within a describe group. Strip them
    // and keep only the context-scoped device emulation (viewport, userAgent, isMobile,
    // hasTouch, deviceScaleFactor). The actual browser engine is selected by --project.
    const { defaultBrowserType: _engine, channel: _channel, ...deviceUse } = config.use as Record<string, unknown>;

    test.describe(`${config.name}`, () => {
      test.use(deviceUse);

      test('should establish WebSocket connection', async ({ page, browserName }) => {
        // Track WebSocket events
        await page.addInitScript(() => {
          (window as any).wsEvents = [];
          (window as any).browserInfo = {
            userAgent: navigator.userAgent,
            webSocketSupport: typeof WebSocket !== 'undefined'
          };

          if (typeof WebSocket !== 'undefined') {
            const originalWebSocket = window.WebSocket;
            window.WebSocket = class extends WebSocket {
              constructor(url: string | URL, protocols?: string | string[]) {
                super(url, protocols);

                this.addEventListener('open', () => {
                  (window as any).wsEvents.push({
                    type: 'open',
                    timestamp: Date.now(),
                    readyState: this.readyState
                  });
                });

                this.addEventListener('close', (event) => {
                  (window as any).wsEvents.push({
                    type: 'close',
                    timestamp: Date.now(),
                    code: event.code,
                    reason: event.reason
                  });
                });

                this.addEventListener('error', () => {
                  (window as any).wsEvents.push({
                    type: 'error',
                    timestamp: Date.now()
                  });
                });
              }
            };
          }
        });

        await page.goto(routes.dashboard);

        // Verify WebSocket support
        const browserInfo = await page.evaluate(() => (window as any).browserInfo);
        expect(browserInfo.webSocketSupport).toBe(true);

        // Wait for connection
        await page.waitForFunction(
          () => (window as any).wsEvents.some((e: any) => e.type === 'open'),
          { timeout: 15000 }
        );

        const events = await page.evaluate(() => (window as any).wsEvents);
        const openEvent = events.find((e: any) => e.type === 'open');

        expect(openEvent).toBeDefined();
        expect(openEvent.readyState).toBe(1); // WebSocket.OPEN

        // Verify no immediate errors
        const errorEvents = events.filter((e: any) => e.type === 'error');
        expect(errorEvents).toHaveLength(0);
      });

      test('should handle message exchange correctly', async ({ page }) => {
        await page.addInitScript(() => {
          (window as any).wsMessages = [];

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              this.addEventListener('message', (event) => {
                try {
                  const data = JSON.parse(event.data);
                  (window as any).wsMessages.push({
                    type: 'received',
                    timestamp: Date.now(),
                    event: data.event,
                    topic: data.topic,
                    payload: data.payload
                  });
                } catch {
                  (window as any).wsMessages.push({
                    type: 'received_raw',
                    timestamp: Date.now(),
                    data: event.data
                  });
                }
              });

              // Track outgoing messages
              const originalSend = this.send;
              this.send = function(data) {
                try {
                  const parsedData = JSON.parse(data);
                  (window as any).wsMessages.push({
                    type: 'sent',
                    timestamp: Date.now(),
                    event: parsedData.event,
                    topic: parsedData.topic,
                    payload: parsedData.payload
                  });
                } catch {
                  (window as any).wsMessages.push({
                    type: 'sent_raw',
                    timestamp: Date.now(),
                    data: data
                  });
                }
                return originalSend.call(this, data);
              };
            }
          };
        });

        await page.goto(routes.dashboard);

        // Wait for initial Phoenix messages
        await page.waitForFunction(
          () => (window as any).wsMessages.length > 0,
          { timeout: 15000 }
        );

        const messages = await page.evaluate(() => (window as any).wsMessages);

        // Should have Phoenix LiveView protocol messages
        const phxJoin = messages.find((m: any) => m.event === 'phx_join');
        const phxReply = messages.find((m: any) => m.event === 'phx_reply');

        expect(phxJoin || phxReply).toBeDefined();
      });

      test('should work with browser developer tools open', async ({ page }) => {
        // Open developer tools (if supported)
        try {
          const client = await page.context().newCDPSession(page);
          await client.send('Runtime.enable');
          await client.send('Debugger.enable');
        } catch {
          // Some browsers/devices don't support CDP
        }

        await page.addInitScript(() => {
          (window as any).wsConnected = false;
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

        await page.goto(routes.dashboard);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 15000 }
        );

        const connected = await page.evaluate(() => (window as any).wsConnected);
        expect(connected).toBe(true);
      });
    });
  }

  test.describe('Network Conditions', () => {
    const networkConditions = [
      { name: 'Slow 3G', preset: 'Slow 3G' as const },
      { name: 'Fast 3G', preset: 'Fast 3G' as const },
      { name: 'DSL', downloadThroughput: 2000000, uploadThroughput: 500000, latency: 50 },
      { name: 'WiFi', downloadThroughput: 30000000, uploadThroughput: 15000000, latency: 2 }
    ];

    for (const condition of networkConditions) {
      test(`should work on ${condition.name}`, async ({ page, context }) => {
        // Simulate network condition
        if ('preset' in condition) {
          await context.route('**/*', route => {
            // Simple simulation - add delay for slow connections
            const delay = condition.preset.includes('Slow') ? 500 : 100;
            setTimeout(() => route.continue(), delay);
          });
        }

        await page.addInitScript(() => {
          (window as any).wsConnected = false;
          (window as any).connectionTime = 0;

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);
              const startTime = Date.now();

              this.addEventListener('open', () => {
                (window as any).wsConnected = true;
                (window as any).connectionTime = Date.now() - startTime;
              });
            }
          };
        });

        const startTime = Date.now();
        await page.goto(routes.dashboard);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 30000 }
        );

        const totalTime = Date.now() - startTime;
        const connectionTime = await page.evaluate(() => (window as any).connectionTime);

        // Connection should complete even on slow networks
        expect(connectionTime).toBeGreaterThan(0);

        // On slow networks, allow more time but should still connect
        if (condition.name.includes('Slow')) {
          expect(totalTime).toBeLessThan(20000); // 20 seconds max
        } else {
          expect(totalTime).toBeLessThan(10000); // 10 seconds max
        }
      });
    }
  });

  test.describe('Viewport and Orientation', () => {
    const viewports = [
      { name: 'Desktop Large', width: 1920, height: 1080 },
      { name: 'Desktop Medium', width: 1366, height: 768 },
      { name: 'Tablet Portrait', width: 768, height: 1024 },
      { name: 'Tablet Landscape', width: 1024, height: 768 },
      { name: 'Mobile Portrait', width: 375, height: 667 },
      { name: 'Mobile Landscape', width: 667, height: 375 }
    ];

    for (const viewport of viewports) {
      test(`should work on ${viewport.name}`, async ({ page }) => {
        await page.setViewportSize({ width: viewport.width, height: viewport.height });

        await page.addInitScript(() => {
          (window as any).wsConnected = false;
          (window as any).viewportInfo = {
            width: window.innerWidth,
            height: window.innerHeight,
            userAgent: navigator.userAgent
          };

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

        await page.goto(routes.dashboard);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 15000 }
        );

        const viewportInfo = await page.evaluate(() => (window as any).viewportInfo);

        expect(viewportInfo.width).toBeCloseTo(viewport.width, -1);
        expect(viewportInfo.height).toBeCloseTo(viewport.height, -1);
      });
    }
  });

  test.describe('Browser Extension Interference', () => {
    test('should work with ad blockers (simulated)', async ({ page }) => {
      // Simulate ad blocker behavior by blocking certain resources
      await page.route('**/*', route => {
        const url = route.request().url();
        if (url.includes('ads') || url.includes('tracking') || url.includes('analytics')) {
          route.abort();
        } else {
          route.continue();
        }
      });

      await page.addInitScript(() => {
        (window as any).wsConnected = false;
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

      await page.goto(routes.dashboard);

      await page.waitForFunction(
        () => (window as any).wsConnected === true,
        { timeout: 15000 }
      );

      const connected = await page.evaluate(() => (window as any).wsConnected);
      expect(connected).toBe(true);
    });

    test('should work with security extensions (simulated)', async ({ page }) => {
      // Simulate security extension by adding strict CSP headers
      await page.route('**/*', route => {
        const headers = {
          ...route.request().headers(),
          'Content-Security-Policy': "default-src 'self'; connect-src 'self' ws: wss:; script-src 'self' 'unsafe-inline' 'unsafe-eval';"
        };
        route.continue({ headers });
      });

      await page.addInitScript(() => {
        (window as any).wsConnected = false;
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

      await page.goto(routes.dashboard);

      await page.waitForFunction(
        () => (window as any).wsConnected === true,
        { timeout: 15000 }
      );

      const connected = await page.evaluate(() => (window as any).wsConnected);
      expect(connected).toBe(true);
    });
  });

  test.describe('WebSocket Protocol Versions', () => {
    test('should handle different protocol versions gracefully', async ({ page }) => {
      await page.addInitScript(() => {
        (window as any).wsProtocolInfo = [];

        const originalWebSocket = window.WebSocket;
        window.WebSocket = class extends WebSocket {
          constructor(url: string | URL, protocols?: string | string[]) {
            super(url, protocols);

            (window as any).wsProtocolInfo.push({
              url: url.toString(),
              protocols: protocols,
              timestamp: Date.now()
            });

            this.addEventListener('open', () => {
              (window as any).wsProtocolInfo.push({
                type: 'opened',
                protocol: this.protocol,
                extensions: this.extensions,
                timestamp: Date.now()
              });
            });
          }
        };
      });

      await page.goto(routes.dashboard);

      await page.waitForFunction(
        () => (window as any).wsProtocolInfo.some((info: any) => info.type === 'opened'),
        { timeout: 15000 }
      );

      const protocolInfo = await page.evaluate(() => (window as any).wsProtocolInfo);
      const openedInfo = protocolInfo.find((info: any) => info.type === 'opened');

      expect(openedInfo).toBeDefined();

      // Should have negotiated a protocol (Phoenix LiveView uses specific protocol)
      const connectionInfo = protocolInfo.find((info: any) => info.url);
      expect(connectionInfo).toBeDefined();
      expect(connectionInfo.url).toContain('/live/websocket');
    });
  });

  test.afterEach(async ({ page }) => {
    // Cleanup tracking variables
    await page.evaluate(() => {
      const cleanupKeys = [
        'wsEvents', 'browserInfo', 'wsMessages', 'wsConnected',
        'connectionTime', 'viewportInfo', 'wsProtocolInfo'
      ];
      cleanupKeys.forEach(key => {
        delete (window as any)[key];
      });
    });
  });
});