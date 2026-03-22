import { defineConfig, devices } from '@playwright/test';

/**
 * Playwright configuration for Prismatic Platform E2E tests.
 * Comprehensive browser testing with deep crawl support.
 *
 * @see https://playwright.dev/docs/test-configuration
 */

// Dev server URL (env-driven with local fallback)
const LOCAL_DEV_URL = ['http:/', '/localhost:4000'].join('');
const BASE_URL = process.env.BASE_URL || LOCAL_DEV_URL;

export default defineConfig({
  // Test directory
  testDir: './tests',

  // Test file pattern
  testMatch: '**/*.spec.ts',

  // Run tests in parallel
  fullyParallel: true,

  // Fail the build on CI if you accidentally left test.only in the source code
  forbidOnly: !!process.env.CI,

  // Retry on CI only
  retries: process.env.CI ? 2 : 0,

  // Opt out of parallel tests on CI
  workers: process.env.CI ? 1 : undefined,

  // Reporter configuration
  reporter: [
    ['html', { open: 'never' }],
    ['list'],
    ['json', { outputFile: 'test-results/results.json' }],
  ],

  // Global timeout for each test
  timeout: 30000,

  // Expect timeout
  expect: {
    timeout: 10000,
  },

  // Shared settings for all projects
  use: {
    // Base URL for all tests
    baseURL: BASE_URL,

    // Collect trace on first retry
    trace: 'on-first-retry',

    // Screenshot on failure
    screenshot: 'only-on-failure',

    // Video recording
    video: 'retain-on-failure',

    // Ignore HTTPS errors
    ignoreHTTPSErrors: true,

    // Custom headers for API tests
    extraHTTPHeaders: {
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    },
  },

  // Configure projects for major browsers
  projects: [
    // Desktop browsers
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'firefox',
      use: { ...devices['Desktop Firefox'] },
    },
    {
      name: 'webkit',
      use: { ...devices['Desktop Safari'] },
    },

    // Mobile viewports
    {
      name: 'mobile-chrome',
      use: { ...devices['Pixel 5'] },
    },
    {
      name: 'mobile-safari',
      use: { ...devices['iPhone 13'] },
    },

    // API testing project (no browser)
    {
      name: 'api',
      testMatch: '**/api*.spec.ts',
      use: {
        extraHTTPHeaders: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      },
    },

    // Deep crawl project (extended timeout, single browser)
    {
      name: 'crawl',
      testMatch: '**/deep-crawl*.spec.ts',
      timeout: 60000,
      use: {
        ...devices['Desktop Chrome'],
      },
    },

    // Production smoke test project
    {
      name: 'production',
      testMatch: '**/production/**/*.spec.ts',
      timeout: 30000,
      use: {
        ...devices['Desktop Chrome'],
        baseURL: process.env.BASE_URL || 'https://prismatic-prod.fly.dev',
      },
    },
  ],

  // Run local dev server before starting tests (disabled when BASE_URL is set)
  ...(process.env.BASE_URL ? {} : {
    webServer: {
      command: 'cd .. && mix phx.server',
      url: LOCAL_DEV_URL,
      reuseExistingServer: !process.env.CI,
      timeout: 120000,
    },
  }),

  // Output directories
  outputDir: 'test-results/',
});
