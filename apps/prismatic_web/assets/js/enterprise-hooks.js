// Enterprise Dashboard Hooks for Flowbite Design System
// Professional, enterprise-grade chart and component interactions

export const EnterpriseHooks = {
  // Enterprise Dashboard Chart Hook - Optimized for 1000+ concurrent users
  EnterpriseChart: {
    mounted() {
      this.chart = null;
      this.updateQueue = [];
      this.lastUpdate = 0;
      this.updateThrottle = 100;
      this.animationId = null;

      this.initChart();
      this.setupEventHandlers();
    },

    setupEventHandlers() {
      // Optimized event handling with throttling
      this.handleEvent('update_chart', (data) => {
        this.queueUpdate(data);
      });

      this.handleEvent('batch_chart_update', (data) => {
        this.processBatchUpdate(data);
      });

      this.handleEvent('theme_changed', (data) => {
        this.updateTheme(data.theme);
      });
    },

    initChart() {
      const { canvas, ctx } = ChartUtils.setupCanvas(this.el);
      const chartType = this.el.dataset.chartType || 'line';
      const chartData = JSON.parse(
        this.el.dataset.chartData || JSON.stringify(this.getDefaultData())
      );
      const isDark = document.documentElement && document.documentElement.classList.contains('dark');

      // Start optimized update loop
      this.startUpdateLoop();

      // Enterprise-grade chart configuration optimized for performance
      this.chart = new Chart(ctx, {
        type: chartType,
        data: chartData,
        options: {
          responsive: false, // Manual responsiveness for better performance
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index',
          },
          plugins: {
            legend: {
              display: true,
              position: 'top',
              labels: {
                color: isDark ? '#D1D5DB' : '#374151',
                font: {
                  family: 'Inter, system-ui, sans-serif',
                  size: 12,
                  weight: '500',
                },
                padding: 20,
                usePointStyle: true,
                pointStyle: 'circle',
              },
            },
            tooltip: {
              backgroundColor: isDark ? '#1F2937' : '#FFFFFF',
              titleColor: isDark ? '#F9FAFB' : '#111827',
              bodyColor: isDark ? '#D1D5DB' : '#374151',
              borderColor: isDark ? '#374151' : '#D1D5DB',
              borderWidth: 1,
              cornerRadius: 8,
              displayColors: true,
              padding: 12,
              titleFont: {
                family: 'Inter, system-ui, sans-serif',
                size: 14,
                weight: '600',
              },
              bodyFont: {
                family: 'Inter, system-ui, sans-serif',
                size: 13,
                weight: '400',
              },
            },
          },
          scales: {
            x: {
              display: true,
              grid: {
                display: true,
                color: isDark ? '#374151' : '#F3F4F6',
                drawBorder: false,
              },
              ticks: {
                color: isDark ? '#9CA3AF' : '#6B7280',
                font: {
                  family: 'Inter, system-ui, sans-serif',
                  size: 11,
                  weight: '400',
                },
              },
            },
            y: {
              display: true,
              grid: {
                display: true,
                color: isDark ? '#374151' : '#F3F4F6',
                drawBorder: false,
              },
              ticks: {
                color: isDark ? '#9CA3AF' : '#6B7280',
                font: {
                  family: 'Inter, system-ui, sans-serif',
                  size: 11,
                  weight: '400',
                },
              },
            },
          },
          animation: {
            duration: 0, // Disable animations for real-time performance
          },
          elements: {
            point: {
              radius: 0, // Hide points for better performance
              hoverRadius: 4,
              borderWidth: 2,
            },
            line: {
              borderWidth: 2, // Thinner lines for better performance
              tension: 0.1, // Reduced tension for smoother rendering
            },
          },
        },
      });
    },

    getDefaultData() {
      return {
        labels: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'],
        datasets: [
          {
            label: 'Performance',
            data: [12, 19, 3, 5, 2, 3],
            borderColor: '#6366F1', // Indigo-500
            backgroundColor: 'rgba(99, 102, 241, 0.1)',
            fill: true,
          },
        ],
      };
    },

    queueUpdate(data) {
      this.updateQueue.push(data);
    },

    processBatchUpdate(data) {
      if (!this.chart || !data.updates) {
        return;
      }

      data.updates.forEach((update) => {
        if (!update) {
          return;
        }
        ChartUtils.updateChartData(this.chart, update.data);
      });
    },

    startUpdateLoop() {
      const processUpdates = () => {
        const now = performance.now();

        if (now - this.lastUpdate >= this.updateThrottle && this.updateQueue.length > 0) {
          const updates = this.updateQueue.splice(0);
          const latestUpdate = updates[updates.length - 1];

          if (latestUpdate) {
            this.updateChart(latestUpdate);
          }

          this.lastUpdate = now;
        }

        this.animationId = requestAnimationFrame(processUpdates);
      };

      this.animationId = requestAnimationFrame(processUpdates);
    },

    updateChart(data) {
      if (this.chart && data) {
        if (data.labels) {
          this.chart.data.labels = data.labels;
        }
        if (data.datasets) {
          this.chart.data.datasets = data.datasets;
        }
        this.chart.update('none'); // Use 'none' for better performance
      }
    },

    updateTheme(theme) {
      if (!this.chart) {
        return;
      }

      const isDark = theme === 'dark';
      const options = this.chart.options;

      // Update colors for theme
      options.plugins.legend.labels.color = isDark ? '#D1D5DB' : '#374151';
      options.plugins.tooltip.backgroundColor = isDark ? '#1F2937' : '#FFFFFF';
      options.plugins.tooltip.titleColor = isDark ? '#F9FAFB' : '#111827';
      options.plugins.tooltip.bodyColor = isDark ? '#D1D5DB' : '#374151';
      options.plugins.tooltip.borderColor = isDark ? '#374151' : '#D1D5DB';

      options.scales.x.grid.color = isDark ? '#374151' : '#F3F4F6';
      options.scales.x.ticks.color = isDark ? '#9CA3AF' : '#6B7280';
      options.scales.y.grid.color = isDark ? '#374151' : '#F3F4F6';
      options.scales.y.ticks.color = isDark ? '#9CA3AF' : '#6B7280';

      this.chart.update('none');
    },

    destroyed() {
      if (this.animationId) {
        cancelAnimationFrame(this.animationId);
      }
      if (this.chart) {
        this.chart.destroy();
        this.chart = null;
      }
      this.updateQueue = [];
    },
  },

  // Enterprise Dashboard KPI Component
  EnterpriseKPI: {
    mounted() {
      this.animateValue();

      this.handleEvent('update_kpi', (data) => {
        this.updateKPI(data);
      });
    },

    animateValue() {
      const valueElement = this.el.querySelector('[data-kpi-value]');
      if (!valueElement) {
        return;
      }

      const targetValue = parseFloat(valueElement.dataset.kpiValue);
      const duration = 1500;
      const startTime = Date.now();

      const animate = () => {
        const elapsed = Date.now() - startTime;
        const progress = Math.min(elapsed / duration, 1);

        // Easing function for smooth animation
        const easeOutQuart = 1 - Math.pow(1 - progress, 4);
        const currentValue = targetValue * easeOutQuart;

        valueElement.textContent = this.formatValue(currentValue, valueElement.dataset.format);

        if (progress < 1) {
          requestAnimationFrame(animate);
        }
      };

      requestAnimationFrame(animate);
    },

    updateKPI(data) {
      const valueElement = this.el.querySelector('[data-kpi-value]');
      const changeElement = this.el.querySelector('[data-kpi-change]');
      const trendElement = this.el.querySelector('[data-kpi-trend]');

      if (valueElement && data.value !== undefined) {
        valueElement.dataset.kpiValue = data.value;
        this.animateValue();
      }

      if (changeElement && data.change !== undefined) {
        changeElement.textContent = data.change;
      }

      if (trendElement && data.trend !== undefined) {
        // Update trend indicator
        trendElement.className = this.getTrendClass(data.trend);
      }
    },

    formatValue(value, format) {
      switch (format) {
        case 'currency':
          return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            minimumFractionDigits: 0,
            maximumFractionDigits: 0,
          }).format(value);
        case 'percentage':
          return Math.round(value) + '%';
        case 'decimal':
          return value.toFixed(1);
        case 'integer':
          return Math.round(value).toLocaleString();
        default:
          return Math.round(value).toLocaleString();
      }
    },

    getTrendClass(trend) {
      const baseClasses = 'text-xs font-medium';
      switch (trend) {
        case 'up':
          return `${baseClasses} text-green-600 dark:text-green-400`;
        case 'down':
          return `${baseClasses} text-red-600 dark:text-red-400`;
        default:
          return `${baseClasses} text-gray-600 dark:text-gray-400`;
      }
    },
  },

  // Enterprise Data Table Component
  EnterpriseTable: {
    mounted() {
      this.initSorting();
      this.initFiltering();
      this.initPagination();

      this.handleEvent('update_table', (data) => {
        this.updateTable(data);
      });
    },

    initSorting() {
      const sortButtons = this.el.querySelectorAll('[data-sort]');
      sortButtons.forEach((button) => {
        if (!button) {
          return;
        }
        button.addEventListener('click', (e) => {
          const column = e.target.dataset.sort;
          const direction = e.target.dataset.direction === 'asc' ? 'desc' : 'asc';

          this.pushEvent('sort_table', {
            column: column,
            direction: direction,
          });
        });
      });
    },

    initFiltering() {
      const filterInputs = this.el.querySelectorAll('[data-filter]');
      filterInputs.forEach((input) => {
        if (!input) {
          return;
        }
        let timeoutId;
        input.addEventListener('input', (e) => {
          clearTimeout(timeoutId);
          timeoutId = setTimeout(() => {
            this.pushEvent('filter_table', {
              column: e.target.dataset.filter,
              value: e.target.value,
            });
          }, 300);
        });
      });
    },

    initPagination() {
      const paginationButtons = this.el.querySelectorAll('[data-page]');
      paginationButtons.forEach((button) => {
        if (!button) {
          return;
        }
        button.addEventListener('click', (e) => {
          const page = parseInt(e.target.dataset.page);
          this.pushEvent('change_page', { page: page });
        });
      });
    },

    updateTable(data) {
      // Re-initialize after table update
      setTimeout(() => {
        this.initSorting();
        this.initFiltering();
        this.initPagination();
      }, 100);
    },
  },

  // Enterprise Form Validation
  EnterpriseForm: {
    mounted() {
      this.initValidation();
    },

    initValidation() {
      const form = this.el;
      const inputs = form.querySelectorAll('input, select, textarea');

      inputs.forEach((input) => {
        input.addEventListener('blur', () => {
          this.validateField(input);
        });

        input.addEventListener('input', () => {
          this.clearFieldError(input);
        });
      });

      form.addEventListener('submit', (e) => {
        let isValid = true;
        inputs.forEach((input) => {
          if (!this.validateField(input)) {
            isValid = false;
          }
        });

        if (!isValid) {
          e.preventDefault();
        }
      });
    },

    validateField(input) {
      const value = input.value.trim();
      const required = input.hasAttribute('required');
      const type = input.type;

      let isValid = true;
      let errorMessage = '';

      if (required && !value) {
        isValid = false;
        errorMessage = 'This field is required';
      } else if (value) {
        switch (type) {
          case 'email':
            const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
            if (!emailRegex.test(value)) {
              isValid = false;
              errorMessage = 'Please enter a valid email address';
            }
            break;
          case 'url':
            try {
              new URL(value);
            } catch {
              isValid = false;
              errorMessage = 'Please enter a valid URL';
            }
            break;
        }
      }

      this.showFieldValidation(input, isValid, errorMessage);
      return isValid;
    },

    showFieldValidation(input, isValid, errorMessage) {
      const errorElement = input.parentElement.querySelector('.field-error');

      if (isValid) {
        input.classList.remove('border-red-500', 'focus:border-red-500');
        input.classList.add('border-green-500', 'focus:border-green-500');
        if (errorElement) {
          errorElement.remove();
        }
      } else {
        input.classList.remove('border-green-500', 'focus:border-green-500');
        input.classList.add('border-red-500', 'focus:border-red-500');

        if (!errorElement) {
          const error = document.createElement('p');
          error.className = 'field-error mt-2 text-sm text-red-600 dark:text-red-400';
          error.textContent = errorMessage;
          input.parentElement.appendChild(error);
        } else {
          errorElement.textContent = errorMessage;
        }
      }
    },

    clearFieldError(input) {
      input.classList.remove(
        'border-red-500',
        'focus:border-red-500',
        'border-green-500',
        'focus:border-green-500'
      );
      const errorElement = input.parentElement.querySelector('.field-error');
      if (errorElement) {
        errorElement.remove();
      }
    },
  },
};

// High-performance chart utilities for enterprise scale
export const ChartUtils = {
  // High-DPI canvas setup for crisp rendering
  setupCanvas(element) {
    const canvas = document.createElement('canvas');
    const rect = element.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;

    canvas.width = rect.width * dpr;
    canvas.height = rect.height * dpr;
    canvas.style.width = rect.width + 'px';
    canvas.style.height = rect.height + 'px';

    const ctx = canvas.getContext('2d');
    ctx.scale(dpr, dpr);

    element.innerHTML = '';
    element.appendChild(canvas);

    return { canvas, ctx };
  },

  // Optimized chart configuration for enterprise performance
  getEnterpriseChartConfig(type, data) {
    return {
      type: type,
      data: data,
      options: {
        responsive: false, // Manual responsiveness for better control
        maintainAspectRatio: false,
        animation: {
          duration: 0, // Disable animations for real-time performance
        },
        interaction: {
          intersect: false,
          mode: 'nearest',
        },
        plugins: {
          legend: {
            display: type !== 'doughnut',
            position: 'top',
            labels: {
              usePointStyle: true,
              padding: 12,
              boxWidth: 10,
            },
          },
          tooltip: {
            enabled: true,
            mode: 'nearest',
            intersect: false,
            backgroundColor: 'rgba(17, 24, 39, 0.9)',
            titleColor: 'rgb(243, 244, 246)',
            bodyColor: 'rgb(209, 213, 219)',
            borderColor: 'rgb(75, 85, 99)',
            borderWidth: 1,
            cornerRadius: 6,
            displayColors: false,
          },
        },
        scales: this.getScalesConfig(type),
        elements: {
          point: {
            radius: 0,
            hoverRadius: 4,
          },
          line: {
            tension: 0.1,
          },
        },
      },
    };
  },

  // Dynamic scales configuration based on chart type
  getScalesConfig(type) {
    if (type === 'doughnut' || type === 'pie' || type === 'radar') {
      return {};
    }

    return {
      x: {
        grid: {
          display: true,
          color: 'rgba(0, 0, 0, 0.05)',
          lineWidth: 1,
        },
        ticks: {
          maxTicksLimit: 8,
        },
      },
      y: {
        beginAtZero: true,
        grid: {
          color: 'rgba(0, 0, 0, 0.05)',
          lineWidth: 1,
        },
        ticks: {
          maxTicksLimit: 6,
        },
      },
    };
  },

  // Efficient data update with minimal redraws
  updateChartData(chart, newData) {
    if (!chart || !newData) {
      return;
    }

    // Update data without triggering expensive recalculations
    Object.assign(chart.data, newData);
    chart.update('none');
  },

  // Throttled update mechanism for high-frequency data
  createThrottledUpdater(updateFn, delay = 100) {
    let lastUpdate = 0;
    let timeoutId = null;

    return function (...args) {
      const now = performance.now();

      if (now - lastUpdate >= delay) {
        updateFn.apply(this, args);
        lastUpdate = now;
      } else {
        if (timeoutId) {
          clearTimeout(timeoutId);
        }
        timeoutId = setTimeout(() => {
          updateFn.apply(this, args);
          lastUpdate = performance.now();
          timeoutId = null;
        }, delay);
      }
    };
  },
};
