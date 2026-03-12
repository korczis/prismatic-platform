// Main TypeScript application entry point
// This file sets up the Phoenix LiveView hooks and any global TypeScript functionality

import { Hooks } from './hooks';
import '../js/telemetry-hooks';

// Export hooks for Phoenix LiveView
export { Hooks };

// Initialize global TypeScript functionality
export function initializeApp() {
  // Application initialization complete - no debug logging in production

  // Setup error handling and monitoring
  setupGlobalErrorHandling();
  setupPerformanceMonitoring();
}

function setupGlobalErrorHandling() {
  window.addEventListener('error', (event) => {
    // Send to telemetry/error tracking service instead of console
    if (window.telemetryHooks && window.telemetryHooks.reportError) {
      window.telemetryHooks.reportError('global_error', {
        message: event.error && event.error.message,
        filename: event.filename,
        lineno: event.lineno,
        colno: event.colno,
        stack: event.error && event.error.stack
      });
    }
  });

  window.addEventListener('unhandledrejection', (event) => {
    // Send to telemetry/error tracking service instead of console
    if (window.telemetryHooks && window.telemetryHooks.reportError) {
      window.telemetryHooks.reportError('unhandled_promise_rejection', {
        reason: (event.reason && event.reason.message) || String(event.reason),
        stack: event.reason && event.reason.stack
      });
    }
  });
}

function setupPerformanceMonitoring() {
  // Monitor page load performance
  window.addEventListener('load', () => {
    if ('performance' in window) {
      const perfData = performance.getEntriesByType('navigation')[0] as PerformanceNavigationTiming;
      if (perfData) {
        const loadTime = perfData.loadEventEnd - perfData.loadEventStart;

        // Send performance metrics to telemetry instead of console
        if (window.telemetryHooks && window.telemetryHooks.recordMetric) {
          window.telemetryHooks.recordMetric('page_load_time', loadTime, {
            url: window.location.pathname,
            timestamp: Date.now()
          });
        }
      }
    }
  });
}

// Auto-initialize when imported
if (typeof window !== 'undefined') {
  initializeApp();
}
