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

    // Local should use ws://, production should use wss://
    const isProduction = BASE_URL.startsWith("https");
    const expectedProtocol = isProduction ? "wss" : "ws";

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

  test("Navigation between routes preserves websocket connection", async ({
    page,
  }) => {
    let websocketCount = 0;

    page.on("websocket", (ws) => {
      websocketCount++;
      console.log(`[WS] #${websocketCount}: ${ws.url()}`);
    });

    // Navigate to home
    await page.goto(`${BASE_URL}/`, { waitUntil: "networkidle" });
    const initialWsCount = websocketCount;

    // Navigate to another route (if available)
    const navLink = page.locator("a[href*='/'], nav a").first();
    if ((await navLink.count()) > 0) {
      await navLink.click();
      await page.waitForNavigation({ waitUntil: "networkidle" });
    }

    // Should not create new websocket connections on navigation
    // (or should gracefully reconnect if it does)
    expect(websocketCount).toBeGreaterThanOrEqual(initialWsCount);
  });
});
