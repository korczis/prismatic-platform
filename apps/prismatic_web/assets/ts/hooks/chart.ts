import { Chart, ChartConfiguration, registerables } from 'chart.js';
import 'chartjs-adapter-date-fns';
import { LiveViewHook, ChartData, ChartOptions } from '../types';

// Register Chart.js components
Chart.register(...registerables);

export interface ChartHook extends LiveViewHook {
  chart: Chart | null;
  initializeChart(): void;
  updateChart(data: ChartData, options?: Partial<ChartOptions>): void;
  destroyChart(): void;
}

export const ChartHook: ChartHook = {
  chart: null,
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.initializeChart();

    // Listen for chart updates from LiveView
    this.handleEvent('chart_update', (payload) => {
      this.updateChart(payload.data, payload.options);
    });
  },

  updated() {
    // Reinitialize chart if canvas was replaced
    if (!this.chart || this.chart.canvas !== this.el.querySelector('canvas')) {
      this.destroyChart();
      this.initializeChart();
    }
  },

  destroyed() {
    this.destroyChart();
  },

  disconnected() {
    this.destroyChart();
  },

  reconnected() {
    this.initializeChart();
  },

  initializeChart() {
    const canvas = this.el.querySelector('canvas') as HTMLCanvasElement;
    if (!canvas) {
      console.error('Chart canvas not found');
      return;
    }

    const ctx = canvas.getContext('2d');
    if (!ctx) {
      console.error('Could not get canvas context');
      return;
    }

    // Get configuration from data attributes
    const chartType = this.el.dataset.chartType || 'line';
    const initialData = this.el.dataset.chartData
      ? JSON.parse(this.el.dataset.chartData)
      : {
          labels: [],
          datasets: [],
        };
    const initialOptions = this.el.dataset.chartOptions
      ? JSON.parse(this.el.dataset.chartOptions)
      : {};

    // Default options with proper typing
    const defaultOptions: ChartOptions = {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          display: true,
          position: 'top',
        },
      },
      scales: {
        x: {
          display: true,
          grid: {
            display: true,
          },
        },
        y: {
          display: true,
          beginAtZero: true,
          grid: {
            display: true,
          },
        },
      },
      animation: {
        duration: 750,
      },
    };

    // Merge options
    const options = { ...defaultOptions, ...initialOptions };

    const config: ChartConfiguration = {
      type: chartType as any,
      data: initialData,
      options: options as any,
    };

    try {
      this.chart = new Chart(ctx, config);
    } catch (error) {
      console.error('Failed to create chart:', error);
    }
  },

  updateChart(data: ChartData, options?: Partial<ChartOptions>) {
    if (!this.chart) {
      console.warn('Chart not initialized, attempting to initialize...');
      this.initializeChart();
      return;
    }

    try {
      // Update data
      this.chart.data = data;

      // Update options if provided
      if (options && this.chart.options) {
        Object.assign(this.chart.options, options);
      }

      // Animate the update
      this.chart.update('active');
    } catch (error) {
      console.error('Failed to update chart:', error);
    }
  },

  destroyChart() {
    if (this.chart) {
      try {
        this.chart.destroy();
      } catch (error) {
        console.error('Failed to destroy chart:', error);
      } finally {
        this.chart = null;
      }
    }
  },
};
