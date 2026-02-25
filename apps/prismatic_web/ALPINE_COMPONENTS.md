# Advanced Alpine.js Components Documentation

This document provides comprehensive documentation for the advanced Alpine.js components implemented in the Prismatic Platform. These components provide sophisticated interactivity, real-time data visualization, and enhanced user experiences.

## Table of Contents

1. [Overview](#overview)
2. [Installation and Setup](#installation-and-setup)
3. [Core Components](#core-components)
4. [Visualization Components](#visualization-components)
5. [UI Interaction Components](#ui-interaction-components)
6. [Integration with LiveView](#integration-with-liveview)
7. [Examples and Usage](#examples-and-usage)
8. [Troubleshooting](#troubleshooting)

## Overview

The advanced Alpine.js components system includes:

- **Interactive Dashboards** - Real-time metrics with Chart.js integration
- **Advanced Search** - Comprehensive search with filtering and suggestions
- **Data Tables** - Sortable, filterable tables with pagination and export
- **Notifications** - Toast notification system with various types
- **Modals** - Advanced modal system with animations
- **Command Palette** - VS Code-style command interface
- **Context Menus** - Right-click context menus
- **Drag & Drop** - Touch-friendly drag and drop
- **Visualization** - Charts, graphs, heatmaps, and network diagrams
- **Progressive Enhancement** - Responsive design with accessibility

## Installation and Setup

### Prerequisites

The components require the following dependencies:

```javascript
// Core dependencies (already included in app.js)
import Alpine from 'alpinejs'
import Chart from 'chart.js/auto'
import 'd3' // For advanced visualizations
```

### Files Structure

```
apps/prismatic_web/assets/js/
├── advanced_alpine_components.js      # Core interactive components
├── visualization_components.js        # Chart and graph components
├── ui_interaction_components.js       # UI interaction components
└── app.js                            # Main application file

apps/prismatic_web/assets/css/
├── alpine_components.css             # Component styles
└── app.css                          # Main stylesheet
```

## Core Components

### 1. Interactive Dashboard

Real-time dashboard with metrics and charts.

#### Usage

```html
<div x-data="interactiveDashboard({
  datasets: [
    {
      label: 'Operations',
      borderColor: 'rgb(59, 130, 246)',
      backgroundColor: 'rgba(59, 130, 246, 0.1)',
      baseValue: 150,
      variance: 30,
      trend: 0.5
    }
  ]
})">
  <!-- Metrics display -->
  <div class="grid grid-cols-4 gap-6">
    <div class="dashboard-metric-card" :class="{ 'pulse-active': pulseActive }">
      <div class="metric-value" x-text="formatNumber(metrics.totalOperations)"></div>
      <div class="metric-label">Total Operations</div>
    </div>
  </div>

  <!-- Chart container -->
  <div class="chart-container">
    <canvas id="operations-chart"></canvas>
  </div>

  <!-- Controls -->
  <div class="chart-controls">
    <button @click="toggle()" class="chart-button"
            :class="{ active: isRunning, inactive: !isRunning }">
      <span x-text="isRunning ? 'Pause' : 'Start'"></span>
    </button>
    <button @click="clearChart()" class="chart-button inactive">Clear</button>
  </div>
</div>
```

#### API Methods

- `loadInitialData()` - Load dashboard data
- `updateMetrics(data)` - Update metric values
- `toggleAutoRefresh()` - Toggle automatic updates
- `pulseMetric()` - Trigger pulse animation

### 2. Advanced Search

Comprehensive search interface with filtering and suggestions.

#### Usage

```html
<div x-data="advancedSearch()">
  <!-- Search input -->
  <div class="search-container">
    <input x-model="query" @input="search()"
           class="search-input"
           placeholder="Search everything...">
    <div class="search-icon">
      <svg class="h-5 w-5 text-gray-400"><!-- Search icon --></svg>
    </div>
  </div>

  <!-- Filter toggles -->
  <button @click="toggleFilters()" class="form-button">
    Filters
    <span x-show="showFilters">↑</span>
    <span x-show="!showFilters">↓</span>
  </button>

  <!-- Filter panel -->
  <div x-show="showFilters" class="bg-gray-50 rounded-lg p-4">
    <select x-model="filters.category" @change="search()">
      <option value="all">All Categories</option>
      <option value="agents">Agents</option>
      <option value="commands">Commands</option>
    </select>
  </div>

  <!-- Search suggestions -->
  <div x-show="showSuggestions" class="search-suggestions">
    <template x-for="(suggestion, index) in suggestions" :key="index">
      <div @click="selectSuggestion(suggestion)"
           class="search-suggestion"
           :class="{ selected: index === selectedIndex }">
        <span x-text="suggestion.text"></span>
      </div>
    </template>
  </div>

  <!-- Results -->
  <div class="space-y-2">
    <template x-for="result in results" :key="result.id">
      <div class="border rounded-lg p-3">
        <h4 x-text="result.title"></h4>
        <p x-text="result.description"></p>
      </div>
    </template>
  </div>
</div>
```

#### Configuration

```javascript
x-data="advancedSearch({
  searchDelay: 300,           // Debounce delay
  maxSuggestions: 8,          // Max suggestions shown
  minQueryLength: 2,          // Min chars to search
  validationMode: 'real-time' // Validation mode
})"
```

### 3. Data Table

Advanced data table with sorting, filtering, and pagination.

#### Usage

```html
<div x-data="dataTable({
  data: tableData,
  columns: tableColumns,
  sortable: true,
  searchable: true,
  paginated: true,
  perPage: 10
})">
  <!-- Search and filters -->
  <div class="flex justify-between mb-4">
    <input x-model="searchQuery" @input="search()"
           placeholder="Search table..."
           class="form-input">
    <button @click="exportData('csv')" class="form-button">
      Export CSV
    </button>
  </div>

  <!-- Table -->
  <table class="data-table">
    <thead>
      <tr>
        <th>
          <input x-model="selectAll" @change="toggleSelectAll()" type="checkbox">
        </th>
        <template x-for="column in columns" :key="column.key">
          <th class="sortable" @click="sortBy(column)">
            <span x-text="column.label"></span>
            <span x-text="getSortIcon(column)"></span>
          </th>
        </template>
      </tr>
    </thead>
    <tbody>
      <template x-for="(row, index) in paginatedData" :key="row.id">
        <tr>
          <td>
            <input @change="toggleRowSelection(index)" type="checkbox">
          </td>
          <template x-for="column in columns" :key="column.key">
            <td x-html="formatCellValue(getNestedValue(row, column.key), column)">
            </td>
          </template>
        </tr>
      </template>
    </tbody>
  </table>

  <!-- Pagination -->
  <div class="table-pagination">
    <span x-text="`Showing ${(currentPage - 1) * perPage + 1} to ${Math.min(currentPage * perPage, filteredData.length)} of ${filteredData.length} results`"></span>
    <div class="pagination-controls">
      <button @click="prevPage()" :disabled="currentPage === 1">Previous</button>
      <template x-for="page in Array.from({length: totalPages}, (_, i) => i + 1)" :key="page">
        <button @click="goToPage(page)"
                :class="{ active: page === currentPage }"
                x-text="page">
        </button>
      </template>
      <button @click="nextPage()" :disabled="currentPage === totalPages">Next</button>
    </div>
  </div>
</div>
```

#### Column Configuration

```javascript
const columns = [
  {
    key: 'id',
    label: 'ID',
    sortable: true,
    searchable: true,
    width: '100px'
  },
  {
    key: 'name',
    label: 'Name',
    sortable: true,
    formatter: (value) => `<strong>${value}</strong>`
  },
  {
    key: 'status',
    label: 'Status',
    sortable: true,
    filterable: true,
    formatter: (value) => `<span class="badge badge-${value}">${value}</span>`
  }
]
```

## Visualization Components

### 1. Real-time Chart

Chart.js integration with live data updates.

#### Usage

```html
<div x-data="realTimeChart({
  type: 'line',
  canvasId: 'my-chart',
  datasets: [
    {
      label: 'Live Data',
      borderColor: 'rgb(59, 130, 246)',
      backgroundColor: 'rgba(59, 130, 246, 0.1)',
      baseValue: 100,
      variance: 20
    }
  ],
  maxDataPoints: 20,
  updateInterval: 2000
})">
  <!-- Chart controls -->
  <div class="chart-controls">
    <button @click="toggle()" :class="{ active: isRunning }">
      <span x-text="isRunning ? 'Pause' : 'Start'"></span>
    </button>
    <button @click="clearChart()">Clear</button>
    <button @click="downloadChart('png')">Download</button>
  </div>

  <!-- Chart container -->
  <div class="chart-container">
    <canvas :id="canvasId"></canvas>
  </div>
</div>
```

### 2. Network Graph

Interactive network visualization using D3.js.

#### Usage

```html
<div x-data="networkGraph({
  containerId: 'network-container',
  nodes: graphNodes,
  edges: graphEdges,
  forceStrength: -300,
  linkDistance: 100
})">
  <!-- Graph controls -->
  <div class="flex space-x-2 mb-4">
    <button @click="fitToView()">Fit to View</button>
    <button @click="restartSimulation()">Restart</button>
    <button @click="toggle()">
      <span x-text="isRunning ? 'Pause' : 'Resume'"></span>
    </button>
  </div>

  <!-- Graph container -->
  <div :id="containerId" class="w-full h-96 border rounded-lg"></div>

  <!-- Node info panel -->
  <div x-show="selectedNode" class="mt-4 p-4 bg-gray-50 rounded-lg">
    <h3 x-text="selectedNode?.label || selectedNode?.id"></h3>
    <p x-text="selectedNode?.description"></p>
  </div>
</div>
```

### 3. Heatmap

Data heatmap with interactive tooltips.

#### Usage

```html
<div x-data="heatmapChart({
  containerId: 'heatmap-container',
  data: heatmapData,
  colorScheme: 'blues'
})">
  <!-- Heatmap controls -->
  <div class="flex space-x-2 mb-4">
    <select x-model="colorScheme" @change="updateColorScheme($event.target.value)">
      <option value="blues">Blues</option>
      <option value="reds">Reds</option>
      <option value="greens">Greens</option>
      <option value="viridis">Viridis</option>
    </select>
    <button @click="exportSVG()">Export SVG</button>
  </div>

  <!-- Heatmap container -->
  <div :id="containerId" class="w-full h-96"></div>
</div>
```

## UI Interaction Components

### 1. Notification System

Toast notifications with various types and animations.

#### Usage

```html
<div x-data="notificationSystem()" :class="getContainerClasses()">
  <template x-for="notification in notifications" :key="notification.id">
    <div :class="getNotificationClasses(notification)"
         x-transition:enter="animate-slide-in-right"
         x-transition:leave="animate-slide-out-right">
      <div class="flex items-start">
        <div class="flex-shrink-0">
          <span :class="getIconClasses(notification)" x-text="getIcon(notification)"></span>
        </div>
        <div class="ml-3">
          <p class="font-medium" x-text="notification.title"></p>
          <p class="text-sm" x-text="notification.message"></p>
        </div>
        <button @click="remove(notification.id)" class="ml-4">×</button>
      </div>
      <!-- Progress bar for timed notifications -->
      <div x-show="!notification.persistent && notification.duration > 0"
           class="notification-progress"
           :style="{ width: notification.progress + '%' }"></div>
    </div>
  </template>
</div>
```

#### JavaScript API

```javascript
// Show notifications
$store.notifications.success('Operation completed!');
$store.notifications.error('Something went wrong!', 'Error');
$store.notifications.warning('Please review your input');
$store.notifications.info('New features available');

// Show with custom options
$store.notifications.show({
  type: 'success',
  title: 'Custom Notification',
  message: 'This is a custom message',
  duration: 8000,
  persistent: false,
  actions: [
    {
      label: 'Action',
      handler: (notification) => console.log('Action clicked'),
      dismiss: true
    }
  ]
});
```

### 2. Command Palette

VS Code-style command interface.

#### Usage

```html
<div x-data="commandPalette()">
  <!-- Trigger button -->
  <button @click="open()" class="form-button">
    Open Command Palette
    <kbd class="ml-2 text-xs border rounded px-1">⌘K</kbd>
  </button>

  <!-- Command palette modal -->
  <div x-show="isOpen" class="command-palette">
    <div class="command-palette-backdrop" @click="close()"></div>
    <div class="command-palette-panel">
      <!-- Search input -->
      <input x-model="query" @input="filterCommands()"
             @keydown.escape="close()"
             @keydown.arrow-down.prevent="selectNext()"
             @keydown.arrow-up.prevent="selectPrev()"
             @keydown.enter.prevent="executeSelected()"
             placeholder="Type a command..."
             class="command-palette-input">

      <!-- Command results -->
      <div class="command-palette-results">
        <template x-for="(command, index) in filteredCommands" :key="command.id">
          <div @click="executeCommand(command)"
               :class="{ selected: index === selectedIndex }"
               class="command-palette-item">
            <span class="command-palette-item-icon" x-text="command.icon"></span>
            <div class="command-palette-item-content">
              <div class="command-palette-item-name" x-text="command.name"></div>
              <div class="command-palette-item-description" x-text="command.description"></div>
            </div>
            <span class="command-palette-item-category" x-text="command.category"></span>
          </div>
        </template>
      </div>
    </div>
  </div>
</div>
```

### 3. Context Menu

Right-click context menus.

#### Usage

```html
<div x-data="contextMenu()">
  <!-- Context menu trigger -->
  <div @contextmenu.prevent="show($event, menuItems)"
       class="p-4 border rounded">
    Right-click me for context menu
  </div>

  <!-- Context menu -->
  <div x-show="isVisible" :style="getMenuStyle()" class="context-menu">
    <template x-for="item in items" :key="item.label">
      <div x-show="isItemVisible(item)">
        <div x-show="item.type === 'separator'" class="context-menu-separator"></div>
        <button x-show="item.type !== 'separator'"
                @click="executeAction(item)"
                :disabled="isItemDisabled(item)"
                class="context-menu-item">
          <span x-show="item.icon" class="context-menu-icon" x-text="item.icon"></span>
          <span x-text="item.label"></span>
        </button>
      </div>
    </template>
  </div>
</div>

<script>
  const menuItems = [
    { label: 'Copy', icon: '📋', action: (target) => navigator.clipboard.writeText(target.textContent) },
    { label: 'Edit', icon: '✏️', action: (target) => console.log('Edit:', target) },
    { type: 'separator' },
    { label: 'Delete', icon: '🗑️', action: (target) => target.remove(), disabled: (target) => target.dataset.protected === 'true' }
  ];
</script>
```

### 4. Advanced Modal System

Feature-rich modal system with animations and configurations.

#### Usage

```html
<div x-data="advancedModal({
  title: 'Confirmation',
  size: 'md',
  closeOnOverlay: true,
  closeOnEscape: true,
  animationIn: 'fadeInScale',
  animationOut: 'fadeOutScale'
})">
  <!-- Modal trigger -->
  <button @click="open()" class="form-button">Open Modal</button>

  <!-- Modal -->
  <div x-show="isOpen" class="modal-backdrop" :class="{ blur: backdrop === 'blur' }">
    <div class="modal-container" :style="{ zIndex: zIndex }">
      <div class="modal-panel" :class="getModalClasses().modal" :class="getAnimationClass()">
        <!-- Header -->
        <div class="modal-header" x-show="showCloseButton || title">
          <h3 class="modal-title" x-text="title"></h3>
          <button x-show="showCloseButton" @click="close()">×</button>
        </div>

        <!-- Body -->
        <div class="modal-body">
          <div x-show="content" x-text="content"></div>
          <div x-show="htmlContent" x-html="htmlContent"></div>
          <div x-show="component" x-component="component"></div>
        </div>

        <!-- Footer -->
        <div class="modal-footer">
          <button @click="close()" class="form-button secondary">Cancel</button>
          <button class="form-button">Confirm</button>
        </div>
      </div>
    </div>
  </div>
</div>
```

### 5. Drag and Drop

Touch-friendly drag and drop system.

#### Usage

```html
<div x-data="dragAndDrop()">
  <!-- Draggable items -->
  <div class="grid grid-cols-2 gap-4 mb-8">
    <div class="border rounded p-4">
      <h3 class="font-medium mb-2">Available Items</h3>
      <div draggable="true"
           data-drag-id="item1"
           data-drag-type="task"
           class="p-2 mb-2 bg-blue-100 rounded cursor-move">
        Task 1
      </div>
      <div draggable="true"
           data-drag-id="item2"
           data-drag-type="task"
           class="p-2 mb-2 bg-blue-100 rounded cursor-move">
        Task 2
      </div>
    </div>

    <!-- Drop zones -->
    <div class="border rounded p-4">
      <h3 class="font-medium mb-2">Drop Zone</h3>
      <div data-drop-zone
           data-accept-types="task"
           data-drop-type="append"
           class="drop-zone">
        Drop tasks here
      </div>
    </div>
  </div>
</div>
```

### 6. Progressive Enhancement Manager

Detect capabilities and adapt the UI accordingly.

#### Usage

```html
<div x-data="progressiveEnhancement()">
  <!-- Feature detection results -->
  <div class="grid grid-cols-3 gap-4">
    <div class="p-4 border rounded">
      <h3 class="font-medium">Device Info</h3>
      <p>Type: <span x-text="device.type"></span></p>
      <p>OS: <span x-text="device.os"></span></p>
      <p>Touch: <span x-text="device.touchSupport ? 'Yes' : 'No'"></span></p>
    </div>

    <div class="p-4 border rounded">
      <h3 class="font-medium">Features</h3>
      <p>Local Storage: <span x-text="features.localStorage ? 'Yes' : 'No'"></span></p>
      <p>WebSockets: <span x-text="features.webSockets ? 'Yes' : 'No'"></span></p>
      <p>Service Worker: <span x-text="features.serviceWorker ? 'Yes' : 'No'"></span></p>
    </div>

    <div class="p-4 border rounded">
      <h3 class="font-medium">Preferences</h3>
      <p>Reduced Motion: <span x-text="preferences.reducedMotion ? 'Yes' : 'No'"></span></p>
      <p>Dark Mode: <span x-text="preferences.darkMode ? 'Yes' : 'No'"></span></p>
      <p>High Contrast: <span x-text="preferences.highContrast ? 'Yes' : 'No'"></span></p>
    </div>
  </div>

  <!-- Adaptive content based on capabilities -->
  <div x-show="isFeatureSupported('notifications')" class="mt-4">
    <button @click="requestNotificationPermission()" class="form-button">
      Enable Notifications
    </button>
  </div>
</div>
```

## Integration with LiveView

### Sending Data from LiveView to Alpine.js

```elixir
# In LiveView
def handle_event("update_metrics", _params, socket) do
  metrics = get_current_metrics()

  socket = push_event(socket, "metrics-update", %{metrics: metrics})
  {:noreply, socket}
end
```

```javascript
// Listen for LiveView events in Alpine.js
document.addEventListener('phx:metrics-update', (event) => {
  const dashboard = document.querySelector('[x-data*="interactiveDashboard"]');
  if (dashboard) {
    dashboard._x_dataStack[0].updateMetrics(event.detail.metrics);
  }
});
```

### Sending Data from Alpine.js to LiveView

```javascript
// In Alpine.js component
this.$dispatch('chart-data-selected', {
  dataPoint: selectedData,
  timestamp: new Date()
});
```

```elixir
# In LiveView template
<div x-data="myChart()" @chart-data-selected="$wire.handle_chart_selection($event.detail)">
```

```elixir
# In LiveView module
def handle_event("handle_chart_selection", %{"dataPoint" => data}, socket) do
  # Process the selected chart data
  {:noreply, socket}
end
```

## Examples and Usage

### Complete Interactive Dashboard Example

See `/interactive-dashboard` route for a complete implementation showing:

- Real-time metrics updates
- Interactive charts with Chart.js
- Command palette integration
- Context menus
- Notification system
- Progressive enhancement

### Data Table Demo

See `/data-table-demo` route for a comprehensive example featuring:

- 100 sample records with realistic data
- Multi-column sorting and filtering
- Pagination with configurable page sizes
- Bulk actions with selection
- Export functionality (CSV, JSON, Excel)
- Responsive design

### Key Files

- **LiveView**: `apps/prismatic_web/lib/prismatic_web/live/interactive_dashboard_live.ex`
- **Template**: `apps/prismatic_web/lib/prismatic_web/live/interactive_dashboard_live.html.heex`
- **Data Table LiveView**: `apps/prismatic_web/lib/prismatic_web/live/data_table_demo_live.ex`
- **Data Table Template**: `apps/prismatic_web/lib/prismatic_web/live/data_table_demo_live.html.heex`

## Troubleshooting

### Common Issues

#### 1. Alpine.js Components Not Initializing

**Problem**: Components don't load or initialize properly.

**Solution**:
- Ensure Alpine.js is loaded after the DOM is ready
- Check browser console for JavaScript errors
- Verify all component files are imported in `app.js`

```javascript
// app.js - ensure proper loading order
import Alpine from 'alpinejs'
import './advanced_alpine_components'
import './visualization_components'
import './ui_interaction_components'

Alpine.start()
```

#### 2. Charts Not Rendering

**Problem**: Chart.js charts are blank or not displaying.

**Solution**:
- Ensure Chart.js is loaded globally before components
- Verify canvas element exists with correct ID
- Check data format matches Chart.js expectations

```javascript
// Ensure Chart.js is available
window.Chart = Chart;
```

#### 3. Styles Not Applied

**Problem**: Component styles are missing or incorrect.

**Solution**:
- Verify `alpine_components.css` is imported in `app.css`
- Check TailwindCSS classes are properly included
- Ensure CSS build process includes all files

#### 4. LiveView Integration Issues

**Problem**: Data doesn't sync between LiveView and Alpine.js.

**Solution**:
- Use proper event dispatching and listening
- Ensure JSON encoding for complex data structures
- Check Phoenix PubSub topic subscriptions

```elixir
# Proper JSON encoding in templates
<%= raw(Jason.encode!(@data)) %>
```

#### 5. Performance Issues

**Problem**: Components are slow or cause browser lag.

**Solution**:
- Enable performance mode for large datasets
- Use debouncing for frequent updates
- Implement virtual scrolling for large lists

```javascript
// Enable performance optimizations
preferredBucketSize: 50,
updateInterval: Math.max(1000, dataSize / 10),
maxDataPoints: 100
```

### Debugging Tips

1. **Console Logging**: Enable debug mode for verbose logging
2. **Alpine DevTools**: Use Alpine.js browser extension
3. **Performance Monitoring**: Use browser dev tools to profile
4. **Event Tracing**: Log all dispatched and received events

```javascript
// Enable debugging
Alpine.data('myComponent', () => ({
  debug: true,

  init() {
    if (this.debug) {
      console.log('Component initialized:', this);
    }
  }
}));
```

## Best Practices

### Performance

- Use `x-show` instead of `x-if` for frequently toggled elements
- Implement virtual scrolling for large data sets
- Debounce user input handlers
- Use `Alpine.store()` for global state management

### Accessibility

- Ensure proper ARIA labels and roles
- Support keyboard navigation
- Respect `prefers-reduced-motion`
- Provide alternative content for screen readers

### Code Organization

- Keep component logic focused and modular
- Use consistent naming conventions
- Document complex interactions
- Test across different devices and browsers

### Security

- Sanitize user input before displaying
- Avoid using `innerHTML` with untrusted content
- Validate data from external sources
- Use CSP headers to prevent XSS attacks

## Contributing

When adding new components:

1. Follow the existing component structure
2. Add comprehensive documentation
3. Include usage examples
4. Add CSS styles to `alpine_components.css`
5. Update this documentation
6. Create tests for component functionality

For questions or issues, refer to the main platform documentation or create an issue in the project repository.