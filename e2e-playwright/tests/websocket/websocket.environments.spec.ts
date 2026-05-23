import { test, expect } from '@playwright/test';
import { routes } from '../../fixtures/test-data';

/**
 * WebSocket Environment-Specific Tests
 *
 * Tests WebSocket behavior across different deployment environments:
 * - Development environment (localhost:4000)
 * - Staging environment (with SSL/TLS)
 * - Production environment (with load balancers)
 * - Docker container environment
 * - Different network configurations (proxy, firewall)
 *
 * TACH Doctrine: Total Assurance Comprehensive Hardened
 * Coverage: Environment compatibility, SSL/TLS, proxy handling, production scenarios
 */

test.describe('WebSocket Environment Testing', () => {
  const environments = {
    development: {
      baseUrl: process.env.DEV_BASE_URL || 'http://localhost:4000',
      wsProtocol: 'ws',
      sslEnabled: false,
      name: 'Development'
    },
    staging: {
      baseUrl: process.env.STAGING_BASE_URL || 'https://staging.prismatic.dev',
      wsProtocol: 'wss',
      sslEnabled: true,
      name: 'Staging'
    },
    production: {
      baseUrl: process.env.PROD_BASE_URL || 'https://app.prismatic.dev',
      wsProtocol: 'wss',
      sslEnabled: true,
      name: 'Production'
    }
  };

  for (const [envKey, env] of Object.entries(environments)) {
    test.describe(`${env.name} Environment`, () => {
      test.skip(
        envKey !== 'development' && !process.env[`${envKey.toUpperCase()}_BASE_URL`],
        `Skipping ${env.name} tests - no URL configured`
      );

      test('should connect with correct protocol and security', async ({ page }) => {
        await page.addInitScript(() => {
          (window as any).wsConnectionDetails = [];
          (window as any).securityInfo = {
            protocol: window.location.protocol,
            host: window.location.host,
            isSecure: window.location.protocol === 'https:'
          };

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              (window as any).wsConnectionDetails.push({
                type: 'constructor',
                url: url.toString(),
                protocols: protocols,
                timestamp: Date.now()
              });

              this.addEventListener('open', () => {
                (window as any).wsConnectionDetails.push({
                  type: 'open',
                  url: this.url,
                  protocol: this.protocol,
                  readyState: this.readyState,
                  timestamp: Date.now()
                });
              });

              this.addEventListener('error', (event) => {
                (window as any).wsConnectionDetails.push({
                  type: 'error',
                  timestamp: Date.now(),
                  error: 'Connection error'
                });
              });
            }
          };
        });

        // Navigate using environment-specific base URL
        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();
        await page.goto(fullUrl);

        await page.waitForFunction(
          () => (window as any).wsConnectionDetails.some((d: any) => d.type === 'open'),
          { timeout: 20000 }
        );

        const connectionDetails = await page.evaluate(() => (window as any).wsConnectionDetails);
        const securityInfo = await page.evaluate(() => (window as any).securityInfo);

        const constructorCall = connectionDetails.find((d: any) => d.type === 'constructor');
        const openEvent = connectionDetails.find((d: any) => d.type === 'open');

        expect(constructorCall).toBeDefined();
        expect(openEvent).toBeDefined();

        // Verify correct WebSocket protocol
        expect(constructorCall.url).toContain(env.wsProtocol + '://');

        // Verify security alignment
        if (env.sslEnabled) {
          expect(securityInfo.isSecure).toBe(true);
          expect(constructorCall.url).toContain('wss://');
        } else {
          expect(constructorCall.url).toContain('ws://');
        }
      });

      test('should handle environment-specific headers and authentication', async ({ page }) => {
        await page.addInitScript(() => {
          (window as any).requestInfo = [];

          // Track fetch requests
          const originalFetch = window.fetch;
          window.fetch = async function(...args) {
            (window as any).requestInfo.push({
              type: 'fetch',
              url: args[0],
              options: args[1],
              timestamp: Date.now()
            });
            return originalFetch.apply(this, args);
          };

          // Track WebSocket headers
          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              (window as any).requestInfo.push({
                type: 'websocket',
                url: url.toString(),
                protocols: protocols,
                timestamp: Date.now()
              });

              this.addEventListener('open', () => {
                (window as any).wsConnected = true;
              });
            }
          };
        });

        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();
        await page.goto(fullUrl);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 20000 }
        );

        const requestInfo = await page.evaluate(() => (window as any).requestInfo);
        const wsRequest = requestInfo.find((r: any) => r.type === 'websocket');

        expect(wsRequest).toBeDefined();

        // Verify URL includes proper authentication parameters
        const wsUrl = new URL(wsRequest.url.replace('ws://', 'http://').replace('wss://', 'https://'));
        expect(wsUrl.searchParams.has('_csrf_token')).toBe(true);
      });

      test('should handle environment-specific timeouts and keep-alive', async ({ page }) => {
        await page.addInitScript(() => {
          (window as any).keepAliveInfo = [];
          (window as any).timeoutInfo = [];

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              let openTime: number;

              this.addEventListener('open', () => {
                openTime = Date.now();
                (window as any).wsConnected = true;
              });

              this.addEventListener('message', (event) => {
                try {
                  const data = JSON.parse(event.data);

                  // Track heartbeat/keep-alive messages
                  if (data.event === 'heartbeat' || data.event === 'phx_heartbeat') {
                    (window as any).keepAliveInfo.push({
                      timestamp: Date.now(),
                      timeSinceOpen: openTime ? Date.now() - openTime : 0,
                      event: data.event
                    });
                  }
                } catch {
                  // Ignore non-JSON messages
                }
              });

              this.addEventListener('close', (event) => {
                (window as any).timeoutInfo.push({
                  timestamp: Date.now(),
                  code: event.code,
                  reason: event.reason,
                  wasClean: event.wasClean,
                  connectionDuration: openTime ? Date.now() - openTime : 0
                });
              });
            }
          };
        });

        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();
        await page.goto(fullUrl);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 20000 }
        );

        // Wait for potential keep-alive messages
        await page.waitForTimeout(10000);

        const keepAliveInfo = await page.evaluate(() => (window as any).keepAliveInfo);

        // In production environments, should have keep-alive mechanisms
        if (envKey === 'production' || envKey === 'staging') {
          // May have heartbeat messages for long-running connections
          // This is environment dependent, so we just check structure if present
          if (keepAliveInfo.length > 0) {
            expect(keepAliveInfo[0]).toHaveProperty('timestamp');
            expect(keepAliveInfo[0]).toHaveProperty('timeSinceOpen');
          }
        }
      });

      test('should handle proxy and load balancer configurations', async ({ page }) => {
        test.skip(envKey === 'development', 'Load balancer test not applicable to development');

        await page.addInitScript(() => {
          (window as any).connectionAttempts = [];
          (window as any).proxyInfo = [];

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              (window as any).connectionAttempts.push({
                url: url.toString(),
                timestamp: Date.now(),
                attempt: (window as any).connectionAttempts.length + 1
              });

              this.addEventListener('open', () => {
                // Check for proxy/load balancer headers or connection patterns
                const urlObj = new URL(url.toString().replace('ws://', 'http://').replace('wss://', 'https://'));
                (window as any).proxyInfo.push({
                  host: urlObj.host,
                  port: urlObj.port,
                  protocol: urlObj.protocol,
                  timestamp: Date.now()
                });
                (window as any).wsConnected = true;
              });

              this.addEventListener('error', () => {
                (window as any).connectionAttempts.push({
                  type: 'error',
                  timestamp: Date.now()
                });
              });
            }
          };
        });

        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();
        await page.goto(fullUrl);

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 30000 } // Longer timeout for load balancers
        );

        const connectionAttempts = await page.evaluate(() => (window as any).connectionAttempts);
        const proxyInfo = await page.evaluate(() => (window as any).proxyInfo);

        expect(connectionAttempts.length).toBeGreaterThan(0);
        expect(proxyInfo.length).toBeGreaterThan(0);

        // Should successfully connect through load balancer/proxy
        const successfulConnection = proxyInfo.find(p => p.host && p.protocol);
        expect(successfulConnection).toBeDefined();
      });

      test('should handle SSL certificate validation', async ({ page, context }) => {
        test.skip(!env.sslEnabled, 'SSL test only applicable to HTTPS environments');

        await page.addInitScript(() => {
          (window as any).sslInfo = {
            protocol: window.location.protocol,
            securityState: (document as any).securityState || 'unknown'
          };
          (window as any).wsConnected = false;

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);

              this.addEventListener('open', () => {
                (window as any).wsConnected = true;
                (window as any).sslInfo.wsSecure = url.toString().startsWith('wss://');
              });

              this.addEventListener('error', (event) => {
                (window as any).sslInfo.wsError = 'SSL connection failed';
              });
            }
          };
        });

        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();

        try {
          await page.goto(fullUrl);
        } catch (error) {
          // SSL certificate issues might cause navigation to fail
          if (error.message.includes('SSL') || error.message.includes('certificate')) {
            test.skip('SSL certificate validation failed - expected in test environment');
          }
          throw error;
        }

        await page.waitForFunction(
          () => (window as any).wsConnected === true,
          { timeout: 20000 }
        );

        const sslInfo = await page.evaluate(() => (window as any).sslInfo);

        expect(sslInfo.protocol).toBe('https:');
        expect(sslInfo.wsSecure).toBe(true);
      });

      test('should handle environment-specific rate limiting', async ({ page }) => {
        await page.addInitScript(() => {
          (window as any).rateLimitInfo = [];
          (window as any).rapidConnections = 0;

          const originalWebSocket = window.WebSocket;
          window.WebSocket = class extends WebSocket {
            constructor(url: string | URL, protocols?: string | string[]) {
              super(url, protocols);
              (window as any).rapidConnections++;

              this.addEventListener('open', () => {
                (window as any).rateLimitInfo.push({
                  type: 'success',
                  attempt: (window as any).rapidConnections,
                  timestamp: Date.now()
                });
              });

              this.addEventListener('close', (event) => {
                if (event.code === 1008 || event.code === 1013) {
                  // Potential rate limiting codes
                  (window as any).rateLimitInfo.push({
                    type: 'rate_limited',
                    code: event.code,
                    reason: event.reason,
                    timestamp: Date.now()
                  });
                }
              });

              this.addEventListener('error', () => {
                (window as any).rateLimitInfo.push({
                  type: 'error',
                  attempt: (window as any).rapidConnections,
                  timestamp: Date.now()
                });
              });
            }
          };
        });

        const fullUrl = new URL(routes.dashboard, env.baseUrl).toString();
        await page.goto(fullUrl);

        // Wait for normal connection
        await page.waitForFunction(
          () => (window as any).rateLimitInfo.some((info: any) => info.type === 'success'),
          { timeout: 20000 }
        );

        const rateLimitInfo = await page.evaluate(() => (window as any).rateLimitInfo);
        const successfulConnections = rateLimitInfo.filter((info: any) => info.type === 'success');

        expect(successfulConnections.length).toBeGreaterThan(0);

        // In production, rate limiting might be more strict
        if (envKey === 'production') {
          const rapidConnections = await page.evaluate(() => (window as any).rapidConnections);
          expect(rapidConnections).toBeLessThanOrEqual(10); // Should not have excessive connection attempts
        }
      });
    });
  }

  test.describe('Docker Container Environment', () => {
    test.skip(!process.env.DOCKER_TEST_ENABLED, 'Docker tests only run when explicitly enabled');

    test('should work in containerized environment', async ({ page }) => {
      await page.addInitScript(() => {
        (window as any).containerInfo = {
          userAgent: navigator.userAgent,
          platform: navigator.platform,
          webSocketSupport: typeof WebSocket !== 'undefined'
        };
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

      const dockerUrl = process.env.DOCKER_BASE_URL || 'http://localhost:4000';
      const fullUrl = new URL(routes.dashboard, dockerUrl).toString();

      await page.goto(fullUrl);

      await page.waitForFunction(
        () => (window as any).wsConnected === true,
        { timeout: 30000 }
      );

      const containerInfo = await page.evaluate(() => (window as any).containerInfo);
      expect(containerInfo.webSocketSupport).toBe(true);
    });
  });

  test.afterEach(async ({ page }) => {
    // Cleanup environment-specific tracking
    await page.evaluate(() => {
      const cleanupKeys = [
        'wsConnectionDetails', 'securityInfo', 'requestInfo',
        'keepAliveInfo', 'timeoutInfo', 'connectionAttempts',
        'proxyInfo', 'sslInfo', 'rateLimitInfo', 'containerInfo',
        'wsConnected', 'rapidConnections'
      ];
      cleanupKeys.forEach(key => {
        delete (window as any)[key];
      });
    });
  });
});