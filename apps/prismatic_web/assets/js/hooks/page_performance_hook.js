/**
 * PagePerformance Hook - Client-side Real User Monitoring (RUM)
 *
 * Measures actual page load performance from the user's perspective:
 * - Navigation timing (DNS, TCP, TTFB, DOM ready, load)
 * - First Contentful Paint (FCP)
 * - Largest Contentful Paint (LCP)
 * - LiveView mount time (phx:page-loading-stop)
 *
 * Sends metrics back to server via pushEvent for telemetry integration.
 *
 * Usage in HEEx:
 *   <div id="page-perf" phx-hook="PagePerformance" class="hidden"></div>
 */
export const PagePerformance = {
  mounted() {
    this.measurePerformance();
  },

  measurePerformance() {
    // Wait for page to fully load
    if (document.readyState === 'complete') {
      this.collectMetrics();
    } else {
      window.addEventListener('load', () => this.collectMetrics(), { once: true });
    }
  },

  collectMetrics() {
    requestAnimationFrame(() => {
      const nav = performance.getEntriesByType('navigation')[0];
      if (!nav) return;

      const metrics = {
        // Navigation timing
        dns_ms: Math.round(nav.domainLookupEnd - nav.domainLookupStart),
        tcp_ms: Math.round(nav.connectEnd - nav.connectStart),
        ttfb_ms: Math.round(nav.responseStart - nav.requestStart),
        download_ms: Math.round(nav.responseEnd - nav.responseStart),
        dom_interactive_ms: Math.round(nav.domInteractive - nav.navigationStart),
        dom_complete_ms: Math.round(nav.domComplete - nav.navigationStart),
        load_ms: Math.round(nav.loadEventEnd - nav.navigationStart),
        // Transfer size
        transfer_kb: Math.round((nav.transferSize || 0) / 1024),
        // Page info
        path: window.location.pathname,
        timestamp: new Date().toISOString()
      };

      // First Contentful Paint
      const fcp = performance.getEntriesByName('first-contentful-paint')[0];
      if (fcp) {
        metrics.fcp_ms = Math.round(fcp.startTime);
      }

      // Largest Contentful Paint (async observer)
      try {
        const lcpObserver = new PerformanceObserver((list) => {
          const entries = list.getEntries();
          if (entries.length > 0) {
            metrics.lcp_ms = Math.round(entries[entries.length - 1].startTime);
            this.sendMetrics(metrics);
            lcpObserver.disconnect();
          }
        });
        lcpObserver.observe({ type: 'largest-contentful-paint', buffered: true });

        // Fallback: send without LCP after 3s
        setTimeout(() => {
          if (!metrics.lcp_ms) {
            this.sendMetrics(metrics);
            lcpObserver.disconnect();
          }
        }, 3000);
      } catch (_e) {
        // LCP observer not supported, send without it
        this.sendMetrics(metrics);
      }
    });
  },

  sendMetrics(metrics) {
    // Send to LiveView server
    this.pushEvent('page_performance', metrics);

    // Log to console in dev
    if (metrics.load_ms > 250) {
      console.warn(`[PagePerf] Slow load: ${metrics.path} ${metrics.load_ms}ms (budget: 250ms)`);
    }
  }
};

export default { PagePerformance };
