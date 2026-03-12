import {
  LiveViewHook,
  SystemMetrics,
  OperationMetrics,
  AdapterMetrics,
  MetricsUpdatePayload,
} from '../types';

export interface MetricsHook extends LiveViewHook {
  metricsInterval: number | null;
  lastUpdate: Date | null;
  updateMetricsDisplay(payload: MetricsUpdatePayload): void;
  formatNumber(num: number, decimals?: number): string;
  formatBytes(bytes: number): string;
  formatPercentage(value: number): string;
  scheduleMetricsUpdate(): void;
  clearMetricsInterval(): void;
  updateSystemMetrics(metrics: SystemMetrics): void;
  updateOperationMetrics(metrics: OperationMetrics): void;
  updateAdapterMetrics(adapters: AdapterMetrics[]): void;
  updateTimestamp(): void;
  createAdapterElement(adapter: AdapterMetrics): HTMLElement;
  getStatusColor(status: string): string;
  formatTimestamp(timestamp: string): string;
}

export const MetricsHook: MetricsHook = {
  metricsInterval: null,
  lastUpdate: null,
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    // Metrics hook mounted - no debug logging in production

    // Listen for metrics updates
    this.handleEvent('metrics_update', (payload: MetricsUpdatePayload) => {
      this.updateMetricsDisplay(payload);
    });

    // Request initial metrics
    this.pushEvent('request_metrics');

    // Schedule periodic updates
    this.scheduleMetricsUpdate();
  },

  updated() {
    // Component was updated, may need to rebind elements
    // No debug logging in production
  },

  destroyed() {
    this.clearMetricsInterval();
  },

  disconnected() {
    this.clearMetricsInterval();
  },

  reconnected() {
    // Reconnected, request fresh metrics
    this.pushEvent('request_metrics');
    this.scheduleMetricsUpdate();
  },

  updateMetricsDisplay(payload: MetricsUpdatePayload) {
    this.lastUpdate = new Date();

    // Update system metrics
    if (payload.system) {
      this.updateSystemMetrics(payload.system);
    }

    // Update operation metrics
    if (payload.operations) {
      this.updateOperationMetrics(payload.operations);
    }

    // Update adapter metrics
    if (payload.adapters) {
      this.updateAdapterMetrics(payload.adapters);
    }

    // Update last updated timestamp
    this.updateTimestamp();
  },

  updateSystemMetrics(metrics: SystemMetrics) {
    const elements = {
      cpuUsage: this.el.querySelector('[data-metric=\"cpu-usage\"]'),
      memoryUsage: this.el.querySelector('[data-metric=\"memory-usage\"]'),
      diskUsage: this.el.querySelector('[data-metric=\"disk-usage\"]'),
      networkIn: this.el.querySelector('[data-metric=\"network-in\"]'),
      networkOut: this.el.querySelector('[data-metric=\"network-out\"]'),
    };

    if (elements.cpuUsage) {
      elements.cpuUsage.textContent = this.formatPercentage(metrics.cpu_usage);
    }

    if (elements.memoryUsage) {
      elements.memoryUsage.textContent = this.formatPercentage(metrics.memory_usage);
    }

    if (elements.diskUsage) {
      elements.diskUsage.textContent = this.formatPercentage(metrics.disk_usage);
    }

    if (elements.networkIn) {
      elements.networkIn.textContent = this.formatBytes(metrics.network_io.bytes_in);
    }

    if (elements.networkOut) {
      elements.networkOut.textContent = this.formatBytes(metrics.network_io.bytes_out);
    }
  },

  updateOperationMetrics(metrics: OperationMetrics) {
    const elements = {
      opsPerSecond: this.el.querySelector('[data-metric=\"ops-per-second\"]'),
      avgLatency: this.el.querySelector('[data-metric=\"avg-latency\"]'),
      errorRate: this.el.querySelector('[data-metric=\"error-rate\"]'),
      throughput: this.el.querySelector('[data-metric=\"throughput\"]'),
    };

    if (elements.opsPerSecond) {
      elements.opsPerSecond.textContent = this.formatNumber(metrics.operations_per_second, 1);
    }

    if (elements.avgLatency) {
      elements.avgLatency.textContent = `${this.formatNumber(metrics.average_latency, 2)}ms`;
    }

    if (elements.errorRate) {
      elements.errorRate.textContent = this.formatPercentage(metrics.error_rate);
    }

    if (elements.throughput) {
      elements.throughput.textContent = this.formatNumber(metrics.throughput, 1);
    }
  },

  updateAdapterMetrics(adapters: AdapterMetrics[]) {
    const container = this.el.querySelector('[data-adapters-container]');
    if (!container) return;

    // Clear existing adapter displays
    container.innerHTML = '';

    adapters.forEach((adapter) => {
      const adapterElement = this.createAdapterElement(adapter);
      container.appendChild(adapterElement);
    });
  },

  createAdapterElement(adapter: AdapterMetrics): HTMLElement {
    const element = document.createElement('div');
    element.className =
      'bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700';

    const statusColor = this.getStatusColor(adapter.status);

    element.innerHTML = `
      <div class="flex items-center justify-between mb-2">
        <h4 class="font-semibold text-gray-900 dark:text-white">${adapter.name}</h4>
        <span class="px-2 py-1 text-xs font-medium rounded-full ${statusColor}">
          ${adapter.status}
        </span>
      </div>
      <div class="grid grid-cols-2 gap-2 text-sm text-gray-600 dark:text-gray-300">
        <div>Operations: ${this.formatNumber(adapter.operations)}</div>
        <div>Response: ${this.formatNumber(adapter.response_time, 2)}ms</div>
        <div>Error Rate: ${this.formatPercentage(adapter.error_rate)}</div>
        <div>Last Seen: ${this.formatTimestamp(adapter.last_seen)}</div>
      </div>
    `;

    return element;
  },

  getStatusColor(status: string): string {
    switch (status) {
      case 'healthy':
        return 'bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300';
      case 'degraded':
        return 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300';
      case 'unhealthy':
        return 'bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300';
      default:
        return 'bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300';
    }
  },

  updateTimestamp() {
    const timestampElement = this.el.querySelector('[data-metric=\"last-updated\"]');
    if (timestampElement && this.lastUpdate) {
      timestampElement.textContent = this.lastUpdate.toLocaleTimeString();
    }
  },

  scheduleMetricsUpdate() {
    this.clearMetricsInterval();

    this.metricsInterval = window.setInterval(() => {
      this.pushEvent('request_metrics');
    }, 5000); // Update every 5 seconds
  },

  clearMetricsInterval() {
    if (this.metricsInterval) {
      clearInterval(this.metricsInterval);
      this.metricsInterval = null;
    }
  },

  formatNumber(num: number, decimals: number = 0): string {
    if (num >= 1000000) {
      return `${(num / 1000000).toFixed(decimals)}M`;
    } else if (num >= 1000) {
      return `${(num / 1000).toFixed(decimals)}K`;
    }
    return num.toFixed(decimals);
  },

  formatBytes(bytes: number): string {
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB'];
    if (bytes === 0) return '0 B';

    const i = Math.floor(Math.log(bytes) / Math.log(1024));
    return `${(bytes / Math.pow(1024, i)).toFixed(1)} ${sizes[i]}`;
  },

  formatPercentage(value: number): string {
    return `${value.toFixed(1)}%`;
  },

  formatTimestamp(timestamp: string): string {
    const date = new Date(timestamp);
    return date.toLocaleTimeString(undefined, {
      hour: '2-digit',
      minute: '2-digit',
    });
  },
};
