// Operations Dashboard Hooks - Real-time Chart.js integration
// Provides live metrics, system health monitoring, and operation execution tracking

const OperationsChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Operations/sec',
          data: [],
          borderColor: 'rgb(99, 102, 241)',
          backgroundColor: 'rgba(99, 102, 241, 0.1)',
          tension: 0.4,
          fill: true
        }, {
          label: 'CPU Usage %',
          data: [],
          borderColor: 'rgb(34, 197, 94)',
          backgroundColor: 'rgba(34, 197, 94, 0.1)',
          tension: 0.4,
          fill: true
        }, {
          label: 'Memory Usage %',
          data: [],
          borderColor: 'rgb(168, 85, 247)',
          backgroundColor: 'rgba(168, 85, 247, 0.1)',
          tension: 0.4,
          fill: true
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false,
        },
        scales: {
          x: {
            display: true,
            title: {
              display: true,
              text: 'Time',
              color: '#6b7280'
            },
            grid: {
              color: '#f3f4f6'
            }
          },
          y: {
            display: true,
            title: {
              display: true,
              text: 'Value',
              color: '#6b7280'
            },
            grid: {
              color: '#f3f4f6'
            },
            beginAtZero: true
          }
        },
        plugins: {
          legend: {
            position: 'top',
            labels: {
              color: '#374151',
              usePointStyle: true
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb',
            borderColor: '#6366f1',
            borderWidth: 1
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });

    // Initialize with current data
    this.updateChart();
    
    // Set up automatic updates every 2 seconds
    this.updateInterval = setInterval(() => {
      this.updateChart();
    }, 2000);
  },

  updated() {
    this.updateChart();
  },

  updateChart() {
    const now = new Date();
    const timeLabel = now.toLocaleTimeString();
    
    // Get real-time metrics from DOM elements
    const opsPerSecEl = document.getElementById('ops-per-second');
    const cpuUsageEl = document.getElementById('cpu-usage');
    const memoryUsageEl = document.getElementById('memory-usage');

    const opsPerSec = (opsPerSecEl && opsPerSecEl.textContent) || '0';
    const cpuUsage = (cpuUsageEl && cpuUsageEl.textContent && cpuUsageEl.textContent.replace('%', '')) || '0';
    const memoryUsage = (memoryUsageEl && memoryUsageEl.textContent && memoryUsageEl.textContent.replace('%', '')) || '0';
    
    // Add new data point
    this.chart.data.labels.push(timeLabel);
    this.chart.data.datasets[0].data.push(parseInt(opsPerSec));
    this.chart.data.datasets[1].data.push(parseFloat(cpuUsage));
    this.chart.data.datasets[2].data.push(parseFloat(memoryUsage));
    
    // Keep only last 20 data points
    if (this.chart.data.labels.length > 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets.forEach(dataset => dataset.data.shift());
    }
    
    this.chart.update('none'); // Update without animation for real-time
  },

  destroyed() {
    if (this.updateInterval) {
      clearInterval(this.updateInterval);
    }
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const SystemHealthChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Healthy', 'Warning', 'Critical'],
        datasets: [{
          data: [85, 10, 5],
          backgroundColor: [
            'rgb(34, 197, 94)',
            'rgb(251, 191, 36)', 
            'rgb(239, 68, 68)'
          ],
          borderWidth: 0
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              color: '#374151',
              padding: 20,
              usePointStyle: true
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb'
          }
        }
      }
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const OperationExecutionStatus = {
  mounted() {
    this.updateStatus();
  },

  updated() {
    this.updateStatus();
  },

  updateStatus() {
    // Animate status changes with smooth transitions
    const statusElements = this.el.querySelectorAll('[data-status]');
    statusElements.forEach(element => {
      element.style.transition = 'all 0.3s ease-in-out';
    });
  }
};

const BlackOpsAuditTrail = {
  mounted() {
    // Special handling for Black Ops - enhanced security indicators
    this.initializeSecurityIndicators();
  },

  initializeSecurityIndicators() {
    // Add visual indicators for classified operations
    const classifiedOps = this.el.querySelectorAll('[data-classification="secret"], [data-classification="top_secret"]');
    
    classifiedOps.forEach(element => {
      // Add subtle security border animation
      element.style.animation = 'securityPulse 3s ease-in-out infinite';
    });
    
    // Add CSS for security pulse animation if not exists
    if (!document.getElementById('security-styles')) {
      const style = document.createElement('style');
      style.id = 'security-styles';
      style.textContent = `
        @keyframes securityPulse {
          0%, 100% { box-shadow: 0 0 0 0 rgba(239, 68, 68, 0.4); }
          50% { box-shadow: 0 0 0 4px rgba(239, 68, 68, 0.1); }
        }
      `;
      document.head.appendChild(style);
    }
  }
};

// Operations Navigator Hooks - Enhanced with Comprehensive Accessibility
const CommandPalette = {
  mounted() {
    this.initializeAccessibility();
    this.initializeKeyboardShortcuts();
    this.initializeFocusManagement();
    this.initializeScreenReaderSupport();
    this.selectedIndex = 0;
    this.maxResults = 0;
    this.previousFocus = null;
    
    // Store the element that opened the palette for focus restoration
    this.previousFocus = document.activeElement;
    
    // Focus the input when mounted with delay for screen readers
    setTimeout(() => {
      this.el.focus();
      this.announceToScreenReader('Command palette opened. Type to search operations.', 'polite');
    }, 100);
  },

  initializeAccessibility() {
    // Set up ARIA attributes
    this.el.setAttribute('role', 'combobox');
    this.el.setAttribute('aria-expanded', 'true');
    this.el.setAttribute('aria-haspopup', 'listbox');
    this.el.setAttribute('aria-autocomplete', 'list');
    this.el.setAttribute('aria-label', 'Search operations');
    
    // Create live region for screen reader announcements
    if (!document.getElementById('command-palette-live-region')) {
      const liveRegion = document.createElement('div');
      liveRegion.id = 'command-palette-live-region';
      liveRegion.setAttribute('aria-live', 'polite');
      liveRegion.setAttribute('aria-atomic', 'true');
      liveRegion.className = 'sr-only';
      document.body.appendChild(liveRegion);
    }
    
    // Setup focus trap
    this.setupFocusTrap();
  },

  initializeKeyboardShortcuts() {
    // Global keyboard listener for Ctrl+K / Cmd+K
    this.globalKeyHandler = (e) => {
      // Toggle command palette with Ctrl+K or Cmd+K
      if ((e.ctrlKey || e.metaKey) && e.key === 'k') {
        e.preventDefault();
        this.pushEvent('toggle_command_palette');
        return;
      }
      
      // Handle keyboard navigation within palette
      if (this.el.closest('.fixed')) {
        this.handlePaletteNavigation(e);
      }
    };
    
    document.addEventListener('keydown', this.globalKeyHandler);

    // Handle input events with debouncing and accessibility
    this.el.addEventListener('input', this.debounce((e) => {
      const query = e.target.value;
      this.pushEvent('search_operations', { query });
      this.selectedIndex = 0;
      
      // Announce search progress
      if (query.length > 0) {
        setTimeout(() => {
          const results = document.querySelectorAll('.command-result');
          this.maxResults = results.length;
          this.announceSearchResults();
        }, 350); // After search completes
      }
    }, 300));
  },

  initializeFocusManagement() {
    // Create focus trap elements
    this.focusTrapStart = document.createElement('button');
    this.focusTrapStart.className = 'focus-trap-start sr-only';
    this.focusTrapStart.setAttribute('tabindex', '0');
    this.focusTrapStart.setAttribute('aria-hidden', 'true');
    
    this.focusTrapEnd = document.createElement('button');
    this.focusTrapEnd.className = 'focus-trap-end sr-only';
    this.focusTrapEnd.setAttribute('tabindex', '0');
    this.focusTrapEnd.setAttribute('aria-hidden', 'true');
    
    const modal = this.el.closest('.fixed');
    if (modal) {
      modal.insertBefore(this.focusTrapStart, modal.firstChild);
      modal.appendChild(this.focusTrapEnd);
    }
  },

  initializeScreenReaderSupport() {
    // Create results container with proper ARIA
    const resultsContainer = this.el.parentElement.nextElementSibling;
    if (resultsContainer) {
      resultsContainer.setAttribute('role', 'listbox');
      resultsContainer.setAttribute('aria-label', 'Search results');
    }
  },

  setupFocusTrap() {
    if (this.focusTrapStart) {
      this.focusTrapStart.addEventListener('focus', () => {
        const modal = this.el.closest('.fixed');
        const focusableElements = modal && modal.querySelectorAll(
          'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
        );
        const lastElement = focusableElements && focusableElements[focusableElements.length - 1];
        if (lastElement) {
          lastElement.focus();
        }
      });
    }

    if (this.focusTrapEnd) {
      this.focusTrapEnd.addEventListener('focus', () => {
        this.el.focus();
      });
    }
  },

  handlePaletteNavigation(e) {
    const results = document.querySelectorAll('.command-result');
    this.maxResults = results.length;

    switch (e.key) {
      case 'ArrowDown':
        e.preventDefault();
        this.selectedIndex = Math.min(this.selectedIndex + 1, this.maxResults - 1);
        this.updateSelection();
        this.announceSelection();
        break;
        
      case 'ArrowUp':
        e.preventDefault();
        this.selectedIndex = Math.max(this.selectedIndex - 1, 0);
        this.updateSelection();
        this.announceSelection();
        break;
        
      case 'Home':
        e.preventDefault();
        this.selectedIndex = 0;
        this.updateSelection();
        this.announceSelection();
        break;
        
      case 'End':
        e.preventDefault();
        this.selectedIndex = this.maxResults - 1;
        this.updateSelection();
        this.announceSelection();
        break;
        
      case 'Enter':
        e.preventDefault();
        this.executeSelected();
        break;
        
      case 'Escape':
        e.preventDefault();
        this.closePalette();
        break;
        
      case 'Tab':
        // Allow normal tab navigation within modal
        if (!e.shiftKey && e.target === this.el) {
          const results = document.querySelectorAll('.command-result');
          if (results.length > 0) {
            e.preventDefault();
            results[0].focus();
          }
        }
        break;
    }
  },

  updateSelection() {
    const results = document.querySelectorAll('.command-result');
    results.forEach((result, index) => {
      const isSelected = index === this.selectedIndex;
      result.setAttribute('aria-selected', isSelected.toString());
      result.classList.toggle('bg-indigo-50', isSelected);
      result.classList.toggle('dark:bg-indigo-900', isSelected);
      
      if (isSelected) {
        result.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
        // Update aria-activedescendant
        this.el.setAttribute('aria-activedescendant', result.id || `result-${index}`);
        if (!result.id) {
          result.id = `result-${index}`;
        }
      }
    });
  },

  executeSelected() {
    const results = document.querySelectorAll('.command-result');
    const selectedResult = results[this.selectedIndex];
    if (selectedResult) {
      const operationName = selectedResult.textContent.trim().split('\n')[0];
      this.announceToScreenReader(`Executing ${operationName}`, 'assertive');
      selectedResult.click();
    }
  },

  closePalette() {
    this.announceToScreenReader('Command palette closed', 'polite');
    this.pushEvent('close_command_palette');
    
    // Restore focus to previous element
    if (this.previousFocus && document.contains(this.previousFocus)) {
      setTimeout(() => {
        this.previousFocus.focus();
      }, 100);
    }
  },

  announceSearchResults() {
    const query = this.el.value;
    if (query.length < 2) return;
    
    let message;
    if (this.maxResults === 0) {
      message = `No results found for "${query}"`;
    } else if (this.maxResults === 1) {
      message = `1 result found for "${query}"`;
    } else {
      message = `${this.maxResults} results found for "${query}"`;
    }
    
    this.announceToScreenReader(message, 'polite');
  },

  announceSelection() {
    const results = document.querySelectorAll('.command-result');
    const selectedResult = results[this.selectedIndex];
    if (selectedResult) {
      const operationName = selectedResult.textContent.trim().split('\n')[0];
      const position = `${this.selectedIndex + 1} of ${this.maxResults}`;
      this.announceToScreenReader(`${operationName}, ${position}`, 'polite');
    }
  },

  announceToScreenReader(message, priority = 'polite') {
    const liveRegion = document.getElementById('command-palette-live-region');
    if (liveRegion) {
      liveRegion.setAttribute('aria-live', priority);
      liveRegion.textContent = message;
      
      // Clear after announcement
      setTimeout(() => {
        liveRegion.textContent = '';
      }, 1000);
    }
  },

  debounce(func, wait) {
    let timeout;
    return function executedFunction(...args) {
      const later = () => {
        clearTimeout(timeout);
        func(...args);
      };
      clearTimeout(timeout);
      timeout = setTimeout(later, wait);
    };
  },

  destroyed() {
    // Clean up event listeners and elements
    if (this.globalKeyHandler) {
      document.removeEventListener('keydown', this.globalKeyHandler);
    }
    
    // Remove focus trap elements
    if (this.focusTrapStart) {
      this.focusTrapStart.remove();
    }
    if (this.focusTrapEnd) {
      this.focusTrapEnd.remove();
    }

    // Remove live region
    const liveRegion = document.getElementById('command-palette-live-region');
    if (liveRegion) {
      liveRegion.remove();
    }
  }
};

const FavoritesManager = {
  mounted() {
    this.initializeDragDrop();
    this.initializeKeyboardShortcuts();
  },

  initializeDragDrop() {
    // Enable drag and drop reordering for favorites
    const container = this.el;
    let draggedElement = null;
    let draggedIndex = null;

    // Add drag attributes to favorites items
    container.querySelectorAll('[data-operation-id]').forEach((item, index) => {
      item.draggable = true;
      item.style.cursor = 'move';
      
      // Add visual drag handle
      const dragHandle = document.createElement('div');
      dragHandle.innerHTML = '⋮⋮';
      dragHandle.className = 'text-gray-400 hover:text-gray-600 text-xs leading-none cursor-move';
      item.insertBefore(dragHandle, item.firstChild);
    });

    // Drag event listeners
    container.addEventListener('dragstart', (e) => {
      draggedElement = e.target.closest('[data-operation-id]');
      if (draggedElement) {
        draggedIndex = parseInt(draggedElement.dataset.index);
        draggedElement.style.opacity = '0.5';
        e.dataTransfer.effectAllowed = 'move';
      }
    });

    container.addEventListener('dragend', (e) => {
      if (draggedElement) {
        draggedElement.style.opacity = '1';
        draggedElement = null;
        draggedIndex = null;
      }
    });

    container.addEventListener('dragover', (e) => {
      e.preventDefault();
      e.dataTransfer.dropEffect = 'move';
    });

    container.addEventListener('drop', (e) => {
      e.preventDefault();
      const dropTarget = e.target.closest('[data-operation-id]');
      
      if (dropTarget && draggedElement && dropTarget !== draggedElement) {
        const newIndex = parseInt(dropTarget.dataset.index);
        
        // Send reorder event to LiveView
        this.pushEvent('reorder_favorites', {
          old_index: draggedIndex,
          new_index: newIndex
        });
      }
    });
  },

  initializeKeyboardShortcuts() {
    // Keyboard shortcuts for favorites (1-9)
    document.addEventListener('keydown', (e) => {
      // Only handle if not in input field
      if (e.target.tagName !== 'INPUT' && e.target.tagName !== 'TEXTAREA') {
        const keyNum = parseInt(e.key);
        
        if (keyNum >= 1 && keyNum <= 9) {
          e.preventDefault();
          const favoriteItem = this.el.querySelector(`[data-index="${keyNum - 1}"]`);
          
          if (favoriteItem) {
            const executeButton = favoriteItem.querySelector('button[phx-click="execute_operation"]');
            if (executeButton) {
              executeButton.click();
              
              // Visual feedback
              favoriteItem.classList.add('ring-2', 'ring-indigo-500');
              setTimeout(() => {
                favoriteItem.classList.remove('ring-2', 'ring-indigo-500');
              }, 300);
            }
          }
        }
      }
    });
  }
};

const OperationsNavigatorStatus = {
  mounted() {
    this.initializeStatusUpdates();
    this.initializeRealTimeMetrics();
  },

  initializeStatusUpdates() {
    // Handle real-time operation status updates
    this.handleEvent('operation_status_update', ({ operation_id, status }) => {
      const operationCards = document.querySelectorAll(`[data-operation-id="${operation_id}"]`);
      
      operationCards.forEach(card => {
        this.updateOperationStatus(card, status);
      });
    });
  },

  initializeRealTimeMetrics() {
    // Update metrics every 5 seconds
    this.metricsInterval = setInterval(() => {
      this.updateMetrics();
    }, 5000);
  },

  updateOperationStatus(card, status) {
    // Add visual status indicators
    const statusColors = {
      'pending': 'bg-gray-100 text-gray-800',
      'in_progress': 'bg-yellow-100 text-yellow-800',
      'completed': 'bg-green-100 text-green-800',
      'failed': 'bg-red-100 text-red-800'
    };

    // Find or create status indicator
    let statusIndicator = card.querySelector('.operation-status');
    if (!statusIndicator) {
      statusIndicator = document.createElement('div');
      statusIndicator.className = 'operation-status absolute top-2 right-2 px-2 py-1 rounded-full text-xs font-medium';
      card.style.position = 'relative';
      card.appendChild(statusIndicator);
    }

    // Update status
    statusIndicator.className = `operation-status absolute top-2 right-2 px-2 py-1 rounded-full text-xs font-medium ${statusColors[status] || statusColors.pending}`;
    statusIndicator.textContent = status.charAt(0).toUpperCase() + status.slice(1);

    // Add pulse animation for in-progress operations
    if (status === 'in_progress') {
      statusIndicator.classList.add('animate-pulse');
    } else {
      statusIndicator.classList.remove('animate-pulse');
    }
  },

  updateMetrics() {
    // Fetch and update real-time metrics
    fetch('/api/chart-data/operations-analytics')
      .then(response => response.json())
      .then(data => {
        this.updateMetricDisplays(data);
      })
  },

  updateMetricDisplays(data) {
    // Update operations per second
    const opsElement = document.getElementById('ops-per-second');
    if (opsElement && data.ops_per_second) {
      opsElement.textContent = data.ops_per_second;
    }

    // Update success rate
    const successElement = document.getElementById('success-rate');
    if (successElement && data.success_rate) {
      successElement.textContent = `${data.success_rate}%`;
    }

    // Update total operations
    const totalElement = document.getElementById('total-operations');
    if (totalElement && data.total_operations) {
      totalElement.textContent = data.total_operations;
    }
  },

  destroyed() {
    if (this.metricsInterval) {
      clearInterval(this.metricsInterval);
    }
  }
};

const OperationsGridAnimations = {
  mounted() {
    this.initializeGridAnimations();
  },

  initializeGridAnimations() {
    // Animate grid items on load
    const gridItems = this.el.querySelectorAll('.grid > div, .space-y-2 > div');
    
    gridItems.forEach((item, index) => {
      item.style.opacity = '0';
      item.style.transform = 'translateY(20px)';
      
      setTimeout(() => {
        item.style.transition = 'all 0.3s ease-out';
        item.style.opacity = '1';
        item.style.transform = 'translateY(0)';
      }, index * 50);
    });

    // Add hover animations
    gridItems.forEach(item => {
      item.addEventListener('mouseenter', () => {
        item.style.transform = 'translateY(-2px)';
      });
      
      item.addEventListener('mouseleave', () => {
        item.style.transform = 'translateY(0)';
      });
    });
  }
};

// Dashboard-specific Chart.js hooks for Operations Dashboard LiveView
const SystemHealthHeatmap = {
  mounted() {
    this.initializeHeatmap();
    this.startRealTimeUpdates();
  },

  initializeHeatmap() {
    // Interactive heatmap with hover details
    const services = this.el.querySelectorAll('[data-service]');
    
    services.forEach(service => {
      service.addEventListener('mouseenter', (e) => {
        this.showServiceTooltip(e);
      });
      
      service.addEventListener('mouseleave', () => {
        this.hideServiceTooltip();
      });
      
      service.addEventListener('click', (e) => {
        this.showServiceDetails(e);
      });
    });
  },

  showServiceTooltip(e) {
    const service = e.target.closest('[data-service]');
    const serviceName = service.dataset.service;
    const health = service.dataset.health;
    const metrics = JSON.parse(service.dataset.metrics || '{}');
    
    // Create tooltip
    this.tooltip = document.createElement('div');
    this.tooltip.className = 'fixed z-50 bg-gray-900 text-white text-sm rounded-lg p-3 pointer-events-none';
    this.tooltip.innerHTML = `
      <div class="font-semibold">${serviceName}</div>
      <div class="text-xs opacity-90">Status: <span class="capitalize">${health}</span></div>
      ${Object.entries(metrics).map(([key, value]) =>
        `<div class="text-xs opacity-75">${key}: ${value}</div>`
      ).join('')}
    `;
    
    document.body.appendChild(this.tooltip);
    
    // Position tooltip
    const rect = service.getBoundingClientRect();
    this.tooltip.style.left = `${rect.right + 10}px`;
    this.tooltip.style.top = `${rect.top}px`;
  },

  hideServiceTooltip() {
    if (this.tooltip) {
      document.body.removeChild(this.tooltip);
      this.tooltip = null;
    }
  },

  showServiceDetails(e) {
    const service = e.target.closest('[data-service]');
    const serviceName = service.dataset.service;
    const metrics = JSON.parse(service.dataset.metrics || '{}');
    
    // Flash service details
    const flash = document.createElement('div');
    flash.className = 'fixed top-4 right-4 bg-blue-600 text-white p-4 rounded-lg shadow-lg z-50 max-w-sm';
    flash.innerHTML = `
      <div class="flex items-center justify-between mb-2">
        <h4 class="font-semibold">${serviceName} Details</h4>
        <button onclick="this.parentElement.parentElement.remove()" class="text-white hover:text-gray-200">×</button>
      </div>
      <div class="text-sm space-y-1">
        ${Object.entries(metrics).map(([key, value]) =>
          `<div>${key}: <span class="font-mono">${value}</span></div>`
        ).join('')}
      </div>
    `;
    
    document.body.appendChild(flash);
    
    // Auto-remove after 5 seconds
    setTimeout(() => {
      if (document.body.contains(flash)) {
        document.body.removeChild(flash);
      }
    }, 5000);
  },

  startRealTimeUpdates() {
    // Update heatmap colors based on real-time data
    setInterval(() => {
      this.updateHeatmapColors();
    }, 5000);
  },

  updateHeatmapColors() {
    const services = this.el.querySelectorAll('[data-service]');
    
    services.forEach(service => {
      const health = service.dataset.health;
      // Add subtle animation on status change
      service.style.transition = 'all 0.3s ease-in-out';
    });
  }
};

const KPITrendChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const kpiId = this.el.dataset.kpiId;
    const trendData = JSON.parse(this.el.dataset.trendData || '[]');
    
    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: trendData.map((_, i) => `T-${trendData.length - i - 1}`),
        datasets: [{
          data: trendData,
          borderColor: this.getKPIColor(kpiId),
          backgroundColor: this.getKPIColor(kpiId, 0.1),
          borderWidth: 2,
          pointRadius: 0,
          pointHoverRadius: 4,
          tension: 0.4,
          fill: true
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: { display: false },
          tooltip: {
            mode: 'nearest',
            intersect: false,
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb'
          }
        },
        scales: {
          x: { display: false },
          y: {
            display: false,
            beginAtZero: false
          }
        },
        elements: {
          line: {
            borderCapStyle: 'round'
          }
        }
      }
    });
  },

  getKPIColor(kpiId, alpha = 1) {
    const colors = {
      'ops_per_second': `rgba(99, 102, 241, ${alpha})`,
      'success_rate': `rgba(34, 197, 94, ${alpha})`,
      'avg_latency': `rgba(168, 85, 247, ${alpha})`,
      'active_users': `rgba(59, 130, 246, ${alpha})`
    };
    return colors[kpiId] || `rgba(107, 114, 128, ${alpha})`;
  },

  updated() {
    const trendData = JSON.parse(this.el.dataset.trendData || '[]');
    
    if (this.chart && trendData.length > 0) {
      this.chart.data.datasets[0].data = trendData;
      this.chart.data.labels = trendData.map((_, i) => `T-${trendData.length - i - 1}`);
      this.chart.update('none');
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const ResourceAllocationChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const resources = JSON.parse(this.el.dataset.resources || '{}');
    
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['CPU Usage', 'Memory Usage', 'Storage Usage', 'Available'],
        datasets: [{
          data: [
            resources.cpu_percentage || 0,
            resources.memory_percentage || 0,
            resources.storage_percentage || 0,
            Math.max(0, 100 - (resources.cpu_percentage + resources.memory_percentage + resources.storage_percentage) / 3)
          ],
          backgroundColor: [
            'rgb(59, 130, 246)',   // Blue for CPU
            'rgb(34, 197, 94)',    // Green for Memory
            'rgb(251, 191, 36)',   // Yellow for Storage
            'rgb(229, 231, 235)'   // Gray for Available
          ],
          borderWidth: 0,
          cutout: '70%'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
            labels: {
              usePointStyle: true,
              padding: 20,
              color: '#374151'
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb',
            callbacks: {
              label: (context) => {
                return `${context.label}: ${context.parsed.toFixed(1)}%`;
              }
            }
          }
        }
      }
    });
  },

  updated() {
    const resources = JSON.parse(this.el.dataset.resources || '{}');
    
    if (this.chart) {
      this.chart.data.datasets[0].data = [
        resources.cpu_percentage || 0,
        resources.memory_percentage || 0,
        resources.storage_percentage || 0,
        Math.max(0, 100 - (resources.cpu_percentage + resources.memory_percentage + resources.storage_percentage) / 3)
      ];
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const CostTrendChart = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const costData = JSON.parse(this.el.dataset.costData || '{}');
    
    const labels = Object.keys(costData);
    const data = Object.values(costData);
    
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: labels,
        datasets: [{
          data: data,
          backgroundColor: [
            'rgb(34, 197, 94)',    // Green for LLM Services
            'rgb(59, 130, 246)',   // Blue for Storage
            'rgb(168, 85, 247)',   // Purple for Compute
            'rgb(251, 191, 36)',   // Yellow for Network
            'rgb(239, 68, 68)'     // Red for others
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
            position: 'right',
            labels: {
              usePointStyle: true,
              padding: 15,
              color: '#374151'
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb',
            callbacks: {
              label: (context) => {
                const total = context.dataset.data.reduce((sum, value) => sum + value, 0);
                const percentage = ((context.parsed / total) * 100).toFixed(1);
                return `${context.label}: $${context.parsed} (${percentage}%)`;
              }
            }
          }
        }
      }
    });
  },

  updated() {
    const costData = JSON.parse(this.el.dataset.costData || '{}');
    
    if (this.chart) {
      const labels = Object.keys(costData);
      const data = Object.values(costData);
      
      this.chart.data.labels = labels;
      this.chart.data.datasets[0].data = data;
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const ComplianceGauge = {
  mounted() {
    const ctx = this.el.getContext('2d');
    const score = parseFloat(this.el.dataset.score || '0');
    
    this.chart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Compliance Score', 'Remaining'],
        datasets: [{
          data: [score, 100 - score],
          backgroundColor: [
            this.getScoreColor(score),
            'rgb(229, 231, 235)'
          ],
          borderWidth: 0,
          cutout: '80%'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        rotation: -90,
        circumference: 180,
        plugins: {
          legend: { display: false },
          tooltip: {
            filter: (item) => item.dataIndex === 0,
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: '#f9fafb',
            bodyColor: '#f9fafb',
            callbacks: {
              label: () => `Compliance: ${score}%`
            }
          }
        }
      },
      plugins: [{
        id: 'center-text',
        afterDraw: (chart) => {
          const { ctx, width, height } = chart;
          ctx.save();
          
          const fontSize = Math.min(width, height) / 8;
          ctx.font = `bold ${fontSize}px Arial`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillStyle = this.getScoreColor(score);
          
          ctx.fillText(`${score}%`, width / 2, height / 2 + 10);
          ctx.restore();
        }
      }]
    });
  },

  getScoreColor(score) {
    if (score >= 90) return 'rgb(34, 197, 94)';   // Green
    if (score >= 70) return 'rgb(251, 191, 36)';  // Yellow
    return 'rgb(239, 68, 68)';                    // Red
  },

  updated() {
    const score = parseFloat(this.el.dataset.score || '0');
    
    if (this.chart) {
      this.chart.data.datasets[0].data = [score, 100 - score];
      this.chart.data.datasets[0].backgroundColor[0] = this.getScoreColor(score);
      this.chart.update();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

const OpsQueueManager = {
  mounted() {
    this.initializeDragDrop();
  },

  initializeDragDrop() {
    const container = this.el;
    let draggedElement = null;
    let draggedIndex = null;

    // Add drag handles and make items draggable
    container.querySelectorAll('[data-operation-id]').forEach((item, index) => {
      item.draggable = true;
      item.style.cursor = 'move';
      
      // Add visual drag indicator
      const dragHandle = item.querySelector('.cursor-move');
      if (dragHandle) {
        dragHandle.style.opacity = '0.5';
        item.addEventListener('mouseenter', () => {
          dragHandle.style.opacity = '1';
        });
        item.addEventListener('mouseleave', () => {
          dragHandle.style.opacity = '0.5';
        });
      }
    });

    // Drag event listeners
    container.addEventListener('dragstart', (e) => {
      draggedElement = e.target.closest('[data-operation-id]');
      if (draggedElement) {
        draggedIndex = parseInt(draggedElement.dataset.index);
        draggedElement.style.opacity = '0.5';
        draggedElement.style.transform = 'rotate(2deg)';
        e.dataTransfer.effectAllowed = 'move';
        e.dataTransfer.setData('text/html', draggedElement.outerHTML);
      }
    });

    container.addEventListener('dragend', (e) => {
      if (draggedElement) {
        draggedElement.style.opacity = '1';
        draggedElement.style.transform = 'rotate(0deg)';
        draggedElement = null;
        draggedIndex = null;
      }
      
      // Remove drop indicators
      container.querySelectorAll('.drop-indicator').forEach(indicator => {
        indicator.remove();
      });
    });

    container.addEventListener('dragover', (e) => {
      e.preventDefault();
      e.dataTransfer.dropEffect = 'move';
      
      // Show drop indicator
      const afterElement = this.getDragAfterElement(container, e.clientY);
      const dropIndicator = document.querySelector('.drop-indicator') ||
        this.createDropIndicator();
      
      if (afterElement == null) {
        container.appendChild(dropIndicator);
      } else {
        container.insertBefore(dropIndicator, afterElement);
      }
    });

    container.addEventListener('dragleave', (e) => {
      // Only remove indicator if leaving the container entirely
      if (!container.contains(e.relatedTarget)) {
        const indicator = container.querySelector('.drop-indicator');
        if (indicator) {
          indicator.remove();
        }
      }
    });

    container.addEventListener('drop', (e) => {
      e.preventDefault();
      const dropTarget = e.target.closest('[data-operation-id]');
      
      if (dropTarget && draggedElement && dropTarget !== draggedElement) {
        const newIndex = parseInt(dropTarget.dataset.index);
        
        // Visual feedback
        dropTarget.style.transform = 'scale(1.05)';
        setTimeout(() => {
          dropTarget.style.transform = 'scale(1)';
        }, 200);
        
        // Send reorder event to LiveView
        this.pushEvent('reorder_queue', {
          old_index: draggedIndex,
          new_index: newIndex
        });
      }
      
      // Clean up
      const indicator = container.querySelector('.drop-indicator');
      if (indicator) {
        indicator.remove();
      }
    });
  },

  getDragAfterElement(container, y) {
    const draggableElements = [...container.querySelectorAll('[data-operation-id]:not(.opacity-50)')];
    
    return draggableElements.reduce((closest, child) => {
      const box = child.getBoundingClientRect();
      const offset = y - box.top - box.height / 2;
      
      if (offset < 0 && offset > closest.offset) {
        return { offset: offset, element: child };
      } else {
        return closest;
      }
    }, { offset: Number.NEGATIVE_INFINITY }).element;
  },

  createDropIndicator() {
    const indicator = document.createElement('div');
    indicator.className = 'drop-indicator h-1 bg-blue-500 rounded-full mx-4 my-2 opacity-75';
    return indicator;
  }
};

// Export enhanced hooks for app.js integration
window.OperationsHooks = {
  OperationsChart,
  SystemHealthChart,
  OperationExecutionStatus,
  BlackOpsAuditTrail,
  // Navigator-specific hooks
  CommandPalette,
  FavoritesManager,
  OperationsNavigatorStatus,
  OperationsGridAnimations,
  // Dashboard-specific hooks
  SystemHealthHeatmap,
  KPITrendChart,
  ResourceAllocationChart,
  CostTrendChart,
  ComplianceGauge,
  OpsQueueManager
};

// Chart.js availability check - hooks will self-initialize when Chart.js loads
if (!window.Chart) {
  setTimeout(() => {
    if (!window.Chart) {
    }
  }, 100);
}
