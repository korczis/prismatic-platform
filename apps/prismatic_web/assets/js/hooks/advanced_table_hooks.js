/**
 * Advanced Table Hooks for Prismatic Labs
 *
 * Phoenix LiveView hooks for advanced table functionality:
 * - AdvancedTable: Main table system with virtual scrolling
 * - DataChart: Chart.js integration for data visualization
 * - DataGrid: Grid view with card-based layout
 * - TableExport: Export functionality
 * - TableCollaboration: Real-time collaboration features
 */

import Chart from 'chart.js/auto';
import { AdvancedTableSystem } from '../advanced_table_system.js';

// Advanced Table Hook
const AdvancedTable = {
  mounted() {
    this.tableSystem = new AdvancedTableSystem(this.el, {
      virtualScrolling: true,
      enableResize: true,
      enableReorder: true,
      enableInlineEdit: true,
      enableFiltering: true,
      enableSorting: true,
      enableExport: true,
      enableCollaboration: false,
      enableKeyboardShortcuts: true,
      maxRows: 50000
    });

    // Initialize with data from LiveView
    const columns = JSON.parse(this.el.dataset.columns || '[]');
    const data = JSON.parse(this.el.dataset.data || '[]');
    const settings = JSON.parse(this.el.dataset.settings || '{}');

    this.tableSystem.setData(data, columns);
    this.setupLiveViewIntegration();
    this.setupPerformanceMonitoring();
  },

  updated() {
    // Update table when LiveView assigns change
    const columns = JSON.parse(this.el.dataset.columns || '[]');
    const data = JSON.parse(this.el.dataset.data || '[]');
    const settings = JSON.parse(this.el.dataset.settings || '{}');

    this.tableSystem.setData(data, columns);
    this.updateTableSettings(settings);
  },

  destroyed() {
    if (this.tableSystem) {
      this.tableSystem.destroy();
    }

    if (this.performanceMonitor) {
      clearInterval(this.performanceMonitor);
    }
  },

  setupLiveViewIntegration() {
    // Listen for LiveView events
    this.handleEvent("new_data_row", (data) => {
      this.tableSystem.addRows([data.row]);
    });

    this.handleEvent("update_data_row", (data) => {
      this.tableSystem.updateRow(data.index, data.row);
    });

    this.handleEvent("delete_data_rows", (data) => {
      this.tableSystem.deleteRows(data.indices);
    });

    this.handleEvent("download_file", (data) => {
      this.downloadFile(data.path, data.format);
    });

    // Send events back to LiveView
    this.tableSystem.onSearch = (query) => {
      this.pushEvent("search_data", { query });
    };

    this.tableSystem.onSort = (column, direction) => {
      this.pushEvent("sort_column", { column, direction });
    };

    this.tableSystem.onSelectionChange = (selectedIndices) => {
      this.pushEvent("select_rows", { indices: Array.from(selectedIndices) });
    };

    this.tableSystem.onCellEdit = (rowIndex, columnId, value) => {
      this.pushEvent("edit_cell", { row: rowIndex, column: columnId, value });
    };

    this.tableSystem.onExport = (format) => {
      this.pushEvent("export_data", { format });
    };

    this.tableSystem.onColumnsChange = (columns) => {
      this.pushEvent("update_columns", { columns });
    };
  },

  setupPerformanceMonitoring() {
    // Monitor performance and memory usage
    this.performanceStats = {
      lastRenderTime: 0,
      avgRenderTime: 0,
      renderCount: 0,
      memoryUsage: 0
    };

    this.performanceMonitor = setInterval(() => {
      this.updatePerformanceStats();
    }, 1000);

    // Hook into table system performance events
    this.tableSystem.onRenderComplete = (renderTime) => {
      this.performanceStats.renderCount++;
      this.performanceStats.lastRenderTime = renderTime;
      this.performanceStats.avgRenderTime =
        (this.performanceStats.avgRenderTime * (this.performanceStats.renderCount - 1) + renderTime) /
        this.performanceStats.renderCount;
    };
  },

  updatePerformanceStats() {
    if (performance.memory) {
      this.performanceStats.memoryUsage = Math.round(performance.memory.usedJSHeapSize / 1024 / 1024);
    }

    // Send stats back to LiveView if needed
    this.pushEvent("performance_stats", this.performanceStats);
  },

  updateTableSettings(settings) {
    if (this.tableSystem) {
      this.tableSystem.updateSettings(settings);
    }
  },

  downloadFile(path, format) {
    // Handle file download
    const link = document.createElement('a');
    link.href = path;
    link.download = `table_export.${format}`;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  }
};

// Data Chart Hook
const DataChart = {
  mounted() {
    this.initChart();
    this.setupEventListeners();
  },

  updated() {
    this.updateChart();
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initChart() {
    const canvas = this.el.querySelector('#chart-canvas');
    if (!canvas) return;

    const config = JSON.parse(this.el.dataset.config || '{}');
    const data = JSON.parse(this.el.dataset.data || '[]');

    const ctx = canvas.getContext('2d');

    this.chart = new Chart(ctx, {
      type: config.type || 'line',
      data: this.processDataForChart(data, config),
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: 'Data Analysis Chart',
            color: '#e5e7eb'
          },
          legend: {
            labels: {
              color: '#e5e7eb'
            }
          }
        },
        scales: {
          x: {
            grid: {
              color: '#374151'
            },
            ticks: {
              color: '#9ca3af'
            }
          },
          y: {
            grid: {
              color: '#374151'
            },
            ticks: {
              color: '#9ca3af'
            }
          }
        },
        onClick: (event, elements) => {
          if (elements.length > 0) {
            this.handleChartClick(event, elements);
          }
        }
      }
    });
  },

  updateChart() {
    if (!this.chart) {
      this.initChart();
      return;
    }

    const config = JSON.parse(this.el.dataset.config || '{}');
    const data = JSON.parse(this.el.dataset.data || '[]');

    this.chart.data = this.processDataForChart(data, config);
    this.chart.update('none');
  },

  processDataForChart(data, config) {
    if (!data || data.length === 0) {
      return {
        labels: [],
        datasets: [{
          label: 'No Data',
          data: [],
          borderColor: '#3b82f6',
          backgroundColor: 'rgba(59, 130, 246, 0.1)'
        }]
      };
    }

    // Process data based on chart configuration
    switch (config.type) {
      case 'line':
      case 'bar':
        return this.processTimeSeriesData(data, config);
      case 'pie':
      case 'doughnut':
        return this.processCategoricalData(data, config);
      case 'scatter':
        return this.processScatterData(data, config);
      default:
        return this.processTimeSeriesData(data, config);
    }
  },

  processTimeSeriesData(data, config) {
    // Group data by time periods
    const groupedData = new Map();

    data.forEach(row => {
      const timestamp = row.timestamp || row.created_at || row.date;
      if (!timestamp) return;

      const date = new Date(timestamp);
      const dateKey = date.toLocaleDateString();

      if (!groupedData.has(dateKey)) {
        groupedData.set(dateKey, 0);
      }
      groupedData.set(dateKey, groupedData.get(dateKey) + 1);
    });

    const sortedEntries = Array.from(groupedData.entries()).sort((a, b) => new Date(a[0]) - new Date(b[0]));

    return {
      labels: sortedEntries.map(([date]) => date),
      datasets: [{
        label: 'Count',
        data: sortedEntries.map(([, count]) => count),
        borderColor: '#3b82f6',
        backgroundColor: 'rgba(59, 130, 246, 0.1)',
        tension: 0.1
      }]
    };
  },

  processCategoricalData(data, config) {
    // Group by categories
    const categories = new Map();
    const categoryField = config.group_by || 'category';

    data.forEach(row => {
      const category = row[categoryField] || 'Unknown';
      categories.set(category, (categories.get(category) || 0) + 1);
    });

    const sortedEntries = Array.from(categories.entries()).sort((a, b) => b[1] - a[1]);

    const colors = [
      '#3b82f6', '#ef4444', '#10b981', '#f59e0b', '#8b5cf6',
      '#06b6d4', '#84cc16', '#f97316', '#ec4899', '#6366f1'
    ];

    return {
      labels: sortedEntries.map(([category]) => category),
      datasets: [{
        data: sortedEntries.map(([, count]) => count),
        backgroundColor: colors.slice(0, sortedEntries.length),
        borderColor: '#1f2937',
        borderWidth: 1
      }]
    };
  },

  processScatterData(data, config) {
    const xField = config.x_axis || 'x';
    const yField = config.y_axis || 'y';

    const scatterData = data
      .filter(row => row[xField] !== null && row[yField] !== null)
      .map(row => ({
        x: parseFloat(row[xField]) || 0,
        y: parseFloat(row[yField]) || 0
      }));

    return {
      datasets: [{
        label: 'Data Points',
        data: scatterData,
        backgroundColor: 'rgba(59, 130, 246, 0.6)',
        borderColor: '#3b82f6'
      }]
    };
  },

  setupEventListeners() {
    // Add chart interaction events
    this.el.addEventListener('update_chart_config', (event) => {
      this.updateChart();
    });
  },

  handleChartClick(event, elements) {
    const element = elements[0];
    if (!element) return;

    const dataIndex = element.index;
    const datasetIndex = element.datasetIndex;

    // Send click event back to LiveView
    this.pushEvent("chart_click", {
      dataIndex,
      datasetIndex,
      value: this.chart.data.datasets[datasetIndex].data[dataIndex]
    });
  }
};

// Data Grid Hook
const DataGrid = {
  mounted() {
    this.renderGrid();
    this.setupGridEvents();
  },

  updated() {
    this.renderGrid();
  },

  renderGrid() {
    const data = JSON.parse(this.el.dataset.data || '[]');
    const columns = JSON.parse(this.el.dataset.columns || '[]');

    // Clear existing content safely
    while (this.el.firstChild) {
      this.el.removeChild(this.el.firstChild);
    }

    if (!data || data.length === 0) {
      this.renderEmptyState();
      return;
    }

    // Render grid items
    data.slice(0, 100).forEach((item, index) => {
      const card = this.createGridCard(item, columns, index);
      this.el.appendChild(card);
    });

    // Add pagination if needed
    if (data.length > 100) {
      this.addPagination(data.length);
    }
  },

  createGridCard(item, columns, index) {
    const card = document.createElement('div');
    card.className = 'bg-gray-800 border border-gray-700 rounded-lg p-4 hover:bg-gray-750 transition-colors cursor-pointer';
    card.setAttribute('data-index', index);

    // Card header
    const header = document.createElement('div');
    header.className = 'flex items-center justify-between mb-3';

    const title = document.createElement('h4');
    title.className = 'text-sm font-medium text-white truncate';
    title.textContent = `Item ${index + 1}`;

    const actions = document.createElement('div');
    actions.className = 'flex items-center space-x-1';

    // Edit button with safe SVG creation
    const editBtn = document.createElement('button');
    editBtn.className = 'p-1 text-gray-400 hover:text-white rounded';

    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('class', 'w-4 h-4');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('viewBox', '0 0 24 24');

    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('stroke-linecap', 'round');
    path.setAttribute('stroke-linejoin', 'round');
    path.setAttribute('stroke-width', '2');
    path.setAttribute('d', 'M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z');

    svg.appendChild(path);
    editBtn.appendChild(svg);

    editBtn.onclick = (e) => {
      e.stopPropagation();
      this.editGridItem(index);
    };

    actions.appendChild(editBtn);
    header.appendChild(title);
    header.appendChild(actions);

    // Card content
    const content = document.createElement('div');
    content.className = 'space-y-2';

    // Show first few columns
    const visibleColumns = columns.slice(0, 4);
    visibleColumns.forEach(column => {
      const field = document.createElement('div');
      field.className = 'flex justify-between text-sm';

      const label = document.createElement('span');
      label.className = 'text-gray-400 truncate';
      label.textContent = column.title + ':';

      const value = document.createElement('span');
      value.className = 'text-white truncate ml-2';
      value.textContent = this.formatGridValue(item[column.id], column.type);

      field.appendChild(label);
      field.appendChild(value);
      content.appendChild(field);
    });

    // Card footer (if more columns)
    if (columns.length > 4) {
      const footer = document.createElement('div');
      footer.className = 'mt-3 pt-2 border-t border-gray-700';

      const moreInfo = document.createElement('span');
      moreInfo.className = 'text-xs text-gray-500';
      moreInfo.textContent = `+${columns.length - 4} more fields`;

      footer.appendChild(moreInfo);
      card.appendChild(footer);
    }

    card.appendChild(header);
    card.appendChild(content);

    // Click handler
    card.onclick = () => {
      this.selectGridItem(index);
    };

    return card;
  },

  formatGridValue(value, type) {
    if (value === null || value === undefined) {
      return '—';
    }

    switch (type) {
      case 'number':
        return parseFloat(value).toLocaleString();
      case 'date':
        return new Date(value).toLocaleDateString();
      case 'datetime':
        return new Date(value).toLocaleString();
      case 'boolean':
        return value ? '✓' : '✗';
      case 'json':
        return '[Object]';
      default:
        const str = String(value);
        return str.length > 30 ? str.substring(0, 27) + '...' : str;
    }
  },

  renderEmptyState() {
    const emptyDiv = document.createElement('div');
    emptyDiv.className = 'col-span-full flex flex-col items-center justify-center py-12 text-gray-400';

    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('class', 'w-12 h-12 mb-4');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('viewBox', '0 0 24 24');

    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('stroke-linecap', 'round');
    path.setAttribute('stroke-linejoin', 'round');
    path.setAttribute('stroke-width', '2');
    path.setAttribute('d', 'M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z');

    svg.appendChild(path);

    const title = document.createElement('h3');
    title.className = 'text-lg font-medium mb-2';
    title.textContent = 'No Data Available';

    const description = document.createElement('p');
    description.className = 'text-sm text-center max-w-sm';
    description.textContent = 'Load a dataset or import data from OSINT tools to view in grid format.';

    emptyDiv.appendChild(svg);
    emptyDiv.appendChild(title);
    emptyDiv.appendChild(description);

    this.el.appendChild(emptyDiv);
  },

  setupGridEvents() {
    // Add keyboard navigation
    this.el.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        const focusedCard = e.target.closest('[data-index]');
        if (focusedCard) {
          const index = parseInt(focusedCard.dataset.index);
          this.selectGridItem(index);
        }
      }
    });
  },

  selectGridItem(index) {
    // Highlight selected item
    this.el.querySelectorAll('[data-index]').forEach(card => {
      card.classList.remove('ring-2', 'ring-blue-500');
    });

    const selectedCard = this.el.querySelector(`[data-index="${index}"]`);
    if (selectedCard) {
      selectedCard.classList.add('ring-2', 'ring-blue-500');
    }

    // Send selection to LiveView
    this.pushEvent("grid_item_selected", { index });
  },

  editGridItem(index) {
    this.pushEvent("grid_item_edit", { index });
  },

  addPagination(totalItems) {
    const pagination = document.createElement('div');
    pagination.className = 'col-span-full mt-6 flex items-center justify-center';

    const paginationInfo = document.createElement('span');
    paginationInfo.className = 'text-sm text-gray-400';
    paginationInfo.textContent = `Showing 100 of ${totalItems} items`;

    pagination.appendChild(paginationInfo);
    this.el.appendChild(pagination);
  }
};

// Table Export Hook
const TableExport = {
  mounted() {
    this.setupExportHandlers();
  },

  setupExportHandlers() {
    this.handleEvent("export_ready", (data) => {
      this.downloadExport(data);
    });

    this.handleEvent("export_progress", (data) => {
      this.updateExportProgress(data.progress);
    });
  },

  downloadExport(data) {
    const blob = new Blob([data.content], { type: data.mimeType });
    const url = window.URL.createObjectURL(blob);

    const link = document.createElement('a');
    link.href = url;
    link.download = data.filename;
    document.body.appendChild(link);
    link.click();

    document.body.removeChild(link);
    window.URL.revokeObjectURL(url);
  },

  updateExportProgress(progress) {
    // Show export progress if UI element exists
    const progressElement = document.querySelector('#export-progress');
    if (progressElement) {
      progressElement.style.width = `${progress}%`;
    }
  }
};

// Table Collaboration Hook
const TableCollaboration = {
  mounted() {
    this.cursors = new Map();
    this.setupCollaboration();
  },

  destroyed() {
    this.cleanup();
  },

  setupCollaboration() {
    this.handleEvent("collaboration_cursor", (data) => {
      this.updateCursor(data);
    });

    this.handleEvent("collaboration_selection", (data) => {
      this.updateSelection(data);
    });

    this.handleEvent("collaboration_edit", (data) => {
      this.showEdit(data);
    });

    // Track local cursor and send to other users
    this.el.addEventListener('mousemove', this.debounce((e) => {
      const rect = this.el.getBoundingClientRect();
      const x = ((e.clientX - rect.left) / rect.width) * 100;
      const y = ((e.clientY - rect.top) / rect.height) * 100;

      this.pushEvent("cursor_move", { x, y });
    }, 100));
  },

  updateCursor(data) {
    let cursor = this.cursors.get(data.userId);

    if (!cursor) {
      cursor = this.createCursor(data.user);
      this.cursors.set(data.userId, cursor);
      this.el.appendChild(cursor);
    }

    cursor.style.left = `${data.x}%`;
    cursor.style.top = `${data.y}%`;
  },

  createCursor(user) {
    const cursor = document.createElement('div');
    cursor.className = 'absolute pointer-events-none z-50 transition-all duration-100';

    const cursorContainer = document.createElement('div');
    cursorContainer.className = 'relative';

    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('class', `w-5 h-5 text-${user.color}-500`);
    svg.setAttribute('fill', 'currentColor');
    svg.setAttribute('viewBox', '0 0 24 24');

    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('d', 'M13.64 21.97c-.16-.3-.26-.64-.26-1.02V11.31l6.05-5.04c.78-.65.78-1.83 0-2.48-.65-.54-1.6-.54-2.25 0L10.2 9.27c-.26.22-.4.54-.4.89v9.79c0 .38-.1.72-.26 1.02-.45.85-1.52 1.19-2.4.76l-1.4-.69c-.88-.43-1.23-1.5-.78-2.35.16-.3.4-.56.7-.74l.7-.34V7.27c0-.89.36-1.73 1.01-2.35L14.86.54c1.3-1.08 3.24-1.08 4.54 0s1.3 2.83 0 3.91l-5.4 4.5v9.79c0 .65-.13 1.29-.36 1.87-.45.85-1.52 1.19-2.4.76l-1.4-.69c-.88-.43-1.23-1.5-.78-2.35z');

    svg.appendChild(path);

    const label = document.createElement('div');
    label.className = `absolute top-5 left-2 bg-${user.color}-500 text-white text-xs px-2 py-1 rounded whitespace-nowrap`;
    label.textContent = user.name;

    cursorContainer.appendChild(svg);
    cursorContainer.appendChild(label);
    cursor.appendChild(cursorContainer);

    return cursor;
  },

  updateSelection(data) {
    // Show collaborative selection highlights
    this.clearSelections(data.userId);

    data.cells.forEach(cellId => {
      const cell = this.el.querySelector(`[data-cell-id="${cellId}"]`);
      if (cell) {
        cell.classList.add(`border-${data.user.color}-400`, 'border-2');
      }
    });
  },

  showEdit(data) {
    // Show real-time editing indicator
    const cell = this.el.querySelector(`[data-cell-id="${data.cellId}"]`);
    if (cell) {
      const indicator = document.createElement('div');
      indicator.className = `absolute top-0 right-0 w-2 h-2 bg-${data.user.color}-500 rounded-full`;
      cell.style.position = 'relative';
      cell.appendChild(indicator);

      setTimeout(() => {
        if (indicator.parentNode) {
          indicator.parentNode.removeChild(indicator);
        }
      }, 3000);
    }
  },

  clearSelections(userId) {
    this.el.querySelectorAll('[class*="border-"]').forEach(cell => {
      cell.className = cell.className.replace(/border-\w+-\d+/g, '');
    });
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

  cleanup() {
    this.cursors.forEach(cursor => {
      if (cursor.parentNode) {
        cursor.parentNode.removeChild(cursor);
      }
    });
    this.cursors.clear();
  }
};

export {
  AdvancedTable,
  DataChart,
  DataGrid,
  TableExport,
  TableCollaboration
};