import { test, expect } from '@playwright/test';

/**
 * app_ide is styled by its compiled Tailwind stylesheet (`mix tailwind app_ide`), not by the
 * Tailwind Play CDN. Runs against the app_ide endpoint (dev port 4007, APP_IDE_URL overrides).
 */
const base = process.env.APP_IDE_URL || 'http://127.0.0.1:4007';

test.describe('app_ide compiled Tailwind', () => {
  test.beforeEach(({}, info) => {
    test.skip(info.project.name !== 'app-ide', 'runs in the app-ide project only');
  });

  test('loads the compiled stylesheet and no Play CDN', async ({ page }) => {
    const cdn: string[] = [];
    page.on('request', (r) => {
      const url = r.url();
      if (url.includes('cdn.tailwindcss.com') || url.includes('npm/flowbite@')) cdn.push(url);
    });
    const css = page.waitForResponse((r) => new URL(r.url()).pathname === '/assets/app.css');
    const js = page.waitForResponse((r) => new URL(r.url()).pathname === '/assets/flowbite.min.js');

    await page.goto(`${base}/ide`);
    const [cssRes, jsRes] = await Promise.all([css, js]);

    expect(cssRes.status()).toBe(200);
    expect(cssRes.headers()['content-type']).toContain('text/css');
    expect(await cssRes.text()).toContain('.bg-ide-bg');
    expect(jsRes.status()).toBe(200);
    expect(cdn).toEqual([]);
  });

  test('Tailwind utilities apply to the rendered IDE', async ({ page }) => {
    await page.goto(`${base}/ide`);
    await page.waitForLoadState('load');

    const applied = await page.evaluate(() => {
      const flex = document.querySelector('[class~="flex"]');
      const muted = document.querySelector('[class~="text-ide-text-muted"]');
      return {
        flex: flex ? getComputedStyle(flex).display : null,
        muted: muted ? getComputedStyle(muted).color : null,
      };
    });

    // `flex` and the theme colour ide.text-muted (#64748b) exist only in the compiled stylesheet.
    expect(applied.flex).toBe('flex');
    expect(applied.muted).toBe('rgb(100, 116, 139)');
  });
});
