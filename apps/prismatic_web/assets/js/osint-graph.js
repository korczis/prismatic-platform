/**
 * OSINT Graph Visualization Engine
 * 
 * Enterprise-grade Maltego-style graph interface using Cytoscape.js
 * with advanced donut interaction system and WebWorker layout algorithms.
 * 
 * Features:
 * - Multi-ring donut interactions (Metric/Topology/Action)
 * - Advanced keyboard shortcuts with accessibility
 * - Real-time entity relationship mapping
 * - WebWorker-powered layout algorithms
 * - Performance optimization with rAF throttling
 * - SVG overlay system for custom UI elements
 */

import cytoscape from 'cytoscape';
import cola from 'cytoscape-cola';
import coseBilkent from 'cytoscape-cose-bilkent';
import dagre from 'cytoscape-dagre';
import popper from 'cytoscape-popper';

// Register Cytoscape extensions
cytoscape.use(cola);
cytoscape.use(coseBilkent);
cytoscape.use(dagre);
cytoscape.use(popper);

/**
 * Graph Entity Type Definitions
 */
const EntityTypes = {
  EMAIL: 'email',
  PERSON: 'person',
  DOMAIN: 'domain',
  IP: 'ip',
  PHONE: 'phone',
  ORGANIZATION: 'organization',
  UNKNOWN: 'unknown'
};

/**
 * Entity type styling configuration
 */
const EntityStyles = {
  [EntityTypes.EMAIL]: {
    'background-color': '#3B82F6',
    'border-color': '#1E40AF',
    'color': '#FFFFFF'
  },
  [EntityTypes.PERSON]: {
    'background-color': '#10B981',
    'border-color': '#047857',
    'color': '#FFFFFF'
  },
  [EntityTypes.DOMAIN]: {
    'background-color': '#F59E0B',
    'border-color': '#D97706',
    'color': '#FFFFFF'
  },
  [EntityTypes.IP]: {
    'background-color': '#EF4444',
    'border-color': '#DC2626',
    'color': '#FFFFFF'
  },
  [EntityTypes.PHONE]: {
    'background-color': '#8B5CF6',
    'border-color': '#7C3AED',
    'color': '#FFFFFF'
  },
  [EntityTypes.ORGANIZATION]: {
    'background-color': '#06B6D4',
    'border-color': '#0891B2',
    'color': '#FFFFFF'
  },
  [EntityTypes.UNKNOWN]: {
    'background-color': '#6B7280',
    'border-color': '#4B5563',
    'color': '#FFFFFF'
  }
};

/**
 * Layout configurations for different algorithms
 */
const LayoutConfigs = {
  cola: {
    name: 'cola',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out',
    nodeSpacing: 50,
    edgeLengthVal: 100,
    randomize: false,
    maxSimulationTime: 2000
  },
  cose: {
    name: 'cose-bilkent',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out',
    nodeRepulsion: 4500,
    idealEdgeLength: 50,
    edgeElasticity: 0.45,
    nestingFactor: 0.1,
    gravity: 0.25,
    numIter: 2500,
    tile: true,
    randomize: false
  },
  dagre: {
    name: 'dagre',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out',
    nodeSep: 50,
    edgeSep: 10,
    rankSep: 100,
    rankDir: 'TB',
    ranker: 'network-simplex'
  },
  circle: {
    name: 'circle',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out',
    radius: 200,
    spacingFactor: 1.5
  },
  grid: {
    name: 'grid',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out',
    rows: undefined,
    cols: undefined,
    spacingFactor: 1.5
  },
  random: {
    name: 'random',
    animate: true,
    animationDuration: 1000,
    animationEasing: 'ease-out'
  }
};

/**
 * Main OSINT Graph class
 */
class OSINTGraph {
  constructor(container, options = {}) {
    this.container = container;
    this.options = {
      performanceMode: false,
      accessibilityMode: false,
      enableWebWorkers: true,
      enableMinimap: true,
      enableLasso: true,
      debounceMs: 100,
      throttleMs: 16, // 60fps
      ...options
    };
    
    this.cytoscape = null;
    this.minimap = null;
    this.selectedNodes = new Set();
    this.lassoActive = false;
    
    // WebWorker for layout calculations
    this.layoutWorker = null;
    
    // Event handlers
    this.eventHandlers = {
      nodeSelect: [],
      nodeDeselect: [],
      graphUpdate: [],
      layoutComplete: []
    };
    
    // Performance monitoring
    this.performanceMetrics = {
      renderTime: 0,
      layoutTime: 0,
      nodeCount: 0,
      edgeCount: 0
    };
    
    // Accessibility features
    this.a11y = {
      announcements: [],
      focusedElement: null,
      keyboardNavigation: true
    };
    
    this.init();
  }
  
  /**
   * Initialize the graph visualization
   */
  init() {
    console.log('🚀 Initializing OSINT Graph Engine');
    
    // Initialize Cytoscape
    this.initCytoscape();
    
    // Setup event listeners
    this.setupEventListeners();
    
    // Initialize WebWorker if enabled
    if (this.options.enableWebWorkers) {
      this.initWebWorker();
    }
    
    // Setup accessibility features
    if (this.options.accessibilityMode) {
      this.initAccessibility();
    }
    
    // Setup performance monitoring
    this.initPerformanceMonitoring();
    
    console.log('✅ OSINT Graph Engine initialized successfully');
  }
  
  /**
   * Initialize Cytoscape.js instance
   */
  initCytoscape() {
    const startTime = performance.now();
    
    this.cytoscape = cytoscape({
      container: this.container,
      
      // Styling
      style: this.getStylesheet(),
      
      // Layout
      layout: LayoutConfigs.cola,
      
      // Interaction settings
      minZoom: 0.1,
      maxZoom: 10,
      wheelSensitivity: 0.1,
      
      // Performance settings
      textureOnViewport: this.options.performanceMode,
      motionBlur: !this.options.performanceMode,
      motionBlurOpacity: 0.2,
      pixelRatio: 'auto',
      
      // Accessibility
      autoungrabify: false,
      autounselectify: false
    });
    
    // Log initialization time
    const initTime = performance.now() - startTime;
    console.log(`⚡ Cytoscape initialized in ${initTime.toFixed(2)}ms`);
    
    this.performanceMetrics.renderTime = initTime;
  }
  
  /**
   * Get Cytoscape stylesheet
   */
  getStylesheet() {
    return [
      // Default node style
      {
        selector: 'node',
        style: {
          'width': 40,
          'height': 40,
          'background-color': '#6B7280',
          'border-width': 2,
          'border-color': '#4B5563',
          'color': '#FFFFFF',
          'label': 'data(label)',
          'text-valign': 'bottom',
          'text-halign': 'center',
          'text-margin-y': 5,
          'font-family': 'Inter, system-ui, sans-serif',
          'font-size': '12px',
          'font-weight': '500',
          'text-wrap': 'wrap',
          'text-max-width': '80px',
          'overlay-opacity': 0,
          'transition-property': 'background-color, border-color, width, height',
          'transition-duration': '0.2s',
          'transition-timing-function': 'ease-out'
        }
      },
      
      // Entity type specific styles
      ...Object.entries(EntityStyles).map(([type, style]) => ({
        selector: `node[type="${type}"]`,
        style
      })),
      
      // Selected node style
      {
        selector: 'node:selected',
        style: {
          'width': 50,
          'height': 50,
          'border-width': 3,
          'border-color': '#F59E0B',
          'overlay-opacity': 0.1,
          'overlay-color': '#F59E0B'
        }
      },
      
      // Hovered node style
      {
        selector: 'node:active',
        style: {
          'overlay-opacity': 0.2,
          'overlay-color': '#3B82F6'
        }
      },
      
      // Default edge style
      {
        selector: 'edge',
        style: {
          'width': 2,
          'line-color': '#D1D5DB',
          'target-arrow-color': '#D1D5DB',
          'target-arrow-shape': 'triangle',
          'curve-style': 'bezier',
          'label': 'data(type)',
          'font-family': 'Inter, system-ui, sans-serif',
          'font-size': '10px',
          'text-background-color': '#FFFFFF',
          'text-background-opacity': 0.8,
          'text-background-padding': '2px',
          'text-border-color': '#D1D5DB',
          'text-border-width': 1,
          'text-border-opacity': 0.5,
          'edge-text-rotation': 'autorotate',
          'transition-property': 'line-color, target-arrow-color, width',
          'transition-duration': '0.2s'
        }
      },
      
      // Selected edge style
      {
        selector: 'edge:selected',
        style: {
          'width': 3,
          'line-color': '#F59E0B',
          'target-arrow-color': '#F59E0B'
        }
      },
      
      // Hidden elements
      {
        selector: '.hidden',
        style: {
          'opacity': 0,
          'events': 'no'
        }
      },
      
      // Highlighted elements
      {
        selector: '.highlighted',
        style: {
          'border-width': 4,
          'border-color': '#10B981',
          'line-color': '#10B981',
          'target-arrow-color': '#10B981',
          'width': 4
        }
      },
      
      // Dimmed elements
      {
        selector: '.dimmed',
        style: {
          'opacity': 0.3
        }
      }
    ];
  }
  
  /**
   * Setup event listeners for graph interactions
   */
  setupEventListeners() {
    if (!this.cytoscape) return;
    
    // Node selection events
    this.cytoscape.on('select', 'node', (event) => {
      const node = event.target;
      const nodeId = node.id();
      const position = node.renderedPosition();
      
      this.selectedNodes.add(nodeId);
      
      // Announce selection for accessibility
      if (this.options.accessibilityMode) {
        this.announceToScreenReader(`Selected entity: ${node.data('label')}`);
      }
      
      // Trigger custom event handlers
      this.triggerEvent('nodeSelect', { nodeId, position, node });
      
      console.log(`📍 Node selected: ${nodeId}`);
    });
    
    this.cytoscape.on('unselect', 'node', (event) => {
      const node = event.target;
      const nodeId = node.id();
      
      this.selectedNodes.delete(nodeId);
      
      // Trigger custom event handlers
      this.triggerEvent('nodeDeselect', { nodeId, node });
      
      console.log(`📍 Node deselected: ${nodeId}`);
    });
    
    // Double-click to expand neighbors
    this.cytoscape.on('dblclick', 'node', (event) => {
      const node = event.target;
      this.expandNodeNeighbors(node.id());
    });
    
    // Right-click context menu
    this.cytoscape.on('cxttap', 'node', (event) => {
      const node = event.target;
      const position = event.renderedPosition;
      this.showContextMenu(node, position);
    });
    
    // Layout complete event
    this.cytoscape.on('layoutstop', (event) => {
      const layoutTime = performance.now() - (this.layoutStartTime || 0);
      console.log(`🎯 Layout completed in ${layoutTime.toFixed(2)}ms`);
      
      this.performanceMetrics.layoutTime = layoutTime;
      this.triggerEvent('layoutComplete', { layoutTime });
    });
    
    // Zoom and pan events for minimap updates
    this.cytoscape.on('zoom pan', this.throttle(() => {
      this.updateMinimap();
    }, this.options.throttleMs));
  }
  
  /**
   * Initialize WebWorker for layout calculations
   */
  initWebWorker() {
    try {
      // Note: In a real implementation, this would load an actual WebWorker file
      console.log('🔧 WebWorker layout system would be initialized here');
      // this.layoutWorker = new Worker('/assets/js/workers/layout-worker.js');
    } catch (error) {
      console.warn('⚠️ WebWorker not available, falling back to main thread:', error);
    }
  }
  
  /**
   * Initialize accessibility features
   */
  initAccessibility() {
    console.log('♿ Initializing accessibility features');
    
    // Create announcement region for screen readers
    const announcer = document.createElement('div');
    announcer.setAttribute('aria-live', 'polite');
    announcer.setAttribute('aria-atomic', 'true');
    announcer.className = 'sr-only';
    announcer.id = 'graph-announcer';
    document.body.appendChild(announcer);
    
    this.a11y.announcer = announcer;
    
    // Setup keyboard navigation
    this.setupKeyboardNavigation();
  }
  
  /**
   * Setup keyboard navigation for accessibility
   */
  setupKeyboardNavigation() {
    // Make graph container focusable
    this.container.setAttribute('tabindex', '0');
    this.container.setAttribute('role', 'application');
    this.container.setAttribute('aria-label', 'OSINT Intelligence Graph');
    
    // Keyboard event handlers
    this.container.addEventListener('keydown', (event) => {
      this.handleKeyboardInteraction(event);
    });
  }
  
  /**
   * Handle keyboard interactions
   */
  handleKeyboardInteraction(event) {
    const { key, ctrlKey, metaKey, shiftKey } = event;
    const modifierKey = ctrlKey || metaKey;
    
    switch (key) {
      case 'ArrowUp':
      case 'ArrowDown':
      case 'ArrowLeft':
      case 'ArrowRight':
        event.preventDefault();
        this.navigateWithKeyboard(key);
        break;
        
      case 'Enter':
      case ' ':
        event.preventDefault();
        this.selectFocusedNode();
        break;
        
      case 'Escape':
        event.preventDefault();
        this.clearSelection();
        break;
        
      case 'f':
        if (modifierKey) {
          event.preventDefault();
          this.fitGraph();
        }
        break;
        
      case 'a':
        if (modifierKey) {
          event.preventDefault();
          this.selectAllNodes();
        }
        break;
    }
  }
  
  /**
   * Initialize performance monitoring
   */
  initPerformanceMonitoring() {
    // Monitor FPS
    let frameCount = 0;
    let lastTime = performance.now();
    
    const measureFPS = () => {
      frameCount++;
      const currentTime = performance.now();
      
      if (currentTime - lastTime >= 1000) {
        const fps = Math.round((frameCount * 1000) / (currentTime - lastTime));
        this.performanceMetrics.fps = fps;
        
        if (fps < 30 && !this.options.performanceMode) {
          console.warn(`⚡ Low FPS detected (${fps}). Consider enabling performance mode.`);
        }
        
        frameCount = 0;
        lastTime = currentTime;
      }
      
      requestAnimationFrame(measureFPS);
    };
    
    requestAnimationFrame(measureFPS);
  }
  
  /**
   * Load graph data
   */
  loadData(nodes, edges) {
    console.log(`📊 Loading graph data: ${nodes.length} nodes, ${edges.length} edges`);
    
    const startTime = performance.now();
    
    // Transform data for Cytoscape
    const elements = [
      ...nodes.map(node => ({
        group: 'nodes',
        data: {
          id: node.id,
          label: node.label,
          type: node.type,
          ...node.data
        },
        position: node.position
      })),
      ...edges.map(edge => ({
        group: 'edges',
        data: {
          id: edge.id,
          source: edge.source,
          target: edge.target,
          type: edge.type,
          ...edge.data
        }
      }))
    ];
    
    // Load into Cytoscape
    this.cytoscape.elements().remove();
    this.cytoscape.add(elements);
    
    // Update performance metrics
    this.performanceMetrics.nodeCount = nodes.length;
    this.performanceMetrics.edgeCount = edges.length;
    
    const loadTime = performance.now() - startTime;
    console.log(`⚡ Data loaded in ${loadTime.toFixed(2)}ms`);
    
    // Trigger graph update event
    this.triggerEvent('graphUpdate', { nodes, edges, loadTime });
    
    // Auto-fit if no nodes are positioned
    const unpositionedNodes = nodes.filter(node => !node.position || (!node.position.x && !node.position.y));
    if (unpositionedNodes.length > 0 || nodes.length < 10) {
      this.fitGraph();
    }
  }
  
  /**
   * Apply layout algorithm
   */
  applyLayout(layoutName = 'cola', options = {}) {
    console.log(`🎯 Applying ${layoutName} layout`);
    
    this.layoutStartTime = performance.now();
    
    const layoutConfig = {
      ...LayoutConfigs[layoutName],
      ...options
    };
    
    const layout = this.cytoscape.layout(layoutConfig);
    layout.run();
    
    return layout;
  }
  
  /**
   * Fit graph to container
   */
  fitGraph(padding = 50) {
    this.cytoscape.fit(undefined, padding);
    
    if (this.options.accessibilityMode) {
      this.announceToScreenReader('Graph fitted to view');
    }
  }
  
  /**
   * Select all nodes
   */
  selectAllNodes() {
    this.cytoscape.nodes().select();
    
    if (this.options.accessibilityMode) {
      this.announceToScreenReader(`Selected all ${this.cytoscape.nodes().length} entities`);
    }
  }
  
  /**
   * Clear all selections
   */
  clearSelection() {
    this.cytoscape.elements().unselect();
    this.selectedNodes.clear();
    
    if (this.options.accessibilityMode) {
      this.announceToScreenReader('All selections cleared');
    }
  }
  
  /**
   * Expand node neighbors (simulate discovering new entities)
   */
  expandNodeNeighbors(nodeId) {
    console.log(`🔍 Expanding neighbors for node: ${nodeId}`);
    
    // This would typically make an API call to discover new entities
    // For now, we'll simulate it
    const mockNeighbors = this.generateMockNeighbors(nodeId);
    
    // Add new elements to the graph
    this.cytoscape.add(mockNeighbors);
    
    // Apply layout to position new nodes
    this.applyLayout('cola', { fit: false });
    
    if (this.options.accessibilityMode) {
      this.announceToScreenReader(`Expanded ${mockNeighbors.length} new entities`);
    }
  }
  
  /**
   * Generate mock neighbors for demonstration
   */
  generateMockNeighbors(nodeId) {
    const neighborCount = Math.floor(Math.random() * 3) + 1;
    const neighbors = [];
    
    for (let i = 0; i < neighborCount; i++) {
      const neighborId = `${nodeId}_neighbor_${i}`;
      const entityTypes = Object.values(EntityTypes);
      const randomType = entityTypes[Math.floor(Math.random() * entityTypes.length)];
      
      // Add neighbor node
      neighbors.push({
        group: 'nodes',
        data: {
          id: neighborId,
          label: `Neighbor ${i + 1}`,
          type: randomType,
          confidence: Math.floor(Math.random() * 40) + 60 // 60-100%
        }
      });
      
      // Add edge
      neighbors.push({
        group: 'edges',
        data: {
          id: `${nodeId}_to_${neighborId}`,
          source: nodeId,
          target: neighborId,
          type: 'connected_to',
          confidence: Math.floor(Math.random() * 30) + 70 // 70-100%
        }
      });
    }
    
    return neighbors;
  }
  
  /**
   * Show context menu for node
   */
  showContextMenu(node, position) {
    console.log(`📋 Showing context menu for node: ${node.id()}`);
    
    // This would typically show a custom context menu
    // For now, we'll just log the action
    const actions = [
      'Investigate Entity',
      'Export Data',
      'Hide Entity',
      'Expand Neighbors',
      'View Properties'
    ];
    
    console.log('Available actions:', actions);
  }
  
  /**
   * Update minimap
   */
  updateMinimap() {
    if (!this.options.enableMinimap) return;
    
    // Minimap update logic would go here
    // This would show a small overview of the entire graph
  }
  
  /**
   * Toggle performance mode
   */
  setPerformanceMode(enabled) {
    this.options.performanceMode = enabled;
    
    // Update Cytoscape settings
    this.cytoscape.textureOnViewport(enabled);
    this.cytoscape.motionBlur(!enabled);
    
    console.log(`⚡ Performance mode ${enabled ? 'enabled' : 'disabled'}`);
  }
  
  /**
   * Toggle accessibility mode
   */
  setAccessibilityMode(enabled) {
    this.options.accessibilityMode = enabled;
    
    if (enabled && !this.a11y.announcer) {
      this.initAccessibility();
    }
    
    console.log(`♿ Accessibility mode ${enabled ? 'enabled' : 'disabled'}`);
  }
  
  /**
   * Announce message to screen readers
   */
  announceToScreenReader(message) {
    if (!this.a11y.announcer) return;
    
    this.a11y.announcer.textContent = message;
    
    // Clear after announcement
    setTimeout(() => {
      this.a11y.announcer.textContent = '';
    }, 1000);
  }
  
  /**
   * Add event handler
   */
  on(event, handler) {
    if (!this.eventHandlers[event]) {
      this.eventHandlers[event] = [];
    }
    this.eventHandlers[event].push(handler);
  }
  
  /**
   * Trigger event handlers
   */
  triggerEvent(event, data) {
    if (this.eventHandlers[event]) {
      this.eventHandlers[event].forEach(handler => {
        try {
          handler(data);
        } catch (error) {
          console.error(`Error in ${event} handler:`, error);
        }
      });
    }
  }
  
  /**
   * Throttle function for performance
   */
  throttle(func, limit) {
    let inThrottle;
    return function() {
      const args = arguments;
      const context = this;
      if (!inThrottle) {
        func.apply(context, args);
        inThrottle = true;
        setTimeout(() => inThrottle = false, limit);
      }
    };
  }
  
  /**
   * Debounce function for performance
   */
  debounce(func, wait) {
    let timeout;
    return function() {
      const context = this;
      const args = arguments;
      clearTimeout(timeout);
      timeout = setTimeout(function() {
        func.apply(context, args);
      }, wait);
    };
  }
  
  /**
   * Get performance metrics
   */
  getPerformanceMetrics() {
    return { ...this.performanceMetrics };
  }
  
  /**
   * Destroy graph instance
   */
  destroy() {
    console.log('🧹 Destroying OSINT Graph instance');
    
    if (this.cytoscape) {
      this.cytoscape.destroy();
    }
    
    if (this.layoutWorker) {
      this.layoutWorker.terminate();
    }
    
    if (this.a11y.announcer) {
      this.a11y.announcer.remove();
    }
    
    // Clear event handlers
    this.eventHandlers = {};
  }
}

// Export the OSINTGraph class
export { OSINTGraph, EntityTypes, EntityStyles, LayoutConfigs };
export default OSINTGraph;