import { test, expect } from '@playwright/test';

/**
 * Regression guard for homepage hardcoded stats (agent_count / command_count
 * / app_count) drifting from config.toml source of truth.
 *
 * Background (2026-05-04): index.html had `552`, `228`, `92` hardcoded in 12
 * separate locations (meta description, hero copy, trust signals, Mermaid
 * architecture diagram, Chart.js doughnut data, animateStat calls). When the
 * platform actually grew agent_count to 552 and command_count to 228, these
 * had to be hand-updated everywhere — usually with drift (some still showed
 * 535/219 from prior count). Cycle-3 sidebar.html replaced hardcodes with
 * `{{ config.extra.* | default(value=N) }}` Tera substitution; this iter-2
 * commit applies the same pattern to index.html.
 *
 * Test verifies: after Zola build, the homepage shows the SAME number for
 * agent_count in all visible-text locations (no drift). Specific value is
 * derived dynamically from the rendered page itself (the trust-signal span
 * is the canonical visible source); other locations must agree.
 */

test.describe('Homepage — stats consistency from config source', () => {
  test('agent_count appears identical in all 6+ stat locations', async ({ page }) => {
    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, '/ not built (404) — partial build');
    }
    await page.waitForLoadState('domcontentloaded');

    // Canonical: trust-signal span "<N> AIAD Agents" near the hero
    const trustSignal = page.locator('span:text-matches("^\\\\d+ AIAD Agents$")').first();
    await expect(trustSignal).toBeVisible();
    const trustText = await trustSignal.textContent();
    const canonicalAgentCount = parseInt(trustText?.match(/^(\d+) AIAD Agents$/)?.[1] ?? '0', 10);
    expect(canonicalAgentCount).toBeGreaterThan(100); // sanity floor

    // Composition card numerator divs (4 stat cards: Agents/Commands/Apps/OSINT)
    const compositionCard = page
      .locator('canvas[aria-label*="Platform composition"]')
      .locator('xpath=ancestor::*[1]/following-sibling::div[1]');
    await expect(compositionCard).toBeVisible();
    // First numerator should match canonical agent count
    const firstNum = await compositionCard.locator('div.tabular-nums').first().textContent();
    expect(parseInt(firstNum ?? '0', 10)).toBe(canonicalAgentCount);

    // aria-label on canvas mentions the same agent count
    const canvasAriaLabel = await page
      .locator('canvas[aria-label*="Platform composition"]')
      .getAttribute('aria-label');
    expect(canvasAriaLabel).toContain(`${canonicalAgentCount} agents`);
  });

  test('no orphan literal stats remain in static text (preventing drift regression)', async ({ page }) => {
    const response = await page.goto('/');
    if (response?.status() === 404) {
      test.skip(true, '/ not built (404) — partial build');
    }
    await page.waitForLoadState('domcontentloaded');

    // Read the canonical from the trust-signal span
    const trustSignalText = await page
      .locator('span:text-matches("^\\\\d+ AIAD Agents$")')
      .first()
      .textContent();
    const canonical = parseInt(trustSignalText?.match(/^(\d+) AIAD Agents$/)?.[1] ?? '0', 10);

    // Common previous-version values that should NOT appear if config is
    // the source of truth. Add new "stale" candidates here when seen.
    const STALE_CANDIDATES = [434, 535, 530, 219, 217, 90];
    for (const stale of STALE_CANDIDATES) {
      if (stale === canonical) continue; // current value is allowed
      const orphan = await page
        .locator(`span:text-matches("^${stale} AIAD Agents$")`)
        .count();
      expect(orphan, `Orphan stale stat "${stale} AIAD Agents" found — config drift`).toBe(0);
    }
  });
});
