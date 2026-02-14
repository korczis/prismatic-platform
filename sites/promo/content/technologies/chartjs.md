+++
title = "Chart.js"
weight = 23
[extra]
category = "frontend"
description = "Simple yet flexible charting library for creating beautiful data visualizations in the browser"
url = "https://www.chartjs.org"
version = "4.4+"
icon = "chartjs"
color = "pink"
+++

## Overview

Chart.js is the primary data visualization library used in the Prismatic Platform for rendering charts, graphs, and visual analytics. It provides a comprehensive set of chart types -- bar, line, doughnut, radar, scatter, and more -- that power the platform's security dashboards, performance [metrics](@/glossary/metrics.md), and intelligence analysis displays.

The Prismatic Platform uses Chart.js for visualizing [security rating](@/glossary/security-rating.md) distributions, agent activity timelines, [OSINT](@/glossary/osint.md) source coverage breakdowns, compliance score comparisons, and real-time performance metrics. Chart.js's responsive design and animation capabilities create polished visualizations that update in real-time through [LiveView](@/technologies/phoenix-liveview.md) hooks -- when a security rating changes or a new agent comes online, the chart animates smoothly to reflect the updated data.

Chart.js's dark mode compatibility and extensive customization options allow it to integrate seamlessly with the platform's [TailwindCSS](@/technologies/tailwindcss.md)-based design system, maintaining visual consistency across all dashboard views. Every chart uses the platform's standard color palette and typography, configured through a shared Chart.js defaults object.

## Key Features

- **8 Chart Types**: Bar, line, doughnut, pie, radar, scatter, bubble, and polar area charts
- **Responsive**: Automatic resizing to fit container dimensions on any screen size
- **Animations**: Smooth transitions and enter/exit animations when data changes
- **Plugins**: Extensible through a plugin system (annotations, zoom, datalabels, streaming)
- **Tooltip System**: Rich, customizable hover tooltips with HTML rendering support
- **Accessibility**: Built-in ARIA support and keyboard navigation for screen reader compatibility
- **Mixed Charts**: Combine multiple chart types on a single canvas for multi-metric views

## Platform Integration

Chart.js renders analytics visualizations across platform dashboards. LiveView hooks manage the chart lifecycle, creating instances on mount and updating data when the server pushes new assigns.

```javascript
// LiveView hook for real-time Chart.js updates
Hooks.SecurityRatingChart = {
    mounted() {
        const ctx = this.el.getContext('2d');
        this.chart = new Chart(ctx, {
            type: 'doughnut',
            data: {
                labels: ['A', 'B', 'C', 'D', 'F'],
                datasets: [{
                    data: JSON.parse(this.el.dataset.ratings),
                    backgroundColor: [
                        '#22c55e', '#3b82f6', '#eab308', '#f97316', '#ef4444'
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
                        labels: { color: '#9ca3af', font: { size: 11 } }
                    }
                }
            }
        });

        this.handleEvent("rating_updated", ({ratings}) => {
            this.chart.data.datasets[0].data = ratings;
            this.chart.update('active');
        });
    },

    destroyed() {
        if (this.chart) this.chart.destroy();
    }
};
```

The [Perimeter EASM](@/apps/prismatic-perimeter.md) dashboard uses a radar chart to visualize security rating breakdowns across categories:

```javascript
// Security breakdown radar chart
new Chart(radarCtx, {
    type: 'radar',
    data: {
        labels: ['SSL/TLS', 'Headers', 'DNS', 'Vulnerabilities', 'Compliance', 'Reputation'],
        datasets: [{
            label: 'Current Score',
            data: [92, 85, 78, 95, 88, 72],
            borderColor: '#3b82f6',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            pointBackgroundColor: '#3b82f6'
        }]
    },
    options: {
        scales: {
            r: {
                beginAtZero: true,
                max: 100,
                grid: { color: '#374151' },
                pointLabels: { color: '#9ca3af' },
                ticks: { display: false }
            }
        }
    }
});
```

## Configuration

Chart.js is loaded via CDN and configured with platform-wide defaults that enforce the dark theme and consistent styling.

```html
<!-- Chart.js loaded via CDN -->
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.1/dist/chart.umd.min.js"></script>

<script>
// Platform-wide Chart.js defaults
Chart.defaults.color = '#9ca3af';
Chart.defaults.borderColor = '#374151';
Chart.defaults.font.family = 'Inter, system-ui, sans-serif';
Chart.defaults.plugins.legend.labels.usePointStyle = true;
</script>
```

## Best Practices

- **Always destroy charts in LiveView `destroyed` hooks** -- orphaned Chart.js instances cause memory leaks in single-page applications
- **Use `update('active')` for smooth transitions** -- calling `update()` without a mode causes jarring full redraws
- **Set `maintainAspectRatio: false`** and control sizing through the container element rather than chart options
- **Use the platform color palette** -- maintain visual consistency by referencing shared color constants
- **Debounce rapid updates** -- when [PubSub](@/glossary/pubsub.md) events arrive faster than the animation duration, batch them to avoid visual stutter

## Related Technologies

- [Three.js](@/technologies/threejs.md) - 3D visualization for network topology and entity graphs
- [Mermaid.js](@/technologies/mermaidjs.md) - Diagram rendering for architecture and flow documentation
- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Server-driven real-time chart data updates
- [Alpine.js](@/technologies/alpinejs.md) - Client-side interaction handling alongside charts

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Dashboard chart rendering across all modules
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security analytics radar and distribution charts
