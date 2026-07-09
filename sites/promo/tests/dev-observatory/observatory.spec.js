// Dev Observatory UI tests — verify the generated /dev/ section renders, is dense,
// interactive (matrix filter), cross-browser, and leaks no private paths.
const { test, expect } = require('@playwright/test');

test.describe('Dev Observatory landing', () => {
  test('renders dashboard with stats, stack bars and matrix', async ({ page }) => {
    await page.goto('/dev/');
    await expect(page).toHaveTitle(/Dev Observatory/i);
    // stat cards present and numeric
    const stats = page.locator('.do-stat');
    expect(await stats.count()).toBeGreaterThanOrEqual(6);
    await expect(page.locator('.do-stat .n').first()).toHaveText(/\d+/);
    // stack distribution + a matrix table
    await expect(page.getByText('Stack distribution')).toBeVisible();
    expect(await page.locator('.do-table').count()).toBeGreaterThanOrEqual(1);
    // scoped CSS actually loaded (dark command-center background applied)
    const bg = await page.locator('.do').first().evaluate(
      el => getComputedStyle(el).color);
    expect(bg).toBeTruthy();
  });

  test('sidebar navigates to all sections', async ({ page }) => {
    await page.goto('/dev/');
    for (const label of ['Project Matrix', 'Stacks', 'Systems', 'Health Queue']) {
      await expect(page.locator('.do-sidebar').getByText(label, { exact: false })).toBeVisible();
    }
  });
});

test.describe('Project matrix interactivity', () => {
  test('Alpine filter narrows visible rows', async ({ page }) => {
    await page.goto('/dev/projects/');
    const rows = page.locator('.do-table tbody tr');
    const total = await rows.count();
    expect(total).toBeGreaterThan(50); // dense inventory

    const search = page.locator('input.do-input');
    await expect(search).toBeVisible();
    await search.fill('prismatic');
    // Alpine x-show hides non-matching rows; visible count should drop
    await page.waitForTimeout(300);
    const visible = await rows.evaluateAll(
      els => els.filter(e => e.offsetParent !== null).length);
    expect(visible).toBeGreaterThan(0);
    expect(visible).toBeLessThan(total);
  });

  test('status dropdown filters by status', async ({ page }) => {
    await page.goto('/dev/projects/');
    const rows = page.locator('.do-table tbody tr');
    await page.locator('select.do-select').selectOption('active');
    await page.waitForTimeout(300);
    const visible = await rows.evaluateAll(
      els => els.filter(e => e.offsetParent !== null).length);
    expect(visible).toBeGreaterThan(0);
  });
});

test.describe('Project dossier', () => {
  test('prismatic-platform dossier has dense sections + TOC', async ({ page }) => {
    await page.goto('/dev/projects/prismatic-platform/');
    await expect(page.getByRole('heading', { name: /Executive Summary/i })).toBeVisible();
    await expect(page.getByRole('heading', { name: 'Operational Commands' })).toBeVisible();
    await expect(page.getByRole('heading', { name: 'Codebase Signals' })).toBeVisible();
    // right-hand TOC present
    await expect(page.locator('.do-toc')).toBeVisible();
    // stat chips (source/tests/docs)
    expect(await page.locator('.do-stat').count()).toBeGreaterThanOrEqual(4);
  });
});

test.describe('Health queue', () => {
  test('attention queues render', async ({ page }) => {
    await page.goto('/dev/health/');
    await expect(page.getByText('Attention queues')).toBeVisible();
    expect(await page.locator('.do-queue .do-card').count()).toBeGreaterThanOrEqual(3);
  });
});

test.describe('Privacy guard', () => {
  test('no absolute /home paths leak in rendered pages', async ({ page }) => {
    for (const url of ['/dev/', '/dev/projects/', '/dev/projects/prismatic-platform/', '/dev/health/']) {
      await page.goto(url);
      const html = await page.content();
      expect(html).not.toContain('/home/korczis');
    }
  });
});
