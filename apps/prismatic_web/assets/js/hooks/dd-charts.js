import Chart from 'chart.js/auto';

export const DDChart = {
    mounted() {
        this.chart = null;
        this.renderChart();

        this.handleEvent('update_chart', (data) => {
            this.updateChart(data);
        });
    },

    updated() {
        // If data attributes change, re-render
        const newData = this.el.dataset.chartData;
        if (newData && this.chart) {
            this.chart.data = JSON.parse(newData);
            this.chart.update();
        }
    },

    destroyed() {
        if (this.chart) {
            this.chart.destroy();
        }
    },

    renderChart() {
        const ctx = this.el.getContext('2d');
        const type = this.el.dataset.type || 'line';
        const data = JSON.parse(this.el.dataset.chartData || '{}');
        const options = JSON.parse(this.el.dataset.chartOptions || '{}');

        // Merge default options for "sexy" dark mode look
        const defaultOptions = {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: {
                    labels: { color: '#9ca3af', font: { family: 'Inter' } }
                },
                tooltip: {
                    backgroundColor: 'rgba(17, 24, 39, 0.9)',
                    titleColor: '#f3f4f6',
                    bodyColor: '#d1d5db',
                    borderColor: 'rgba(255, 255, 255, 0.1)',
                    borderWidth: 1,
                    padding: 10,
                    cornerRadius: 8,
                    displayColors: true
                }
            },
            scales: {
                x: {
                    grid: { color: 'rgba(255, 255, 255, 0.05)' },
                    ticks: { color: '#6b7280' }
                },
                y: {
                    beginAtZero: true,
                    grid: { color: 'rgba(255, 255, 255, 0.05)' },
                    ticks: { color: '#6b7280' }
                }
            },
            interaction: {
                mode: 'index',
                intersect: false,
            },
        };

        this.chart = new Chart(ctx, {
            type: type,
            data: data,
            options: { ...defaultOptions, ...options }
        });
    },

    updateChart(data) {
        if (!this.chart) return;
        this.chart.data = data;
        this.chart.update();
    }
};
