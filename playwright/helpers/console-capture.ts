import { Page, ConsoleMessage, Request } from '@playwright/test';

/**
 * Captures browser console messages and network failures during page navigation.
 * Filters known benign errors (MetaMask SES, favicon 404, LiveSocket reconnect).
 */
export class ConsoleCapture {
  private errors: string[] = [];
  private warnings: string[] = [];
  private networkFailures: string[] = [];
  private attached = false;

  /**
   * Known benign error patterns that should be ignored.
   */
  private static readonly BENIGN_PATTERNS = [
    // MetaMask SES lockdown prevents D3.js prototype modification
    'Cannot set property',
    'which has only a getter',
    // Favicon not found
    'favicon.ico',
    // LiveView socket reconnection is normal behavior
    'LiveSocket',
    'WebSocket connection',
    'phx-socket',
    // Browser extensions
    'chrome-extension://',
    'moz-extension://',
    // Development hot reload
    'live_reload',
    // CSP violations from extensions
    'Content Security Policy',
    // Font loading warnings
    'Failed to decode downloaded font',
    // Common third-party script errors
    'ResizeObserver loop',
  ];

  /**
   * Attach console and network listeners to a page.
   * Must be called BEFORE page.goto().
   */
  attach(page: Page): void {
    if (this.attached) return;
    this.attached = true;

    page.on('console', (msg: ConsoleMessage) => {
      const text = msg.text();
      if (msg.type() === 'error') {
        this.errors.push(text);
      } else if (msg.type() === 'warning') {
        this.warnings.push(text);
      }
    });

    page.on('requestfailed', (request: Request) => {
      const failure = request.failure();
      const url = request.url();
      // Ignore cancelled requests (normal for SPA navigation)
      const errorText = failure && failure.errorText ? failure.errorText : 'unknown';
      if (errorText !== 'net::ERR_ABORTED') {
        this.networkFailures.push(`${request.method()} ${url}: ${errorText}`);
      }
    });
  }

  /**
   * Check if an error message matches a known benign pattern.
   */
  private static isBenign(message: string): boolean {
    return ConsoleCapture.BENIGN_PATTERNS.some((pattern) =>
      message.includes(pattern)
    );
  }

  /**
   * Get real errors (excluding known benign patterns).
   */
  getRealErrors(): string[] {
    return this.errors.filter((e) => !ConsoleCapture.isBenign(e));
  }

  /**
   * Get all captured errors (including benign).
   */
  getAllErrors(): string[] {
    return [...this.errors];
  }

  /**
   * Get all captured warnings.
   */
  getWarnings(): string[] {
    return [...this.warnings];
  }

  /**
   * Get all network failures.
   */
  getNetworkFailures(): string[] {
    return [...this.networkFailures];
  }

  /**
   * Check if there are real (non-benign) errors.
   */
  hasRealErrors(): boolean {
    return this.getRealErrors().length > 0;
  }

  /**
   * Generate a human-readable report.
   */
  toReport(): string {
    const lines: string[] = [];
    const realErrors = this.getRealErrors();

    if (realErrors.length > 0) {
      lines.push(`JS Errors (${realErrors.length}):`);
      realErrors.forEach((e) => lines.push(`  - ${e.substring(0, 200)}`));
    }

    if (this.networkFailures.length > 0) {
      lines.push(`Network Failures (${this.networkFailures.length}):`);
      this.networkFailures.forEach((f) => lines.push(`  - ${f.substring(0, 200)}`));
    }

    if (this.warnings.length > 0) {
      lines.push(`Warnings (${this.warnings.length}):`);
      this.warnings.slice(0, 5).forEach((w) => lines.push(`  - ${w.substring(0, 200)}`));
    }

    return lines.length > 0 ? lines.join('\n') : 'Clean (no errors)';
  }

  /**
   * Reset captured data for reuse.
   */
  reset(): void {
    this.errors = [];
    this.warnings = [];
    this.networkFailures = [];
  }
}

export default ConsoleCapture;
