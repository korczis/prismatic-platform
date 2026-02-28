/**
 * ARCHER SUPREME: Visibility Optimization Hook
 *
 * Optimizes LiveView performance by pausing/resuming real-time updates
 * based on page visibility and element intersection.
 *
 * Features:
 * - Pauses updates when tab is inactive (Page Visibility API)
 * - Pauses updates when element is out of viewport (Intersection Observer)
 * - Resumes with delta sync when visibility restored
 * - Tracks and reports optimization metrics
 *
 * Usage in LiveView:
 *   <div id="metrics-panel" phx-hook="VisibilityOptimization">
 *     Real-time content here
 *   </div>
 *
 * And in Elixir:
 *   def handle_event("visibility_change", %{"visible" => visible}, socket) do
 *     {:noreply, assign(socket, :refresh_active, visible)}
 *   end
 */

export const VisibilityOptimization = {
  mounted() {
    this.isVisible = true;
    this.isInViewport = true;
    this.pausedAt = null;
    this.resumedAt = null;
    this.totalPausedTime = 0;
    this.pauseCount = 0;

    // Initialize Page Visibility API
    this.initPageVisibility();

    // Initialize Intersection Observer
    this.initIntersectionObserver();

    // Track performance metrics
    this.metrics = {
      updatesReceived: 0,
      updatesPaused: 0,
      avgPauseDuration: 0
    };

    console.debug('VisibilityOptimization: Mounted for', this.el.id);
  },

  initPageVisibility() {
    this.handleVisibilityChange = () => {
      const wasVisible = this.isVisible;
      this.isVisible = !document.hidden;

      if (wasVisible !== this.isVisible) {
        this.updateVisibilityState();
      }
    };

    document.addEventListener('visibilitychange', this.handleVisibilityChange);
  },

  initIntersectionObserver() {
    // Only observe if IntersectionObserver is supported
    if (!('IntersectionObserver' in window)) {
      console.debug('VisibilityOptimization: IntersectionObserver not supported');
      return;
    }

    this.observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          const wasInViewport = this.isInViewport;
          this.isInViewport = entry.isIntersecting;

          if (wasInViewport !== this.isInViewport) {
            this.updateVisibilityState();
          }
        });
      },
      {
        root: null, // viewport
        rootMargin: '50px', // Pre-load slightly before visible
        threshold: 0.1 // Trigger when 10% visible
      }
    );

    this.observer.observe(this.el);
  },

  updateVisibilityState() {
    const shouldBeActive = this.isVisible && this.isInViewport;

    if (!shouldBeActive && this.pausedAt === null) {
      // Transitioning to paused
      this.pausedAt = Date.now();
      this.pauseCount++;

      this.pushEvent('visibility_change', {
        visible: false,
        reason: this.isVisible ? 'out_of_viewport' : 'tab_hidden',
        element_id: this.el.id,
        paused_at: new Date().toISOString()
      });

      console.debug(`VisibilityOptimization: Paused updates for ${this.el.id}`);
    } else if (shouldBeActive && this.pausedAt !== null) {
      // Transitioning to active
      const pauseDuration = Date.now() - this.pausedAt;
      this.totalPausedTime += pauseDuration;
      this.resumedAt = Date.now();

      this.pushEvent('visibility_change', {
        visible: true,
        element_id: this.el.id,
        paused_duration_ms: pauseDuration,
        resumed_at: new Date().toISOString(),
        request_delta: pauseDuration > 5000 // Request delta sync for long pauses
      });

      console.debug(
        `VisibilityOptimization: Resumed updates for ${this.el.id} ` +
        `(paused for ${pauseDuration}ms)`
      );

      this.pausedAt = null;
    }
  },

  updated() {
    // Track update metrics
    this.metrics.updatesReceived++;

    if (this.pausedAt !== null) {
      this.metrics.updatesPaused++;
    }
  },

  destroyed() {
    // Cleanup
    document.removeEventListener('visibilitychange', this.handleVisibilityChange);

    if (this.observer) {
      this.observer.disconnect();
    }

    // Report final metrics
    const avgPause = this.pauseCount > 0
      ? this.totalPausedTime / this.pauseCount
      : 0;

    console.debug(`VisibilityOptimization: Destroyed for ${this.el.id}`, {
      totalPausedTime: `${this.totalPausedTime}ms`,
      pauseCount: this.pauseCount,
      avgPauseDuration: `${avgPause.toFixed(0)}ms`,
      updatesReceived: this.metrics.updatesReceived,
      updatesPaused: this.metrics.updatesPaused
    });
  }
};

/**
 * ARCHER SUPREME: Delta Update Hook
 *
 * Optimizes chart updates by only pushing changed data points
 * instead of full data refresh.
 *
 * Usage in LiveView:
 *   push_event(socket, "chart_delta", %{
 *     chart_id: "ops-chart",
 *     operation: "append",
 *     data: new_point,
 *     max_points: 100
 *   })
 */
export const DeltaChart = {
  mounted() {
    this.chartData = [];
    this.maxPoints = parseInt(this.el.dataset.maxPoints || '100');

    // Handle delta updates from server
    this.handleEvent('chart_delta', ({ operation, data, max_points }) => {
      if (max_points) {
        this.maxPoints = max_points;
      }

      switch (operation) {
        case 'append':
          this.appendData(data);
          break;
        case 'update_last':
          this.updateLast(data);
          break;
        case 'replace_all':
          this.replaceAll(data);
          break;
        default:
          console.warn('DeltaChart: Unknown operation', operation);
      }
    });

    console.debug('DeltaChart: Mounted for', this.el.id);
  },

  appendData(newData) {
    // Add new data point(s)
    if (Array.isArray(newData)) {
      this.chartData.push(...newData);
    } else {
      this.chartData.push(newData);
    }

    // Trim to max points (sliding window)
    while (this.chartData.length > this.maxPoints) {
      this.chartData.shift();
    }

    this.updateChart();
  },

  updateLast(newValue) {
    if (this.chartData.length > 0) {
      this.chartData[this.chartData.length - 1] = newValue;
      this.updateChart();
    }
  },

  replaceAll(newData) {
    this.chartData = Array.isArray(newData) ? newData : [newData];
    this.updateChart();
  },

  updateChart() {
    // Get the chart instance from the element
    const chartCanvas = this.el.querySelector('canvas');
    if (!chartCanvas || !window.Chart) return;

    const chartInstance = window.Chart.getChart(chartCanvas);
    if (!chartInstance) return;

    // Update chart data
    chartInstance.data.datasets[0].data = [...this.chartData];
    chartInstance.update('none'); // Update without animation for performance
  },

  destroyed() {
    console.debug('DeltaChart: Destroyed for', this.el.id);
  }
};

/**
 * ARCHER SUPREME: Performance Monitor Hook
 *
 * Tracks and reports LiveView performance metrics:
 * - Render time
 * - Update frequency
 * - Memory usage (if available)
 *
 * Usage:
 *   <div phx-hook="PerformanceMonitor" data-report-interval="30000">
 *     Monitored content
 *   </div>
 */
export const PerformanceMonitor = {
  mounted() {
    this.updateCount = 0;
    this.lastUpdateTime = Date.now();
    this.updateTimes = [];
    this.reportInterval = parseInt(this.el.dataset.reportInterval || '30000');

    // Start periodic reporting
    this.reportTimer = setInterval(() => {
      this.reportMetrics();
    }, this.reportInterval);

    // Track mount time
    this.mountTime = Date.now();

    console.debug('PerformanceMonitor: Mounted for', this.el.id);
  },

  updated() {
    const now = Date.now();
    const timeSinceLastUpdate = now - this.lastUpdateTime;

    this.updateCount++;
    this.updateTimes.push(timeSinceLastUpdate);

    // Keep only last 100 update times for rolling average
    if (this.updateTimes.length > 100) {
      this.updateTimes.shift();
    }

    this.lastUpdateTime = now;
  },

  reportMetrics() {
    const avgUpdateInterval = this.updateTimes.length > 0
      ? this.updateTimes.reduce((a, b) => a + b, 0) / this.updateTimes.length
      : 0;

    const metrics = {
      element_id: this.el.id,
      total_updates: this.updateCount,
      avg_update_interval_ms: avgUpdateInterval.toFixed(2),
      updates_per_minute: this.updateCount > 0
        ? ((this.updateCount / (Date.now() - this.mountTime)) * 60000).toFixed(2)
        : 0,
      memory_mb: this.getMemoryUsage()
    };

    // Push to server for aggregation
    this.pushEvent('performance_metrics', metrics);

    console.debug('PerformanceMonitor:', metrics);
  },

  getMemoryUsage() {
    if (performance.memory) {
      return (performance.memory.usedJSHeapSize / 1024 / 1024).toFixed(2);
    }
    return null;
  },

  destroyed() {
    clearInterval(this.reportTimer);

    // Final report
    this.reportMetrics();

    console.debug('PerformanceMonitor: Destroyed for', this.el.id);
  }
};

export default {
  VisibilityOptimization,
  DeltaChart,
  PerformanceMonitor
};
