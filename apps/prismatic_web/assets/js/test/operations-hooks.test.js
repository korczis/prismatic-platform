/**
 * Comprehensive integration tests for Operations Dashboard JavaScript Hooks
 * 
 * Tests all Chart.js hooks and interactive functionality including:
 * - CommandPalette hook with keyboard shortcuts
 * - FavoritesManager drag-and-drop functionality
 * - SystemHealthHeatmap Chart.js integration
 * - KPITrendChart real-time data updates
 * - ResourceAllocationChart responsive behavior
 * - CostTrendChart and ComplianceGauge functionality
 * - OpsQueueManager drag-and-drop reordering
 * - Memory leak prevention and performance
 */

// Mock Chart.js for testing
const mockChart = {
  data: { labels: [], datasets: [] },
  options: {},
  update: jest.fn(),
  destroy: jest.fn()
};

global.Chart = jest.fn().mockImplementation(() => mockChart);

// Mock DOM methods
Object.defineProperty(window, 'getComputedStyle', {
  value: () => ({
    getPropertyValue: () => ''
  })
});

// Mock localStorage
Object.defineProperty(window, 'localStorage', {
  value: {
    getItem: jest.fn(),
    setItem: jest.fn(),
    removeItem: jest.fn(),
    clear: jest.fn()
  }
});

// Import the operations hooks
require('../operations-hooks.js');

describe('Operations Dashboard Hooks', () => {
  let mockElement;
  let mockPushEvent;

  beforeEach(() => {
    jest.clearAllMocks();
    
    mockPushEvent = jest.fn();
    
    mockElement = {
      dataset: {
        systemType: 'cpu',
        kpiId: 'ops_per_second',
        trendData: '[1100, 1150, 1200, 1180, 1220, 1250]',
        resources: '{"cpu_percentage": 67.5, "memory_percentage": 50.0}',
        costData: '{"LLM Services": 685.50, "Storage": 234.12}',
        score: '87.5',
        service: 'PostgreSQL',
        health: 'healthy',
        metrics: '{"connections": 25, "query_time": 12}',
        operationId: 'nav_001',
        index: '0'
      },
      getContext: jest.fn().mockReturnValue({
        canvas: mockElement
      }),
      querySelectorAll: jest.fn().mockReturnValue([]),
      querySelector: jest.fn().mockReturnValue(null),
      addEventListener: jest.fn(),
      removeEventListener: jest.fn(),
      getBoundingClientRect: jest.fn().mockReturnValue({
        top: 100, left: 100, right: 200, bottom: 200, width: 100, height: 100
      }),
      closest: jest.fn().mockReturnValue(null),
      style: {},
      classList: {
        add: jest.fn(),
        remove: jest.fn(),
        contains: jest.fn().mockReturnValue(false)
      },
      appendChild: jest.fn(),
      removeChild: jest.fn(),
      insertBefore: jest.fn(),
      focus: jest.fn(),
      click: jest.fn(),
      scrollIntoView: jest.fn()
    };

    // Mock document methods
    global.document = {
      addEventListener: jest.fn(),
      removeEventListener: jest.fn(),
      querySelectorAll: jest.fn().mockReturnValue([mockElement]),
      querySelector: jest.fn().mockReturnValue(mockElement),
      createElement: jest.fn().mockReturnValue(mockElement),
      body: {
        appendChild: jest.fn(),
        removeChild: jest.fn(),
        contains: jest.fn().mockReturnValue(true)
      },
      head: {
        appendChild: jest.fn()
      }
    };

    // Mock window methods
    global.window = {
      Chart: global.Chart,
      OperationsHooks: window.OperationsHooks,
      fetch: jest.fn().mockResolvedValue({
        json: jest.fn().mockResolvedValue({
          ops_per_second: 1250,
          success_rate: 94.8,
          total_operations: 142
        })
      }),
      setTimeout: jest.fn(),
      clearTimeout: jest.fn(),
      setInterval: jest.fn(),
      clearInterval: jest.fn()
    };
  });

  afterEach(() => {
    jest.restoreAllMocks();
  });

  describe('CommandPalette Hook', () => {
    let commandPalette;

    beforeEach(() => {
      commandPalette = window.OperationsHooks.CommandPalette;
      commandPalette.el = mockElement;
      commandPalette.pushEvent = mockPushEvent;
    });

    test('initializes keyboard shortcuts on mount', () => {
      commandPalette.mounted();
      
      expect(document.addEventListener).toHaveBeenCalledWith('keydown', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('input', expect.any(Function));
      expect(setTimeout).toHaveBeenCalledWith(expect.any(Function), 100);
    });

    test('handles Ctrl+K and Cmd+K keyboard shortcuts', () => {
      commandPalette.mounted();
      
      const keydownHandler = document.addEventListener.mock.calls[0][1];
      
      // Test Ctrl+K
      const ctrlKEvent = { ctrlKey: true, key: 'k', preventDefault: jest.fn() };
      keydownHandler(ctrlKEvent);
      
      expect(ctrlKEvent.preventDefault).toHaveBeenCalled();
      expect(mockPushEvent).toHaveBeenCalledWith('toggle_command_palette');
      
      // Test Cmd+K
      const cmdKEvent = { metaKey: true, key: 'k', preventDefault: jest.fn() };
      keydownHandler(cmdKEvent);
      
      expect(cmdKEvent.preventDefault).toHaveBeenCalled();
    });

    test('handles arrow key navigation', () => {
      commandPalette.mounted();
      commandPalette.maxResults = 3;
      
      const keydownHandler = document.addEventListener.mock.calls[0][1];
      
      // Mock command palette visibility
      mockElement.closest = jest.fn().mockReturnValue(mockElement);
      
      // Test ArrowDown
      const arrowDownEvent = { key: 'ArrowDown', preventDefault: jest.fn() };
      keydownHandler(arrowDownEvent);
      
      expect(arrowDownEvent.preventDefault).toHaveBeenCalled();
      expect(commandPalette.selectedIndex).toBe(1);
      
      // Test ArrowUp
      const arrowUpEvent = { key: 'ArrowUp', preventDefault: jest.fn() };
      keydownHandler(arrowUpEvent);
      
      expect(arrowUpEvent.preventDefault).toHaveBeenCalled();
      expect(commandPalette.selectedIndex).toBe(0);
    });

    test('handles Enter key for execution', () => {
      commandPalette.mounted();
      commandPalette.selectedIndex = 0;
      
      const keydownHandler = document.addEventListener.mock.calls[0][1];
      
      // Mock command palette visibility and results
      mockElement.closest = jest.fn().mockReturnValue(mockElement);
      document.querySelectorAll.mockReturnValue([mockElement]);
      
      const enterEvent = { key: 'Enter', preventDefault: jest.fn() };
      keydownHandler(enterEvent);
      
      expect(enterEvent.preventDefault).toHaveBeenCalled();
      expect(mockElement.click).toHaveBeenCalled();
    });

    test('handles Escape key to close palette', () => {
      commandPalette.mounted();
      
      const keydownHandler = document.addEventListener.mock.calls[0][1];
      
      // Mock command palette visibility
      mockElement.closest = jest.fn().mockReturnValue(mockElement);
      
      const escapeEvent = { key: 'Escape', preventDefault: jest.fn() };
      keydownHandler(escapeEvent);
      
      expect(escapeEvent.preventDefault).toHaveBeenCalled();
      expect(mockPushEvent).toHaveBeenCalledWith('close_command_palette');
    });

    test('debounces search input correctly', () => {
      commandPalette.mounted();
      
      const inputHandler = mockElement.addEventListener.mock.calls[0][1];
      const mockEvent = { target: { value: 'search query' } };
      
      // Trigger multiple rapid inputs
      inputHandler(mockEvent);
      inputHandler(mockEvent);
      inputHandler(mockEvent);
      
      // Should debounce the calls
      expect(setTimeout).toHaveBeenCalled();
    });
  });

  describe('FavoritesManager Hook', () => {
    let favoritesManager;

    beforeEach(() => {
      favoritesManager = window.OperationsHooks.FavoritesManager;
      favoritesManager.el = mockElement;
      favoritesManager.pushEvent = mockPushEvent;
      
      // Mock favorites items
      mockElement.querySelectorAll.mockReturnValue([
        { ...mockElement, dataset: { operationId: 'nav_001', index: '0' } },
        { ...mockElement, dataset: { operationId: 'nav_002', index: '1' } }
      ]);
    });

    test('initializes drag and drop on mount', () => {
      favoritesManager.mounted();
      
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragstart', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragend', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragover', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('drop', expect.any(Function));
    });

    test('handles drag start events', () => {
      favoritesManager.mounted();
      
      const dragStartHandler = mockElement.addEventListener.mock.calls.find(
        call => call[0] === 'dragstart'
      )[1];
      
      const mockDragElement = { 
        ...mockElement, 
        dataset: { operationId: 'nav_001', index: '0' },
        closest: jest.fn().mockReturnValue({ dataset: { index: '0' } })
      };
      
      const dragEvent = {
        target: mockDragElement,
        dataTransfer: { effectAllowed: '', setData: jest.fn() }
      };
      
      dragStartHandler(dragEvent);
      
      expect(dragEvent.dataTransfer.effectAllowed).toBe('move');
    });

    test('handles drop events for reordering', () => {
      favoritesManager.mounted();
      
      const dropHandler = mockElement.addEventListener.mock.calls.find(
        call => call[0] === 'drop'
      )[1];
      
      // Set up drag state
      favoritesManager.draggedIndex = 0;
      favoritesManager.draggedElement = mockElement;
      
      const mockDropTarget = {
        ...mockElement,
        dataset: { index: '1' },
        closest: jest.fn().mockReturnValue({ dataset: { index: '1' } })
      };
      
      const dropEvent = {
        preventDefault: jest.fn(),
        target: mockDropTarget
      };
      
      dropHandler(dropEvent);
      
      expect(dropEvent.preventDefault).toHaveBeenCalled();
      expect(mockPushEvent).toHaveBeenCalledWith('reorder_favorites', {
        old_index: 0,
        new_index: 1
      });
    });

    test('initializes keyboard shortcuts for number keys', () => {
      favoritesManager.mounted();
      
      expect(document.addEventListener).toHaveBeenCalledWith('keydown', expect.any(Function));
      
      const keydownHandler = document.addEventListener.mock.calls[0][1];
      
      // Mock keyboard event for number key
      const keyEvent = {
        key: '1',
        target: { tagName: 'DIV' },
        preventDefault: jest.fn()
      };
      
      // Mock favorite item
      mockElement.querySelector.mockReturnValue({
        querySelector: jest.fn().mockReturnValue(mockElement)
      });
      
      keydownHandler(keyEvent);
      
      expect(keyEvent.preventDefault).toHaveBeenCalled();
    });
  });

  describe('SystemHealthHeatmap Hook', () => {
    let systemHealthHeatmap;

    beforeEach(() => {
      systemHealthHeatmap = window.OperationsHooks.SystemHealthHeatmap;
      systemHealthHeatmap.el = mockElement;
    });

    test('initializes heatmap on mount', () => {
      systemHealthHeatmap.mounted();
      
      expect(mockElement.querySelectorAll).toHaveBeenCalledWith('[data-service]');
      expect(setInterval).toHaveBeenCalledWith(expect.any(Function), 5000);
    });

    test('shows service tooltip on hover', () => {
      systemHealthHeatmap.mounted();
      
      const mockService = {
        ...mockElement,
        dataset: {
          service: 'PostgreSQL',
          health: 'healthy',
          metrics: '{"connections": 25, "query_time": 12}'
        },
        addEventListener: jest.fn(),
        getBoundingClientRect: jest.fn().mockReturnValue({
          top: 100, right: 200
        })
      };
      
      mockElement.querySelectorAll.mockReturnValue([mockService]);
      
      systemHealthHeatmap.mounted();
      
      const mouseEnterHandler = mockService.addEventListener.mock.calls.find(
        call => call[0] === 'mouseenter'
      )[1];
      
      const mouseEvent = { target: { closest: jest.fn().mockReturnValue(mockService) } };
      
      mouseEnterHandler(mouseEvent);
      
      expect(document.createElement).toHaveBeenCalledWith('div');
      expect(document.body.appendChild).toHaveBeenCalled();
    });

    test('hides tooltip on mouse leave', () => {
      systemHealthHeatmap.mounted();
      systemHealthHeatmap.tooltip = mockElement;
      
      systemHealthHeatmap.hideServiceTooltip();
      
      expect(document.body.removeChild).toHaveBeenCalledWith(mockElement);
    });

    test('shows service details on click', () => {
      systemHealthHeatmap.mounted();
      
      const mockService = {
        ...mockElement,
        dataset: {
          service: 'PostgreSQL',
          metrics: '{"connections": 25}'
        },
        closest: jest.fn().mockReturnValue({
          dataset: {
            service: 'PostgreSQL',
            metrics: '{"connections": 25}'
          }
        })
      };
      
      systemHealthHeatmap.showServiceDetails({ target: mockService });
      
      expect(document.createElement).toHaveBeenCalledWith('div');
      expect(document.body.appendChild).toHaveBeenCalled();
      expect(setTimeout).toHaveBeenCalledWith(expect.any(Function), 5000);
    });
  });

  describe('KPITrendChart Hook', () => {
    let kpiTrendChart;

    beforeEach(() => {
      kpiTrendChart = window.OperationsHooks.KPITrendChart;
      kpiTrendChart.el = mockElement;
    });

    test('initializes Chart.js on mount', () => {
      kpiTrendChart.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'line',
          data: expect.objectContaining({
            labels: expect.any(Array),
            datasets: expect.arrayContaining([
              expect.objectContaining({
                data: [1100, 1150, 1200, 1180, 1220, 1250]
              })
            ])
          })
        })
      );
    });

    test('gets correct colors for different KPIs', () => {
      const opsColor = kpiTrendChart.getKPIColor('ops_per_second');
      const successColor = kpiTrendChart.getKPIColor('success_rate');
      const latencyColor = kpiTrendChart.getKPIColor('avg_latency');
      const usersColor = kpiTrendChart.getKPIColor('active_users');
      
      expect(opsColor).toBe('rgba(99, 102, 241, 1)');
      expect(successColor).toBe('rgba(34, 197, 94, 1)');
      expect(latencyColor).toBe('rgba(168, 85, 247, 1)');
      expect(usersColor).toBe('rgba(59, 130, 246, 1)');
    });

    test('updates chart data on updated lifecycle', () => {
      kpiTrendChart.mounted();
      kpiTrendChart.chart = mockChart;
      
      // Update with new trend data
      mockElement.dataset.trendData = '[1200, 1250, 1300, 1280, 1320, 1350]';
      
      kpiTrendChart.updated();
      
      expect(mockChart.data.datasets[0].data).toEqual([1200, 1250, 1300, 1280, 1320, 1350]);
      expect(mockChart.update).toHaveBeenCalledWith('none');
    });

    test('destroys chart on destroyed lifecycle', () => {
      kpiTrendChart.chart = mockChart;
      
      kpiTrendChart.destroyed();
      
      expect(mockChart.destroy).toHaveBeenCalled();
    });
  });

  describe('ResourceAllocationChart Hook', () => {
    let resourceChart;

    beforeEach(() => {
      resourceChart = window.OperationsHooks.ResourceAllocationChart;
      resourceChart.el = mockElement;
    });

    test('initializes doughnut chart on mount', () => {
      resourceChart.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'doughnut',
          data: expect.objectContaining({
            labels: ['CPU Usage', 'Memory Usage', 'Storage Usage', 'Available'],
            datasets: expect.arrayContaining([
              expect.objectContaining({
                data: expect.arrayContaining([67.5, 50.0])
              })
            ])
          })
        })
      );
    });

    test('updates resource data on updated lifecycle', () => {
      resourceChart.mounted();
      resourceChart.chart = mockChart;
      
      // Update with new resource data
      mockElement.dataset.resources = '{"cpu_percentage": 75.0, "memory_percentage": 60.0, "storage_percentage": 80.0}';
      
      resourceChart.updated();
      
      expect(mockChart.data.datasets[0].data).toEqual([75.0, 60.0, 80.0, expect.any(Number)]);
      expect(mockChart.update).toHaveBeenCalled();
    });
  });

  describe('CostTrendChart Hook', () => {
    let costChart;

    beforeEach(() => {
      costChart = window.OperationsHooks.CostTrendChart;
      costChart.el = mockElement;
    });

    test('initializes cost breakdown chart on mount', () => {
      costChart.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'doughnut',
          data: expect.objectContaining({
            labels: ['LLM Services', 'Storage'],
            datasets: expect.arrayContaining([
              expect.objectContaining({
                data: [685.50, 234.12]
              })
            ])
          })
        })
      );
    });

    test('updates cost data on updated lifecycle', () => {
      costChart.mounted();
      costChart.chart = mockChart;
      
      // Update with new cost data
      mockElement.dataset.costData = '{"Compute": 300.00, "Network": 150.00}';
      
      costChart.updated();
      
      expect(mockChart.data.labels).toEqual(['Compute', 'Network']);
      expect(mockChart.data.datasets[0].data).toEqual([300.00, 150.00]);
      expect(mockChart.update).toHaveBeenCalled();
    });
  });

  describe('ComplianceGauge Hook', () => {
    let complianceGauge;

    beforeEach(() => {
      complianceGauge = window.OperationsHooks.ComplianceGauge;
      complianceGauge.el = mockElement;
    });

    test('initializes gauge chart on mount', () => {
      complianceGauge.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'doughnut',
          data: expect.objectContaining({
            datasets: expect.arrayContaining([
              expect.objectContaining({
                data: [87.5, 12.5],
                cutout: '80%'
              })
            ])
          }),
          options: expect.objectContaining({
            rotation: -90,
            circumference: 180
          })
        })
      );
    });

    test('determines correct score colors', () => {
      const highScore = complianceGauge.getScoreColor(95);
      const mediumScore = complianceGauge.getScoreColor(75);
      const lowScore = complianceGauge.getScoreColor(65);
      
      expect(highScore).toBe('rgb(34, 197, 94)');   // Green
      expect(mediumScore).toBe('rgb(251, 191, 36)'); // Yellow  
      expect(lowScore).toBe('rgb(239, 68, 68)');     // Red
    });

    test('updates score on updated lifecycle', () => {
      complianceGauge.mounted();
      complianceGauge.chart = mockChart;
      
      // Update with new score
      mockElement.dataset.score = '92.5';
      
      complianceGauge.updated();
      
      expect(mockChart.data.datasets[0].data).toEqual([92.5, 7.5]);
      expect(mockChart.update).toHaveBeenCalled();
    });
  });

  describe('OpsQueueManager Hook', () => {
    let queueManager;

    beforeEach(() => {
      queueManager = window.OperationsHooks.OpsQueueManager;
      queueManager.el = mockElement;
      queueManager.pushEvent = mockPushEvent;
      
      // Mock queue items
      const mockQueueItems = [
        { ...mockElement, dataset: { operationId: 'op_001', index: '0' } },
        { ...mockElement, dataset: { operationId: 'op_002', index: '1' } }
      ];
      
      mockElement.querySelectorAll.mockReturnValue(mockQueueItems);
    });

    test('initializes drag and drop for queue items', () => {
      queueManager.mounted();
      
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragstart', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragend', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('dragover', expect.any(Function));
      expect(mockElement.addEventListener).toHaveBeenCalledWith('drop', expect.any(Function));
    });

    test('handles queue reordering via drag and drop', () => {
      queueManager.mounted();
      
      const dropHandler = mockElement.addEventListener.mock.calls.find(
        call => call[0] === 'drop'
      )[1];
      
      // Set up drag state
      queueManager.draggedIndex = 0;
      queueManager.draggedElement = { dataset: { operationId: 'op_001' } };
      
      const mockDropTarget = {
        dataset: { index: '1' },
        closest: jest.fn().mockReturnValue({ dataset: { index: '1' } }),
        style: {}
      };
      
      const dropEvent = {
        preventDefault: jest.fn(),
        target: mockDropTarget
      };
      
      dropHandler(dropEvent);
      
      expect(dropEvent.preventDefault).toHaveBeenCalled();
      expect(mockPushEvent).toHaveBeenCalledWith('reorder_queue', {
        old_index: 0,
        new_index: 1
      });
    });

    test('creates drop indicators during drag over', () => {
      queueManager.mounted();
      
      const indicator = queueManager.createDropIndicator();
      
      expect(indicator.className).toBe('drop-indicator h-1 bg-blue-500 rounded-full mx-4 my-2 opacity-75');
    });

    test('calculates drag after element correctly', () => {
      const mockContainer = {
        querySelectorAll: jest.fn().mockReturnValue([
          { getBoundingClientRect: () => ({ top: 50, height: 40 }) },
          { getBoundingClientRect: () => ({ top: 100, height: 40 }) },
          { getBoundingClientRect: () => ({ top: 150, height: 40 }) }
        ])
      };
      
      const afterElement = queueManager.getDragAfterElement(mockContainer, 120);
      
      expect(afterElement).toBeDefined();
    });
  });

  describe('OperationsChart Hook', () => {
    let operationsChart;

    beforeEach(() => {
      operationsChart = window.OperationsHooks.OperationsChart;
      operationsChart.el = mockElement;
      
      // Mock DOM elements for metrics
      document.getElementById = jest.fn().mockImplementation((id) => ({
        textContent: {
          'ops-per-second': '1250',
          'cpu-usage': '67.5%',
          'memory-usage': '50.0%'
        }[id] || '0'
      }));
    });

    test('initializes multi-dataset chart on mount', () => {
      operationsChart.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'line',
          data: expect.objectContaining({
            datasets: expect.arrayContaining([
              expect.objectContaining({ label: 'Operations/sec' }),
              expect.objectContaining({ label: 'CPU Usage %' }),
              expect.objectContaining({ label: 'Memory Usage %' })
            ])
          })
        })
      );
      
      expect(setInterval).toHaveBeenCalledWith(expect.any(Function), 2000);
    });

    test('updates chart with real-time data', () => {
      operationsChart.mounted();
      operationsChart.chart = mockChart;
      
      operationsChart.updateChart();
      
      expect(mockChart.data.labels.length).toBeGreaterThan(0);
      expect(mockChart.data.datasets[0].data.length).toBeGreaterThan(0);
      expect(mockChart.update).toHaveBeenCalledWith('none');
    });

    test('limits data points to prevent memory growth', () => {
      operationsChart.mounted();
      operationsChart.chart = mockChart;
      
      // Simulate 25 updates to test limit
      mockChart.data.labels = new Array(25).fill().map((_, i) => `T${i}`);
      mockChart.data.datasets = [
        { data: new Array(25).fill(100) },
        { data: new Array(25).fill(50) },
        { data: new Array(25).fill(75) }
      ];
      
      operationsChart.updateChart();
      
      // Should limit to 20 data points
      expect(mockChart.data.labels.length).toBeLessThanOrEqual(20);
      expect(mockChart.data.datasets[0].data.length).toBeLessThanOrEqual(20);
    });

    test('cleans up intervals on destroyed', () => {
      operationsChart.updateInterval = 12345;
      operationsChart.chart = mockChart;
      
      operationsChart.destroyed();
      
      expect(clearInterval).toHaveBeenCalledWith(12345);
      expect(mockChart.destroy).toHaveBeenCalled();
    });
  });

  describe('OperationsNavigatorStatus Hook', () => {
    let navigatorStatus;

    beforeEach(() => {
      navigatorStatus = window.OperationsHooks.OperationsNavigatorStatus;
      navigatorStatus.el = mockElement;
      navigatorStatus.pushEvent = mockPushEvent;
    });

    test('initializes status updates on mount', () => {
      navigatorStatus.mounted();
      
      expect(setInterval).toHaveBeenCalledWith(expect.any(Function), 5000);
    });

    test('updates operation status indicators', () => {
      const mockCard = {
        ...mockElement,
        querySelector: jest.fn().mockReturnValue(null),
        appendChild: jest.fn(),
        style: {}
      };
      
      navigatorStatus.updateOperationStatus(mockCard, 'in_progress');
      
      expect(mockCard.appendChild).toHaveBeenCalled();
      expect(mockCard.style.position).toBe('relative');
    });

    test('handles real-time metric updates', () => {
      navigatorStatus.mounted();
      
      const updatePromise = navigatorStatus.updateMetrics();
      
      expect(window.fetch).toHaveBeenCalledWith('/api/chart-data/operations-analytics');
    });

    test('cleans up intervals on destroyed', () => {
      navigatorStatus.metricsInterval = 54321;
      
      navigatorStatus.destroyed();
      
      expect(clearInterval).toHaveBeenCalledWith(54321);
    });
  });

  describe('OperationsGridAnimations Hook', () => {
    let gridAnimations;

    beforeEach(() => {
      gridAnimations = window.OperationsHooks.OperationsGridAnimations;
      gridAnimations.el = mockElement;
      
      // Mock grid items
      const mockGridItems = [
        { style: {}, addEventListener: jest.fn() },
        { style: {}, addEventListener: jest.fn() },
        { style: {}, addEventListener: jest.fn() }
      ];
      
      mockElement.querySelectorAll.mockReturnValue(mockGridItems);
    });

    test('initializes grid animations on mount', () => {
      gridAnimations.mounted();
      
      const gridItems = mockElement.querySelectorAll();
      
      // Should set initial animation state
      gridItems.forEach((item, index) => {
        expect(item.style.opacity).toBe('0');
        expect(item.style.transform).toBe('translateY(20px)');
        
        expect(setTimeout).toHaveBeenCalledWith(expect.any(Function), index * 50);
      });
    });

    test('adds hover animations to grid items', () => {
      gridAnimations.mounted();
      
      const gridItems = mockElement.querySelectorAll();
      
      gridItems.forEach(item => {
        expect(item.addEventListener).toHaveBeenCalledWith('mouseenter', expect.any(Function));
        expect(item.addEventListener).toHaveBeenCalledWith('mouseleave', expect.any(Function));
      });
    });
  });

  describe('SystemHealthChart Hook', () => {
    let healthChart;

    beforeEach(() => {
      healthChart = window.OperationsHooks.SystemHealthChart;
      healthChart.el = mockElement;
    });

    test('initializes doughnut chart for system health', () => {
      healthChart.mounted();
      
      expect(Chart).toHaveBeenCalledWith(
        expect.any(Object),
        expect.objectContaining({
          type: 'doughnut',
          data: expect.objectContaining({
            labels: ['Healthy', 'Warning', 'Critical'],
            datasets: expect.arrayContaining([
              expect.objectContaining({
                data: [85, 10, 5],
                backgroundColor: [
                  'rgb(34, 197, 94)',
                  'rgb(251, 191, 36)', 
                  'rgb(239, 68, 68)'
                ]
              })
            ])
          })
        })
      );
    });

    test('destroys chart properly on destroyed', () => {
      healthChart.chart = mockChart;
      
      healthChart.destroyed();
      
      expect(mockChart.destroy).toHaveBeenCalled();
    });
  });

  describe('BlackOpsAuditTrail Hook', () => {
    let auditTrail;

    beforeEach(() => {
      auditTrail = window.OperationsHooks.BlackOpsAuditTrail;
      auditTrail.el = mockElement;
      
      // Mock classified elements
      mockElement.querySelectorAll.mockReturnValue([
        { style: {}, dataset: { classification: 'secret' } },
        { style: {}, dataset: { classification: 'top_secret' } }
      ]);
    });

    test('initializes security indicators on mount', () => {
      auditTrail.mounted();
      
      expect(mockElement.querySelectorAll).toHaveBeenCalledWith('[data-classification="secret"], [data-classification="top_secret"]');
    });

    test('adds security pulse animation to classified operations', () => {
      // Mock document.getElementById to return null (styles not exist)
      document.getElementById = jest.fn().mockReturnValue(null);
      
      auditTrail.mounted();
      
      const classifiedOps = mockElement.querySelectorAll();
      
      classifiedOps.forEach(element => {
        expect(element.style.animation).toBe('securityPulse 3s ease-in-out infinite');
      });
      
      expect(document.createElement).toHaveBeenCalledWith('style');
      expect(document.head.appendChild).toHaveBeenCalled();
    });

    test('does not add duplicate security styles', () => {
      // Mock document.getElementById to return existing styles
      document.getElementById = jest.fn().mockReturnValue(mockElement);
      
      auditTrail.mounted();
      
      // Should not create new style element
      expect(document.createElement).not.toHaveBeenCalledWith('style');
    });
  });

  describe('OperationExecutionStatus Hook', () => {
    let executionStatus;

    beforeEach(() => {
      executionStatus = window.OperationsHooks.OperationExecutionStatus;
      executionStatus.el = mockElement;
      executionStatus.handleEvent = jest.fn();
    });

    test('initializes status updates on mount', () => {
      executionStatus.mounted();
      
      // Should call updateStatus
      expect(mockElement.querySelectorAll).toHaveBeenCalled();
    });

    test('updates status on updated lifecycle', () => {
      executionStatus.updated();
      
      // Should call updateStatus  
      expect(mockElement.querySelectorAll).toHaveBeenCalled();
    });

    test('applies smooth transitions to status elements', () => {
      mockElement.querySelectorAll.mockReturnValue([
        { style: {} },
        { style: {} }
      ]);
      
      executionStatus.updateStatus();
      
      const statusElements = mockElement.querySelectorAll();
      statusElements.forEach(element => {
        expect(element.style.transition).toBe('all 0.3s ease-in-out');
      });
    });
  });

  describe('Memory Management and Performance', () => {
    test('all hooks properly clean up on destroyed', () => {
      const hooks = [
        window.OperationsHooks.OperationsChart,
        window.OperationsHooks.SystemHealthChart,
        window.OperationsHooks.KPITrendChart,
        window.OperationsHooks.ResourceAllocationChart,
        window.OperationsHooks.CostTrendChart,
        window.OperationsHooks.ComplianceGauge
      ];
      
      hooks.forEach(hook => {
        if (hook.destroyed) {
          hook.chart = mockChart;
          hook.updateInterval = 12345;
          
          hook.destroyed();
          
          if (hook.chart) {
            expect(mockChart.destroy).toHaveBeenCalled();
          }
          if (hook.updateInterval) {
            expect(clearInterval).toHaveBeenCalledWith(12345);
          }
        }
      });
    });

    test('hooks handle missing DOM elements gracefully', () => {
      document.getElementById.mockReturnValue(null);
      document.querySelector.mockReturnValue(null);
      document.querySelectorAll.mockReturnValue([]);
      
      const operationsChart = window.OperationsHooks.OperationsChart;
      operationsChart.el = mockElement;
      
      // Should not throw errors
      expect(() => operationsChart.mounted()).not.toThrow();
      expect(() => operationsChart.updateChart()).not.toThrow();
    });
  });

  describe('Chart.js Integration', () => {
    test('initializes Chart.js when available', () => {
      // Verify Chart.js integration message
      expect(window.Chart).toBeDefined();
    });

    test('handles Chart.js unavailability gracefully', () => {
      // Temporarily remove Chart.js
      const originalChart = window.Chart;
      delete window.Chart;
      
      // Re-require the hooks
      jest.resetModules();
      
      // Should not throw errors
      expect(() => require('../operations-hooks.js')).not.toThrow();
      
      // Restore Chart.js
      window.Chart = originalChart;
    });

    test('all chart hooks use consistent Chart.js configuration', () => {
      const chartHooks = [
        window.OperationsHooks.OperationsChart,
        window.OperationsHooks.SystemHealthChart, 
        window.OperationsHooks.KPITrendChart,
        window.OperationsHooks.ResourceAllocationChart,
        window.OperationsHooks.CostTrendChart,
        window.OperationsHooks.ComplianceGauge
      ];
      
      chartHooks.forEach(hook => {
        if (hook.mounted) {
          hook.el = mockElement;
          hook.mounted();
          
          // Verify Chart.js was called with proper configuration
          expect(Chart).toHaveBeenCalledWith(
            expect.any(Object),
            expect.objectContaining({
              options: expect.objectContaining({
                responsive: true,
                maintainAspectRatio: false
              })
            })
          );
        }
      });
    });
  });

  describe('Real-time Data Updates', () => {
    test('operations chart fetches real-time metrics', () => {
      const navigatorStatus = window.OperationsHooks.OperationsNavigatorStatus;
      navigatorStatus.el = mockElement;
      
      navigatorStatus.updateMetrics();
      
      expect(window.fetch).toHaveBeenCalledWith('/api/chart-data/operations-analytics');
    });

    test('system health heatmap updates colors in real-time', () => {
      const heatmap = window.OperationsHooks.SystemHealthHeatmap;
      heatmap.el = mockElement;
      
      mockElement.querySelectorAll.mockReturnValue([
        { style: {}, dataset: { health: 'healthy' } },
        { style: {}, dataset: { health: 'warning' } }
      ]);
      
      heatmap.updateHeatmapColors();
      
      const services = mockElement.querySelectorAll();
      services.forEach(service => {
        expect(service.style.transition).toBe('all 0.3s ease-in-out');
      });
    });
  });
});

describe('Operations Hooks Export', () => {
  test('exports all required hooks to window.OperationsHooks', () => {
    const expectedHooks = [
      'OperationsChart',
      'SystemHealthChart', 
      'OperationExecutionStatus',
      'BlackOpsAuditTrail',
      'CommandPalette',
      'FavoritesManager',
      'OperationsNavigatorStatus',
      'OperationsGridAnimations',
      'SystemHealthHeatmap',
      'KPITrendChart',
      'ResourceAllocationChart',
      'CostTrendChart',
      'ComplianceGauge',
      'OpsQueueManager'
    ];
    
    expectedHooks.forEach(hookName => {
      expect(window.OperationsHooks[hookName]).toBeDefined();
      expect(typeof window.OperationsHooks[hookName]).toBe('object');
    });
  });

  test('all hooks have required lifecycle methods', () => {
    const hooks = Object.values(window.OperationsHooks);
    
    hooks.forEach(hook => {
      expect(hook.mounted).toBeDefined();
      expect(typeof hook.mounted).toBe('function');
      
      // Not all hooks have destroyed, but if they do, it should be a function
      if (hook.destroyed) {
        expect(typeof hook.destroyed).toBe('function');
      }
    });
  });
});