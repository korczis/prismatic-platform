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

      // Update chart label based on data type
      if (data.current_value !== undefined) {
        const unit = window.location.pathname.includes('latency') ? 'ms' : 'ops/sec';
        this.chart.data.datasets[0].label = `Value (${unit})`;

        // Update y-axis callback
        this.chart.options.scales.y.ticks.callback = function(value) {
          return value + (unit === 'ms' ? 'ms' : '');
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
  }
};

export default Hooks;