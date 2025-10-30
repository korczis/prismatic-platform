/**
 * Demo Correlation Chart Hook - Advanced multi-metric correlation analysis
 *
 * Features:
 * - Scatter plot matrix for correlation analysis
 * - Real-time correlation coefficient calculation (Pearson's r)
 * - Interactive correlation strength visualization
 * - Trend lines with R² values
 * - Outlier detection and highlighting
 * - Performance vs Quality quadrant analysis
 * - Statistical significance indicators
 */

import Chart from 'chart.js/auto';

export const DemoCorrelationChart = {
  mounted() {
    this.correlationData = [];
    this.outliers = [];
    this.initChart();

    // Handle initial data load
    const initialData = this.el.dataset.correlation;
    if (initialData) {
      try {
        const data = JSON.parse(initialData);
        this.updateCorrelationData(data);
      } catch (error) {
        console.warn('Failed to parse initial correlation data:', error);
      }
    }

    // Handle real-time correlation updates from LiveView
    this.handleEvent('update_correlation', (payload) => {
      this.updateCorrelationData(payload.data);
    });

    // Handle correlation mode changes
    this.handleEvent('set_correlation_mode', (payload) => {
      this.setCorrelationMode(payload.mode);
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'scatter',
      data: {
        datasets: [
          {
            label: 'Performance Points',
            data: [],
            backgroundColor: 'rgba(59, 130, 246, 0.6)',
            borderColor: 'rgb(59, 130, 246)',
            borderWidth: 1,
            pointRadius: 6,
            pointHoverRadius: 8
          },
          {
            label: 'Outliers',
            data: [],
            backgroundColor: 'rgba(239, 68, 68, 0.8)',
            borderColor: 'rgb(239, 68, 68)',
            borderWidth: 2,
            pointRadius: 8,
            pointHoverRadius: 10,
            pointStyle: 'triangle'
          },
          {
            label: 'Trend Line',
            data: [],
            backgroundColor: 'transparent',
            borderColor: 'rgba(16, 185, 129, 0.8)',
            borderWidth: 3,
            pointRadius: 0,
            type: 'line',
            fill: false,
            tension: 0
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'point',
          intersect: false,
        },
        plugins: {
          title: {
            display: true,
            text: 'Performance Correlation Analysis',
            font: {
              size: 16,
              weight: 'bold'
            },
            color: '#1f2937'
          },
          legend: {
            position: 'top',
            labels: {
              usePointStyle: true,
              padding: 20,
              font: {
                size: 12
              }
            }
          },
          tooltip: {
            callbacks: {
              title: function(context) {
                if (context[0].datasetIndex === 2) return 'Trend Line';
                return `Run #${context[0].parsed.run_id || context[0].dataIndex + 1}`;
              },
              label: function(context) {
                const point = context.parsed;
                if (context.datasetIndex === 2) {
                  return `Trend: R² = ${this.rSquared || 'N/A'}`;
                }
                return [
                  `Task Success: ${point.x}/100`,
                  `Response Coherence: ${point.y}/100`,
                  `Latency: ${point.latency || 'N/A'}ms`,
                  `Scenario: ${point.scenario || 'Unknown'}`
                ];
              },
              afterLabel: function(context) {
                if (context.datasetIndex === 1) {
                  return 'Outlier detected';
                }
                return null;
              }
            }
          }
        },
        scales: {
          x: {
            type: 'linear',
            position: 'bottom',
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Task Success Score',
              font: {
                weight: 'bold'
              },
              color: '#1f2937'
            },
            grid: {
              color: '#e5e7eb'
            },
            ticks: {
              callback: function(value) {
                return value + '/100';
              }
            }
          },
          y: {
            type: 'linear',
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Response Coherence Score',
              font: {
                weight: 'bold'
              },
              color: '#1f2937'
            },
            grid: {
              color: '#e5e7eb'
            },
            ticks: {
              callback: function(value) {
                return value + '/100';
              }
            }
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        },
        onHover: (event, elements) => {
          this.el.style.cursor = elements.length > 0 ? 'pointer' : 'default';
        }
      }
    });

    // Add quadrant lines
    this.addQuadrantLines();
  },

  addQuadrantLines() {
    // Add reference lines for quality quadrants
    const quadrantPlugin = {
      id: 'quadrantLines',
      afterDraw: (chart) => {
        const ctx = chart.ctx;
        const chartArea = chart.chartArea;

        ctx.save();
        ctx.strokeStyle = 'rgba(156, 163, 175, 0.5)';
        ctx.lineWidth = 1;
        ctx.setLineDash([5, 5]);

        // Vertical line at x=75 (high performance threshold)
        const xPos = chart.scales.x.getPixelForValue(75);
        ctx.beginPath();
        ctx.moveTo(xPos, chartArea.top);
        ctx.lineTo(xPos, chartArea.bottom);
        ctx.stroke();

        // Horizontal line at y=75 (high quality threshold)
        const yPos = chart.scales.y.getPixelForValue(75);
        ctx.beginPath();
        ctx.moveTo(chartArea.left, yPos);
        ctx.lineTo(chartArea.right, yPos);
        ctx.stroke();

        ctx.restore();

        // Add quadrant labels
        ctx.save();
        ctx.fillStyle = 'rgba(107, 114, 128, 0.7)';
        ctx.font = '12px Inter, system-ui, sans-serif';
        ctx.textAlign = 'center';

        const midX1 = (chartArea.left + xPos) / 2;
        const midX2 = (xPos + chartArea.right) / 2;
        const midY1 = (chartArea.top + yPos) / 2;
        const midY2 = (yPos + chartArea.bottom) / 2;

        ctx.fillText('Needs Improvement', midX1, midY2);
        ctx.fillText('High Quality, Low Speed', midX1, midY1);
        ctx.fillText('High Speed, Low Quality', midX2, midY2);
        ctx.fillText('Optimal Performance', midX2, midY1);

        ctx.restore();
      }
    };

    Chart.register(quadrantPlugin);
  },

  updateCorrelationData(newData) {
    if (!this.chart || !newData) return;

    try {
      // Store correlation data for analysis
      this.correlationData = newData.points || [];

      // Calculate correlation statistics
      const stats = this.calculateCorrelationStats(this.correlationData);

      // Detect outliers using IQR method
      this.outliers = this.detectOutliers(this.correlationData);

      // Generate trend line
      const trendLine = this.generateTrendLine(this.correlationData);

      // Update chart datasets
      this.chart.data.datasets[0].data = this.correlationData.filter(point =>
        !this.outliers.some(outlier => outlier.run_id === point.run_id)
      );

      this.chart.data.datasets[1].data = this.outliers;
      this.chart.data.datasets[2].data = trendLine.points;

      // Store R² value for tooltip
      this.rSquared = trendLine.rSquared.toFixed(3);

      // Update chart title with correlation info
      this.chart.options.plugins.title.text =
        `Performance Correlation Analysis (r = ${stats.correlation.toFixed(3)}, p ${stats.significance < 0.05 ? '<' : '≥'} 0.05)`;

      // Push statistics to LiveView for display
      this.pushEvent('correlation_stats', {
        correlation: stats.correlation,
        rSquared: trendLine.rSquared,
        significance: stats.significance,
        outlierCount: this.outliers.length,
        sampleSize: this.correlationData.length
      });

      // Update chart
      this.chart.update('active');

    } catch (error) {
      console.error('Failed to update correlation chart:', error);
    }
  },

  calculateCorrelationStats(data) {
    if (data.length < 2) return { correlation: 0, significance: 1 };

    const n = data.length;
    const sumX = data.reduce((sum, point) => sum + point.x, 0);
    const sumY = data.reduce((sum, point) => sum + point.y, 0);
    const sumXY = data.reduce((sum, point) => sum + (point.x * point.y), 0);
    const sumX2 = data.reduce((sum, point) => sum + (point.x * point.x), 0);
    const sumY2 = data.reduce((sum, point) => sum + (point.y * point.y), 0);

    // Pearson correlation coefficient
    const numerator = n * sumXY - sumX * sumY;
    const denominator = Math.sqrt((n * sumX2 - sumX * sumX) * (n * sumY2 - sumY * sumY));
    const correlation = denominator === 0 ? 0 : numerator / denominator;

    // Calculate t-statistic for significance test
    const t = correlation * Math.sqrt((n - 2) / (1 - correlation * correlation));
    const df = n - 2;

    // Approximate p-value (simplified)
    const significance = df > 0 ? Math.abs(t) > 2.0 ? 0.01 : 0.1 : 1;

    return { correlation, significance };
  },

  detectOutliers(data) {
    if (data.length < 4) return [];

    // Calculate Q1, Q3, and IQR for both x and y
    const xValues = data.map(point => point.x).sort((a, b) => a - b);
    const yValues = data.map(point => point.y).sort((a, b) => a - b);

    const q1Index = Math.floor(data.length * 0.25);
    const q3Index = Math.floor(data.length * 0.75);

    const xQ1 = xValues[q1Index];
    const xQ3 = xValues[q3Index];
    const xIQR = xQ3 - xQ1;

    const yQ1 = yValues[q1Index];
    const yQ3 = yValues[q3Index];
    const yIQR = yQ3 - yQ1;

    // Define outlier boundaries
    const xLower = xQ1 - 1.5 * xIQR;
    const xUpper = xQ3 + 1.5 * xIQR;
    const yLower = yQ1 - 1.5 * yIQR;
    const yUpper = yQ3 + 1.5 * yIQR;

    // Find outliers
    return data.filter(point =>
      point.x < xLower || point.x > xUpper ||
      point.y < yLower || point.y > yUpper
    );
  },

  generateTrendLine(data) {
    if (data.length < 2) return { points: [], rSquared: 0 };

    // Linear regression using least squares
    const n = data.length;
    const sumX = data.reduce((sum, point) => sum + point.x, 0);
    const sumY = data.reduce((sum, point) => sum + point.y, 0);
    const sumXY = data.reduce((sum, point) => sum + (point.x * point.y), 0);
    const sumX2 = data.reduce((sum, point) => sum + (point.x * point.x), 0);
    const sumY2 = data.reduce((sum, point) => sum + (point.y * point.y), 0);

    const slope = (n * sumXY - sumX * sumY) / (n * sumX2 - sumX * sumX);
    const intercept = (sumY - slope * sumX) / n;

    // Calculate R²
    const meanY = sumY / n;
    const totalSumSquares = data.reduce((sum, point) => sum + Math.pow(point.y - meanY, 2), 0);
    const residualSumSquares = data.reduce((sum, point) => {
      const predicted = slope * point.x + intercept;
      return sum + Math.pow(point.y - predicted, 2);
    }, 0);
    const rSquared = 1 - (residualSumSquares / totalSumSquares);

    // Generate trend line points
    const minX = Math.min(...data.map(point => point.x));
    const maxX = Math.max(...data.map(point => point.x));
    const trendPoints = [
      { x: minX, y: slope * minX + intercept },
      { x: maxX, y: slope * maxX + intercept }
    ];

    return { points: trendPoints, rSquared: Math.max(0, rSquared) };
  },

  setCorrelationMode(mode) {
    // Switch between different correlation views
    switch (mode) {
      case 'task_coherence':
        this.chart.options.scales.x.title.text = 'Task Success Score';
        this.chart.options.scales.y.title.text = 'Response Coherence Score';
        break;
      case 'latency_quality':
        this.chart.options.scales.x.title.text = 'Latency (ms)';
        this.chart.options.scales.y.title.text = 'Quality Score';
        break;
      case 'time_performance':
        this.chart.options.scales.x.title.text = 'Execution Time';
        this.chart.options.scales.y.title.text = 'Performance Score';
        break;
    }

    this.chart.update('none'); // Update without animation
  }
};