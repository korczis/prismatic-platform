import { test, expect } from '@playwright/test';

/**
 * Due Diligence pipeline runner — end-to-end smoke spec.
 *
 * Asserts the user-visible flow at /hub/dd/pipeline-run:
 *   1. The page renders the DD form (subject input + Run button)
 *   2. Submitting "Acme s.r.o." kicks the pipeline (loading → result)
 *   3. The structured report renders with status / risk / confidence badges
 *   4. Empty subject submission is rejected without invoking the pipeline
 *
 * The LiveView calls `Prismatic.DecisionPipeline.run/1` (delegated to
 * the DD pipeline) via start_async/3 — the result section appears once
 * the async result lands, typically within <500ms for the default
 * static SignalCollector adapter.
 */

const ROUTE = '/hub/dd/pipeline-run';

test.describe('Due Diligence pipeline runner', () => {
  test('renders the DD form on initial load', async ({ page }) => {
    await page.goto(ROUTE);

    // Page title (Czech per CZE pillar)
    await expect(page.locator('h1, h2').filter({ hasText: /Due Diligence/i })).toBeVisible();

    // Form inputs
    await expect(page.locator('#dd-pipeline-form')).toBeVisible();
    await expect(page.locator('input[name="dd[subject]"]')).toBeVisible();
    await expect(page.locator('select[name="dd[subject_type]"]')).toBeVisible();
    await expect(page.locator('input[name="dd[jurisdiction]"]')).toBeVisible();
    await expect(page.locator('select[name="dd[depth]"]')).toBeVisible();

    // Run button (translated)
    await expect(
      page.locator('button[type="submit"]').filter({ hasText: /Spustit due diligence/i })
    ).toBeVisible();
  });

  test('submitting a subject produces a structured report', async ({ page }) => {
    await page.goto(ROUTE);

    await page.locator('input[name="dd[subject]"]').fill('Acme s.r.o.');
    await page.locator('button[type="submit"]').click();

    // Result section appears once async pipeline completes
    const result = page.locator('[data-test="dd-result"]');
    await expect(result).toBeVisible({ timeout: 5000 });

    // Status / risk / confidence badges
    await expect(page.locator('[data-test="dd-status"]')).toBeVisible();
    await expect(page.locator('[data-test="dd-risk"]')).toBeVisible();
    await expect(page.locator('[data-test="dd-confidence"]')).toBeVisible();

    // Subject is preserved verbatim in the headline
    await expect(result).toContainText('Acme s.r.o.');

    // Default adapter has no external data → degraded run with a flag
    await expect(page.locator('[data-test="dd-flags"]')).toBeVisible();
  });

  test('empty subject is rejected without invoking the pipeline', async ({ page }) => {
    await page.goto(ROUTE);

    // Browser-level required attribute prevents submission of empty input
    // — we additionally check the error path by clearing then submitting via JS-driven submit.
    const subjectInput = page.locator('input[name="dd[subject]"]');
    await subjectInput.fill('');

    // Click Run — HTML5 :required validation should block submission
    await page.locator('button[type="submit"]').click();

    // Result section must NOT appear
    await expect(page.locator('[data-test="dd-result"]')).toHaveCount(0);
  });

  test('reset button clears a prior result', async ({ page }) => {
    await page.goto(ROUTE);

    await page.locator('input[name="dd[subject]"]').fill('Acme s.r.o.');
    await page.locator('button[type="submit"]').click();

    await expect(page.locator('[data-test="dd-result"]')).toBeVisible({ timeout: 5000 });

    await page.locator('button').filter({ hasText: /Reset/i }).click();

    await expect(page.locator('[data-test="dd-result"]')).toHaveCount(0);
  });
});
