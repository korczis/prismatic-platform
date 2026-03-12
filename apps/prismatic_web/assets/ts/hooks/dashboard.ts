import { LiveViewHook } from '../types';

export interface DashboardHook extends LiveViewHook {
  refreshInterval: number | null;
  isVisible: boolean;
  initializeDashboard(): void;
  scheduleRefresh(): void;
  clearRefreshInterval(): void;
  handleVisibilityChange(): void;
  updateHealthIndicators(data: any): void;
  updatePerformanceMetrics(data: any): void;
  animateCounters(element: HTMLElement, target: number, duration?: number): void;
  setupTooltips(): void;
  initializeCounters(): void;
  showTooltip(element: HTMLElement, text: string): void;
  hideTooltip(): void;
  updateHealthElement(element: HTMLElement, status: string | number): void;
}

export const DashboardHook: DashboardHook = {
  refreshInterval: null,
  isVisible: true,
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    // Dashboard hook mounted - no debug logging in production
    this.initializeDashboard();

    // Listen for dashboard updates
    this.handleEvent('dashboard_update', (data) => {
      this.updateHealthIndicators(data.health);
      this.updatePerformanceMetrics(data.performance);
    });

    // Handle visibility changes to pause/resume updates
    document.addEventListener('visibilitychange', () => {
      this.handleVisibilityChange();
    });

    // Request initial data
    this.pushEvent('request_dashboard_data');
    this.scheduleRefresh();
  },

  updated() {
    // Dashboard hook updated - no debug logging in production
    // Reinitialize any dynamic elements
  },

  destroyed() {
    this.clearRefreshInterval();
    document.removeEventListener('visibilitychange', this.handleVisibilityChange);
  },

  disconnected() {
    this.clearRefreshInterval();
    this.isVisible = false;
  },

  reconnected() {
    this.isVisible = true;
    this.pushEvent('request_dashboard_data');
    this.scheduleRefresh();
  },

  initializeDashboard() {
    // Initialize any dashboard-specific components
    // No debug logging in production

    // Setup tooltips for metrics
    this.setupTooltips();

    // Initialize counter animations
    this.initializeCounters();
  },

  setupTooltips() {
    const tooltipElements = this.el.querySelectorAll('[data-tooltip]');

    tooltipElements.forEach((element) => {
      element.addEventListener('mouseenter', (e) => {
        const target = e.target as HTMLElement;
        const tooltipText = target.getAttribute('data-tooltip');
        if (tooltipText) {
          this.showTooltip(target, tooltipText);
        }
      });

      element.addEventListener('mouseleave', (e) => {
        this.hideTooltip();
      });
    });
  },

  showTooltip(element: HTMLElement, text: string) {
    // Create tooltip element
    const tooltip = document.createElement('div');
    tooltip.className =
      'absolute z-50 px-2 py-1 text-sm text-white bg-gray-900 rounded shadow-lg pointer-events-none';
    tooltip.textContent = text;
    tooltip.id = 'dashboard-tooltip';

    // Position tooltip
    const rect = element.getBoundingClientRect();
    tooltip.style.left = `${rect.left + rect.width / 2}px`;
    tooltip.style.top = `${rect.top - 30}px`;
    tooltip.style.transform = 'translateX(-50%)';

    document.body.appendChild(tooltip);
  },

  hideTooltip() {
    const tooltip = document.getElementById('dashboard-tooltip');
    if (tooltip) {
      tooltip.remove();
    }
  },

  initializeCounters() {
    const counters = this.el.querySelectorAll('[data-counter]');

    counters.forEach((counter) => {
      const target = parseFloat(counter.getAttribute('data-counter') || '0');
      this.animateCounters(counter as HTMLElement, target);
    });
  },

  scheduleRefresh() {
    this.clearRefreshInterval();

    if (!this.isVisible) return;

    this.refreshInterval = window.setInterval(() => {
      if (this.isVisible) {
        this.pushEvent('request_dashboard_data');
      }
    }, 5000); // Refresh every 5 seconds
  },

  clearRefreshInterval() {
    if (this.refreshInterval) {
      clearInterval(this.refreshInterval);
      this.refreshInterval = null;
    }
  },

  handleVisibilityChange() {
    this.isVisible = !document.hidden;

    if (this.isVisible) {
      // Page became visible - resume updates
      this.pushEvent('request_dashboard_data');
      this.scheduleRefresh();
    } else {
      // Page became hidden - pause updates
      this.clearRefreshInterval();
    }
  },

  updateHealthIndicators(data: any) {
    if (!data) return;

    // Update health status indicators
    const healthElements = {
      overall: this.el.querySelector('[data-health="overall"]'),
      cpu: this.el.querySelector('[data-health="cpu"]'),
      memory: this.el.querySelector('[data-health="memory"]'),
      storage: this.el.querySelector('[data-health="storage"]'),
      network: this.el.querySelector('[data-health="network"]'),
    };

    Object.entries(healthElements).forEach(([key, element]) => {
      if (element && data[key] !== undefined) {
        this.updateHealthElement(element as HTMLElement, data[key]);
      }
    });
  },

  updateHealthElement(element: HTMLElement, status: string | number) {
    const statusClasses = {
      healthy: 'bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300',
      warning: 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300',
      critical: 'bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300',
    };

    // Determine status based on value
    let statusKey: keyof typeof statusClasses = 'healthy';
    if (typeof status === 'number') {
      if (status > 80) statusKey = 'critical';
      else if (status > 60) statusKey = 'warning';
    } else {
      statusKey = status as keyof typeof statusClasses;
    }

    // Remove old classes and add new ones
    Object.values(statusClasses).forEach((className) => {
      element.classList.remove(...className.split(' '));
    });
    element.classList.add(...statusClasses[statusKey].split(' '));

    // Update text content if it's a percentage
    if (typeof status === 'number') {
      element.textContent = `${status.toFixed(1)}%`;
    }
  },

  updatePerformanceMetrics(data: any) {
    if (!data) return;

    // Update performance metrics with animations
    const metrics = {
      throughput: this.el.querySelector('[data-metric="throughput"]'),
      latency: this.el.querySelector('[data-metric="latency"]'),
      errorRate: this.el.querySelector('[data-metric="error-rate"]'),
      uptime: this.el.querySelector('[data-metric="uptime"]'),
    };

    Object.entries(metrics).forEach(([key, element]) => {
      if (element && data[key] !== undefined) {
        const target = parseFloat(data[key]);
        this.animateCounters(element as HTMLElement, target, 1000);
      }
    });
  },

  animateCounters(element: HTMLElement, target: number, duration: number = 2000) {
    const startValue = parseFloat(element.textContent || '0');
    const startTime = performance.now();

    const animate = (currentTime: number) => {
      const elapsed = currentTime - startTime;
      const progress = Math.min(elapsed / duration, 1);

      // Easing function (ease-out)
      const easeOut = 1 - Math.pow(1 - progress, 3);
      const currentValue = startValue + (target - startValue) * easeOut;

      // Format based on the metric type
      const suffix = element.getAttribute('data-suffix') || '';
      const decimals = parseInt(element.getAttribute('data-decimals') || '0');

      element.textContent = currentValue.toFixed(decimals) + suffix;

      if (progress < 1) {
        requestAnimationFrame(animate);
      }
    };

    requestAnimationFrame(animate);
  },
};
