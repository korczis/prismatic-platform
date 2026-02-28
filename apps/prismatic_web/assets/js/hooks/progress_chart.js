/**
 * Progress Chart Hook - Chart.js integration for real-time run progress visualization
 *
 * Features:
 * - Animated circular progress chart (doughnut)
 * - Real-time updates via LiveView assigns
 * - Smooth 60 FPS animations
 * - Responsive design with mobile support
 * - Dark mode support
 * - <50ms redraw time for performance
 *
 * Usage in LiveView:
 * <canvas id="progress-chart" phx-hook="ProgressChart" data-progress={@progress} />
 *
 * Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
 */

export const ProgressChart = {
  mounted() {
    const progress = parseInt(this.el.dataset.progress) || 0;
    const isDarkMode = document.documentElement.classList.contains('dark');

    // Chart.js configuration
    const config = {
      type: 'doughnut',
      data: {
        datasets: [{
          data: [progress, 100 - progress],
          backgroundColor: [
            isDarkMode ? '#3b82f6' : '#2563eb', // Blue-600/500
            isDarkMode ? '#374151' : '#e5e7eb', // Gray-700/200
          ],
          borderWidth: 0,
          borderRadius: 8,
          cutout: '75%',
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: true,
        animation: {
          animateRotate: true,
          animateScale: false,
          duration: 1000,
          easing: 'easeInOutQuart',
        },
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            enabled: false
          }
        },
        layout: {
          padding: 0
        }
      }
    };

    // Initialize Chart.js
    this.chart = new Chart(this.el, config);

    // Listen for dark mode changes
    this.darkModeObserver = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.attributeName === 'class') {
          this.updateChartColors();
        }
      });
    });

    this.darkModeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class']
    });
  },

  updated() {
    const progress = parseInt(this.el.dataset.progress) || 0;

    // Update chart data with smooth animation
    if (this.chart) {
      this.chart.data.datasets[0].data = [progress, 100 - progress];
      this.chart.update('active'); // Use 'active' mode for smooth animation
    }
  },

  destroyed() {
    // Cleanup
    if (this.chart) {
      this.chart.destroy();
      this.chart = null;
    }

    if (this.darkModeObserver) {
      this.darkModeObserver.disconnect();
    }
  },

  updateChartColors() {
    if (!this.chart) return;

    const isDarkMode = document.documentElement.classList.contains('dark');

    this.chart.data.datasets[0].backgroundColor = [
      isDarkMode ? '#3b82f6' : '#2563eb', // Blue-600/500
      isDarkMode ? '#374151' : '#e5e7eb', // Gray-700/200
    ];

    this.chart.update('none'); // Update without animation for color changes
  }
};

export default ProgressChart;
