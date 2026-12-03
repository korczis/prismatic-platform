import { defineConfig, devices } from '@playwright/test';

/**
 * Prismatic Platform E2E Test Configuration
 *
 * ARCHER SUPREME Mission: Comprehensive E2E testing
 * from account creation to full platform usage
 */
export default defineConfig({
  testDir: './tests',

  // Exclude obsolete control-tower specs that test non-existent routes
  testIgnore: [
    '**/tests/control-tower/ui_visual_proof_batch1.spec.ts',
    '**/tests/control-tower/complete_ui_validation.spec.ts',
  ],

  // Run tests in parallel for speed
  fullyParallel: true,

  // Fail the build on CI if you accidentally left test.only
  forbidOnly: !!process.env.CI,

  // Retry on CI only
  retries: process.env.CI ? 2 : 0,

  // Parallel workers - 50% of CPUs on CI, all locally
  workers: process.env.CI ? 1 : undefined,

  // Reporter configuration
  reporter: [
    ['list'],
    ['html', { open: 'never' }],
    ['json', { outputFile: 'test-results/results.json' }]
  ],

  // Shared settings for all projects
  use: {
    // Base URL for the Phoenix server
    // Main platform: http://localhost:4000
    // AI Drift standalone: http://localhost:4003
    baseURL: process.env.PLAYWRIGHT_BASE_URL || 'http://localhost:4000',

    // Collect trace on failure
    trace: 'on-first-retry',

    // Screenshot on failure
    screenshot: 'only-on-failure',

    // Video on failure
    video: 'on-first-retry',

    // Timeout for actions
    actionTimeout: 10000,

    // Navigation timeout
    navigationTimeout: 30000,
  },

  // Configure projects for major browsers
  projects: [
    // app_ide runs on its own endpoint (dev port 4007, no login). The project exists only when
    // APP_IDE_URL names that server; APP_IDE_CHANNEL=chrome uses the installed Chrome.
    ...(process.env.APP_IDE_URL
      ? [
          {
            name: 'app-ide',
            testMatch: /app_ide\/.*\.spec\.ts/,
            use: { ...devices['Desktop Chrome'], channel: process.env.APP_IDE_CHANNEL },
          },
        ]
      : []),

    // Setup project - runs first to handle auth state
    {
      name: 'setup',
      testMatch: /.*\.setup\.ts/,
    },

    {
      name: 'chromium',
      use: {
        ...devices['Desktop Chrome'],
        // Use auth state from setup
        storageState: 'playwright/.auth/user.json',
      },
      dependencies: ['setup'],
    },

    {
      name: 'firefox',
      use: {
        ...devices['Desktop Firefox'],
        storageState: 'playwright/.auth/user.json',
      },
      dependencies: ['setup'],
    },

    {
      name: 'webkit',
      use: {
        ...devices['Desktop Safari'],
        storageState: 'playwright/.auth/user.json',
      },
      dependencies: ['setup'],
    },

    // Mobile viewports
    {
      name: 'Mobile Chrome',
      use: {
        ...devices['Pixel 5'],
        storageState: 'playwright/.auth/user.json',
      },
      dependencies: ['setup'],
    },

    {
      name: 'Mobile Safari',
      use: {
        ...devices['iPhone 12'],
        storageState: 'playwright/.auth/user.json',
      },
      dependencies: ['setup'],
    },
  ],

  // Web server configuration - DISABLED to avoid EXLA compilation issues
  //
  // IMPORTANT: Start the server manually before running tests:
  //
  // For main Prismatic platform (port 4000):
  //   cd /Users/linhnguyen/dev/prismatic-platform
  //   mix phx.server
  //
  // For AI Drift standalone (port 4003):
  //   cd /Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone
  //   ./scripts/start_ai_drift_server.sh
  //
  // Then run tests with:
  //   npm run test:hr-ingestion  (for AI Drift tests)
  //   npx playwright test         (for all tests)
  //
  // webServer: {
  //   command: 'cd .. && mix phx.server',
  //   url: 'http://localhost:4000',
  //   reuseExistingServer: !process.env.CI,
  //   timeout: 120000,
  //   stdout: 'pipe',
  //   stderr: 'pipe',
  // },

  // Test timeout
  timeout: 60000,

  // Expect timeout
  expect: {
    timeout: 10000,
  },

  // Output directory for test artifacts
  outputDir: 'test-results/',
});
