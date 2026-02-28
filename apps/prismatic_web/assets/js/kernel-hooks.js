/**
 * Kernel-specific JavaScript hooks for real-time functionality
 * 
 * Provides Chart.js integration and real-time updates for:
 * - KernelHealthChart: Real-time health metrics visualization
 * - KernelOperationsChart: Operations timeline and status
 * - KernelDiagnosticsChart: Diagnostic results visualization
 * - KernelStatusIndicator: Live status updates and alerts
 */

import Chart from 'chart.js/auto';

// Kernel Health Chart Hook
export const KernelHealthChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Health Score',
          data: [],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4,
          fill: true
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            max: 100,
            ticks: {
              callback: function(value) {
                return value + '%';
              }
            }
          },
          x: {
            type: 'time',
            time: {
              unit: 'minute',
              displayFormats: {
                minute: 'HH:mm'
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
            mode: 'index',
            intersect: false,
            callbacks: {
              label: function(context) {
                return `Health Score: ${context.parsed.y}%`;
              }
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

    // Handle real-time updates
    this.handleEvent("update_health_chart", (data) => {
      this.updateHealthChart(data);
    });
  },

  updateHealthChart(data) {
    const now = new Date();
    
    // Add new data point
    this.chart.data.labels.push(now);
    this.chart.data.datasets[0].data.push(data.score || 0);
    
    // Keep only last 20 points
    if (this.chart.data.labels.length > 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets[0].data.shift();
    }
    
    // Update chart color based on health status
    const color = this.getHealthColor(data.status);
    this.chart.data.datasets[0].borderColor = color;
    this.chart.data.datasets[0].backgroundColor = color + '20';
    
    this.chart.update('none');
  },

  getHealthColor(status) {
    switch(status) {
      case 'healthy': return 'rgb(34, 197, 94)';
      case 'warning': return 'rgb(234, 179, 8)';
      case 'critical': return 'rgb(249, 115, 22)';
      case 'error': return 'rgb(239, 68, 68)';
      default: return 'rgb(107, 114, 128)';
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Kernel Operations Chart Hook
export const KernelOperationsChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    
    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: ['Heal', 'Diagnostics', 'Rollback', 'Fix', 'Other'],
        datasets: [{
          label: 'Operations Count',
          data: [0, 0, 0, 0, 0],
          backgroundColor: [
            'rgba(34, 197, 94, 0.8)',
            'rgba(59, 130, 246, 0.8)',
            'rgba(249, 115, 22, 0.8)',
            'rgba(168, 85, 247, 0.8)',
            'rgba(107, 114, 128, 0.8)'
          ],
          borderColor: [
            'rgb(34, 197, 94)',
            'rgb(59, 130, 246)',
            'rgb(249, 115, 22)',
            'rgb(168, 85, 247)',
            'rgb(107, 114, 128)'
          ],
          borderWidth: 1
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              stepSize: 1
            }
          }
        },
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            callbacks: {
              label: function(context) {
                return `${context.label}: ${context.parsed.y} operations`;
              }
            }
          }
        }
      }
    });

    // Handle real-time updates
    this.handleEvent("update_operations_chart", (data) => {
      this.updateOperationsChart(data);
    });
  },

  updateOperationsChart(operations) {
    // Count operations by type
    const counts = {
      heal: 0,
      health_check: 0,
      rollback: 0,
      fix: 0,
      other: 0
    };

    operations.forEach(op => {
      const type = op.operation_type || 'other';
      if (counts.hasOwnProperty(type)) {
        counts[type]++;
      } else {
        counts.other++;
      }
    });

    // Update chart data
    this.chart.data.datasets[0].data = [
      counts.heal,
      counts.health_check,
      counts.rollback,
      counts.fix,
      counts.other
    ];
    
    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Kernel Diagnostics Chart Hook
export const KernelDiagnosticsChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    
    this.chart = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: ['Build', 'Test', 'Dependencies', 'Performance', 'Quality', 'Security'],
        datasets: [{
          label: 'Health Scores',
          data: [100, 100, 100, 100, 100, 100],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.2)',
          pointBackgroundColor: 'rgb(59, 130, 246)',
          pointBorderColor: '#fff',
          pointHoverBackgroundColor: '#fff',
          pointHoverBorderColor: 'rgb(59, 130, 246)'
        }]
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
                return `${context.label}: ${context.parsed.r}%`;
              }
            }
          }
        }
      }
    });

    // Handle real-time updates
    this.handleEvent("update_diagnostics_chart", (data) => {
      this.updateDiagnosticsChart(data);
    });
  },

  updateDiagnosticsChart(diagnosticResult) {
    if (diagnosticResult.checks) {
      const scores = [100, 100, 100, 100, 100, 100]; // Default scores
      
      // Update scores based on diagnostic checks
      diagnosticResult.checks.forEach(check => {
        const index = this.getCategoryIndex(check.diagnostic_type);
        if (index !== -1) {
          scores[index] = check.score || 0;
        }
      });

      this.chart.data.datasets[0].data = scores;
      
      // Update colors based on overall status
      const color = this.getDiagnosticColor(diagnosticResult.status);
      this.chart.data.datasets[0].borderColor = color;
      this.chart.data.datasets[0].backgroundColor = color + '40';
      this.chart.data.datasets[0].pointBackgroundColor = color;
      
      this.chart.update('none');
    }
  },

  getCategoryIndex(category) {
    const categories = ['build', 'test', 'dependencies', 'performance', 'quality', 'security'];
    return categories.indexOf(category);
  },

  getDiagnosticColor(status) {
    switch(status) {
      case 'healthy': return 'rgb(34, 197, 94)';
      case 'warning': return 'rgb(234, 179, 8)';
      case 'critical': return 'rgb(249, 115, 22)';
      case 'error': return 'rgb(239, 68, 68)';
      default: return 'rgb(59, 130, 246)';
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Kernel Status Indicator Hook
export const KernelStatusIndicator = {
  mounted() {
    this.updateStatus('unknown', 0);
    
    // Handle real-time status updates
    this.handleEvent("update_kernel_status", (data) => {
      this.updateStatus(data.status, data.score);
    });
  },

  updateStatus(status, score) {
    const indicator = this.el.querySelector('.status-indicator');
    const scoreText = this.el.querySelector('.status-score');
    const statusText = this.el.querySelector('.status-text');
    
    if (indicator) {
      // Remove existing status classes
      indicator.classList.remove('status-healthy', 'status-warning', 'status-critical', 'status-error', 'status-unknown');
      
      // Add new status class
      indicator.classList.add(`status-${status}`);
      
      // Update pulse animation based on status
      if (status === 'critical' || status === 'error') {
        indicator.classList.add('animate-pulse');
      } else {
        indicator.classList.remove('animate-pulse');
      }
    }
    
    if (scoreText) {
      scoreText.textContent = `${Math.round(score || 0)}%`;
    }
    
    if (statusText) {
      statusText.textContent = status.charAt(0).toUpperCase() + status.slice(1);
    }
  }
};

// Kernel Real-time Updates Hook
export const KernelRealtimeUpdates = {
  mounted() {
    this.setupEventListeners();
    
    // Handle various kernel events
    this.handleEvent("kernel_health_update", (data) => {
      this.handleHealthUpdate(data);
    });
    
    this.handleEvent("kernel_operation_update", (data) => {
      this.handleOperationUpdate(data);
    });
    
    this.handleEvent("kernel_alert", (data) => {
      this.showAlert(data);
    });
  },

  setupEventListeners() {
    // Setup any additional event listeners for kernel interactions
    document.addEventListener('kernel:emergency_stop', (event) => {
      this.handleEmergencyStop(event.detail);
    });
  },

  handleHealthUpdate(data) {
    // Update health indicators throughout the interface
    const healthElements = document.querySelectorAll('[data-kernel-health]');
    healthElements.forEach(element => {
      this.updateHealthElement(element, data);
    });
  },

  handleOperationUpdate(data) {
    // Update operation status indicators
    const operationElements = document.querySelectorAll(`[data-operation-id="${data.operation_id}"]`);
    operationElements.forEach(element => {
      this.updateOperationElement(element, data);
    });
  },

  updateHealthElement(element, data) {
    const statusClass = `health-${data.status}`;
    element.className = element.className.replace(/health-\w+/g, '') + ` ${statusClass}`;
    
    const scoreElement = element.querySelector('.health-score');
    if (scoreElement) {
      scoreElement.textContent = `${Math.round(data.score || 0)}%`;
    }
  },

  updateOperationElement(element, data) {
    const statusElement = element.querySelector('.operation-status');
    if (statusElement) {
      statusElement.textContent = data.status;
      statusElement.className = statusElement.className.replace(/status-\w+/g, '') + ` status-${data.status}`;
    }
  },

  showAlert(data) {
    // Create and show alert notification
    const alertContainer = document.getElementById('kernel-alerts');
    if (alertContainer) {
      const alertElement = this.createAlertElement(data);
      alertContainer.appendChild(alertElement);
      
      // Auto-dismiss after 5 seconds for non-critical alerts
      if (data.level !== 'critical') {
        setTimeout(() => {
          if (alertElement.parentNode) {
            alertElement.remove();
          }
        }, 5000);
      }
    }
  },

  createAlertElement(data) {
    const alert = document.createElement('div');
    alert.className = `alert alert-${data.level} p-4 mb-3 rounded-lg border`;
    alert.innerHTML = `
      <div class="flex items-center justify-between">
        <div class="flex items-center space-x-3">
          <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
          </svg>
          <div>
            <h4 class="font-medium">${data.title}</h4>
            <p class="text-sm opacity-90">${data.message}</p>
          </div>
        </div>
        <button onclick="this.parentElement.parentElement.remove()" class="text-current opacity-60 hover:opacity-100">
          <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
            <path fill-rule="evenodd" d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z" clip-rule="evenodd"></path>
          </svg>
        </button>
      </div>
    `;
    
    return alert;
  },

  handleEmergencyStop(data) {
    // Handle emergency stop with immediate UI feedback
    const emergencyOverlay = document.createElement('div');
    emergencyOverlay.id = 'emergency-overlay';
    emergencyOverlay.className = 'fixed inset-0 bg-red-600 bg-opacity-90 flex items-center justify-center z-50';
    emergencyOverlay.innerHTML = `
      <div class="bg-white rounded-lg p-8 max-w-md mx-4 text-center">
        <svg class="w-16 h-16 text-red-600 mx-auto mb-4" fill="currentColor" viewBox="0 0 20 20">
          <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clip-rule="evenodd"></path>
        </svg>
        <h3 class="text-lg font-semibold text-gray-900 mb-2">Emergency Stop Activated</h3>
        <p class="text-sm text-gray-600 mb-4">All kernel operations have been halted</p>
        <button onclick="document.getElementById('emergency-overlay').remove()" class="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700">
          Acknowledge
        </button>
      </div>
    `;
    
    document.body.appendChild(emergencyOverlay);
  },

  destroyed() {
    // Clean up event listeners
    document.removeEventListener('kernel:emergency_stop', this.handleEmergencyStop);
  }
};

// Kernel Metrics Dashboard Hook
export const KernelMetricsDashboard = {
  mounted() {
    this.setupMetricsDisplay();
    
    // Handle real-time metrics updates
    this.handleEvent("update_kernel_metrics", (data) => {
      this.updateMetrics(data);
    });
  },

  setupMetricsDisplay() {
    // Initialize any metric-specific displays
    this.updateConnectionStatus(true);
  },

  updateMetrics(data) {
    // Update CPU usage
    this.updateProgressBar('cpu-usage', data.cpu_usage || 0);
    
    // Update Memory usage
    this.updateProgressBar('memory-usage', data.memory_usage || 0);
    
    // Update Disk usage
    this.updateProgressBar('disk-usage', data.disk_usage || 0);
    
    // Update text metrics
    this.updateTextMetric('active-processes', data.active_processes || 0);
    this.updateTextMetric('uptime', data.uptime || 'Unknown');
  },

  updateProgressBar(id, value) {
    const progressBar = document.getElementById(id);
    if (progressBar) {
      const bar = progressBar.querySelector('.progress-fill');
      const text = progressBar.querySelector('.progress-text');
      
      if (bar) {
        bar.style.width = `${value}%`;
        
        // Update color based on value
        bar.className = bar.className.replace(/bg-\w+-\d+/g, '');
        if (value < 50) {
          bar.classList.add('bg-green-600');
        } else if (value < 80) {
          bar.classList.add('bg-yellow-600');
        } else {
          bar.classList.add('bg-red-600');
        }
      }
      
      if (text) {
        text.textContent = `${value}%`;
      }
    }
  },

  updateTextMetric(id, value) {
    const element = document.getElementById(id);
    if (element) {
      element.textContent = value;
    }
  },

  updateConnectionStatus(connected) {
    const indicator = document.querySelector('.connection-indicator');
    if (indicator) {
      if (connected) {
        indicator.classList.remove('bg-red-500');
        indicator.classList.add('bg-green-500');
      } else {
        indicator.classList.remove('bg-green-500');
        indicator.classList.add('bg-red-500');
      }
    }
  }
};

// Export all hooks
export default {
  KernelHealthChart,
  KernelOperationsChart,
  KernelDiagnosticsChart,
  KernelStatusIndicator,
  KernelRealtimeUpdates,
  KernelMetricsDashboard
};