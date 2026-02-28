/**
 * LLM Dashboard Phoenix LiveView Hooks
 *
 * Provides client-side functionality for the LLM Dashboard including:
 * - Export data download
 * - Real-time chart updates
 * - Performance metric visualization
 */

export const LLMDashboardHooks = {
  /**
   * Download Export Hook
   *
   * Handles downloading exported data as JSON files
   */
  DownloadExport: {
    mounted() {
      this.handleEvent("download_export", ({ data, filename, mime_type }) => {
        const blob = new Blob([data], { type: mime_type || "application/json" });
        const url = window.URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.style.display = "none";
        a.href = url;
        a.download = filename || "export.json";
        document.body.appendChild(a);
        a.click();
        window.URL.revokeObjectURL(url);
        document.body.removeChild(a);
      });
    }
  },

  /**
   * Performance Chart Hook
   *
   * Renders and updates performance metrics charts using Chart.js
   */
  PerformanceChart: {
    mounted() {
      const ctx = this.el.getContext("2d");

      // Initialize Chart.js chart
      this.chart = new Chart(ctx, {
        type: "line",
        data: {
          labels: [],
          datasets: [{
            label: "Response Time (ms)",
            data: [],
            borderColor: "rgb(59, 130, 246)",
            backgroundColor: "rgba(59, 130, 246, 0.1)",
            tension: 0.4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: "Latency (ms)"
              }
            },
            x: {
              title: {
                display: true,
                text: "Time"
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: "top"
            },
            tooltip: {
              mode: "index",
              intersect: false
            }
          }
        }
      });

      // Handle metric updates from LiveView
      this.handleEvent("update_chart", ({ labels, datasets }) => {
        this.chart.data.labels = labels;
        this.chart.data.datasets = datasets;
        this.chart.update();
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Provider Health Monitor Hook
   *
   * Displays real-time provider health status with visual indicators
   */
  ProviderHealthMonitor: {
    mounted() {
      this.handleEvent("health_update", ({ provider, status }) => {
        const providerEl = this.el.querySelector(`[data-provider="${provider}"]`);
        if (providerEl) {
          // Update status indicator
          const statusEl = providerEl.querySelector(".health-status");
          if (statusEl) {
            statusEl.className = `health-status ${this.getStatusClass(status)}`;
            statusEl.textContent = status;
          }

          // Add pulse animation for status changes
          providerEl.classList.add("pulse-animation");
          setTimeout(() => {
            providerEl.classList.remove("pulse-animation");
          }, 1000);
        }
      });
    },

    getStatusClass(status) {
      switch (status) {
        case "healthy":
          return "bg-green-100 text-green-800";
        case "unhealthy":
          return "bg-red-100 text-red-800";
        case "not_configured":
          return "bg-gray-100 text-gray-800";
        default:
          return "bg-yellow-100 text-yellow-800";
      }
    }
  },

  /**
   * Cost Tracker Hook
   *
   * Visualizes cost metrics and savings over time
   */
  CostTracker: {
    mounted() {
      const ctx = this.el.getContext("2d");

      this.chart = new Chart(ctx, {
        type: "bar",
        data: {
          labels: [],
          datasets: [{
            label: "Cost ($)",
            data: [],
            backgroundColor: "rgba(147, 51, 234, 0.5)",
            borderColor: "rgb(147, 51, 234)",
            borderWidth: 1
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: "Cost (USD)"
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: "top"
            }
          }
        }
      });

      this.handleEvent("update_costs", ({ labels, costs }) => {
        this.chart.data.labels = labels;
        this.chart.data.datasets[0].data = costs;
        this.chart.update();
      });
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  /**
   * Request Queue Visualizer Hook
   *
   * Shows real-time request queue status and processing
   */
  RequestQueueVisualizer: {
    mounted() {
      this.handleEvent("queue_update", ({ queue_length, active_requests }) => {
        const queueEl = this.el.querySelector(".queue-length");
        const activeEl = this.el.querySelector(".active-requests");

        if (queueEl) {
          queueEl.textContent = queue_length;
          this.animateNumber(queueEl);
        }

        if (activeEl) {
          activeEl.textContent = active_requests;
          this.animateNumber(activeEl);
        }
      });
    },

    animateNumber(element) {
      element.classList.add("number-update-animation");
      setTimeout(() => {
        element.classList.remove("number-update-animation");
      }, 500);
    }
  },

  /**
   * Circuit Breaker Status Hook
   *
   * Displays circuit breaker states with visual indicators
   */
  CircuitBreakerStatus: {
    mounted() {
      this.handleEvent("circuit_update", ({ provider, state, failures }) => {
        const circuitEl = this.el.querySelector(`[data-circuit="${provider}"]`);
        if (circuitEl) {
          const stateEl = circuitEl.querySelector(".circuit-state");
          const failuresEl = circuitEl.querySelector(".circuit-failures");

          if (stateEl) {
            stateEl.className = `circuit-state ${this.getStateClass(state)}`;
            stateEl.textContent = state;
          }

          if (failuresEl) {
            failuresEl.textContent = `${failures} failures`;
          }

          // Highlight critical states
          if (state === "open") {
            circuitEl.classList.add("circuit-open-alert");
          } else {
            circuitEl.classList.remove("circuit-open-alert");
          }
        }
      });
    },

    getStateClass(state) {
      switch (state) {
        case "closed":
          return "bg-green-100 text-green-800";
        case "open":
          return "bg-red-100 text-red-800";
        case "half_open":
          return "bg-yellow-100 text-yellow-800";
        default:
          return "bg-gray-100 text-gray-800";
      }
    }
  }
};

// Export individual hooks for selective use
export const DownloadExportHook = LLMDashboardHooks.DownloadExport;
export const PerformanceChartHook = LLMDashboardHooks.PerformanceChart;
export const ProviderHealthMonitorHook = LLMDashboardHooks.ProviderHealthMonitor;
export const CostTrackerHook = LLMDashboardHooks.CostTracker;
export const RequestQueueVisualizerHook = LLMDashboardHooks.RequestQueueVisualizer;
export const CircuitBreakerStatusHook = LLMDashboardHooks.CircuitBreakerStatus;

export default LLMDashboardHooks;
