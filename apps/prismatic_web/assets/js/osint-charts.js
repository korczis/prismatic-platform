/**
 * OSINT Chart Integration for Prismatic Platform
 * Real-time visualization components for intelligence analytics
 */

import Chart from 'chart.js/auto';

// OSINT Intelligence Activity Chart
export const OSINTActivityChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    // Initialize the chart
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [
          {
            label: 'Social Media Discoveries',
            data: [],
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.4,
            fill: true,
          },
          {
            label: 'Breach Records Found',
            data: [],
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            tension: 0.4,
            fill: true,
          },
          {
            label: 'Domain Intelligence',
            data: [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            tension: 0.4,
            fill: true,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              stepSize: 1,
            },
          },
          x: {
            type: 'linear',
            position: 'bottom',
          },
        },
        plugins: {
          legend: {
            position: 'top',
          },
          title: {
            display: true,
            text: 'Real-time Intelligence Collection',
          },
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart',
        },
      },
    });

    // Handle real-time updates from LiveView
    this.handleEvent(
      'intelligence_update',
      ({ timestamp, social_count, breach_count, domain_count }) => {
        this.addDataPoint(timestamp, social_count, breach_count, domain_count);
      }
    );

    // Handle reset command
    this.handleEvent('reset_chart', () => {
      this.resetChart();
    });
  },

  addDataPoint(timestamp, socialCount, breachCount, domainCount) {
    const chart = this.chart;
    const timeLabel = new Date(timestamp).toLocaleTimeString();

    chart.data.labels.push(timeLabel);
    chart.data.datasets[0].data.push(socialCount);
    chart.data.datasets[1].data.push(breachCount);
    chart.data.datasets[2].data.push(domainCount);

    // Keep only last 20 data points
    if (chart.data.labels.length > 20) {
      chart.data.labels.shift();
      chart.data.datasets.forEach((dataset) => dataset.data.shift());
    }

    chart.update('none'); // No animation for real-time updates
  },

  resetChart() {
    this.chart.data.labels = [];
    this.chart.data.datasets.forEach((dataset) => {
      dataset.data = [];
    });
    this.chart.update();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};

// OSINT Progress Visualization
export const OSINTProgressChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Completed', 'In Progress', 'Pending'],
        datasets: [
          {
            data: [0, 0, 100],
            backgroundColor: [
              'rgb(34, 197, 94)', // Green for completed
              'rgb(59, 130, 246)', // Blue for in progress
              'rgb(156, 163, 175)', // Gray for pending
            ],
            borderWidth: 0,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
          },
          title: {
            display: true,
            text: 'Analysis Progress',
          },
        },
        cutout: '60%',
      },
    });

    // Handle progress updates
    this.handleEvent('progress_update', ({ completed, in_progress, pending }) => {
      this.updateProgress(completed, in_progress, pending);
    });
  },

  updateProgress(completed, inProgress, pending) {
    this.chart.data.datasets[0].data = [completed, inProgress, pending];
    this.chart.update('active');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};

// OSINT Source Confidence Radar Chart
export const OSINTConfidenceChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: [
          'Social Media',
          'Breach Data',
          'Domain Intel',
          'Corporate',
          'Geolocation',
          'Reputation',
        ],
        datasets: [
          {
            label: 'Confidence Score',
            data: [0, 0, 0, 0, 0, 0],
            borderColor: 'rgb(147, 51, 234)',
            backgroundColor: 'rgba(147, 51, 234, 0.2)',
            pointBackgroundColor: 'rgb(147, 51, 234)',
            pointBorderColor: '#fff',
            pointHoverBackgroundColor: '#fff',
            pointHoverBorderColor: 'rgb(147, 51, 234)',
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          r: {
            beginAtZero: true,
            max: 100,
            ticks: {
              stepSize: 20,
            },
          },
        },
        plugins: {
          legend: {
            display: false,
          },
          title: {
            display: true,
            text: 'Intelligence Confidence Levels',
          },
        },
      },
    });

    // Handle confidence updates
    this.handleEvent('confidence_update', (confidenceData) => {
      this.updateConfidence(confidenceData);
    });
  },

  updateConfidence({ social, breach, domain, corporate, geo, reputation }) {
    this.chart.data.datasets[0].data = [
      social || 0,
      breach || 0,
      domain || 0,
      corporate || 0,
      geo || 0,
      reputation || 0,
    ];
    this.chart.update('active');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};

// OSINT Threat Level Bar Chart
export const OSINTThreatChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: ['Low Risk', 'Medium Risk', 'High Risk', 'Critical'],
        datasets: [
          {
            label: 'Findings Count',
            data: [0, 0, 0, 0],
            backgroundColor: [
              'rgba(34, 197, 94, 0.8)', // Green
              'rgba(250, 204, 21, 0.8)', // Yellow
              'rgba(249, 115, 22, 0.8)', // Orange
              'rgba(239, 68, 68, 0.8)', // Red
            ],
            borderColor: [
              'rgb(34, 197, 94)',
              'rgb(250, 204, 21)',
              'rgb(249, 115, 22)',
              'rgb(239, 68, 68)',
            ],
            borderWidth: 2,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              stepSize: 1,
            },
          },
        },
        plugins: {
          legend: {
            display: false,
          },
          title: {
            display: true,
            text: 'Threat Level Distribution',
          },
        },
      },
    });

    // Handle threat level updates
    this.handleEvent('threat_update', ({ low, medium, high, critical }) => {
      this.updateThreats(low, medium, high, critical);
    });
  },

  updateThreats(low, medium, high, critical) {
    this.chart.data.datasets[0].data = [low || 0, medium || 0, high || 0, critical || 0];
    this.chart.update('active');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};

// OSINT Timeline Visualization
export const OSINTTimelineChart = {
  mounted() {
    const canvas = this.el;
    const ctx = canvas.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'scatter',
      data: {
        datasets: [
          {
            label: 'Social Media Events',
            data: [],
            backgroundColor: 'rgb(59, 130, 246)',
            borderColor: 'rgb(59, 130, 246)',
            pointRadius: 6,
            pointHoverRadius: 8,
          },
          {
            label: 'Security Events',
            data: [],
            backgroundColor: 'rgb(239, 68, 68)',
            borderColor: 'rgb(239, 68, 68)',
            pointRadius: 6,
            pointHoverRadius: 8,
          },
          {
            label: 'Corporate Events',
            data: [],
            backgroundColor: 'rgb(34, 197, 94)',
            borderColor: 'rgb(34, 197, 94)',
            pointRadius: 6,
            pointHoverRadius: 8,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          x: {
            type: 'time',
            time: {
              unit: 'month',
            },
            title: {
              display: true,
              text: 'Timeline',
            },
          },
          y: {
            title: {
              display: true,
              text: 'Event Impact Score',
            },
            min: 0,
            max: 100,
          },
        },
        plugins: {
          legend: {
            position: 'top',
          },
          title: {
            display: true,
            text: 'Intelligence Timeline Analysis',
          },
          tooltip: {
            callbacks: {
              label: function (context) {
                return `${context.dataset.label}: ${context.parsed.y} (${new Date(context.parsed.x).toLocaleDateString()})`;
              },
            },
          },
        },
      },
    });

    // Handle timeline updates
    this.handleEvent('timeline_update', (events) => {
      this.updateTimeline(events);
    });
  },

  updateTimeline(events) {
    // Clear existing data
    this.chart.data.datasets.forEach((dataset) => {
      dataset.data = [];
    });

    // Add new events to appropriate datasets
    events.forEach((event) => {
      const dataPoint = {
        x: new Date(event.timestamp),
        y: event.impact_score,
      };

      switch (event.type) {
        case 'social':
          this.chart.data.datasets[0].data.push(dataPoint);
          break;
        case 'security':
          this.chart.data.datasets[1].data.push(dataPoint);
          break;
        case 'corporate':
          this.chart.data.datasets[2].data.push(dataPoint);
          break;
      }
    });

    this.chart.update();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },
};

// Export all OSINT chart components
export const OSINTCharts = {
  OSINTActivityChart,
  OSINTProgressChart,
  OSINTConfidenceChart,
  OSINTThreatChart,
  OSINTTimelineChart,
};
