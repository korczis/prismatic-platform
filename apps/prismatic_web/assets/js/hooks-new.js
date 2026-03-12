// LiveView hooks for real-time charts and components
import { OSINTCharts } from './osint-charts.js';
import { HeroCarousel } from './carousel.js';

const Hooks = {
  // Operations per second chart using Chart.js
  OperationsChart: {
    mounted() {
      this.chart = null;
      this.dataPoints = [];
      this.maxDataPoints = 20;
      this.initChart();

      // Listen for real-time updates
      this.handleEvent('update_operations', (data) => {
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
          y: Math.floor(Math.random() * 1000) + 1500,
        });
      }

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'Operations/sec',
              data: this.dataPoints,
              borderColor: 'rgb(99, 102, 241)',
              backgroundColor: 'rgba(99, 102, 241, 0.1)',
              borderWidth: 2,
              fill: true,
              tension: 0.4,
              pointRadius: 0,
              pointHoverRadius: 4,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'index',
          },
          scales: {
            x: {
              type: 'time',
              time: {
                displayFormats: {
                  second: 'HH:mm:ss',
                },
              },
              grid: {
                display: false,
              },
            },
            y: {
              beginAtZero: true,
              grid: {
                color: 'rgba(0, 0, 0, 0.05)',
              },
            },
          },
          plugins: {
            legend: {
              display: false,
            },
          },
          animation: {
            duration: 750,
          },
        },
      });

      // Start real-time simulation
      this.startSimulation();
    },

    updateChart(operations) {
      if (!this.chart) {
        return;
      }

      const newDataPoint = {
        x: new Date(),
        y: operations || Math.floor(Math.random() * 1000) + 1500,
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
    },
  },

  // Theme toggle hook for robust dark mode switching with Flowbite integration
  ThemeToggle: {
    mounted() {
      this.idPrefix = this.el.dataset.idPrefix || '';
      this.initializeTheme();
      this.bindThemeToggle();
    },

    initializeTheme() {
      // Set initial theme based on localStorage or system preference
      const savedTheme = localStorage.getItem('color-theme');
      const systemDarkMode = window.matchMedia('(prefers-color-scheme: dark)').matches;

      if (savedTheme === 'dark' || (!savedTheme && systemDarkMode)) {
        if (document.documentElement) {
          document.documentElement.classList.add('dark');
        }
      } else {
        if (document.documentElement) {
          document.documentElement.classList.remove('dark');
        }
      }

      // Update all theme icons after setting the theme
      this.updateAllThemeIcons();
    },

    bindThemeToggle() {
      this.el.addEventListener('click', (e) => {
        e.preventDefault();
        this.toggleTheme();
      });
    },

    toggleTheme() {
      const isDarkMode = document.documentElement && document.documentElement.classList.contains('dark');

      if (isDarkMode) {
        if (document.documentElement) {
          document.documentElement.classList.remove('dark');
        }
        localStorage.setItem('color-theme', 'light');
      } else {
        if (document.documentElement) {
          document.documentElement.classList.add('dark');
        }
        localStorage.setItem('color-theme', 'dark');
      }

      // Update all theme toggle icons across the page
      this.updateAllThemeIcons();
    },

    updateAllThemeIcons() {
      const isDarkMode = document.documentElement && document.documentElement.classList.contains('dark');
      const prefixes = ['desktop', 'mobile'];

      prefixes.forEach((prefix) => {
        const darkIcon = document.getElementById(`${prefix}-theme-toggle-dark-icon`);
        const lightIcon = document.getElementById(`${prefix}-theme-toggle-light-icon`);

        if (darkIcon && lightIcon) {
          if (isDarkMode) {
            // In dark mode, show sun icon (to switch back to light)
            darkIcon.classList.add('hidden');
            lightIcon.classList.remove('hidden');
          } else {
            // In light mode, show moon icon (to switch to dark)
            darkIcon.classList.remove('hidden');
            lightIcon.classList.add('hidden');
          }
        }
      });
    },

    updated() {
      // Re-apply theme state after LiveView updates
      this.idPrefix = this.el.dataset.idPrefix || '';
      this.updateAllThemeIcons();
    },
  },

  // Copy to clipboard functionality
  CopyToClipboard: {
    mounted() {
      this.el.addEventListener('click', () => {
        const text = this.el.dataset.clipboard || this.el.textContent;

        navigator.clipboard
          .writeText(text)
          .then(() => {
            // Show success feedback
            const originalText = this.el.textContent;
            this.el.textContent = 'Copied!';

            setTimeout(() => {
              this.el.textContent = originalText;
            }, 1000);
          })
          .catch(() => {
            // Fallback for older browsers
            const textArea = document.createElement('textarea');
            textArea.value = text;
            document.body.appendChild(textArea);
            textArea.select();
            document.execCommand('copy');
            document.body.removeChild(textArea);
          });
      });
    },
  },

  // Auto-refresh component for real-time updates
  AutoRefresh: {
    mounted() {
      const interval = this.el.dataset.interval || 5000;

      this.timer = setInterval(() => {
        this.pushEvent('refresh', {});
      }, parseInt(interval));
    },

    destroyed() {
      if (this.timer) {
        clearInterval(this.timer);
      }
    },
  },

  // Flash message auto-dismiss
  FlashMessage: {
    mounted() {
      const autoDismiss = this.el.dataset.autoDismiss;
      if (autoDismiss !== 'false') {
        setTimeout(() => {
          this.el.style.transition = 'opacity 0.3s ease-out';
          this.el.style.opacity = '0';

          setTimeout(() => {
            this.el.remove();
          }, 300);
        }, 5000);
      }
    },
  },
};

// Add OSINT chart hooks and carousel
Object.assign(Hooks, OSINTCharts);
Hooks.HeroCarousel = HeroCarousel;

export default Hooks;
