// Main TypeScript application entry point
// This file sets up the Phoenix LiveView hooks and any global TypeScript functionality

import { Hooks } from './hooks';
import '../js/telemetry-hooks';

// Export hooks for Phoenix LiveView
export { Hooks };

// Initialize global TypeScript functionality
export function initializeApp() {
  console.log('Prismatic TypeScript application initialized');

  // Any global initialization code can go here
  setupGlobalErrorHandling();
  setupPerformanceMonitoring();
}

function setupGlobalErrorHandling() {
  window.addEventListener('error', (event) => {
    console.error('Global error caught:', event.error);
    // Could integrate with error tracking service here
  });

  window.addEventListener('unhandledrejection', (event) => {
    console.error('Unhandled promise rejection:', event.reason);
    // Could integrate with error tracking service here
  });
}

function setupPerformanceMonitoring() {
  // Monitor page load performance
  window.addEventListener('load', () => {
    if ('performance' in window) {
      const perfData = performance.getEntriesByType('navigation')[0] as PerformanceNavigationTiming;
      if (perfData) {
        const loadTime = perfData.loadEventEnd - perfData.loadEventStart;
        console.log(`Page load time: ${loadTime}ms`);
      }
    }
  });
}

// Auto-initialize when imported
if (typeof window !== 'undefined') {
  initializeApp();
}
