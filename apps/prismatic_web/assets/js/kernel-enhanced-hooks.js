/**
 * Enhanced Kernel Dashboard Hooks
 * 
 * Provides advanced JavaScript functionality for the enhanced kernel dashboard including:
 * - Real-time health metric visualization
 * - Predictive analytics charts
 * - Interactive healing progress tracking
 * - Self-documentation generation UI
 * - Advanced alerting system
 */

// Enhanced Health Metrics Hook
const EnhancedHealthMetrics = {
  mounted() {
    this.initializeHealthVisualization();
    this.startRealTimeUpdates();
  },

  updated() {
    this.updateHealthVisualization();
  },

  destroyed() {
    if (this.updateInterval) {
      clearInterval(this.updateInterval);
    }
  },

  initializeHealthVisualization() {
    // Create enhanced health visualization
    this.healthChart = this.createHealthChart();
    this.dimensionCharts = this.createDimensionCharts();
  },

  createHealthChart() {
    const canvas = this.el.querySelector('#health-chart');
    if (!canvas) return null;

    const ctx = canvas.getContext('2d');
    return new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Excellent', 'Good', 'Warning', 'Critical'],
        datasets: [{
          data: [85, 10, 4, 1],
          backgroundColor: [
            '#10B981', // green
            '#F59E0B', // yellow
            '#F97316', // orange
            '#EF4444'  // red
          ],
          borderWidth: 0
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom'
          }
        }
      }
    });
  },

  createDimensionCharts() {
    const dimensions = this.el.querySelectorAll('.dimension-chart');
    return Array.from(dimensions).map(canvas => {
      const ctx = canvas.getContext('2d');
      const dimension = canvas.dataset.dimension;
      
      return new Chart(ctx, {
        type: 'line',
        data: {
          labels: this.generateTimeLabels(),
          datasets: [{
            label: dimension,
            data: this.generateMockData(),
            borderColor: '#6366F1',
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            tension: 0.4
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          scales: {
            y: {
              beginAtZero: true,
              max: 100
            }
          }
        }
      });
    });
  },

  updateHealthVisualization() {
    // Update charts with new data
    if (this.healthChart) {
      this.healthChart.update();
    }
    
    this.dimensionCharts.forEach(chart => {
      if (chart) chart.update();
    });
  },

  startRealTimeUpdates() {
    this.updateInterval = setInterval(() => {
      this.simulateRealTimeData();
    }, 2000);
  },

  simulateRealTimeData() {
    // Simulate real-time health metric updates
    const healthElements = this.el.querySelectorAll('.health-metric');
    healthElements.forEach(element => {
      const currentValue = parseFloat(element.textContent);
      const variation = (Math.random() - 0.5) * 2;
      const newValue = Math.max(0, Math.min(100, currentValue + variation));
      element.textContent = newValue.toFixed(1);
    });
  },

  generateTimeLabels() {
    const labels = [];
    for (let i = 11; i >= 0; i--) {
      const time = new Date(Date.now() - i * 5 * 60 * 1000);
      labels.push(time.toLocaleTimeString([], {hour: '2-digit', minute:'2-digit'}));
    }
    return labels;
  },

  generateMockData() {
    return Array.from({length: 12}, () => Math.random() * 20 + 80);
  }
};

// Predictive Analytics Hook
const PredictiveAnalytics = {
  mounted() {
    this.initializePredictiveCharts();
    this.setupRiskMonitoring();
  },

  updated() {
    this.updatePredictiveData();
  },

  initializePredictiveCharts() {
    this.createRiskTrendChart();
    this.createPredictionAccuracyChart();
  },

  createRiskTrendChart() {
    const canvas = this.el.querySelector('#risk-trend-chart');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    this.riskChart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Risk Level',
          data: this.generateRiskData(),
          borderColor: '#EF4444',
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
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
            max: 1,
            ticks: {
              callback: function(value) {
                return (value * 100).toFixed(0) + '%';
              }
            }
          }
        }
      }
    });
  },

  createPredictionAccuracyChart() {
    const canvas = this.el.querySelector('#prediction-accuracy-chart');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    this.accuracyChart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: ['Last 7 days', 'Last 30 days', 'Last 90 days'],
        datasets: [{
          label: 'Prediction Accuracy',
          data: [94.2, 91.8, 89.5],
          backgroundColor: [
            '#10B981',
            '#059669', 
            '#047857'
          ]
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
          }
        }
      }
    });
  },

  setupRiskMonitoring() {
    // Setup real-time risk monitoring
    this.riskMonitorInterval = setInterval(() => {
      this.updateRiskIndicators();
    }, 5000);
  },

  updateRiskIndicators() {
    const riskElements = this.el.querySelectorAll('.risk-indicator');
    riskElements.forEach(element => {
      const currentRisk = parseFloat(element.dataset.risk || 0);
      const variation = (Math.random() - 0.5) * 0.1;
      const newRisk = Math.max(0, Math.min(1, currentRisk + variation));
      
      element.dataset.risk = newRisk;
      element.textContent = (newRisk * 100).toFixed(1) + '%';
      
      // Update color based on risk level
      element.className = element.className.replace(/text-\w+-\d+/, 
        newRisk > 0.7 ? 'text-red-600' : 
        newRisk > 0.4 ? 'text-yellow-600' : 'text-green-600'
      );
    });
  },

  generateRiskData() {
    return Array.from({length: 12}, () => Math.random() * 0.3 + 0.1);
  },

  updatePredictiveData() {
    if (this.riskChart) {
      this.riskChart.data.datasets[0].data = this.generateRiskData();
      this.riskChart.update();
    }
  }
};

// Healing Progress Hook
const HealingProgress = {
  mounted() {
    this.initializeProgressTracking();
    this.setupProgressAnimations();
  },

  updated() {
    this.updateProgressBars();
    this.updateHealingStatus();
  },

  initializeProgressTracking() {
    this.progressBars = this.el.querySelectorAll('.healing-progress-bar');
    this.statusElements = this.el.querySelectorAll('.healing-status');
  },

  setupProgressAnimations() {
    // Add smooth animations to progress bars
    this.progressBars.forEach(bar => {
      bar.style.transition = 'width 0.5s ease-out';
    });
  },

  updateProgressBars() {
    this.progressBars.forEach(bar => {
      const progress = parseInt(bar.dataset.progress || 0);
      const targetWidth = `${progress}%`;
      
      // Animate progress bar
      requestAnimationFrame(() => {
        bar.style.width = targetWidth;
      });
      
      // Add pulse effect for active operations
      if (progress > 0 && progress < 100) {
        bar.classList.add('animate-pulse');
      } else {
        bar.classList.remove('animate-pulse');
      }
    });
  },

  updateHealingStatus() {
    this.statusElements.forEach(element => {
      const status = element.dataset.status;
      
      // Add status-specific styling
      element.classList.remove('text-blue-600', 'text-green-600', 'text-red-600');
      
      switch(status) {
        case 'running':
          element.classList.add('text-blue-600');
          break;
        case 'completed':
          element.classList.add('text-green-600');
          break;
        case 'failed':
          element.classList.add('text-red-600');
          break;
      }
    });
  }
};

// Self-Documentation Hook
const SelfDocumentation = {
  mounted() {
    this.initializeDocumentationUI();
    this.setupAutoGeneration();
  },

  initializeDocumentationUI() {
    this.setupMarkdownRenderer();
    this.setupSearchFunctionality();
  },

  setupMarkdownRenderer() {
    // Setup markdown rendering for generated documentation
    const docElements = this.el.querySelectorAll('.documentation-content');
    docElements.forEach(element => {
      // Add syntax highlighting and formatting
      this.enhanceDocumentationDisplay(element);
    });
  },

  setupSearchFunctionality() {
    const searchInput = this.el.querySelector('#doc-search');
    if (searchInput) {
      searchInput.addEventListener('input', (e) => {
        this.filterDocumentation(e.target.value);
      });
    }
  },

  setupAutoGeneration() {
    // Setup automatic documentation generation triggers
    this.observeSystemChanges();
  },

  observeSystemChanges() {
    // Monitor for system changes that should trigger documentation updates
    this.changeObserver = new MutationObserver((mutations) => {
      const significantChanges = mutations.some(mutation => 
        mutation.type === 'childList' && 
        mutation.addedNodes.length > 0
      );
      
      if (significantChanges) {
        this.scheduleDocumentationUpdate();
      }
    });
    
    this.changeObserver.observe(document.body, {
      childList: true,
      subtree: true
    });
  },

  scheduleDocumentationUpdate() {
    // Debounce documentation updates
    clearTimeout(this.updateTimeout);
    this.updateTimeout = setTimeout(() => {
      this.pushEvent('auto_generate_documentation', {});
    }, 5000);
  },

  enhanceDocumentationDisplay(element) {
    // Add interactive features to documentation
    element.style.lineHeight = '1.6';
    element.style.fontSize = '14px';
    
    // Add copy-to-clipboard functionality
    const codeBlocks = element.querySelectorAll('code');
    codeBlocks.forEach(block => {
      this.addCopyButton(block);
    });
  },

  addCopyButton(codeBlock) {
    const button = document.createElement('button');
    button.textContent = '📋';
    button.className = 'absolute top-2 right-2 text-gray-500 hover:text-gray-700';
    button.onclick = () => {
      navigator.clipboard.writeText(codeBlock.textContent);
      button.textContent = '✅';
      setTimeout(() => button.textContent = '📋', 2000);
    };
    
    codeBlock.style.position = 'relative';
    codeBlock.appendChild(button);
  },

  filterDocumentation(query) {
    const sections = this.el.querySelectorAll('.doc-section');
    sections.forEach(section => {
      const text = section.textContent.toLowerCase();
      const matches = text.includes(query.toLowerCase());
      section.style.display = matches ? 'block' : 'none';
    });
  }
};

// Learning System Hook
const LearningSystem = {
  mounted() {
    this.initializeLearningVisualization();
    this.setupPatternRecognition();
  },

  updated() {
    this.updateLearningMetrics();
  },

  initializeLearningVisualization() {
    this.createLearningChart();
    this.createPatternChart();
  },

  createLearningChart() {
    const canvas = this.el.querySelector('#learning-chart');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    this.learningChart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Learning Accuracy',
          data: this.generateLearningData(),
          borderColor: '#8B5CF6',
          backgroundColor: 'rgba(139, 92, 246, 0.1)',
          tension: 0.4,
          fill: true
        }, {
          label: 'Adaptation Rate',
          data: this.generateAdaptationData(),
          borderColor: '#06B6D4',
          backgroundColor: 'rgba(6, 182, 212, 0.1)',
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
            max: 100
          }
        }
      }
    });
  },

  createPatternChart() {
    const canvas = this.el.querySelector('#pattern-chart');
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    this.patternChart = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: ['System Patterns', 'User Patterns', 'Error Patterns', 'Performance Patterns', 'Security Patterns'],
        datasets: [{
          label: 'Recognition Score',
          data: [92, 87, 94, 89, 91],
          borderColor: '#F59E0B',
          backgroundColor: 'rgba(245, 158, 11, 0.2)',
          pointBackgroundColor: '#F59E0B'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          r: {
            beginAtZero: true,
            max: 100
          }
        }
      }
    });
  },

  setupPatternRecognition() {
    // Setup real-time pattern recognition monitoring
    this.patternInterval = setInterval(() => {
      this.updatePatternRecognition();
    }, 10000);
  },

  updatePatternRecognition() {
    if (this.patternChart) {
      // Update pattern recognition scores
      const newData = this.patternChart.data.datasets[0].data.map(value => {
        const variation = (Math.random() - 0.5) * 4;
        return Math.max(0, Math.min(100, value + variation));
      });
      
      this.patternChart.data.datasets[0].data = newData;
      this.patternChart.update();
    }
  },

  updateLearningMetrics() {
    if (this.learningChart) {
      // Add new data point
      const newAccuracy = Math.random() * 10 + 90;
      const newAdaptation = Math.random() * 15 + 80;
      
      this.learningChart.data.datasets[0].data.push(newAccuracy);
      this.learningChart.data.datasets[1].data.push(newAdaptation);
      
      // Keep only last 12 points
      if (this.learningChart.data.datasets[0].data.length > 12) {
        this.learningChart.data.datasets[0].data.shift();
        this.learningChart.data.datasets[1].data.shift();
        this.learningChart.data.labels.shift();
      }
      
      // Add new time label
      const now = new Date();
      this.learningChart.data.labels.push(
        now.toLocaleTimeString([], {hour: '2-digit', minute:'2-digit'})
      );
      
      this.learningChart.update();
    }
  },

  generateTimeLabels() {
    const labels = [];
    for (let i = 11; i >= 0; i--) {
      const time = new Date(Date.now() - i * 5 * 60 * 1000);
      labels.push(time.toLocaleTimeString([], {hour: '2-digit', minute:'2-digit'}));
    }
    return labels;
  },

  generateLearningData() {
    return Array.from({length: 12}, () => Math.random() * 10 + 85);
  },

  generateAdaptationData() {
    return Array.from({length: 12}, () => Math.random() * 15 + 75);
  }
};

// Enhanced Alerting Hook
const EnhancedAlerting = {
  mounted() {
    this.initializeAlertSystem();
    this.setupNotifications();
  },

  initializeAlertSystem() {
    this.setupAlertAnimations();
    this.setupAlertActions();
  },

  setupAlertAnimations() {
    // Add entrance animations to new alerts
    const alerts = this.el.querySelectorAll('.alert-item');
    alerts.forEach((alert, index) => {
      alert.style.animationDelay = `${index * 100}ms`;
      alert.classList.add('animate-slide-in');
    });
  },

  setupAlertActions() {
    // Setup interactive alert actions
    const actionButtons = this.el.querySelectorAll('.alert-action');
    actionButtons.forEach(button => {
      button.addEventListener('click', (e) => {
        const action = e.target.dataset.action;
        const alertId = e.target.closest('.alert-item').dataset.alertId;
        this.handleAlertAction(action, alertId);
      });
    });
  },

  setupNotifications() {
    // Request notification permission
    if ('Notification' in window && Notification.permission === 'default') {
      Notification.requestPermission();
    }
  },

  handleAlertAction(action, alertId) {
    switch(action) {
      case 'Emergency Heal':
        this.pushEvent('trigger_emergency_heal', {alert_id: alertId});
        break;
      case 'Rollback':
        this.pushEvent('trigger_rollback', {alert_id: alertId});
        break;
      case 'Investigate':
        this.pushEvent('start_investigation', {alert_id: alertId});
        break;
      default:
        this.pushEvent('alert_action', {action: action, alert_id: alertId});
    }
  },

  showNotification(title, message, type = 'info') {
    if ('Notification' in window && Notification.permission === 'granted') {
      const icon = type === 'critical' ? '🚨' : 
                   type === 'warning' ? '⚠️' : 
                   type === 'success' ? '✅' : 'ℹ️';
      
      new Notification(`${icon} ${title}`, {
        body: message,
        icon: '/favicon.ico'
      });
    }
  }
};

// Recovery System Hook
const RecoverySystem = {
  mounted() {
    this.initializeRecoveryUI();
    this.setupCheckpointManagement();
  },

  initializeRecoveryUI() {
    this.setupCheckpointTimeline();
    this.setupRollbackConfirmation();
  },

  setupCheckpointTimeline() {
    // Create visual timeline of checkpoints
    const timeline = this.el.querySelector('#checkpoint-timeline');
    if (timeline) {
      this.renderCheckpointTimeline(timeline);
    }
  },

  renderCheckpointTimeline(container) {
    // Create interactive checkpoint timeline
    const checkpoints = JSON.parse(container.dataset.checkpoints || '[]');
    
    checkpoints.forEach((checkpoint, index) => {
      const item = this.createTimelineItem(checkpoint, index);
      container.appendChild(item);
    });
  },

  createTimelineItem(checkpoint, index) {
    const item = document.createElement('div');
    item.className = 'timeline-item flex items-center space-x-4 p-4 hover:bg-gray-50 rounded-lg cursor-pointer';
    item.dataset.checkpointId = checkpoint.id;
    
    item.innerHTML = `
      <div class="flex-shrink-0 w-8 h-8 bg-blue-500 rounded-full flex items-center justify-center text-white text-sm font-bold">
        ${index + 1}
      </div>
      <div class="flex-1">
        <h4 class="text-sm font-medium text-gray-900">${checkpoint.name}</h4>
        <p class="text-xs text-gray-500">${this.formatTimestamp(checkpoint.created_at)} • ${checkpoint.size}</p>
      </div>
      <button class="px-3 py-1 bg-orange-600 text-white rounded text-sm hover:bg-orange-700" 
              onclick="this.closest('[data-checkpoint-id]').dispatchEvent(new CustomEvent('rollback'))">
        Rollback
      </button>
    `;
    
    item.addEventListener('rollback', () => {
      this.confirmRollback(checkpoint);
    });
    
    return item;
  },

  setupRollbackConfirmation() {
    // Setup confirmation dialogs for rollback operations
    this.confirmationModal = this.createConfirmationModal();
  },

  createConfirmationModal() {
    const modal = document.createElement('div');
    modal.className = 'fixed inset-0 z-50 hidden bg-black bg-opacity-50 flex items-center justify-center';
    modal.innerHTML = `
      <div class="bg-white rounded-lg p-6 max-w-md mx-4">
        <h3 class="text-lg font-medium text-gray-900 mb-4">Confirm Rollback</h3>
        <p class="text-sm text-gray-600 mb-6" id="rollback-message"></p>
        <div class="flex space-x-3">
          <button id="confirm-rollback" class="px-4 py-2 bg-red-600 text-white rounded hover:bg-red-700">
            Confirm Rollback
          </button>
          <button id="cancel-rollback" class="px-4 py-2 bg-gray-300 text-gray-700 rounded hover:bg-gray-400">
            Cancel
          </button>
        </div>
      </div>
    `;
    
    document.body.appendChild(modal);
    return modal;
  },

  confirmRollback(checkpoint) {
    const message = `Are you sure you want to rollback to "${checkpoint.name}"? This action cannot be undone.`;
    this.confirmationModal.querySelector('#rollback-message').textContent = message;
    this.confirmationModal.classList.remove('hidden');
    
    const confirmBtn = this.confirmationModal.querySelector('#confirm-rollback');
    const cancelBtn = this.confirmationModal.querySelector('#cancel-rollback');
    
    confirmBtn.onclick = () => {
      this.pushEvent('rollback_to_checkpoint', {checkpoint_id: checkpoint.id});
      this.confirmationModal.classList.add('hidden');
    };
    
    cancelBtn.onclick = () => {
      this.confirmationModal.classList.add('hidden');
    };
  },

  formatTimestamp(timestamp) {
    return new Date(timestamp).toLocaleString();
  }
};

// Export hooks for use in app.js
window.KernelEnhancedHooks = {
  EnhancedHealthMetrics,
  PredictiveAnalytics,
  HealingProgress,
  SelfDocumentation,
  EnhancedAlerting,
  RecoverySystem
};