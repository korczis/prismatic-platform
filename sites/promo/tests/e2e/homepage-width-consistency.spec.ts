import { test, expect } from '@playwright/test';

type WidthProbe = {
  name: string;
  container: string;
  content: string;
};

const HOMEPAGE_WIDTH_PROBES: WidthProbe[] = [
  {
    name: 'problem cards',
    container: '#problem > .max-w-screen-xl',
    content: '#problem > .max-w-screen-xl > .grid'
  },
  {
    name: 'comparison tables',
    container: '#compare > .max-w-screen-xl',
    content: '#compare > .max-w-screen-xl > .w-full'
  },
  {
    name: 'outcomes cards',
    container: '#outcomes > .max-w-screen-xl',
    content: '#outcomes > .max-w-screen-xl > .grid'
  },
  {
    name: 'category definition',
    container: 'section:nth-of-type(11) > .max-w-screen-xl',
    content: 'section:nth-of-type(11) > .max-w-screen-xl > .w-full'
  },
  {
    name: 'milestones timeline',
    container: '#milestones > .max-w-screen-xl',
    content: '#milestones > .max-w-screen-xl > .w-full'
  },
  {
    name: 'final CTA grid',
    container: 'section:nth-of-type(14) > .max-w-screen-xl',
    content: 'section:nth-of-type(14) > .max-w-screen-xl > .grid'
  }
];

test.describe('Homepage width consistency', () => {
  test('content blocks use the full shared container width on desktop', async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 2200 });
    await page.goto('/');
    await page.waitForLoadState('networkidle');

    for (const probe of HOMEPAGE_WIDTH_PROBES) {
      const metrics = await page.evaluate(({ container, content }) => {
        const containerEl = document.querySelector(container);
        const contentEl = document.querySelector(content);

        if (!containerEl || !contentEl) {
          return null;
        }

        const containerRect = containerEl.getBoundingClientRect();
        const contentRect = contentEl.getBoundingClientRect();

        return {
          containerWidth: Math.round(containerRect.width),
          contentWidth: Math.round(contentRect.width),
          delta: Math.round(containerRect.width - contentRect.width)
        };
      }, probe);

      expect(metrics, `${probe.name}: selectors not found`).not.toBeNull();

      expect(
        metrics!.delta,
        `${probe.name}: content remains narrower than its shared container`
      ).toBeLessThanOrEqual(2);
    }
  });
});
