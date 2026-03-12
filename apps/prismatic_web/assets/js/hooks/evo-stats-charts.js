import Chart from 'chart.js/auto';

/**
 * EvoStats Chart Hooks - Real-time evolutionary optimization visualization
 * Provides Chart.js-based visualizations for EvoStats dashboard
 */

// Fitness Evolution Chart - Shows fitness over generations with confidence intervals
export const FitnessEvolutionChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_fitness', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: (initialData && initialData.generations) || [],
        datasets: [
          {
            label: 'Best Fitness',
            data: (initialData && initialData.best_fitness) || [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            fill: true,
            tension: 0.2
          },
          {
            label: 'Average Fitness',
            data: (initialData && initialData.avg_fitness) || [],
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            fill: false,
            tension: 0.2
          },
          {
            label: 'Confidence Interval',
            data: (initialData && initialData.confidence_interval) || [],
            borderColor: 'rgba(156, 163, 175, 0.5)',
            backgroundColor: 'rgba(156, 163, 175, 0.1)',
            fill: '+1',
            tension: 0.2,
            pointRadius: 0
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
        plugins: {
          title: {
            display: true,
            text: 'Fitness Evolution Over Generations',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          },
          tooltip: {
            callbacks: {
              label: (context) => {
                const label = context.dataset.label || '';
                const value = context.parsed.y.toFixed(4);
                return `${label}: ${value}`;
              }
            }
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'Generation'
            }
          },
          y: {
            title: {
              display: true,
              text: 'Fitness Score'
            },
            beginAtZero: false
          }
        },
        animation: {
          duration: 750,
          easing: 'easeInOutQuart'
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.generations;
    this.chart.data.datasets[0].data = data.best_fitness;
    this.chart.data.datasets[1].data = data.avg_fitness;
    this.chart.data.datasets[2].data = data.confidence_interval;

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Population Diversity Chart - Shows genetic diversity over time
export const PopulationDiversityChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_diversity', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: (initialData && initialData.generations) || [],
        datasets: [
          {
            label: 'Genetic Diversity',
            data: (initialData && initialData.genetic_diversity) || [],
            borderColor: 'rgb(168, 85, 247)',
            backgroundColor: 'rgba(168, 85, 247, 0.1)',
            fill: true,
            tension: 0.2
          },
          {
            label: 'Phenotypic Diversity',
            data: (initialData && initialData.phenotypic_diversity) || [],
            borderColor: 'rgb(245, 158, 11)',
            backgroundColor: 'rgba(245, 158, 11, 0.1)',
            fill: false,
            tension: 0.2
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'Population Diversity Over Time',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'Generation'
            }
          },
          y: {
            title: {
              display: true,
              text: 'Diversity Index'
            },
            beginAtZero: true,
            max: 1.0
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.generations;
    this.chart.data.datasets[0].data = data.genetic_diversity;
    this.chart.data.datasets[1].data = data.phenotypic_diversity;

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Population Scatter Plot - 2D visualization of parameter space
export const PopulationScatterChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_population', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'scatter',
      data: {
        datasets: [
          {
            label: 'Current Population',
            data: (initialData && initialData.population) || [],
            backgroundColor: 'rgba(59, 130, 246, 0.6)',
            borderColor: 'rgb(59, 130, 246)',
            pointRadius: 6,
            pointHoverRadius: 8
          },
          {
            label: 'Elite Solutions',
            data: (initialData && initialData.elite) || [],
            backgroundColor: 'rgba(34, 197, 94, 0.8)',
            borderColor: 'rgb(34, 197, 94)',
            pointRadius: 8,
            pointHoverRadius: 10,
            pointStyle: 'star'
          },
          {
            label: 'Pareto Front',
            data: (initialData && initialData.pareto_front) || [],
            backgroundColor: 'rgba(239, 68, 68, 0.8)',
            borderColor: 'rgb(239, 68, 68)',
            pointRadius: 7,
            pointHoverRadius: 9,
            pointStyle: 'triangle'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'Population Distribution in Parameter Space',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          },
          tooltip: {
            callbacks: {
              label: (context) => {
                const point = context.raw;
                return [
                  `${context.dataset.label}`,
                  `X: ${point.x.toFixed(3)}`,
                  `Y: ${point.y.toFixed(3)}`,
                  `Fitness: ${point.fitness ? point.fitness.toFixed(4) : 'N/A'}`
                ];
              }
            }
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'Parameter 1'
            }
          },
          y: {
            title: {
              display: true,
              text: 'Parameter 2'
            }
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.datasets[0].data = data.population || [];
    this.chart.data.datasets[1].data = data.elite || [];
    this.chart.data.datasets[2].data = data.pareto_front || [];

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Pareto Frontier Chart - Multi-objective optimization visualization
export const ParetoFrontierChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_pareto', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'scatter',
      data: {
        datasets: [
          {
            label: 'All Solutions',
            data: (initialData && initialData.all_solutions) || [],
            backgroundColor: 'rgba(156, 163, 175, 0.4)',
            borderColor: 'rgb(156, 163, 175)',
            pointRadius: 4
          },
          {
            label: 'Pareto Optimal',
            data: (initialData && initialData.pareto_optimal) || [],
            backgroundColor: 'rgba(239, 68, 68, 0.8)',
            borderColor: 'rgb(239, 68, 68)',
            pointRadius: 8,
            pointHoverRadius: 10
          },
          {
            label: 'Pareto Front',
            data: (initialData && initialData.pareto_front_line) || [],
            type: 'line',
            borderColor: 'rgb(239, 68, 68)',
            backgroundColor: 'rgba(239, 68, 68, 0.1)',
            fill: false,
            pointRadius: 0,
            tension: 0.2
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'Pareto Frontier - Multi-Objective Optimization',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          },
          tooltip: {
            callbacks: {
              label: (context) => {
                const point = context.raw;
                return [
                  `${context.dataset.label}`,
                  `Objective 1: ${point.x.toFixed(4)}`,
                  `Objective 2: ${point.y.toFixed(4)}`,
                  `Dominance Rank: ${point.rank || 'N/A'}`
                ];
              }
            }
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'Objective 1 (minimize)'
            }
          },
          y: {
            title: {
              display: true,
              text: 'Objective 2 (minimize)'
            }
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.datasets[0].data = data.all_solutions || [];
    this.chart.data.datasets[1].data = data.pareto_optimal || [];
    this.chart.data.datasets[2].data = data.pareto_front_line || [];

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Convergence Diagnostics Chart - Statistical convergence metrics
export const ConvergenceDiagnosticsChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_convergence', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: (initialData && initialData.generations) || [],
        datasets: [
          {
            label: 'Geweke Z-Score',
            data: (initialData && initialData.geweke_scores) || [],
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            yAxisID: 'y'
          },
          {
            label: 'Gelman-Rubin R̂',
            data: (initialData && initialData.gelman_rubin_scores) || [],
            borderColor: 'rgb(168, 85, 247)',
            backgroundColor: 'rgba(168, 85, 247, 0.1)',
            yAxisID: 'y1'
          },
          {
            label: 'Effective Sample Size',
            data: (initialData && initialData.effective_sample_sizes) || [],
            borderColor: 'rgb(34, 197, 94)',
            backgroundColor: 'rgba(34, 197, 94, 0.1)',
            yAxisID: 'y2'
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
        plugins: {
          title: {
            display: true,
            text: 'Convergence Diagnostics',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'Generation'
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Geweke Z-Score'
            }
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Gelman-Rubin R̂'
            },
            grid: {
              drawOnChartArea: false,
            },
          },
          y2: {
            type: 'linear',
            display: false,
            position: 'right'
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.generations;
    this.chart.data.datasets[0].data = data.geweke_scores;
    this.chart.data.datasets[1].data = data.gelman_rubin_scores;
    this.chart.data.datasets[2].data = data.effective_sample_sizes;

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// AIAD Agent Performance Chart - Shows AI agent recommendations over time
export const AIADPerformanceChart = {
  mounted() {
    this.initChart();
    this.handleEvent('update_aiad', (data) => {
      this.updateChart(data);
    });
  },

  initChart() {
    const ctx = this.el.getContext('2d');
    const initialData = this.el.dataset.initialData ? JSON.parse(this.el.dataset.initialData) : null;

    this.chart = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: (initialData && initialData.agent_names) || ['Population Reviewer', 'Crossover Suggester', 'Stagnation Diagnostician', 'Parameter Recommender', 'Strategy Selector'],
        datasets: [
          {
            label: 'Success Rate',
            data: (initialData && initialData.success_rates) || [0.85, 0.92, 0.78, 0.88, 0.91],
            backgroundColor: 'rgba(34, 197, 94, 0.7)',
            borderColor: 'rgb(34, 197, 94)',
            borderWidth: 1
          },
          {
            label: 'Recommendation Count',
            data: (initialData && initialData.recommendation_counts) || [120, 89, 45, 67, 103],
            backgroundColor: 'rgba(59, 130, 246, 0.7)',
            borderColor: 'rgb(59, 130, 246)',
            borderWidth: 1,
            yAxisID: 'y1'
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'AIAD Agent Performance',
            font: {
              size: 16,
              weight: 'bold'
            }
          },
          legend: {
            position: 'top'
          }
        },
        scales: {
          x: {
            title: {
              display: true,
              text: 'AIAD Agents'
            }
          },
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Success Rate'
            },
            beginAtZero: true,
            max: 1.0
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Recommendation Count'
            },
            beginAtZero: true,
            grid: {
              drawOnChartArea: false,
            }
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart) return;

    this.chart.data.labels = data.agent_names;
    this.chart.data.datasets[0].data = data.success_rates;
    this.chart.data.datasets[1].data = data.recommendation_counts;

    this.chart.update('none');
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  }
};

// Real-time Status Display Hook - Shows evolution status without charts
export const EvoStatsStatus = {
  mounted() {
    this.handleEvent('update_status', (data) => {
      this.updateStatus(data);
    });
  },

  updateStatus(data) {
    const statusElement = this.el.querySelector('[data-status]');
    const generationElement = this.el.querySelector('[data-generation]');
    const fitnessElement = this.el.querySelector('[data-fitness]');
    const diversityElement = this.el.querySelector('[data-diversity]');

    if (statusElement) {
      statusElement.textContent = data.status || 'Stopped';
      statusElement.className = this.getStatusClass(data.status);
    }

    if (generationElement) {
      generationElement.textContent = data.generation || 0;
    }

    if (fitnessElement) {
      fitnessElement.textContent = (data.best_fitness && data.best_fitness.toFixed(4)) || '0.0000';
    }

    if (diversityElement) {
      diversityElement.textContent = (data.diversity && data.diversity.toFixed(3)) || '0.000';
    }
  },

  getStatusClass(status) {
    const baseClass = 'px-2 py-1 text-xs font-medium rounded-full';
    switch (status) {
      case 'Running':
        return `${baseClass} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300`;
      case 'Converged':
        return `${baseClass} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300`;
      case 'Stagnated':
        return `${baseClass} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300`;
      case 'Error':
        return `${baseClass} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300`;
      default:
        return `${baseClass} bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300`;
    }
  }
};