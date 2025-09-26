// LiveView hooks for real-time charts and components

const Hooks = {
  // Operations per second chart using Chart.js
  OperationsChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_operations", (data) => {
        this.updateChart(data.operations);
      });
    },

    initChart() {
      // Create Chart.js line chart for real-time operations data
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with some sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 2000),
          y: Math.floor(Math.random() * 1000) + 1500
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Operations/sec',
            data: this.dataPoints,
            borderColor: 'rgb(99, 102, 241)',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 0,
            pointHoverRadius: 4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: false
              }
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              }
            }
          },
          plugins: {
            legend: {
              display: false
            }
          },
          animation: {
            duration: 750
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(operations) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: operations || Math.floor(Math.random() * 1000) + 1500
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;
      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 2000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Average latency chart using Chart.js
  LatencyChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_latency", (data) => {
        this.updateChart(data.latency);
      });
    },

    initChart() {
      // Create Chart.js area chart for latency data
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with some sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 3000),
          y: Math.floor(Math.random() * 30) + 15
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Latency (ms)',
            data: this.dataPoints,
            borderColor: 'rgb(16, 185, 129)',
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 0,
            pointHoverRadius: 4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: false
              }
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              ticks: {
                callback: function(value) {
                  return value + 'ms';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: false
            }
          },
          animation: {
            duration: 750
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(latency) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: latency || Math.floor(Math.random() * 30) + 15
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;
      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 3000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Migration progress bar
  MigrationProgress: {
    mounted() {
      this.initProgressBar();

      // Listen for progress updates
      this.handleEvent("progress_update", (data) => {
        this.updateProgress(data.progress);
      });
    },

    initProgressBar() {
      const container = this.el;
      const initialProgress = container.dataset.progress || 0;

      container.innerHTML = `
        <div class="w-full bg-gray-200 rounded-full h-2">
          <div class="bg-blue-600 h-2 rounded-full transition-all duration-300"
               style="width: ${initialProgress}%"
               id="progress-bar"></div>
        </div>
        <div class="text-sm text-gray-600 mt-1" id="progress-text">${initialProgress}%</div>
      `;
    },

    updateProgress(progress) {
      const progressBar = this.el.querySelector('#progress-bar');
      const progressText = this.el.querySelector('#progress-text');

      if (progressBar && progressText) {
        progressBar.style.width = `${progress}%`;
        progressText.textContent = `${progress}%`;

        // Change color based on progress
        if (progress >= 100) {
          progressBar.className = progressBar.className.replace('bg-blue-600', 'bg-green-600');
        } else if (progress >= 75) {
          progressBar.className = progressBar.className.replace('bg-blue-600', 'bg-yellow-600');
        }
      }
    }
  },

  // Auto-refresh component for real-time updates
  AutoRefresh: {
    mounted() {
      const interval = this.el.dataset.interval || 5000;

      this.timer = setInterval(() => {
        this.pushEvent("refresh", {});
      }, parseInt(interval));
    },

    destroyed() {
      if (this.timer) {
        clearInterval(this.timer);
      }
    }
  },

  // Clipboard copy functionality
  CopyToClipboard: {
    mounted() {
      this.el.addEventListener("click", () => {
        const text = this.el.dataset.clipboard || this.el.textContent;

        navigator.clipboard.writeText(text).then(() => {
          // Show success feedback
          const originalText = this.el.textContent;
          this.el.textContent = "Copied!";

          setTimeout(() => {
            this.el.textContent = originalText;
          }, 1000);
        }).catch(() => {
          // Fallback for older browsers
          const textArea = document.createElement("textarea");
          textArea.value = text;
          document.body.appendChild(textArea);
          textArea.select();
          document.execCommand("copy");
          document.body.removeChild(textArea);
        });
      });
    }
  },

  // Flash message auto-dismiss
  FlashMessage: {
    mounted() {
      const autoDismiss = this.el.dataset.autoDismiss;
      if (autoDismiss !== "false") {
        setTimeout(() => {
          this.el.style.transition = "opacity 0.3s ease-out";
          this.el.style.opacity = "0";

          setTimeout(() => {
            this.el.remove();
          }, 300);
        }, 5000);
      }
    }
  },

  // System Health chart for CPU, Memory, Storage monitoring
  SystemChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time updates from SystemHealthLive
      this.handleEvent("update_system_chart", (data) => {
        this.updateChart(data.current_usage || data.current_value);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 3000),
          y: Math.floor(Math.random() * 40) + 20  // 20-60% usage
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Usage %',
            data: this.dataPoints,
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.4,
            pointRadius: 2,
            pointHoverRadius: 6,
            pointBackgroundColor: 'rgb(59, 130, 246)',
            pointBorderColor: '#fff',
            pointBorderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: true,
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              max: 100,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Usage (%)'
              },
              ticks: {
                callback: function(value) {
                  return value + '%';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.dataset.label + ': ' + context.parsed.y + '%';
                }
              }
            }
          },
          animation: {
            duration: 1000,
            easing: 'easeInOutQuart'
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(usage) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: usage || Math.floor(Math.random() * 40) + 20
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;

      // Update chart color based on usage level
      if (usage >= 80) {
        this.chart.data.datasets[0].borderColor = 'rgb(239, 68, 68)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(239, 68, 68, 0.1)';
      } else if (usage >= 60) {
        this.chart.data.datasets[0].borderColor = 'rgb(245, 158, 11)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(245, 158, 11, 0.1)';
      } else {
        this.chart.data.datasets[0].borderColor = 'rgb(34, 197, 94)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(34, 197, 94, 0.1)';
      }

      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 3000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // System Health Overview with multi-metric display
  SystemHealthOverview: {
    mounted() {
      this.charts = {};
      this.initCharts();

      // Listen for real-time updates
      this.handleEvent("update_system_health", (data) => {
        this.updateCharts(data);
      });
    },

    initCharts() {
      const container = this.el;
      container.innerHTML = `
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div class="chart-container">
            <canvas id="cpu-chart" width="200" height="100"></canvas>
            <div class="chart-title">CPU Usage</div>
          </div>
          <div class="chart-container">
            <canvas id="memory-chart" width="200" height="100"></canvas>
            <div class="chart-title">Memory Usage</div>
          </div>
          <div class="chart-container">
            <canvas id="disk-chart" width="200" height="100"></canvas>
            <div class="chart-title">Storage Usage</div>
          </div>
        </div>
      `;

      // Initialize CPU chart
      this.charts.cpu = new Chart(document.getElementById('cpu-chart'), {
        type: 'doughnut',
        data: {
          datasets: [{
            data: [45, 55],
            backgroundColor: ['#ef4444', '#f3f4f6'],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: '70%',
          plugins: {
            legend: { display: false }
          }
        }
      });

      // Initialize Memory chart
      this.charts.memory = new Chart(document.getElementById('memory-chart'), {
        type: 'doughnut',
        data: {
          datasets: [{
            data: [62, 38],
            backgroundColor: ['#f59e0b', '#f3f4f6'],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: '70%',
          plugins: {
            legend: { display: false }
          }
        }
      });

      // Initialize Disk chart
      this.charts.disk = new Chart(document.getElementById('disk-chart'), {
        type: 'doughnut',
        data: {
          datasets: [{
            data: [35, 65],
            backgroundColor: ['#10b981', '#f3f4f6'],
            borderWidth: 0
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          cutout: '70%',
          plugins: {
            legend: { display: false }
          }
        }
      });
    },

    updateCharts(data) {
      if (data.cpu_usage && this.charts.cpu) {
        const cpu = data.cpu_usage;
        this.charts.cpu.data.datasets[0].data = [cpu, 100 - cpu];
        this.charts.cpu.data.datasets[0].backgroundColor = [
          cpu > 80 ? '#ef4444' : cpu > 60 ? '#f59e0b' : '#10b981',
          '#f3f4f6'
        ];
        this.charts.cpu.update('none');
      }

      if (data.memory_usage && this.charts.memory) {
        const memory = data.memory_usage;
        this.charts.memory.data.datasets[0].data = [memory, 100 - memory];
        this.charts.memory.data.datasets[0].backgroundColor = [
          memory > 80 ? '#ef4444' : memory > 60 ? '#f59e0b' : '#10b981',
          '#f3f4f6'
        ];
        this.charts.memory.update('none');
      }

      if (data.disk_usage && this.charts.disk) {
        const disk = data.disk_usage;
        this.charts.disk.data.datasets[0].data = [disk, 100 - disk];
        this.charts.disk.data.datasets[0].backgroundColor = [
          disk > 80 ? '#ef4444' : disk > 60 ? '#f59e0b' : '#10b981',
          '#f3f4f6'
        ];
        this.charts.disk.update('none');
      }
    },

    destroyed() {
      Object.values(this.charts).forEach(chart => {
        if (chart) chart.destroy();
      });
    }
  },

  // Top Performers bar chart
  TopPerformersChart: {
    mounted() {
      this.chart = null;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_top_performers", (data) => {
        this.updateChart(data.adapters);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: ['ETS Cache', 'PostgreSQL', 'Meilisearch', 'Redis'],
          datasets: [{
            label: 'Operations/sec',
            data: [1250, 890, 234, 156],
            backgroundColor: [
              'rgba(59, 130, 246, 0.8)',
              'rgba(139, 69, 19, 0.8)',
              'rgba(245, 158, 11, 0.8)',
              'rgba(239, 68, 68, 0.8)'
            ],
            borderColor: [
              'rgb(59, 130, 246)',
              'rgb(139, 69, 19)',
              'rgb(245, 158, 11)',
              'rgb(239, 68, 68)'
            ],
            borderWidth: 2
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
              callbacks: {
                label: function(context) {
                  return context.dataset.label + ': ' + context.parsed.y + ' ops/sec';
                }
              }
            }
          },
          scales: {
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Operations per Second'
              }
            },
            x: {
              grid: {
                display: false
              }
            }
          },
          animation: {
            duration: 1000,
            easing: 'easeInOutQuart'
          }
        }
      });
    },

    updateChart(adapters) {
      if (!this.chart || !adapters) return;

      const labels = adapters.map(a => a.name);
      const data = adapters.map(a => a.operations);
      const colors = adapters.map((_, index) => {
        const colorMap = [
          'rgba(59, 130, 246, 0.8)',
          'rgba(139, 69, 19, 0.8)',
          'rgba(245, 158, 11, 0.8)',
          'rgba(239, 68, 68, 0.8)',
          'rgba(16, 185, 129, 0.8)'
        ];
        return colorMap[index % colorMap.length];
      });

      this.chart.data.labels = labels;
      this.chart.data.datasets[0].data = data;
      this.chart.data.datasets[0].backgroundColor = colors;
      this.chart.update('none');
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Active Adapters Status Chart
  ActiveAdaptersChart: {
    mounted() {
      this.chart = null;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_active_adapters", (data) => {
        this.updateChart(data.adapters);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'pie',
        data: {
          labels: ['Healthy', 'Warning', 'Error'],
          datasets: [{
            data: [4, 1, 0],
            backgroundColor: [
              '#10b981',
              '#f59e0b',
              '#ef4444'
            ],
            borderWidth: 2,
            borderColor: '#ffffff'
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'bottom',
              labels: {
                padding: 20,
                usePointStyle: true
              }
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  const label = context.label || '';
                  const value = context.parsed;
                  const total = context.dataset.data.reduce((a, b) => a + b, 0);
                  const percentage = ((value / total) * 100).toFixed(1);
                  return `${label}: ${value} (${percentage}%)`;
                }
              }
            }
          },
          animation: {
            duration: 1500,
            easing: 'easeInOutCubic'
          }
        }
      });
    },

    updateChart(adapters) {
      if (!this.chart || !adapters) return;

      const healthy = adapters.filter(a => a.status === 'healthy').length;
      const warning = adapters.filter(a => a.status === 'warning').length;
      const error = adapters.filter(a => a.status === 'error').length;

      this.chart.data.datasets[0].data = [healthy, warning, error];
      this.chart.update('none');
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Throughput Analytics time-series chart
  ThroughputChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 30;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_throughput", (data) => {
        this.updateChart(data.throughput);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 5000),
          y: Math.floor(Math.random() * 2000) + 1000
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Total Throughput',
            data: this.dataPoints,
            borderColor: 'rgb(99, 102, 241)',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            borderWidth: 3,
            fill: true,
            tension: 0.4,
            pointRadius: 0,
            pointHoverRadius: 6
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: true,
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Operations/sec'
              },
              ticks: {
                callback: function(value) {
                  return value + ' ops/s';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.dataset.label + ': ' + context.parsed.y + ' ops/sec';
                }
              }
            }
          },
          animation: {
            duration: 750
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(throughput) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: throughput || Math.floor(Math.random() * 2000) + 1000
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;
      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 5000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Error Rate monitoring chart
  ErrorRateChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 25;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent("update_error_rate", (data) => {
        this.updateChart(data.error_rate);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 4000),
          y: Math.random() * 2 + 0.1 // 0.1% to 2.1% error rate
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Error Rate %',
            data: this.dataPoints,
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            borderWidth: 2,
            fill: true,
            tension: 0.3,
            pointRadius: 3,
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
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: true,
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              max: 5,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Error Rate (%)'
              },
              ticks: {
                callback: function(value) {
                  return value.toFixed(1) + '%';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.dataset.label + ': ' + context.parsed.y.toFixed(2) + '%';
                }
              }
            }
          },
          animation: {
            duration: 1000
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(errorRate) {
      if (!this.chart) return;

      const newDataPoint = {
        x: new Date(),
        y: errorRate !== undefined ? errorRate : Math.random() * 2 + 0.1
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;

      // Update chart color based on error rate level
      if (newDataPoint.y > 3) {
        this.chart.data.datasets[0].borderColor = 'rgb(239, 68, 68)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(239, 68, 68, 0.2)';
      } else if (newDataPoint.y > 1) {
        this.chart.data.datasets[0].borderColor = 'rgb(245, 158, 11)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(245, 158, 11, 0.2)';
      } else {
        this.chart.data.datasets[0].borderColor = 'rgb(34, 197, 94)';
        this.chart.data.datasets[0].backgroundColor = 'rgba(34, 197, 94, 0.1)';
      }

      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart();
      }, 4000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Advanced Performance Analytics Chart with histogram and percentile support
  PerformanceHistogram: {
    mounted() {
      this.chart = null;
      this.initChart();

      // Listen for histogram updates
      this.handleEvent("update_histogram", (data) => {
        this.updateHistogram(data);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize histogram chart
      this.chart = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: ['0-1ms', '1-5ms', '5-10ms', '10-25ms', '25-50ms', '50-100ms', '100-250ms', '250-500ms', '500ms+'],
          datasets: [{
            label: 'Request Count',
            data: [800, 150, 30, 15, 5, 2, 1, 0, 0],
            backgroundColor: 'rgba(99, 102, 241, 0.8)',
            borderColor: 'rgb(99, 102, 241)',
            borderWidth: 1
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  const total = context.dataset.data.reduce((a, b) => a + b, 0);
                  const percentage = ((context.parsed.y / total) * 100).toFixed(1);
                  return `${context.dataset.label}: ${context.parsed.y} (${percentage}%)`;
                }
              }
            }
          },
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Number of Requests'
              }
            },
            x: {
              title: {
                display: true,
                text: 'Latency Buckets'
              }
            }
          },
          animation: {
            duration: 1000
          }
        }
      });
    },

    updateHistogram(data) {
      if (!this.chart || !data.buckets || !data.counts) return;

      this.chart.data.datasets[0].data = data.counts;

      // Update colors based on distribution
      const colors = data.counts.map((count, index) => {
        const intensity = Math.min(count / Math.max(...data.counts), 1);
        return `rgba(99, 102, 241, ${0.3 + intensity * 0.7})`;
      });

      this.chart.data.datasets[0].backgroundColor = colors;
      this.chart.update('none');
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Resource Utilization Multi-metric Chart
  ResourceUtilization: {
    mounted() {
      this.chart = null;
      this.cpuData = [];
      this.memoryData = [];
      this.diskData = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for resource updates
      this.handleEvent("update_resources", (data) => {
        this.updateChart(data);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        const timestamp = new Date(now.getTime() - i * 3000);
        this.cpuData.push({ x: timestamp, y: Math.random() * 60 + 20 });
        this.memoryData.push({ x: timestamp, y: Math.random() * 40 + 30 });
        this.diskData.push({ x: timestamp, y: Math.random() * 30 + 15 });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'CPU Usage',
              data: this.cpuData,
              borderColor: 'rgb(239, 68, 68)',
              backgroundColor: 'rgba(239, 68, 68, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4
            },
            {
              label: 'Memory Usage',
              data: this.memoryData,
              borderColor: 'rgb(245, 158, 11)',
              backgroundColor: 'rgba(245, 158, 11, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4
            },
            {
              label: 'Storage Usage',
              data: this.diskData,
              borderColor: 'rgb(34, 197, 94)',
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              borderWidth: 2,
              fill: false,
              tension: 0.4
            }
          ]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              max: 100,
              title: {
                display: true,
                text: 'Usage (%)'
              },
              ticks: {
                callback: function(value) {
                  return value + '%';
                }
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return context.dataset.label + ': ' + context.parsed.y.toFixed(1) + '%';
                }
              }
            }
          },
          animation: {
            duration: 750
          }
        }
      });

      // Start simulation
      this.startSimulation();
    },

    updateChart(data) {
      if (!this.chart) return;

      const timestamp = new Date();

      // Add new data points
      if (data.cpu !== undefined) {
        this.cpuData.push({ x: timestamp, y: data.cpu });
        if (this.cpuData.length > this.maxDataPoints) this.cpuData.shift();
        this.chart.data.datasets[0].data = this.cpuData;
      }

      if (data.memory !== undefined) {
        this.memoryData.push({ x: timestamp, y: data.memory });
        if (this.memoryData.length > this.maxDataPoints) this.memoryData.shift();
        this.chart.data.datasets[1].data = this.memoryData;
      }

      if (data.storage !== undefined) {
        this.diskData.push({ x: timestamp, y: data.storage });
        if (this.diskData.length > this.maxDataPoints) this.diskData.shift();
        this.chart.data.datasets[2].data = this.diskData;
      }

      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart({
          cpu: Math.random() * 60 + 20,
          memory: Math.random() * 40 + 30,
          storage: Math.random() * 30 + 15
        });
      }, 3000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Operations per Second with Adapter Breakdown
  OperationsBreakdown: {
    mounted() {
      this.chart = null;
      this.dataHistory = {};
      this.maxDataPoints = 25;
      this.initChart();

      // Listen for operations breakdown updates
      this.handleEvent("update_operations_breakdown", (data) => {
        this.updateChart(data);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize datasets for different adapters
      const adapters = ['ETS Cache', 'PostgreSQL', 'Meilisearch', 'Redis'];
      const colors = [
        'rgb(59, 130, 246)',
        'rgb(139, 69, 19)',
        'rgb(245, 158, 11)',
        'rgb(239, 68, 68)'
      ];

      const datasets = adapters.map((adapter, index) => {
        this.dataHistory[adapter] = [];
        return {
          label: adapter,
          data: [],
          borderColor: colors[index],
          backgroundColor: colors[index].replace('rgb', 'rgba').replace(')', ', 0.1)'),
          borderWidth: 2,
          fill: false,
          tension: 0.3
        };
      });

      this.chart = new Chart(ctx, {
        type: 'line',
        data: { datasets },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              stacked: false,
              title: {
                display: true,
                text: 'Operations per Second'
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              mode: 'index',
              intersect: false
            }
          },
          animation: {
            duration: 500
          }
        }
      });

      // Start simulation
      this.startSimulation();
    },

    updateChart(data) {
      if (!this.chart) return;

      const timestamp = new Date();

      // Update each adapter's data
      this.chart.data.datasets.forEach((dataset, index) => {
        const adapterName = dataset.label;
        const operations = data.adapters?.[index]?.operations || Math.random() * 500 + 100;

        // Add new data point
        this.dataHistory[adapterName].push({ x: timestamp, y: operations });

        // Limit data points
        if (this.dataHistory[adapterName].length > this.maxDataPoints) {
          this.dataHistory[adapterName].shift();
        }

        dataset.data = this.dataHistory[adapterName];
      });

      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        const mockData = {
          adapters: [
            { operations: Math.random() * 300 + 200 }, // ETS Cache
            { operations: Math.random() * 200 + 150 }, // PostgreSQL
            { operations: Math.random() * 150 + 100 }, // Meilisearch
            { operations: Math.random() * 100 + 50 }   // Redis
          ]
        };
        this.updateChart(mockData);
      }, 4000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Analytics chart for operations and latency analytics
  AnalyticsChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 30;
      this.initChart();

      // Listen for real-time updates from AnalyticsLive
      this.handleEvent("update_analytics_chart", (data) => {
        this.updateChart(data);
      });
    },

    initChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Initialize with sample data
      const now = new Date();
      for (let i = this.maxDataPoints - 1; i >= 0; i--) {
        this.dataPoints.push({
          x: new Date(now.getTime() - i * 2000),
          y: Math.floor(Math.random() * 500) + 200
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [{
            label: 'Value',
            data: this.dataPoints,
            borderColor: 'rgb(79, 70, 229)',
            backgroundColor: 'rgba(79, 70, 229, 0.1)',
            borderWidth: 3,
            fill: true,
            tension: 0.3,
            pointRadius: 3,
            pointHoverRadius: 8,
            pointBackgroundColor: 'rgb(79, 70, 229)',
            pointBorderColor: '#fff',
            pointBorderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index'
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss'
                }
              },
              grid: {
                display: true,
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Time'
              }
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)'
              },
              title: {
                display: true,
                text: 'Value'
              }
            }
          },
          plugins: {
            legend: {
              display: true,
              position: 'top'
            },
            tooltip: {
              backgroundColor: 'rgba(0, 0, 0, 0.8)',
              titleColor: '#fff',
              bodyColor: '#fff',
              borderColor: 'rgba(79, 70, 229, 0.8)',
              borderWidth: 1
            }
          },
          animation: {
            duration: 1200,
            easing: 'easeInOutCubic'
          }
        }
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(data) {
      if (!this.chart) return;

      const value = data.current_value || Math.floor(Math.random() * 500) + 200;

      const newDataPoint = {
        x: new Date(),
        y: value
      };

      this.dataPoints.push(newDataPoint);

      // Keep only the last maxDataPoints
      if (this.dataPoints.length > this.maxDataPoints) {
        this.dataPoints.shift();
      }

      this.chart.data.datasets[0].data = this.dataPoints;

      // Update chart label and formatting based on data type
      if (data.current_value !== undefined) {
        const isLatency = window.location.pathname.includes('latency');
        const unit = isLatency ? 'ms' : 'ops/sec';
        this.chart.data.datasets[0].label = `${isLatency ? 'Latency' : 'Operations'} (${unit})`;

        // Update chart colors based on performance thresholds
        if (isLatency) {
          if (value > 100) {
            this.chart.data.datasets[0].borderColor = 'rgb(239, 68, 68)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(239, 68, 68, 0.1)';
          } else if (value > 50) {
            this.chart.data.datasets[0].borderColor = 'rgb(245, 158, 11)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(245, 158, 11, 0.1)';
          } else {
            this.chart.data.datasets[0].borderColor = 'rgb(34, 197, 94)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(34, 197, 94, 0.1)';
          }
        } else {
          // Operations per second - higher is better
          if (value > 1000) {
            this.chart.data.datasets[0].borderColor = 'rgb(34, 197, 94)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(34, 197, 94, 0.1)';
          } else if (value > 500) {
            this.chart.data.datasets[0].borderColor = 'rgb(245, 158, 11)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(245, 158, 11, 0.1)';
          } else {
            this.chart.data.datasets[0].borderColor = 'rgb(239, 68, 68)';
            this.chart.data.datasets[0].backgroundColor = 'rgba(239, 68, 68, 0.1)';
          }
        }

        // Update y-axis callback
        this.chart.options.scales.y.ticks.callback = function(value) {
          return value + (isLatency ? 'ms' : '');
        };
      }

      this.chart.update('none');
    },

    startSimulation() {
      this.interval = setInterval(() => {
        this.updateChart({});
      }, 2000);
    },

    destroyed() {
      if (this.interval) {
        clearInterval(this.interval);
      }
      if (this.chart) {
        this.chart.destroy();
      }
    }
  },

  // Theme toggle hook for robust dark mode switching with Flowbite integration
  ThemeToggle: {
    mounted() {
      this.idPrefix = this.el.dataset.idPrefix || ''
      this.initializeTheme()
      this.bindThemeToggle()
    },

    initializeTheme() {
      // Set initial theme based on localStorage or system preference
      const savedTheme = localStorage.getItem('color-theme')
      const systemDarkMode = window.matchMedia('(prefers-color-scheme: dark)').matches

      if (savedTheme === 'dark' || (!savedTheme && systemDarkMode)) {
        document.documentElement.classList.add('dark')
      } else {
        document.documentElement.classList.remove('dark')
      }

      // Update all theme icons after setting the theme
      this.updateAllThemeIcons()
    },

    bindThemeToggle() {
      this.el.addEventListener('click', (e) => {
        e.preventDefault()
        this.toggleTheme()
      })
    },

    toggleTheme() {
      const isDarkMode = document.documentElement.classList.contains('dark')

      if (isDarkMode) {
        document.documentElement.classList.remove('dark')
        localStorage.setItem('color-theme', 'light')
      } else {
        document.documentElement.classList.add('dark')
        localStorage.setItem('color-theme', 'dark')
      }

      // Update all theme toggle icons across the page
      this.updateAllThemeIcons()
    },

    updateAllThemeIcons() {
      const isDarkMode = document.documentElement.classList.contains('dark')
      const prefixes = ['desktop', 'mobile']

      prefixes.forEach(prefix => {
        const darkIcon = document.getElementById(`${prefix}-theme-toggle-dark-icon`)
        const lightIcon = document.getElementById(`${prefix}-theme-toggle-light-icon`)

        if (darkIcon && lightIcon) {
          if (isDarkMode) {
            // In dark mode, show sun icon (to switch back to light)
            darkIcon.classList.add('hidden')
            lightIcon.classList.remove('hidden')
          } else {
            // In light mode, show moon icon (to switch to dark)
            darkIcon.classList.remove('hidden')
            lightIcon.classList.add('hidden')
          }
        }
      })
    },

    updated() {
      // Re-apply theme state after LiveView updates
      this.idPrefix = this.el.dataset.idPrefix || ''
      this.updateAllThemeIcons()
    }
  },

  // Hero Carousel for landing page
  HeroCarousel: {
    mounted() {
      this.currentSlide = 0
      this.totalSlides = 4 // Update based on actual slide count
      this.initParallax()
      this.bindKeyboardNavigation()

      // Listen for carousel advance events from LiveView
      this.handleEvent("carousel_advance", (data) => {
        this.currentSlide = data.index
        this.updateParallax()
      })
    },

    initParallax() {
      // Add subtle parallax effect to background elements
      window.addEventListener('scroll', this.handleScroll.bind(this))
    },

    handleScroll() {
      const scrolled = window.pageYOffset
      const parallax = this.el.querySelector('.parallax-bg')

      if (parallax) {
        const speed = scrolled * 0.5
        parallax.style.transform = `translateY(${speed}px)`
      }
    },

    bindKeyboardNavigation() {
      document.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowLeft') {
          this.pushEvent('carousel_prev', {})
        } else if (e.key === 'ArrowRight') {
          this.pushEvent('carousel_next', {})
        }
      })
    },

    updateParallax() {
      // Smooth transition effects when carousel advances
      const activeSlide = this.el.querySelector('[style*="opacity: 1"]')
      if (activeSlide) {
        activeSlide.style.animation = 'slideInFade 1s ease-in-out'
      }
    },

    destroyed() {
      window.removeEventListener('scroll', this.handleScroll.bind(this))
    }
  }
};

// Add Adapter Creation Form hooks
Hooks.AdapterCreationForm = {
  mounted() {
    this.initializeFormValidation()
    this.bindFormEvents()
  },\n\n  initializeFormValidation() {\n    // Real-time form validation\n    const form = this.el\n    const inputs = form.querySelectorAll('input, select, textarea')\n    \n    inputs.forEach(input => {\n      input.addEventListener('blur', () => {\n        this.validateField(input)\n      })\n      \n      input.addEventListener('input', () => {\n        this.clearFieldErrors(input)\n      })\n    })\n  },\n\n  bindFormEvents() {\n    // Handle form submission with loading states\n    const submitButtons = this.el.querySelectorAll('button[type=\"submit\"]')\n    \n    submitButtons.forEach(button => {\n      button.addEventListener('click', () => {\n        this.setLoadingState(button, true)\n      })\n    })\n  },\n\n  validateField(field) {\n    // Client-side validation for immediate feedback\n    const value = field.value.trim()\n    const fieldName = field.name\n    let isValid = true\n    let errorMessage = ''\n    \n    // Required field validation\n    if (field.hasAttribute('required') && !value) {\n      isValid = false\n      errorMessage = `${this.getFieldLabel(field)} is required`\n    }\n    \n    // Specific validations\n    switch (fieldName) {\n      case 'name':\n        if (value && !/^[a-zA-Z0-9_-]+$/.test(value)) {\n          isValid = false\n          errorMessage = 'Name can only contain letters, numbers, underscores, and dashes'\n        }\n        break\n        \n      case 'port':\n        if (value && (isNaN(value) || value < 1 || value > 65535)) {\n          isValid = false\n          errorMessage = 'Port must be a number between 1 and 65535'\n        }\n        break\n    }\n    \n    this.updateFieldValidation(field, isValid, errorMessage)\n    return isValid\n  },\n\n  updateFieldValidation(field, isValid, errorMessage) {\n    const container = field.closest('div')\n    const existingError = container.querySelector('.validation-error')\n    \n    // Remove existing error\n    if (existingError) {\n      existingError.remove()\n    }\n    \n    // Update field styling\n    if (isValid) {\n      field.classList.remove('border-red-300', 'dark:border-red-500')\n      field.classList.add('border-gray-300', 'dark:border-gray-600')\n    } else {\n      field.classList.remove('border-gray-300', 'dark:border-gray-600')\n      field.classList.add('border-red-300', 'dark:border-red-500')\n      \n      // Add error message\n      if (errorMessage) {\n        const errorDiv = document.createElement('p')\n        errorDiv.className = 'mt-1 text-sm text-red-600 dark:text-red-400 flex items-center validation-error'\n        errorDiv.innerHTML = `\n          <svg class=\"w-4 h-4 mr-1\" fill=\"currentColor\" viewBox=\"0 0 20 20\">\n            <path fill-rule=\"evenodd\" d=\"M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z\" clip-rule=\"evenodd\"/>\n          </svg>\n          ${errorMessage}\n        `\n        container.appendChild(errorDiv)\n      }\n    }\n  },\n\n  clearFieldErrors(field) {\n    const container = field.closest('div')\n    const existingError = container.querySelector('.validation-error')\n    \n    if (existingError) {\n      existingError.remove()\n    }\n    \n    field.classList.remove('border-red-300', 'dark:border-red-500')\n    field.classList.add('border-gray-300', 'dark:border-gray-600')\n  },\n\n  getFieldLabel(field) {\n    const label = field.closest('div').querySelector('label')\n    return label ? label.textContent.replace('*', '').trim() : 'Field'\n  },\n\n  setLoadingState(button, loading) {\n    if (loading) {\n      button.disabled = true\n      button.classList.add('opacity-50', 'cursor-not-allowed')\n    } else {\n      button.disabled = false\n      button.classList.remove('opacity-50', 'cursor-not-allowed')\n    }\n  },\n\n  updated() {\n    // Re-initialize components after LiveView updates\n  }\n};\n\nexport default Hooks;