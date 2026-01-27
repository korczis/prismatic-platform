import Chart from 'chart.js/auto';

const RiskScorecardHooks = {
  mounted() {
    this.initCharts();
    this.handleEvents();
  },

  updated() {
    this.updateCharts();
  },

  destroyed() {
    if (this.trendChart) {
      this.trendChart.destroy();
    }
    if (this.factorChart) {
      this.factorChart.destroy();
    }
  },

  initCharts() {
    // Initialize Trend Chart
    const trendCanvas = this.el.querySelector('#trend-canvas');
    if (trendCanvas) {
      const trendData = JSON.parse(this.el.dataset.trendData || '[]');
      this.initTrendChart(trendCanvas, trendData);
    }

    // Initialize Factor Chart
    const factorCanvas = this.el.querySelector('#factor-canvas');
    if (factorCanvas) {
      const factorData = JSON.parse(this.el.dataset.factorData || '[]');
      this.initFactorChart(factorCanvas, factorData);
    }
  },

  initTrendChart(canvas, data) {
    const ctx = canvas.getContext('2d');

    // Prepare data
    const labels = data.map(d => d.date);
    const scores = data.map(d => d.score);
    const grades = data.map(d => d.numeric_grade);

    this.trendChart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [
          {
            label: 'Risk Score',
            data: scores,
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            yAxisID: 'y-score',
            tension: 0.4,
            fill: true
          },
          {
            label: 'Security Grade',
            data: grades,
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            yAxisID: 'y-grade',
            tension: 0.4,
            fill: true
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          title: {
            display: false
          },
          legend: {
            position: 'top',
            labels: {
              usePointStyle: true,
              padding: 15
            }
          },
          tooltip: {
            backgroundColor: 'rgba(0, 0, 0, 0.8)',
            padding: 12,
            cornerRadius: 8,
            callbacks: {
              label: function(context) {
                if (context.dataset.label === 'Risk Score') {
                  return `Risk: ${context.parsed.y}%`;
                } else {
                  const gradeMap = { 900: 'A', 750: 'B', 600: 'C', 450: 'D', 300: 'F' };
                  const grade = gradeMap[context.parsed.y] || context.parsed.y;
                  return `Grade: ${grade} (${context.parsed.y})`;
                }
              }
            }
          }
        },
        scales: {
          x: {
            grid: {
              display: false
            }
          },
          'y-score': {
            type: 'linear',
            display: true,
            position: 'left',
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Risk Score (%)'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.05)'
            }
          },
          'y-grade': {
            type: 'linear',
            display: true,
            position: 'right',
            min: 0,
            max: 1000,
            title: {
              display: true,
              text: 'Security Grade'
            },
            grid: {
              display: false
            },
            ticks: {
              callback: function(value) {
                const gradeMap = {
                  900: 'A',
                  750: 'B',
                  600: 'C',
                  450: 'D',
                  300: 'F'
                };
                return gradeMap[value] || '';
              }
            }
          }
        }
      }
    });
  },

  initFactorChart(canvas, data) {
    const ctx = canvas.getContext('2d');

    // Prepare data
    const labels = data.map(d => d.name);
    const scores = data.map(d => d.score);
    const weights = data.map(d => d.weight);
    const weighted = data.map(d => d.weighted_score);

    // Color based on score
    const backgroundColors = scores.map(score => {
      if (score <= 25) return 'rgba(34, 197, 94, 0.8)';  // Green
      if (score <= 50) return 'rgba(250, 204, 21, 0.8)'; // Yellow
      if (score <= 75) return 'rgba(251, 146, 60, 0.8)'; // Orange
      return 'rgba(239, 68, 68, 0.8)';                    // Red
    });

    this.factorChart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: labels,
        datasets: [
          {
            label: 'Risk Score',
            data: scores,
            backgroundColor: backgroundColors,
            borderWidth: 0,
            barPercentage: 0.7
          },
          {
            label: 'Weighted Impact',
            data: weighted,
            type: 'line',
            borderColor: 'rgb(99, 102, 241)',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            borderWidth: 2,
            pointRadius: 4,
            pointBackgroundColor: 'rgb(99, 102, 241)',
            tension: 0.4
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'top',
            labels: {
              usePointStyle: true,
              padding: 15
            }
          },
          tooltip: {
            backgroundColor: 'rgba(0, 0, 0, 0.8)',
            padding: 12,
            cornerRadius: 8,
            callbacks: {
              afterLabel: function(context) {
                const index = context.dataIndex;
                const weight = weights[index];
                return `Weight: ${weight}%`;
              }
            }
          }
        },
        scales: {
          x: {
            grid: {
              display: false
            }
          },
          y: {
            beginAtZero: true,
            max: 100,
            title: {
              display: true,
              text: 'Score (%)'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.05)'
            }
          }
        }
      }
    });
  },

  updateCharts() {
    const trendData = JSON.parse(this.el.dataset.trendData || '[]');
    const factorData = JSON.parse(this.el.dataset.factorData || '[]');

    if (this.trendChart && trendData.length > 0) {
      this.trendChart.data.labels = trendData.map(d => d.date);
      this.trendChart.data.datasets[0].data = trendData.map(d => d.score);
      this.trendChart.data.datasets[1].data = trendData.map(d => d.numeric_grade);
      this.trendChart.update();
    }

    if (this.factorChart && factorData.length > 0) {
      this.factorChart.data.labels = factorData.map(d => d.name);
      this.factorChart.data.datasets[0].data = factorData.map(d => d.score);
      this.factorChart.data.datasets[1].data = factorData.map(d => d.weighted_score);
      this.factorChart.update();
    }
  },

  handleEvents() {
    // Handle chart update events from server
    this.handleEvent("update_charts", ({ trend_data, factor_data }) => {
      this.el.dataset.trendData = JSON.stringify(trend_data);
      this.el.dataset.factorData = JSON.stringify(factor_data);
      this.updateCharts();
    });

    // Handle report download
    this.handleEvent("download_report", ({ data, filename }) => {
      const blob = new Blob([data], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = filename;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    });
  }
};

// Simplified hook for the trend chart specifically
const RiskTrendChart = {
  mounted() {
    this.initChart();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const canvas = this.el.querySelector('canvas');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');

    // Get data from parent component if available
    const parentData = this.el.closest('[data-trend-data]');
    const trendData = parentData ? JSON.parse(parentData.dataset.trendData || '[]') : [];

    if (trendData.length === 0) {
      // Show placeholder
      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          labels: ['Day 1', 'Day 2', 'Day 3', 'Day 4', 'Day 5', 'Day 6', 'Day 7'],
          datasets: [{
            label: 'No Data Available',
            data: [0, 0, 0, 0, 0, 0, 0],
            borderColor: 'rgb(156, 163, 175)',
            backgroundColor: 'rgba(156, 163, 175, 0.1)',
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: false
            }
          }
        }
      });
      return;
    }

    // Prepare data
    const labels = trendData.map(d => d.date);
    const scores = trendData.map(d => d.score);

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [{
          label: 'Risk Score',
          data: scores,
          borderColor: 'rgb(239, 68, 68)',
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 4,
          pointHoverRadius: 6,
          pointBackgroundColor: 'rgb(239, 68, 68)',
          pointBorderColor: '#fff',
          pointBorderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            backgroundColor: 'rgba(0, 0, 0, 0.8)',
            padding: 12,
            cornerRadius: 8,
            displayColors: false,
            callbacks: {
              title: function(tooltipItems) {
                return tooltipItems[0].label;
              },
              label: function(context) {
                return `Risk Score: ${context.parsed.y}%`;
              }
            }
          }
        },
        scales: {
          x: {
            grid: {
              display: false
            },
            ticks: {
              maxRotation: 45,
              minRotation: 45
            }
          },
          y: {
            beginAtZero: true,
            max: 100,
            title: {
              display: true,
              text: 'Risk Score (%)'
            },
            grid: {
              color: 'rgba(0, 0, 0, 0.05)'
            }
          }
        }
      }
    });
  }
};

export { RiskScorecardHooks, RiskTrendChart };