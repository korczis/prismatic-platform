/**
 * HAWKEYE Chart Hooks
 *
 * Phoenix LiveView hooks for Chart.js integration in HAWKEYE dashboard.
 */

export const LineChart = {
  mounted() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    const ctx = this.el.querySelector('canvas').getContext('2d');

    this.chart = new window.Chart(ctx, {
      type: 'line',
      data: chartConfig,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            position: 'top',
          },
          tooltip: {
            mode: 'index',
            intersect: false,
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            grid: {
              color: 'rgba(0, 0, 0, 0.05)'
            }
          },
          x: {
            grid: {
              display: false
            }
          }
        },
        interaction: {
          mode: 'nearest',
          axis: 'x',
          intersect: false
        }
      }
    });

    // Listen for data updates from LiveView
    this.handleEvent('update_chart', ({data}) => {
      if (this.chart && data) {
        this.chart.data = data;
        this.chart.update('none');
      }
    });
  },

  updated() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    if (this.chart && chartConfig) {
      this.chart.data = chartConfig;
      this.chart.update('none');
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

export const PieChart = {
  mounted() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    const ctx = this.el.querySelector('canvas').getContext('2d');

    this.chart = new window.Chart(ctx, {
      type: 'pie',
      data: chartConfig,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            position: 'right',
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                let label = context.label || '';
                if (label) {
                  label += ': ';
                }
                const value = context.parsed;
                const total = context.dataset.data.reduce((a, b) => a + b, 0);
                const percentage = ((value / total) * 100).toFixed(1);
                label += value + ' (' + percentage + '%)';
                return label;
              }
            }
          }
        }
      }
    });

    // Listen for data updates from LiveView
    this.handleEvent('update_chart', ({data}) => {
      if (this.chart && data) {
        this.chart.data = data;
        this.chart.update('none');
      }
    });
  },

  updated() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    if (this.chart && chartConfig) {
      this.chart.data = chartConfig;
      this.chart.update('none');
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};

export const DoughnutChart = {
  mounted() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    const ctx = this.el.querySelector('canvas').getContext('2d');

    this.chart = new window.Chart(ctx, {
      type: 'doughnut',
      data: chartConfig,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            display: true,
            position: 'bottom',
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                let label = context.label || '';
                if (label) {
                  label += ': ';
                }
                const value = context.parsed;
                const total = context.dataset.data.reduce((a, b) => a + b, 0);
                const percentage = ((value / total) * 100).toFixed(1);
                label += value + ' (' + percentage + '%)';
                return label;
              }
            }
          }
        },
        cutout: '60%'
      }
    });

    // Listen for data updates from LiveView
    this.handleEvent('update_chart', ({data}) => {
      if (this.chart && data) {
        this.chart.data = data;
        this.chart.update('none');
      }
    });
  },

  updated() {
    const chartConfig = JSON.parse(this.el.dataset.chart);
    if (this.chart && chartConfig) {
      this.chart.data = chartConfig;
      this.chart.update('none');
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }
  }
};
