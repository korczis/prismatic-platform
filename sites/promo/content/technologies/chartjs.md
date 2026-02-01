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

Chart.js is the primary data visualization library used in the Prismatic Platform for rendering charts, graphs, and visual analytics. It provides a comprehensive set of chart types -- bar, line, doughnut, radar, scatter, and more -- that power the platform's security dashboards, performance metrics, and intelligence analysis displays.

The Prismatic Platform uses Chart.js for visualizing security ratings distribution, agent activity timelines, OSINT source coverage, compliance score breakdowns, and real-time performance metrics. Chart.js's responsive design and animation capabilities create polished visualizations that update in real-time through LiveView hooks.

Chart.js's dark mode compatibility and extensive customization options allow it to integrate seamlessly with the platform's TailwindCSS-based design system, maintaining visual consistency across all dashboard views.

## Key Features

- **8 Chart Types**: Bar, line, doughnut, pie, radar, scatter, bubble, polar area
- **Responsive**: Automatic resizing with container
- **Animations**: Smooth transitions and enter/exit animations
- **Plugins**: Extensible through plugin system (annotations, zoom, datalabels)
- **Tooltip System**: Rich, customizable hover tooltips
- **Accessibility**: Built-in ARIA support and keyboard navigation

## Platform Integration

Chart.js renders analytics visualizations across platform dashboards.

```javascript
// Security rating distribution chart
new Chart(ctx, {
    type: 'doughnut',
    data: {
        labels: ['Czech', 'Global', 'EU', 'Sanctions'],
        datasets: [{
            data: [45, 38, 25, 13],
            backgroundColor: ['#3b82f6', '#8b5cf6', '#eab308', '#ef4444'],
            borderWidth: 0
        }]
    },
    options: {
        responsive: true,
        plugins: {
            legend: {
                position: 'bottom',
                labels: { color: '#9ca3af', font: { size: 11 } }
            }
        }
    }
});
```

## Configuration

```html
<!-- Chart.js loaded via CDN -->
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.1/dist/chart.umd.min.js">
</script>
```

## Related Technologies

- [Three.js](@/technologies/threejs.md) - 3D visualization companion
- [Mermaid.js](@/technologies/mermaidjs.md) - Diagram rendering
- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Real-time chart updates

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Dashboard chart rendering
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security analytics charts
