import { test, expect } from "@playwright/test";

test.describe("LiveView WebSocket Runtime Validation", () => {
  const BASE_URL = process.env.BASE_URL ?? "http://localhost:4000";

  test("WebSocket connects successfully on configured environment", async ({
    page,
  }) => {
    const consoleErrors: string[] = [];
    const pageErrors: string[] = [];
    const websocketUrls: string[] = [];

    // Capture console errors
    page.on("console", (msg) => {
      if (msg.type() === "error") {
        consoleErrors.push(msg.text());
      }
    });

    // Capture page errors
    page.on("pageerror", (err) => {
      pageErrors.push(err.message);
    });

    // Capture WebSocket connections
    page.on("websocket", (ws) => {
      websocketUrls.push(ws.url());
      console.log(`[WS] Connected: ${ws.url()}`);
    });

    // Navigate to app
    await page.goto(`${BASE_URL}/`, {
      waitUntil: "networkidle",
      timeout: 30000,
    });

    // Verify page loaded
    await expect(page.locator("body")).toBeVisible();

    // Assertions
    expect(websocketUrls.length).toBeGreaterThan(0);
    expect(
      websocketUrls.some((url) => url.includes("/live"))
    ).toBeTruthy();

    // No page errors
    expect(pageErrors).toEqual([]);

    // No WebSocket-related console errors
    const wsConsoleErrors = consoleErrors.filter((msg) =>
      /websocket|reconnect|ERR_CONNECTION|CORS|origin|failed/i.test(msg)
    );
    expect(wsConsoleErrors).toEqual([]);

    // Verify no stuck "Reconnecting..." state
    const reconnecting = await page.locator(
      "text=/Reconnecting|Connection lost/i"
    );
    expect(await reconnecting.isVisible()).toBeFalsy();
  });

  test("WebSocket protocol matches environment (ws/wss)", async ({ page }) => {
    const websocketUrls: string[] = [];

    page.on("websocket", (ws) => {
      websocketUrls.push(ws.url());
    });

    await page.goto(`${BASE_URL}/`, { waitUntil: "networkidle" });
    // Give the LiveView socket a moment to open after hydration.
    await page.waitForTimeout(3000);

    // Local should use ws://, production should use wss://
    const isProduction = BASE_URL.startsWith("https");
    const expectedProtocol = isProduction ? "wss" : "ws";

    // Require at least one socket so the protocol assertion is not vacuous.
    expect(websocketUrls.length).toBeGreaterThan(0);
    websocketUrls.forEach((url) => {
      expect(url.startsWith(expectedProtocol)).toBeTruthy();
    });
  });

  test("No LiveView errors in console output", async ({ page }) => {
    const consoleMessages: { type: string; text: string }[] = [];

    page.on("console", (msg) => {
      consoleMessages.push({
        type: msg.type(),
        text: msg.text(),
      });
    });

    await page.goto(`${BASE_URL}/`, { waitUntil: "networkidle" });

    const liveViewErrors = consoleMessages.filter(
      (msg) =>
        msg.type === "error" &&
        /phoenix|liveview|websocket|reload|connection/i.test(msg.text)
    );

    expect(liveViewErrors).toEqual([]);
  });

  test("Navigation to a distinct route keeps a live socket without errors", async ({
    page,
  }) => {
    const consoleErrors: string[] = [];
    page.on("console", (msg) => {
      if (msg.type() === "error") consoleErrors.push(msg.text());
    });

    await page.goto(`${BASE_URL}/`, { waitUntil: "networkidle" });
    await page.waitForTimeout(2000);

    // Find a link that navigates to a DIFFERENT path than the current one,
    // so we exercise real cross-route behavior (not the home/logo link).
    const currentPath = new URL(page.url()).pathname;
    const candidate = page
      .locator(`a[href^='/']:not([href='${currentPath}']):not([href='/'])`)
      .first();

    if ((await candidate.count()) === 0) {
      test.skip(true, "No distinct in-app route link found to exercise navigation");
      return;
    }

    await candidate.click();
    // LiveView navigation may be a live patch (pushState) or full nav; wait for URL change.
    await page.waitForURL((url) => url.pathname !== currentPath, { timeout: 15000 });
    await page.waitForTimeout(2000);

    // After cross-route navigation the page must still be alive with no
    // socket/LiveView errors and no stuck reconnecting banner.
    await expect(page.locator("body")).toBeVisible();
    await expect(page.locator("text=/Reconnecting|Connection lost/i")).toHaveCount(0);
    expect(
      consoleErrors.filter((e) => /websocket|reconnect|ERR_|LiveView.*failed/i.test(e))
    ).toEqual([]);
  });
});
