/**
 * Academy Confidence Chart Hook - Chart.js integration for case evidence evolution
 *
 * Handles real-time visualization of learning progress during case execution:
 * - Evidence Confidence (blue line) - 0.0-1.0 scale showing confidence evolution
 * - Engagement Score (green area fill) - 0-100 scale showing user engagement
 * - Learning Velocity (amber line) - evidence submissions per minute with dual Y-axis
 *
 * Features:
 * - Responsive design optimized for Academy case detail view
 * - Real-time data updates via LiveView telemetry events
 * - Dual Y-axis for different confidence/engagement scales
 * - Academic color scheme matching Academy design system
 * - Smooth animations optimized for learning feedback
 */

import Chart from 'chart.js/auto';

export const AcademyConfidenceChart = {
  mounted() {
    this.initChart();
    this.evidenceBuffer = []; // Buffer for real-time updates

    // Handle initial data load from case history
    const initialData = this.el.dataset.confidenceHistory;
    if (initialData) {
      try {
        const data = JSON.parse(initialData);
        this.updateChart(data);
      } catch (error) {
        console.warn('Failed to parse initial confidence data:', error);
      }
    }

    // Handle real-time evidence recording events
    this.handleEvent('evidence_recorded', (payload) => {
      this.addEvidencePoint(payload);
    });

    // Handle case completion event
    this.handleEvent('case_completed', (payload) => {
      this.markCaseCompletion(payload);
    });

    // Handle confidence recalculation (batch updates)
    this.handleEvent('confidence_updated', (payload) => {
      this.updateChart(payload.data);
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
    if (this.bufferTimer) {
      clearInterval(this.bufferTimer);
    }
  },

  initChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [], // Time points or evidence submission numbers
        datasets: [
          {
            label: 'Evidence Confidence',
            data: [],
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            borderColor: 'rgb(59, 130, 246)',
            borderWidth: 3,
            type: 'line',
            fill: false,
            tension: 0.3,
            pointRadius: 4,
            pointHoverRadius: 6,
            pointBackgroundColor: 'rgb(59, 130, 246)',
            yAxisID: 'confidence'
          },
          {
            label: 'Engagement Score',
            data: [],
            backgroundColor: 'rgba(16, 185, 129, 0.2)',
            borderColor: 'rgb(16, 185, 129)',
            borderWidth: 2,
            type: 'line',
            fill: true, // Area fill for engagement
            tension: 0.2,
            pointRadius: 2,
            pointHoverRadius: 4,
            yAxisID: 'engagement'
          },
          {
            label: 'Learning Velocity (per min)',
            data: [],
            backgroundColor: 'rgba(245, 158, 11, 0.8)',
            borderColor: 'rgb(245, 158, 11)',
            borderWidth: 2,
            type: 'line',
            fill: false,
            tension: 0.1,
            pointRadius: 3,
            pointStyle: 'triangle',
            yAxisID: 'velocity'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false,
        },
        plugins: {
          title: {
            display: true,
            text: 'Learning Progress & Evidence Evolution',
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
              label: function(context) {
                const label = context.dataset.label || '';
                const value = context.parsed.y;

                if (label.includes('Confidence')) {
                  return `${label}: ${(value * 100).toFixed(1)}%`;
                } else if (label.includes('Engagement')) {
                  return `${label}: ${value}/100`;
                } else if (label.includes('Velocity')) {
                  return `${label}: ${value.toFixed(1)}/min`;
                }
                return `${label}: ${value}`;
              }
            }
          }
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Evidence Submissions',
              font: {
                weight: 'bold'
              }
            },
            grid: {
              display: false
            }
          },
          confidence: {
            type: 'linear',
            display: true,
            position: 'left',
            min: 0,
            max: 1,
            title: {
              display: true,
              text: 'Confidence (0-100%)',
              font: {
                weight: 'bold'
              },
              color: 'rgb(59, 130, 246)'
            },
            grid: {
              color: '#e5e7eb'
            },
            ticks: {
              callback: function(value) {
                return `${(value * 100).toFixed(0)}%`;
              }
            }
          },
          engagement: {
            type: 'linear',
            display: true,
            position: 'right',
            min: 0,
            max: 100,
            title: {
              display: true,
              text: 'Engagement Score',
              font: {
                weight: 'bold'
              },
              color: 'rgb(16, 185, 129)'
            },
            grid: {
              drawOnChartArea: false, // Only show confidence grid
            },
            ticks: {
              callback: function(value) {
                return `${value}/100`;
              }
            }
          },
          velocity: {
            type: 'linear',
            display: false, // Hide axis, show only in tooltip
            position: 'right',
            min: 0
          }
        },
        animation: {
          duration: 500, // Faster for real-time feedback
          easing: 'easeOutCubic'
        }
      }
    });

    // Initialize buffer timer for smooth real-time updates
    this.bufferTimer = setInterval(() => {
      this.flushEvidenceBuffer();
    }, 1000); // Update every 1 second for smooth experience
  },

  addEvidencePoint(evidenceData) {
    // Buffer evidence points for smooth batching
    this.evidenceBuffer.push({
      timestamp: Date.now(),
      confidence: evidenceData.confidence,
      engagement: evidenceData.engagement_score || 75, // Default if not provided
      submissionNumber: evidenceData.submission_number || this.evidenceBuffer.length + 1
    });
  },

  flushEvidenceBuffer() {
    if (this.evidenceBuffer.length === 0 || !this.chart) return;

    try {
      // Process all buffered evidence points
      this.evidenceBuffer.forEach(evidence => {
        // Add label (submission number or time)
        this.chart.data.labels.push(`#${evidence.submissionNumber}`);

        // Add confidence data point (0.0-1.0)
        this.chart.data.datasets[0].data.push(evidence.confidence);

        // Add engagement data point (0-100)
        this.chart.data.datasets[1].data.push(evidence.engagement);

        // Calculate learning velocity (submissions per minute)
        const velocity = this.calculateLearningVelocity();
        this.chart.data.datasets[2].data.push(velocity);
      });

      // Keep only last 20 points for performance
      if (this.chart.data.labels.length > 20) {
        this.chart.data.labels = this.chart.data.labels.slice(-20);
        this.chart.data.datasets.forEach(dataset => {
          dataset.data = dataset.data.slice(-20);
        });
      }

      // Update chart with smooth animation
      this.chart.update('none'); // No animation for real-time updates

      // Clear buffer
      this.evidenceBuffer = [];

    } catch (error) {
      console.error('Failed to flush evidence buffer:', error);
    }
  },

  calculateLearningVelocity() {
    if (this.chart.data.labels.length < 2) return 0;

    const recentLabels = this.chart.data.labels.slice(-5); // Last 5 submissions
    const timeSpanMinutes = 1; // Assume 1 minute span for demo

    return recentLabels.length / timeSpanMinutes; // Submissions per minute
  },

  markCaseCompletion(completionData) {
    if (!this.chart) return;

    // Add completion marker annotation
    const completionLabel = `Completed (${(completionData.final_confidence * 100).toFixed(1)}%)`;

    // Update chart title to show completion
    this.chart.options.plugins.title.text = `Learning Progress - ${completionLabel}`;
    this.chart.update();
  },

  updateChart(chartData) {
    if (!this.chart || !chartData) return;

    try {
      // Update chart data in batch (for historical data loading)
      this.chart.data.labels = chartData.labels || [];

      if (chartData.datasets) {
        chartData.datasets.forEach((newDataset, index) => {
          if (this.chart.data.datasets[index]) {
            this.chart.data.datasets[index].data = newDataset.data || [];
          }
        });
      }

      // Apply any chart option updates
      if (chartData.options) {
        Object.assign(this.chart.options, chartData.options);
      }

      // Update chart with smooth animation for historical data
      this.chart.update('active');

    } catch (error) {
      console.error('Failed to update academy confidence chart:', error);
    }
  }
};