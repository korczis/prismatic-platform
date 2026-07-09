// Playwright config for Dev Observatory smoke/UI tests.
// Serves the built /dev/ output from a static dir and runs cross-browser checks.
const { defineConfig, devices } = require('@playwright/test');
const path = require('path');

// DEV_OBSERVATORY_DIST = a built site root containing public/dev/** (defaults to an
// isolated build dir produced by run-tests.sh).
const DIST = process.env.DEV_OBSERVATORY_DIST || path.join(__dirname, '.dist');
const PORT = process.env.DEV_OBSERVATORY_PORT || 8799;

module.exports = defineConfig({
  testDir: __dirname,
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: 0,
  reporter: [['list'], ['html', { open: 'never', outputFolder: path.join(__dirname, 'report') }]],
  use: {
    baseURL: `http://127.0.0.1:${PORT}`,
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
  },
  projects: [
    { name: 'chromium', use: { ...devices['Desktop Chrome'] } },
    { name: 'firefox', use: { ...devices['Desktop Firefox'] } },
    { name: 'webkit', use: { ...devices['Desktop Safari'] } },
  ],
  webServer: {
    command: `python3 -m http.server ${PORT} --directory "${DIST}"`,
    port: Number(PORT),
    reuseExistingServer: !process.env.CI,
    timeout: 30_000,
  },
});
