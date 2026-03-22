import { Page } from '@playwright/test';

/**
 * Analysis result for a single page.
 */
export interface PageAnalysis {
  url: string;
  title: string;
  headings: { level: number; text: string }[];
  links: { href: string; text: string }[];
  buttons: { text: string; type: string; disabled: boolean }[];
  forms: { action: string; method: string; fields: string[] }[];
  inputs: { name: string; type: string; placeholder: string }[];
  selects: number;
  tabs: string[];
  modals: number;
  tables: number;
  charts: number;
  images: number;
  iframes: number;
  liveViewConnected: boolean;
  hasPhxMain: boolean;
  responseTime: number;
  status: number;
  bodyText: string;
}

/**
 * Analyzes page structure and interactive elements after navigation.
 */
export class PageAnalyzer {
  /**
   * Analyze the current page state after navigation.
   */
  async analyze(page: Page, status: number, responseTime: number): Promise<PageAnalysis> {
    const url = page.url();
    const title = await page.title().catch(() => '');

    // Extract page structure in a single evaluate call for performance
    const structure = await page.evaluate(() => {
      const headings = Array.from(document.querySelectorAll('h1, h2, h3, h4, h5, h6')).map((h) => ({
        level: parseInt(h.tagName[1]),
        text: (h.textContent || '').trim().substring(0, 100),
      }));

      const links = Array.from(document.querySelectorAll('a[href]')).slice(0, 50).map((a) => ({
        href: a.getAttribute('href') || '',
        text: (a.textContent || '').trim().substring(0, 80),
      }));

      const buttons = Array.from(document.querySelectorAll('button, [role="button"], input[type="submit"]')).map((b) => ({
        text: (b.textContent || (b as HTMLInputElement).value || '').trim().substring(0, 80),
        type: b.getAttribute('type') || 'button',
        disabled: (b as HTMLButtonElement).disabled || false,
      }));

      const forms = Array.from(document.querySelectorAll('form')).map((f) => ({
        action: f.getAttribute('action') || '',
        method: f.getAttribute('method') || 'get',
        fields: Array.from(f.querySelectorAll('input, select, textarea')).map(
          (i) => i.getAttribute('name') || i.getAttribute('id') || 'unnamed'
        ),
      }));

      const inputs = Array.from(document.querySelectorAll('input:not([type="hidden"]), textarea')).map((i) => ({
        name: i.getAttribute('name') || '',
        type: i.getAttribute('type') || 'text',
        placeholder: i.getAttribute('placeholder') || '',
      }));

      const selects = document.querySelectorAll('select').length;

      // Detect tabs (common patterns)
      const tabs = Array.from(
        document.querySelectorAll('[role="tab"], [data-tabs-target], .tab-item, [phx-click*="tab"]')
      ).map((t) => (t.textContent || '').trim().substring(0, 50));

      const modals = document.querySelectorAll('[role="dialog"], .modal, [data-modal-target]').length;
      const tables = document.querySelectorAll('table').length;
      const charts = document.querySelectorAll('canvas').length;
      const images = document.querySelectorAll('img').length;
      const iframes = document.querySelectorAll('iframe').length;

      // LiveView detection
      const hasPhxMain = !!document.querySelector('[data-phx-main]');
      const liveViewConnected = !!document.querySelector('[data-phx-main].phx-connected');

      const bodyText = (document.body && document.body.innerText ? document.body.innerText : '').substring(0, 500);

      return {
        headings,
        links,
        buttons,
        forms,
        inputs,
        selects,
        tabs,
        modals,
        tables,
        charts,
        images,
        iframes,
        hasPhxMain,
        liveViewConnected,
        bodyText,
      };
    }).catch(() => ({
      headings: [],
      links: [],
      buttons: [],
      forms: [],
      inputs: [],
      selects: 0,
      tabs: [],
      modals: 0,
      tables: 0,
      charts: 0,
      images: 0,
      iframes: 0,
      hasPhxMain: false,
      liveViewConnected: false,
      bodyText: '',
    }));

    return {
      url,
      title,
      ...structure,
      responseTime,
      status,
    };
  }
}

export default PageAnalyzer;
