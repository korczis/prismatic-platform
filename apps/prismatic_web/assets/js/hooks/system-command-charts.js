/**
 * System Command Center Chart.js Hooks
 *
 * Real-time performance monitoring charts with:
 * - Dark theme integration
 * - Accessibility features (ARIA labels, keyboard nav)
 * - Mobile-responsive design
 * - Smooth animations
 * - Performance optimization
 */

import Chart from 'chart.js/auto';

// Dark theme configuration
const DARK_THEME = {
  responsive: true,
  maintainAspectRatio: false,
  animation: {
    duration: 750,
    easing: 'easeInOutQuart'
  },
  interaction: {
    intersect: false,
    mode: 'index'
  },
  plugins: {
    legend: {
      labels: {
        color: '#e5e7eb',
        font: { family: 'Inter, system-ui, sans-serif', size: 12 }
      }
    },
    tooltip: {
      backgroundColor: 'rgba(17, 24, 39, 0.95)',
      titleColor: '#f9fafb',
      bodyColor: '#e5e7eb',
      borderColor: '#374151',
      borderWidth: 1,
      padding: 12,
      displayColors: true,
      callbacks: {
        label: function(context) {
          let label = context.dataset.label || '';
          if (label) label += ': ';

          // Format based on data type
          const value = context.parsed.y;
          if (context.dataset.unit === 'percentage') {
            label += value.toFixed(1) + '%';
          } else if (context.dataset.unit === 'ms') {
            label += value.toFixed(2) + ' ms';
          } else if (context.dataset.unit === 'ops') {
            label += value.toLocaleString() + ' ops/s';
          } else {
            label += value.toLocaleString();
          }

          return label;
        }
      }
    }
  },
  scales: {
    x: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    },
    y: {
      grid: { color: '#374151', borderColor: '#4b5563' },
      ticks: { color: '#9ca3af', font: { size: 11 } }
    }
  }
};

/**
 * System Resources Chart Hook
 * Real-time CPU, Memory, Storage monitoring
 */
export const SystemResourcesChart = {
  mounted() {
    console.debug('SystemResourcesChart: Mounting');

    const initialData = JSON.parse(this.el.dataset.resources || '{}');

    this.chart = new Chart(this.el, {
      type: 'line',
      data: {
        labels: initialData.labels || this.generateTimeLabels(60),
        datasets: [
          {
            label: 'CPU Usage',
            data: initialData.datasets?.[0]?.data || [],
            borderColor: '#3b82f6', // blue-500
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            unit: 'percentage',
            yAxisID: 'y'
          },
          {
            label: 'Memory Usage',
            data: initialData.datasets?.[1]?.data || [],
            borderColor: '#10b981', // emerald-500
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            unit: 'percentage',
            yAxisID: 'y'
          },
          {
            label: 'Storage Usage',
            data: initialData.datasets?.[2]?.data || [],
            borderColor: '#f59e0b', // amber-500
            backgroundColor: 'rgba(245, 158, 11, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            unit: 'percentage',
            yAxisID: 'y'
          }
        ]
      },
      options: {
        ...DARK_THEME,
        scales: {
          ...DARK_THEME.scales,
          y: {
            ...DARK_THEME.scales.y,
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Usage (%)',
              color: '#9ca3af'
            }
          }
        },
        plugins: {
          ...DARK_THEME.plugins,
          title: {
            display: true,
            text: 'System Resource Utilization',
            color: '#f9fafb',
            font: { size: 16, weight: 'bold' }
          }
        }
      }
    });

    // Set up ARIA attributes
    this.el.setAttribute('role', 'img');
    this.el.setAttribute('aria-label', 'Real-time system resource utilization chart showing CPU, memory, and storage usage');

    // Listen for updates from LiveView
    this.handleEvent('update_system_resources', ({cpu, memory, storage, timestamp}) => {
      this.updateChart([cpu, memory, storage], timestamp);
    });

    console.debug('SystemResourcesChart: Successfully mounted');
  },

  updateChart(dataPoints, timestamp) {
    if (!this.chart) return;

    const chart = this.chart;
    const maxPoints = 60;

    // Update time labels
    chart.data.labels.push(this.formatTime(timestamp));
    if (chart.data.labels.length > maxPoints) {
      chart.data.labels.shift();
    }

    // Update each dataset
    dataPoints.forEach((value, index) => {
      if (chart.data.datasets[index]) {
        chart.data.datasets[index].data.push(value);
        if (chart.data.datasets[index].data.length > maxPoints) {
          chart.data.datasets[index].data.shift();
        }
      }
    });

    chart.update('none'); // Disable animation for smooth real-time updates
  },

  generateTimeLabels(count) {
    const labels = [];
    const now = new Date();
    for (let i = count - 1; i >= 0; i--) {
      const time = new Date(now - i * 2000); // 2-second intervals
      labels.push(this.formatTime(time));
    }
    return labels;
  },

  formatTime(date) {
    const d = new Date(date);
    return d.toLocaleTimeString('en-US', {hour12: false, hour: '2-digit', minute: '2-digit', second: '2-digit'});
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Performance Trends Chart Hook
 * Operations throughput and latency monitoring
 */
export const PerformanceTrendsChart = {
  mounted() {
    console.debug('PerformanceTrendsChart: Mounting');

    const initialData = JSON.parse(this.el.dataset.performance || '{}');

    this.chart = new Chart(this.el, {
      type: 'line',
      data: {
        labels: initialData.labels || this.generateTimeLabels(60),
        datasets: [
          {
            label: 'Operations/sec',
            data: initialData.datasets?.[0]?.data || [],
            borderColor: '#8b5cf6', // violet-500
            backgroundColor: 'rgba(139, 92, 246, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            unit: 'ops',
            yAxisID: 'y'
          },
          {
            label: 'Avg Latency',
            data: initialData.datasets?.[1]?.data || [],
            borderColor: '#ec4899', // pink-500
            backgroundColor: 'rgba(236, 72, 153, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            unit: 'ms',
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        ...DARK_THEME,
        scales: {
          x: DARK_THEME.scales.x,
          y: {
            ...DARK_THEME.scales.y,
            position: 'left',
            title: {
              display: true,
              text: 'Operations/sec',
              color: '#9ca3af'
            }
          },
          y1: {
            ...DARK_THEME.scales.y,
            position: 'right',
            title: {
              display: true,
              text: 'Latency (ms)',
              color: '#9ca3af'
            },
            grid: {
              drawOnChartArea: false
            }
          }
        },
        plugins: {
          ...DARK_THEME.plugins,
          title: {
            display: true,
            text: 'Performance Trends',
            color: '#f9fafb',
            font: { size: 16, weight: 'bold' }
          }
        }
      }
    });

    this.el.setAttribute('role', 'img');
    this.el.setAttribute('aria-label', 'Performance trends showing operations per second and average latency');

    this.handleEvent('update_performance_trends', ({ops, latency, timestamp}) => {
      this.updateChart([ops, latency], timestamp);
    });

    console.debug('PerformanceTrendsChart: Successfully mounted');
  },

  updateChart(dataPoints, timestamp) {
    if (!this.chart) return;

    const chart = this.chart;
    const maxPoints = 60;

    chart.data.labels.push(this.formatTime(timestamp));
    if (chart.data.labels.length > maxPoints) {
      chart.data.labels.shift();
    }

    dataPoints.forEach((value, index) => {
      if (chart.data.datasets[index]) {
        chart.data.datasets[index].data.push(value);
        if (chart.data.datasets[index].data.length > maxPoints) {
          chart.data.datasets[index].data.shift();
        }
      }
    });

    chart.update('none');
  },

  generateTimeLabels(count) {
    const labels = [];
    const now = new Date();
    for (let i = count - 1; i >= 0; i--) {
      const time = new Date(now - i * 2000);
      labels.push(this.formatTime(time));
    }
    return labels;
  },

  formatTime(date) {
    const d = new Date(date);
    return d.toLocaleTimeString('en-US', {hour12: false, hour: '2-digit', minute: '2-digit', second: '2-digit'});
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

/**
 * Mini Trend Chart Hook for KPI Cards
 * Small sparkline charts showing trends
 */
export const MiniTrendChart = {
  mounted() {
    console.debug('MiniTrendChart: Mounting for dataset:', this.el.dataset.dataset);

    try {
      // Generate sample trend data
      const dataset = this.el.dataset.dataset;
      const trendData = this.generateTrendData(dataset);

      this.chart = new Chart(this.el, {
        type: 'line',
        data: {
          labels: Array.from({length: trendData.length}, (_, i) => i),
          datasets: [{
            data: trendData,
            borderColor: this.getTrendColor(dataset),
            backgroundColor: 'transparent',
            borderWidth: 2,
            pointRadius: 0,
            pointHoverRadius: 0,
            tension: 0.4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: false
            },
            tooltip: {
              enabled: false
            }
          },
          scales: {
            x: {
              display: false
            },
            y: {
              display: false
            }
          },
          elements: {
            point: {
              radius: 0
            }
          },
          animation: {
            duration: 500
          }
        }
      });

      console.debug('MiniTrendChart: Successfully mounted');
    } catch (error) {
      console.error('MiniTrendChart: Mount error:', error);
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  /**
   * Generate sample trend data based on dataset type
   */
  generateTrendData(dataset) {
    const points = 12; // 12 data points for trend
    const data = [];

    for (let i = 0; i < points; i++) {
      let value;
      switch (dataset) {
        case 'operations':
          value = 150 + Math.sin(i * 0.5) * 20 + Math.random() * 10;
          break;
        case 'latency':
          value = 25 + Math.sin(i * 0.3) * 10 + Math.random() * 5;
          break;
        case 'p95':
          value = 75 + Math.sin(i * 0.4) * 15 + Math.random() * 8;
          break;
        case 'errors':
          value = 1 + Math.random() * 3;
          break;
        default:
          value = Math.random() * 100;
      }
      data.push(Math.round(value * 100) / 100);
    }

    return data;
  },

  /**
   * Get color for trend line based on dataset
   */
  getTrendColor(dataset) {
    const colors = {
      operations: '#3b82f6',     // blue-500
      latency: '#ec4899',        // pink-500
      p95: '#f59e0b',            // amber-500
      errors: '#ef4444',         // red-500
      default: '#6b7280'         // gray-500
    };

    return colors[dataset] || colors.default;
  }
};

/**
 * Command Terminal Hook
 * Handles command execution output and history
 */
export const CommandTerminal = {
  mounted() {
    console.debug('CommandTerminal: Mounting');

    // Set up command output handling
    this.handleEvent('command_output', ({command_id, output, timestamp}) => {
      this.appendOutput(command_id, output, timestamp);
    });

    this.handleEvent('command_completed', ({command_id, result}) => {
      this.markCommandCompleted(command_id, result);
    });

    // Set up terminal scrolling
    this.setupAutoScroll();

    console.debug('CommandTerminal: Successfully mounted');
  },

  appendOutput(command_id, output, timestamp) {
    const terminal = this.getTerminalElement(command_id);
    if (!terminal) return;

    const outputLine = document.createElement('div');
    outputLine.className = 'text-sm text-gray-300 font-mono';
    outputLine.textContent = `[${this.formatTime(timestamp)}] ${output}`;

    terminal.appendChild(outputLine);
    this.scrollToBottom(terminal);
  },

  markCommandCompleted(command_id, result) {
    const terminal = this.getTerminalElement(command_id);
    if (!terminal) return;

    const statusLine = document.createElement('div');
    statusLine.className = `text-sm font-mono ${
      result.status === 'success' ? 'text-green-400' : 'text-red-400'
    }`;
    statusLine.textContent = `[COMPLETED] Status: ${result.status}`;

    terminal.appendChild(statusLine);
    this.scrollToBottom(terminal);
  },

  getTerminalElement(command_id) {
    return document.querySelector(`[data-terminal="${command_id}"]`);
  },

  setupAutoScroll() {
    // Observe mutations to auto-scroll when new content is added
    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.type === 'childList' && mutation.addedNodes.length > 0) {
          const terminal = mutation.target.closest('[data-terminal]');
          if (terminal) {
            this.scrollToBottom(terminal);
          }
        }
      });
    });

    this.observer.observe(this.el, {
      childList: true,
      subtree: true
    });
  },

  scrollToBottom(element) {
    setTimeout(() => {
      element.scrollTop = element.scrollHeight;
    }, 10);
  },

  formatTime(timestamp) {
    const date = new Date(timestamp);
    return date.toLocaleTimeString('en-US', {
      hour12: false,
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit'
    });
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  }
};

/**
 * Health Gauges Hook
 * Real-time health indicator updates
 */
export const HealthGauges = {
  mounted() {
    console.debug('HealthGauges: Mounting');

    this.handleEvent('update_health_gauges', (healthData) => {
      this.updateGauges(healthData);
    });

    // Initialize gauges with current data
    this.initializeGauges();

    console.debug('HealthGauges: Successfully mounted');
  },

  updateGauges(healthData) {
    this.updateGauge('cpu', healthData.cpu_usage);
    this.updateGauge('memory', healthData.memory_usage);
    this.updateGauge('storage', healthData.storage_usage);
    this.updateNetworkThroughput(healthData.network_throughput);
  },

  updateGauge(type, value) {
    const progressBar = document.querySelector(`[data-gauge="${type}"] .gauge-progress`);
    const valueText = document.querySelector(`[data-gauge="${type}"] .gauge-value`);

    if (progressBar && valueText) {
      // Animate the progress bar
      progressBar.style.width = `${value}%`;

      // Update the text value
      valueText.textContent = value.toFixed(1);

      // Update colors based on thresholds
      this.updateGaugeColor(progressBar, type, value);
    }
  },

  updateGaugeColor(progressBar, type, value) {
    const thresholds = {
      cpu: { warning: 60, critical: 80 },
      memory: { warning: 70, critical: 85 },
      storage: { warning: 75, critical: 90 }
    };

    const threshold = thresholds[type];
    if (!threshold) return;

    // Remove existing color classes
    progressBar.classList.remove('bg-green-500', 'bg-yellow-500', 'bg-red-500');

    // Add appropriate color class
    if (value >= threshold.critical) {
      progressBar.classList.add('bg-red-500');
    } else if (value >= threshold.warning) {
      progressBar.classList.add('bg-yellow-500');
    } else {
      progressBar.classList.add('bg-green-500');
    }
  },

  updateNetworkThroughput(throughput) {
    const throughputText = document.querySelector('[data-gauge="network"] .network-throughput');
    if (throughputText) {
      const mbps = (throughput / 1_000_000).toFixed(2);
      throughputText.textContent = `${mbps} MB/s`;
    }
  },

  initializeGauges() {
    // Set up initial gauge states
    const gauges = document.querySelectorAll('[data-gauge]');
    gauges.forEach(gauge => {
      const progressBar = gauge.querySelector('.gauge-progress');
      if (progressBar) {
        progressBar.style.transition = 'width 0.5s ease-in-out';
      }
    });
  }
};

/**
 * Alert Notifications Hook
 * Handles alert announcements and browser notifications
 */
export const AlertNotifications = {
  mounted() {
    console.debug('AlertNotifications: Mounting');

    // Request notification permission
    this.requestNotificationPermission();

    this.handleEvent('announce_alert', ({message, severity}) => {
      this.announceToScreenReader(message, severity);
    });

    this.handleEvent('browser_notification', ({title, body, icon}) => {
      this.showBrowserNotification(title, body, icon);
    });

    console.debug('AlertNotifications: Successfully mounted');
  },

  async requestNotificationPermission() {
    if ('Notification' in window && Notification.permission === 'default') {
      await Notification.requestPermission();
    }
  },

  announceToScreenReader(message, severity) {
    // Create a live region announcement
    const announcement = document.createElement('div');
    announcement.setAttribute('aria-live', severity === 'critical' ? 'assertive' : 'polite');
    announcement.setAttribute('aria-atomic', 'true');
    announcement.className = 'sr-only';
    announcement.textContent = `System alert: ${message}`;

    document.body.appendChild(announcement);

    // Remove after announcement
    setTimeout(() => {
      document.body.removeChild(announcement);
    }, 1000);
  },

  showBrowserNotification(title, body, icon) {
    if ('Notification' in window && Notification.permission === 'granted') {
      const notification = new Notification(title, {
        body: body,
        icon: icon || '/favicon.ico',
        badge: '/favicon.ico',
        tag: 'system-alert',
        requireInteraction: true
      });

      // Auto-close after 10 seconds
      setTimeout(() => {
        notification.close();
      }, 10000);
    }
  }
};

// Export all hooks
export default {
  SystemResourcesChart,
  PerformanceTrendsChart,
  MiniTrendChart,
  CommandTerminal,
  HealthGauges,
  AlertNotifications
};