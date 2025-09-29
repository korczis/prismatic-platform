// ANALYTICS INTELLIGENCE COMMANDER - Financial Intelligence Chart.js Integration
// Advanced financial visualization hooks for comprehensive business intelligence

export const FinancialIntelligenceCharts = {
  // Financial Timeline Chart - Career progression and financial milestones
  FinancialTimelineChart: {
    mounted() {
      this.chart = null;
      this.initTimelineChart();

      // Listen for real-time financial data updates
      this.handleEvent('update_financial_charts', (data) => {
        this.updateTimelineChart(data.chart_data.financial_flow);
      });

      this.handleEvent('refresh_all_charts', (data) => {
        this.refreshTimelineChart(data.chart_data.financial_flow);
      });
    },

    initTimelineChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Sample financial timeline data for Vít Kalvoda
      const timelineData = [
        { x: '2015-03-01', y: 35000, category: 'Employment', event: 'OVB Start' },
        { x: '2018-09-15', y: 50000, category: 'Income Growth', event: 'OVB Promotion' },
        { x: '2020-06-30', y: 0, category: 'Employment Change', event: 'OVB End' },
        { x: '2021-02-15', y: -50000, category: 'Investment', event: 'Planning Costs' },
        {
          x: '2021-08-01',
          y: -3000000,
          category: 'Major Investment',
          event: 'Ponava Cafe Investment',
        },
        { x: '2022-01-10', y: 850000, category: 'Revenue', event: 'Restaurant Operations' },
      ];

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'Financial Timeline',
              data: timelineData,
              borderColor: 'rgb(59, 130, 246)',
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              borderWidth: 3,
              fill: false,
              tension: 0.2,
              pointRadius: 8,
              pointHoverRadius: 12,
              pointBackgroundColor: function (context) {
                const category = context.raw.category;
                switch (category) {
                  case 'Employment':
                    return 'rgb(34, 197, 94)';
                  case 'Income Growth':
                    return 'rgb(16, 185, 129)';
                  case 'Employment Change':
                    return 'rgb(239, 68, 68)';
                  case 'Investment':
                    return 'rgb(245, 158, 11)';
                  case 'Major Investment':
                    return 'rgb(168, 85, 247)';
                  case 'Revenue':
                    return 'rgb(59, 130, 246)';
                  default:
                    return 'rgb(107, 114, 128)';
                }
              },
              pointBorderColor: '#ffffff',
              pointBorderWidth: 2,
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          interaction: {
            intersect: false,
            mode: 'point',
          },
          plugins: {
            legend: {
              display: false,
            },
            tooltip: {
              callbacks: {
                title: function (context) {
                  return context[0].raw.event;
                },
                label: function (context) {
                  const amount = context.raw.y;
                  const formattedAmount = new Intl.NumberFormat('cs-CZ', {
                    style: 'currency',
                    currency: 'CZK',
                    minimumFractionDigits: 0,
                  }).format(amount);
                  return `Amount: ${formattedAmount}`;
                },
                afterLabel: function (context) {
                  return `Category: ${context.raw.category}`;
                },
              },
              backgroundColor: 'rgba(17, 24, 39, 0.95)',
              titleColor: '#ffffff',
              bodyColor: '#ffffff',
              borderColor: 'rgba(59, 130, 246, 0.5)',
              borderWidth: 1,
            },
          },
          scales: {
            x: {
              type: 'time',
              time: {
                parser: 'YYYY-MM-DD',
                displayFormats: {
                  month: 'MMM YYYY',
                },
              },
              title: {
                display: true,
                text: 'Timeline',
                font: { weight: 'bold' },
              },
            },
            y: {
              title: {
                display: true,
                text: 'Amount (CZK)',
                font: { weight: 'bold' },
              },
              ticks: {
                callback: function (value) {
                  return new Intl.NumberFormat('cs-CZ', {
                    style: 'currency',
                    currency: 'CZK',
                    minimumFractionDigits: 0,
                  }).format(value);
                },
              },
            },
          },
        },
      });
    },

    updateTimelineChart(financialFlowData) {
      if (!this.chart || !financialFlowData) {
        return;
      }

      const chartData = financialFlowData.map((item) => ({
        x: item.date,
        y: item.amount,
        category: item.category,
        event: item.description,
      }));

      this.chart.data.datasets[0].data = chartData;
      this.chart.update('none');
    },

    refreshTimelineChart(financialFlowData) {
      if (this.chart) {
        this.chart.destroy();
      }
      this.initTimelineChart();
      if (financialFlowData) {
        this.updateTimelineChart(financialFlowData);
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },

  // Investment Flow Chart - Capital sources and deployment analysis
  InvestmentFlowChart: {
    mounted() {
      this.chart = null;
      this.initInvestmentChart();

      this.handleEvent('update_financial_charts', (data) => {
        this.updateInvestmentChart(data.chart_data.investment_timeline);
      });

      this.handleEvent('refresh_all_charts', (data) => {
        this.refreshInvestmentChart(data.chart_data.investment_timeline);
      });
    },

    initInvestmentChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Investment flow data
      const investmentData = {
        labels: ['OVB Savings', 'Family/Loans', 'Business Financing', 'Operating Capital'],
        datasets: [
          {
            label: 'Investment Sources',
            data: [2700000, 750000, 500000, 200000],
            backgroundColor: [
              'rgba(34, 197, 94, 0.8)', // OVB Savings - Green
              'rgba(59, 130, 246, 0.8)', // Family/Loans - Blue
              'rgba(168, 85, 247, 0.8)', // Business Financing - Purple
              'rgba(245, 158, 11, 0.8)', // Operating Capital - Yellow
            ],
            borderColor: [
              'rgb(34, 197, 94)',
              'rgb(59, 130, 246)',
              'rgb(168, 85, 247)',
              'rgb(245, 158, 11)',
            ],
            borderWidth: 2,
            hoverOffset: 4,
          },
        ],
      };

      this.chart = new Chart(ctx, {
        type: 'doughnut',
        data: investmentData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              position: 'bottom',
              labels: {
                padding: 20,
                usePointStyle: true,
                font: { size: 12 },
              },
            },
            tooltip: {
              callbacks: {
                label: function (context) {
                  const value = context.parsed;
                  const total = context.dataset.data.reduce((a, b) => a + b, 0);
                  const percentage = ((value / total) * 100).toFixed(1);
                  const formattedValue = new Intl.NumberFormat('cs-CZ', {
                    style: 'currency',
                    currency: 'CZK',
                    minimumFractionDigits: 0,
                  }).format(value);
                  return `${context.label}: ${formattedValue} (${percentage}%)`;
                },
              },
              backgroundColor: 'rgba(17, 24, 39, 0.95)',
              titleColor: '#ffffff',
              bodyColor: '#ffffff',
            },
          },
        },
      });
    },

    updateInvestmentChart(investmentTimelineData) {
      if (!this.chart || !investmentTimelineData) {
        return;
      }

      // Update chart with new investment data
      const amounts = investmentTimelineData.map((item) => item.amount);
      const sources = investmentTimelineData.map((item) => item.source);

      this.chart.data.labels = sources;
      this.chart.data.datasets[0].data = amounts;
      this.chart.update('none');
    },

    refreshInvestmentChart(investmentTimelineData) {
      if (this.chart) {
        this.chart.destroy();
      }
      this.initInvestmentChart();
      if (investmentTimelineData) {
        this.updateInvestmentChart(investmentTimelineData);
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },

  // Risk Assessment Radar Chart - Multi-dimensional risk analysis
  RiskAssessmentChart: {
    mounted() {
      this.chart = null;
      this.initRiskChart();

      this.handleEvent('update_financial_charts', (data) => {
        this.updateRiskChart(data.chart_data.risk_metrics);
      });

      this.handleEvent('refresh_all_charts', (data) => {
        this.refreshRiskChart(data.chart_data.risk_metrics);
      });
    },

    initRiskChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Risk assessment radar data
      const riskData = {
        labels: [
          'Financial Risk',
          'Operational Risk',
          'Market Risk',
          'Compliance Risk',
          'Industry Risk',
          'Location Risk',
        ],
        datasets: [
          {
            label: 'Current Risk Profile',
            data: [40, 50, 35, 25, 45, 30],
            backgroundColor: 'rgba(239, 68, 68, 0.2)',
            borderColor: 'rgb(239, 68, 68)',
            borderWidth: 2,
            pointBackgroundColor: 'rgb(239, 68, 68)',
            pointBorderColor: '#ffffff',
            pointBorderWidth: 2,
            pointRadius: 5,
          },
          {
            label: 'Industry Benchmark',
            data: [35, 40, 45, 30, 50, 35],
            backgroundColor: 'rgba(107, 114, 128, 0.1)',
            borderColor: 'rgb(107, 114, 128)',
            borderWidth: 1,
            pointBackgroundColor: 'rgb(107, 114, 128)',
            pointBorderColor: '#ffffff',
            pointBorderWidth: 1,
            pointRadius: 3,
          },
        ],
      };

      this.chart = new Chart(ctx, {
        type: 'radar',
        data: riskData,
        options: {
          responsive: true,
          maintainAspectRatio: false,
          elements: {
            line: {
              borderWidth: 3,
            },
          },
          plugins: {
            legend: {
              position: 'bottom',
              labels: {
                padding: 15,
                usePointStyle: true,
              },
            },
            tooltip: {
              callbacks: {
                label: function (context) {
                  return `${context.dataset.label}: ${context.parsed.r}% risk`;
                },
              },
              backgroundColor: 'rgba(17, 24, 39, 0.95)',
              titleColor: '#ffffff',
              bodyColor: '#ffffff',
            },
          },
          scales: {
            r: {
              beginAtZero: true,
              max: 100,
              ticks: {
                stepSize: 20,
                callback: function (value) {
                  return value + '%';
                },
              },
              grid: {
                color: 'rgba(107, 114, 128, 0.3)',
              },
              angleLines: {
                color: 'rgba(107, 114, 128, 0.3)',
              },
              pointLabels: {
                font: {
                  size: 11,
                  weight: 'bold',
                },
              },
            },
          },
        },
      });
    },

    updateRiskChart(riskMetricsData) {
      if (!this.chart || !riskMetricsData) {
        return;
      }

      const riskScores = riskMetricsData.map((item) => item.score);
      const categories = riskMetricsData.map((item) => item.category);

      this.chart.data.labels = categories;
      this.chart.data.datasets[0].data = riskScores;
      this.chart.update('none');
    },

    refreshRiskChart(riskMetricsData) {
      if (this.chart) {
        this.chart.destroy();
      }
      this.initRiskChart();
      if (riskMetricsData) {
        this.updateRiskChart(riskMetricsData);
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },

  // Performance Projection Chart - Revenue forecasting and business analytics
  PerformanceProjectionChart: {
    mounted() {
      this.chart = null;
      this.initProjectionChart();

      this.handleEvent('update_financial_charts', (data) => {
        this.updateProjectionChart(data.chart_data.revenue_projections);
      });

      this.handleEvent('refresh_all_charts', (data) => {
        this.refreshProjectionChart(data.chart_data.revenue_projections);
      });
    },

    initProjectionChart() {
      const canvas = document.createElement('canvas');
      canvas.width = this.el.clientWidth;
      canvas.height = this.el.clientHeight;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      // Generate sample revenue projection data
      const projectionData = this.generateProjectionData();

      this.chart = new Chart(ctx, {
        type: 'line',
        data: {
          datasets: [
            {
              label: 'Revenue Projection',
              data: projectionData.revenue,
              borderColor: 'rgb(34, 197, 94)',
              backgroundColor: 'rgba(34, 197, 94, 0.1)',
              borderWidth: 3,
              fill: true,
              tension: 0.4,
              pointRadius: 4,
              pointHoverRadius: 8,
            },
            {
              label: 'Conservative Estimate',
              data: projectionData.conservative,
              borderColor: 'rgb(107, 114, 128)',
              backgroundColor: 'rgba(107, 114, 128, 0.05)',
              borderWidth: 2,
              borderDash: [5, 5],
              fill: false,
              tension: 0.4,
              pointRadius: 2,
              pointHoverRadius: 6,
            },
            {
              label: 'Optimistic Estimate',
              data: projectionData.optimistic,
              borderColor: 'rgb(59, 130, 246)',
              backgroundColor: 'rgba(59, 130, 246, 0.05)',
              borderWidth: 2,
              borderDash: [10, 5],
              fill: false,
              tension: 0.4,
              pointRadius: 2,
              pointHoverRadius: 6,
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
          plugins: {
            legend: {
              position: 'bottom',
              labels: {
                padding: 15,
                usePointStyle: true,
              },
            },
            tooltip: {
              callbacks: {
                title: function (context) {
                  return new Date(context[0].parsed.x).toLocaleDateString('cs-CZ', {
                    month: 'long',
                    year: 'numeric',
                  });
                },
                label: function (context) {
                  const value = context.parsed.y;
                  const formattedValue = new Intl.NumberFormat('cs-CZ', {
                    style: 'currency',
                    currency: 'CZK',
                    minimumFractionDigits: 0,
                  }).format(value);
                  return `${context.dataset.label}: ${formattedValue}`;
                },
              },
              backgroundColor: 'rgba(17, 24, 39, 0.95)',
              titleColor: '#ffffff',
              bodyColor: '#ffffff',
            },
          },
          scales: {
            x: {
              type: 'time',
              time: {
                unit: 'month',
                displayFormats: {
                  month: 'MMM YY',
                },
              },
              title: {
                display: true,
                text: 'Timeline',
                font: { weight: 'bold' },
              },
            },
            y: {
              title: {
                display: true,
                text: 'Revenue (CZK)',
                font: { weight: 'bold' },
              },
              ticks: {
                callback: function (value) {
                  return new Intl.NumberFormat('cs-CZ', {
                    style: 'currency',
                    currency: 'CZK',
                    minimumFractionDigits: 0,
                    notation: 'compact',
                  }).format(value);
                },
              },
            },
          },
        },
      });
    },

    generateProjectionData() {
      const baseDate = new Date();
      const months = 12;
      const baseRevenue = 950000;

      const revenue = [];
      const conservative = [];
      const optimistic = [];

      for (let i = 0; i < months; i++) {
        const date = new Date(baseDate.getFullYear(), baseDate.getMonth() + i, 1);

        // Seasonal adjustments
        const seasonalFactor = this.getSeasonalFactor(date.getMonth());

        const projectedRevenue = Math.floor(baseRevenue * seasonalFactor * (1 + i * 0.02));
        const conservativeRevenue = Math.floor(projectedRevenue * 0.85);
        const optimisticRevenue = Math.floor(projectedRevenue * 1.25);

        revenue.push({ x: date, y: projectedRevenue });
        conservative.push({ x: date, y: conservativeRevenue });
        optimistic.push({ x: date, y: optimisticRevenue });
      }

      return { revenue, conservative, optimistic };
    },

    getSeasonalFactor(month) {
      // Seasonal factors for restaurant business
      const factors = {
        0: 0.8, // January
        1: 0.8, // February
        2: 0.9, // March
        3: 1.0, // April
        4: 1.2, // May
        5: 1.3, // June
        6: 1.3, // July
        7: 1.2, // August
        8: 1.1, // September
        9: 1.0, // October
        10: 0.9, // November
        11: 1.1, // December
      };
      return factors[month] || 1.0;
    },

    updateProjectionChart(revenueProjectionData) {
      if (!this.chart || !revenueProjectionData) {
        return;
      }

      const chartData = revenueProjectionData.map((item) => ({
        x: new Date(item.date),
        y: item.revenue,
      }));

      this.chart.data.datasets[0].data = chartData;
      this.chart.update('none');
    },

    refreshProjectionChart(revenueProjectionData) {
      if (this.chart) {
        this.chart.destroy();
      }
      this.initProjectionChart();
      if (revenueProjectionData) {
        this.updateProjectionChart(revenueProjectionData);
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },

  // Financial Progress Indicator - Real-time operation progress
  FinancialProgressChart: {
    mounted() {
      this.chart = null;
      this.initProgressChart();

      this.handleEvent('update_financial_progress', (data) => {
        this.updateProgress(data.progress);
      });
    },

    initProgressChart() {
      const canvas = document.createElement('canvas');
      canvas.width = 200;
      canvas.height = 200;
      this.el.innerHTML = '';
      this.el.appendChild(canvas);

      const ctx = canvas.getContext('2d');

      this.chart = new Chart(ctx, {
        type: 'doughnut',
        data: {
          datasets: [
            {
              data: [0, 100],
              backgroundColor: ['rgb(59, 130, 246)', 'rgba(229, 231, 235, 0.5)'],
              borderWidth: 0,
              cutout: '75%',
            },
          ],
        },
        options: {
          responsive: true,
          maintainAspectRatio: true,
          plugins: {
            legend: { display: false },
            tooltip: { enabled: false },
          },
        },
      });
    },

    updateProgress(progress) {
      if (!this.chart) {
        return;
      }

      this.chart.data.datasets[0].data = [progress, 100 - progress];
      this.chart.update('none');

      // Update progress text
      const progressText = this.el.querySelector('.progress-text');
      if (progressText) {
        progressText.textContent = `${progress}%`;
      }
    },

    destroyed() {
      if (this.chart) {
        this.chart.destroy();
      }
    },
  },
};
