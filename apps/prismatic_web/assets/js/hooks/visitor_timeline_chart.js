// Visitor Timeline Chart Hook
// Displays visitor activity over time using Chart.js

export default {
  mounted() {
    this.initChart();
  },

  updated() {
    // Update chart when data changes
    const timelineData = this.el.dataset.timeline;
    if (timelineData && this.chart) {
      this.updateChart(JSON.parse(timelineData));
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const canvas = this.el.querySelector('#timeline-canvas');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    const timelineData = JSON.parse(this.el.dataset.timeline || '[]');

    // Prepare data for Chart.js
    const labels = timelineData.map(d => {
      const date = new Date(d.bucket_time);
      return date.toLocaleTimeString('en-US', { hour: 'numeric', hour12: true });
    });

    const visitorCounts = timelineData.map(d => d.visitor_count || 0);
    const identifiedCounts = timelineData.map(d => d.identified_count || 0);
    const avgEngagement = timelineData.map(d => (d.avg_engagement || 0) * 100);

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: labels,
        datasets: [
          {
            label: 'Total Visitors',
            data: visitorCounts,
            borderColor: 'rgb(59, 130, 246)', // blue-500
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y'
          },
          {
            label: 'Identified Companies',
            data: identifiedCounts,
            borderColor: 'rgb(16, 185, 129)', // green-500
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            tension: 0.4,
            fill: true,
            yAxisID: 'y'
          },
          {
            label: 'Avg Engagement %',
            data: avgEngagement,
            borderColor: 'rgb(168, 85, 247)', // purple-500
            backgroundColor: 'rgba(168, 85, 247, 0.1)',
            tension: 0.4,
            fill: false,
            yAxisID: 'y2',
            borderDash: [5, 5]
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
            titleFont: { size: 14, weight: 'bold' },
            bodyFont: { size: 13 },
            callbacks: {
              label: function(context) {
                const label = context.dataset.label || '';
                const value = context.parsed.y;
                if (label.includes('%')) {
                  return `${label}: ${value.toFixed(1)}%`;
                }
                return `${label}: ${value}`;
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
              minRotation: 0
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Visitor Count'
            },
            ticks: {
              precision: 0
            }
          },
          y2: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Engagement %'
            },
            min: 0,
            max: 100,
            grid: {
              drawOnChartArea: false
            }
          }
        }
      }
    });

    // Set canvas height
    canvas.style.height = '300px';
  },

  updateChart(newData) {
    if (!this.chart) return;

    const labels = newData.map(d => {
      const date = new Date(d.bucket_time);
      return date.toLocaleTimeString('en-US', { hour: 'numeric', hour12: true });
    });

    const visitorCounts = newData.map(d => d.visitor_count || 0);
    const identifiedCounts = newData.map(d => d.identified_count || 0);
    const avgEngagement = newData.map(d => (d.avg_engagement || 0) * 100);

    this.chart.data.labels = labels;
    this.chart.data.datasets[0].data = visitorCounts;
    this.chart.data.datasets[1].data = identifiedCounts;
    this.chart.data.datasets[2].data = avgEngagement;
    this.chart.update('none'); // Update without animation for real-time feel
  }
};