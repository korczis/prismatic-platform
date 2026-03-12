/**
 * Maltego-grade Visual Link Analysis Engine
 *
 * Core Cytoscape.js-based graph visualization with real-time updates,
 * transform operations, case management, and enterprise-grade UI/UX.
 */

import cytoscape from 'cytoscape';
import dagre from 'cytoscape-dagre';
import fcose from 'cytoscape-fcose';
import cola from 'cytoscape-cola';
import spread from 'cytoscape-spread';
import cise from 'cytoscape-cise';
import popper from 'cytoscape-popper';

// Register layout extensions
cytoscape.use(dagre);
cytoscape.use(fcose);
cytoscape.use(cola);
cytoscape.use(spread);
cytoscape.use(cise);
cytoscape.use(popper);

export default class LinkAnalysisEngine {
  constructor(container, liveSocket) {
    this.container = container;
    this.liveSocket = liveSocket;
    this.cy = null;
    this.currentLayout = 'fcose';
    this.selectedNodes = new Set();
    this.contextMenu = null;
    this.loading = false;

    // Visual state
    this.showLabels = true;
    this.showEdgeLabels = false;
    this.nodeSize = 'confidence'; // 'confidence' | 'degree' | 'fixed'
    this.colorScheme = 'type'; // 'type' | 'confidence' | 'custom'

    this.init();
  }

  init() {
    this.setupCytoscape();
    this.setupEventHandlers();
    this.setupContextMenu();
    this.setupKeyboardShortcuts();
  }

  setupCytoscape() {
    this.cy = cytoscape({
      container: this.container,

      style: [
        // Node styles
        {
          selector: 'node',
          style: {
            'background-color': (node) => this.getNodeColor(node),
            'border-color': '#000',
            'border-width': 1,
            'border-opacity': 0.2,
            width: (node) => this.getNodeSize(node),
            height: (node) => this.getNodeSize(node),
            label: (node) => (this.showLabels ? node.data('label') : ''),
            'text-valign': 'center',
            'text-halign': 'center',
            'text-max-width': '80px',
            'text-wrap': 'wrap',
            'text-overflow-wrap': 'anywhere',
            'font-size': '10px',
            'font-family': 'Inter, system-ui, sans-serif',
            color: '#374151',
            'text-outline-color': '#fff',
            'text-outline-width': 1,
            'overlay-opacity': 0,
          },
        },

        // Selected node styles
        {
          selector: 'node:selected',
          style: {
            'border-color': '#3B82F6',
            'border-width': 3,
            'border-opacity': 1,
          },
        },

        // Hovered node styles
        {
          selector: 'node:active',
          style: {
            'overlay-color': '#3B82F6',
            'overlay-opacity': 0.1,
          },
        },

        // Edge styles
        {
          selector: 'edge',
          style: {
            width: 2,
            'line-color': '#9CA3AF',
            'target-arrow-color': '#9CA3AF',
            'target-arrow-shape': 'triangle',
            'curve-style': 'bezier',
            'arrow-scale': 1,
            label: (edge) => (this.showEdgeLabels ? edge.data('kind') : ''),
            'font-size': '8px',
            'font-family': 'Inter, system-ui, sans-serif',
            'text-rotation': 'autorotate',
            color: '#6B7280',
            'text-outline-color': '#fff',
            'text-outline-width': 1,
          },
        },

        // Selected edge styles
        {
          selector: 'edge:selected',
          style: {
            'line-color': '#3B82F6',
            'target-arrow-color': '#3B82F6',
            width: 3,
          },
        },

        // Entity type specific styles
        {
          selector: 'node[type="email"]',
          style: {
            shape: 'round-rectangle',
            'background-color': '#EF4444',
          },
        },
        {
          selector: 'node[type="domain"]',
          style: {
            shape: 'hexagon',
            'background-color': '#10B981',
          },
        },
        {
          selector: 'node[type="ip"]',
          style: {
            shape: 'diamond',
            'background-color': '#F59E0B',
          },
        },
        {
          selector: 'node[type="person"]',
          style: {
            shape: 'ellipse',
            'background-color': '#8B5CF6',
          },
        },
        {
          selector: 'node[type="phone"]',
          style: {
            shape: 'round-tag',
            'background-color': '#06B6D4',
          },
        },
        {
          selector: 'node[type="account"]',
          style: {
            shape: 'cut-rectangle',
            'background-color': '#84CC16',
          },
        },
        {
          selector: 'node[type="asset"]',
          style: {
            shape: 'barrel',
            'background-color': '#F97316',
          },
        },
        {
          selector: 'node[type="doc"]',
          style: {
            shape: 'round-rectangle',
            'background-color': '#6366F1',
          },
        },

        // Loading and disabled states
        {
          selector: 'node.loading',
          style: {
            'background-opacity': 0.5,
            'border-style': 'dashed',
          },
        },
        {
          selector: 'node.disabled',
          style: {
            opacity: 0.3,
          },
        },
      ],

      layout: {
        name: 'fcose',
        animate: true,
        animationDuration: 1000,
        randomize: false,
        fit: true,
        padding: 50,
      },

      // Interaction options
      minZoom: 0.1,
      maxZoom: 3,
      wheelSensitivity: 0.2,
      boxSelectionEnabled: true,
      selectionType: 'additive',
    });
  }

  setupEventHandlers() {
    // Node interaction events
    this.cy.on('tap', 'node', (evt) => {
      const node = evt.target;
      this.selectNode(node);
      this.pushEvent('node_selected', { id: node.id() });
    });

    this.cy.on('cxttap', 'node', (evt) => {
      evt.preventDefault();
      const node = evt.target;
      this.showContextMenu(evt.renderedPosition, node);
    });

    // Edge interaction events
    this.cy.on('tap', 'edge', (evt) => {
      const edge = evt.target;
      this.pushEvent('edge_selected', {
        id: edge.id(),
        source: edge.source().id(),
        target: edge.target().id(),
        kind: edge.data('kind'),
      });
    });

    // Background events
    this.cy.on('tap', (evt) => {
      if (evt.target === this.cy) {
        this.clearSelection();
        this.hideContextMenu();
      }
    });

    // Layout events
    this.cy.on('layoutstop', () => {
      this.pushEvent('layout_complete', { layout: this.currentLayout });
    });

    // Viewport events for performance
    this.cy.on(
      'zoom pan',
      this.debounce(() => {
        this.updateVisibility();
      }, 100)
    );
  }

  setupContextMenu() {
    // Create context menu element
    const menu = document.createElement('div');
    menu.className = 'link-analysis-context-menu';
    menu.style.cssText = `
      position: fixed;
      background: white;
      border: 1px solid #e5e7eb;
      border-radius: 8px;
      box-shadow: 0 10px 15px -3px rgb(0 0 0 / 0.1);
      z-index: 1000;
      display: none;
      min-width: 200px;
      padding: 8px 0;
    `;
    document.body.appendChild(menu);
    this.contextMenu = menu;
  }

  showContextMenu(position, node) {
    const menu = this.contextMenu;
    const nodeData = node.data();

    // Build menu items based on node type and capabilities
    const menuItems = [
      { label: `Expand ${nodeData.label}`, action: 'expand', icon: '🔍' },
      { label: 'Expand by Type', action: 'expand_slice', icon: '📊' },
      { label: 'Find Paths', action: 'find_paths', icon: '🛤️' },
      { label: 'Enrich Data', action: 'enrich', icon: '✨' },
      { separator: true },
      { label: 'Add Note', action: 'add_note', icon: '📝' },
      { label: 'Add Evidence', action: 'add_evidence', icon: '📎' },
      { label: 'Bookmark', action: 'bookmark', icon: '⭐' },
      { separator: true },
      { label: 'Hide Node', action: 'hide', icon: '👁️' },
      { label: 'Remove Node', action: 'remove', icon: '🗑️' },
    ];

    menu.innerHTML = menuItems
      .map((item) => {
        if (item.separator) {
          return '<div style="height: 1px; background: #e5e7eb; margin: 4px 0;"></div>';
        }
        return `
        <div class="menu-item" data-action="${item.action}" style="
          padding: 8px 16px;
          cursor: pointer;
          display: flex;
          align-items: center;
          gap: 8px;
          font-size: 14px;
          color: #374151;
        ">
          <span style="font-size: 16px;">${item.icon}</span>
          ${item.label}
        </div>
      `;
      })
      .join('');

    // Position menu
    menu.style.left = `${position.x}px`;
    menu.style.top = `${position.y}px`;
    menu.style.display = 'block';

    // Add event listeners
    menu.querySelectorAll('.menu-item').forEach((item) => {
      item.addEventListener('mouseenter', () => {
        item.style.backgroundColor = '#f3f4f6';
      });
      item.addEventListener('mouseleave', () => {
        item.style.backgroundColor = 'transparent';
      });
      item.addEventListener('click', () => {
        const action = item.dataset.action;
        this.handleContextAction(action, node);
        this.hideContextMenu();
      });
    });

    // Close menu on outside click
    setTimeout(() => {
      document.addEventListener('click', this.hideContextMenu.bind(this), { once: true });
    }, 0);
  }

  hideContextMenu() {
    if (this.contextMenu) {
      this.contextMenu.style.display = 'none';
    }
  }

  handleContextAction(action, node) {
    const nodeId = node.id();

    switch (action) {
      case 'expand':
        this.pushEvent('expand_node', { id: nodeId });
        break;
      case 'expand_slice':
        this.showExpandSliceDialog(nodeId);
        break;
      case 'find_paths':
        this.showFindPathsDialog(nodeId);
        break;
      case 'enrich':
        this.showEnrichDialog(nodeId);
        break;
      case 'add_note':
        this.showAddNoteDialog(nodeId);
        break;
      case 'add_evidence':
        this.showAddEvidenceDialog(nodeId);
        break;
      case 'bookmark':
        this.pushEvent('bookmark_node', { id: nodeId });
        break;
      case 'hide':
        this.hideNode(nodeId);
        break;
      case 'remove':
        this.removeNode(nodeId);
        break;
    }
  }

  setupKeyboardShortcuts() {
    document.addEventListener('keydown', (evt) => {
      if (evt.target.closest('.link-analysis-container')) {
        switch (evt.key) {
          case 'Delete':
          case 'Backspace':
            this.removeSelectedNodes();
            break;
          case 'a':
            if (evt.ctrlKey || evt.metaKey) {
              evt.preventDefault();
              this.selectAllNodes();
            }
            break;
          case 'f':
            if (evt.ctrlKey || evt.metaKey) {
              evt.preventDefault();
              this.focusSearch();
            }
            break;
          case 'Escape':
            this.clearSelection();
            this.hideContextMenu();
            break;
          case ' ':
            evt.preventDefault();
            this.fitToContent();
            break;
        }
      }
    });
  }

  // Public API methods

  addNode(nodeData) {
    const node = {
      group: 'nodes',
      data: {
        id: nodeData.id,
        label: nodeData.label,
        type: nodeData.type,
        confidence: (nodeData.metrics && nodeData.metrics.confidence) || 0.5,
        sources: (nodeData.metrics && nodeData.metrics.sources) || 1,
        recency: (nodeData.metrics && nodeData.metrics.recency) || 0.5,
        attrs: nodeData.attrs || {},
      },
    };

    this.cy.add(node);
    return this.cy.getElementById(nodeData.id);
  }

  addEdge(edgeData) {
    const edge = {
      group: 'edges',
      data: {
        id: edgeData.id,
        source: edgeData.source,
        target: edgeData.target,
        kind: edgeData.kind,
        weight: edgeData.weight || 1,
        confidence: edgeData.confidence || 0.5,
        observed_at: edgeData.observed_at,
      },
    };

    this.cy.add(edge);
    return this.cy.getElementById(edgeData.id);
  }

  updateGraph(graphData) {
    this.setLoading(true);

    // Add new nodes
    if (graphData.nodes) {
      graphData.nodes.forEach((nodeData) => {
        if (!this.cy.getElementById(nodeData.id).length) {
          this.addNode(nodeData);
        }
      });
    }

    // Add new edges
    if (graphData.edges) {
      graphData.edges.forEach((edgeData) => {
        if (!this.cy.getElementById(edgeData.id).length) {
          this.addEdge(edgeData);
        }
      });
    }

    // Remove specified nodes and edges
    if (graphData.remove) {
      if (graphData.remove.nodes) {
        graphData.remove.nodes.forEach((nodeId) => {
          this.cy.getElementById(nodeId).remove();
        });
      }
      if (graphData.remove.edges) {
        graphData.remove.edges.forEach((edgeId) => {
          this.cy.getElementById(edgeId).remove();
        });
      }
    }

    // Re-run layout if new elements were added
    if ((graphData.nodes && graphData.nodes.length) || (graphData.edges && graphData.edges.length)) {
      this.runLayout();
    }

    this.setLoading(false);
  }

  setLoading(loading) {
    this.loading = loading;
    const container = this.container.parentElement;

    if (loading) {
      container.classList.add('loading');
      this.showSpinner();
    } else {
      container.classList.remove('loading');
      this.hideSpinner();
    }
  }

  showSpinner() {
    let spinner = this.container.querySelector('.graph-spinner');
    if (!spinner) {
      spinner = document.createElement('div');
      spinner.className = 'graph-spinner';
      spinner.innerHTML = `
        <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
        <div class="text-sm text-gray-600 mt-2">Loading...</div>
      `;
      spinner.style.cssText = `
        position: absolute;
        top: 50%;
        left: 50%;
        transform: translate(-50%, -50%);
        display: flex;
        flex-direction: column;
        align-items: center;
        background: rgba(255, 255, 255, 0.9);
        padding: 20px;
        border-radius: 8px;
        z-index: 10;
      `;
      this.container.appendChild(spinner);
    }
    spinner.style.display = 'flex';
  }

  hideSpinner() {
    const spinner = this.container.querySelector('.graph-spinner');
    if (spinner) {
      spinner.style.display = 'none';
    }
  }

  runLayout(layoutName = this.currentLayout) {
    this.currentLayout = layoutName;

    const layoutConfigs = {
      fcose: {
        name: 'fcose',
        animate: true,
        animationDuration: 1000,
        randomize: false,
        fit: true,
        padding: 50,
        nodeSeparation: 75,
        idealEdgeLength: 50,
        edgeElasticity: 0.45,
        nestingFactor: 0.1,
        gravity: 0.25,
        numIter: 2500,
        tile: true,
        tilingPaddingVertical: 10,
        tilingPaddingHorizontal: 10,
      },
      dagre: {
        name: 'dagre',
        animate: true,
        animationDuration: 1000,
        fit: true,
        padding: 50,
        nodeSep: 50,
        edgeSep: 10,
        rankSep: 50,
        rankDir: 'TB',
      },
      cola: {
        name: 'cola',
        animate: true,
        animationDuration: 1000,
        maxSimulationTime: 4000,
        fit: true,
        padding: 50,
        nodeSpacing: 50,
        edgeLength: 100,
        convergenceThreshold: 0.01,
      },
      spread: {
        name: 'spread',
        animate: true,
        animationDuration: 1000,
        fit: true,
        padding: 50,
        minDist: 50,
      },
      circle: {
        name: 'circle',
        animate: true,
        animationDuration: 1000,
        fit: true,
        padding: 50,
        radius: Math.min(this.container.clientWidth, this.container.clientHeight) / 3,
      },
    };

    const layout = this.cy.layout(layoutConfigs[layoutName] || layoutConfigs.fcose);
    layout.run();
  }

  // Node management
  selectNode(node) {
    this.selectedNodes.add(node.id());
    node.addClass('selected');
  }

  selectAllNodes() {
    this.cy.nodes().forEach((node) => {
      this.selectNode(node);
    });
  }

  clearSelection() {
    this.selectedNodes.clear();
    this.cy.elements().removeClass('selected');
  }

  removeSelectedNodes() {
    this.selectedNodes.forEach((nodeId) => {
      this.removeNode(nodeId);
    });
    this.clearSelection();
  }

  removeNode(nodeId) {
    this.cy.getElementById(nodeId).remove();
    this.selectedNodes.delete(nodeId);
    this.pushEvent('node_removed', { id: nodeId });
  }

  hideNode(nodeId) {
    const node = this.cy.getElementById(nodeId);
    node.addClass('disabled');
    node.style('display', 'none');
  }

  // Visual configuration
  setShowLabels(show) {
    this.showLabels = show;
    this.cy.style().update();
  }

  setShowEdgeLabels(show) {
    this.showEdgeLabels = show;
    this.cy.style().update();
  }

  setNodeSize(mode) {
    this.nodeSize = mode;
    this.cy.style().update();
  }

  setColorScheme(scheme) {
    this.colorScheme = scheme;
    this.cy.style().update();
  }

  // Helper methods
  getNodeColor(node) {
    const data = node.data();

    switch (this.colorScheme) {
      case 'confidence':
        const confidence = data.confidence || 0.5;
        const hue = confidence * 120; // 0 = red, 120 = green
        return `hsl(${hue}, 70%, 50%)`;

      case 'type':
      default:
        const typeColors = {
          email: '#EF4444',
          domain: '#10B981',
          ip: '#F59E0B',
          person: '#8B5CF6',
          phone: '#06B6D4',
          account: '#84CC16',
          asset: '#F97316',
          doc: '#6366F1',
        };
        return typeColors[data.type] || '#6B7280';
    }
  }

  getNodeSize(node) {
    const data = node.data();
    const baseSize = 30;

    switch (this.nodeSize) {
      case 'confidence':
        const confidence = data.confidence || 0.5;
        return baseSize + confidence * 20;

      case 'degree':
        const degree = node.degree();
        return baseSize + Math.min(degree, 10) * 3;

      case 'fixed':
      default:
        return baseSize;
    }
  }

  updateVisibility() {
    // Hide labels on high zoom levels for performance
    const zoom = this.cy.zoom();
    if (zoom < 0.5) {
      this.cy.style().selector('node').style('label', '').update();
    } else if (this.showLabels) {
      this.cy
        .style()
        .selector('node')
        .style('label', (node) => node.data('label'))
        .update();
    }
  }

  fitToContent() {
    this.cy.fit(this.cy.elements(), 50);
  }

  focusSearch() {
    const searchInput = document.querySelector('.link-analysis-search input');
    if (searchInput) {
      searchInput.focus();
    }
  }

  // Utility methods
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
  }

  pushEvent(event, payload) {
    if (this.liveSocket) {
      this.liveSocket.pushEvent(event, payload);
    }
  }

  // Dialog methods (to be implemented)
  showExpandSliceDialog(nodeId) {
    this.pushEvent('show_expand_slice_dialog', { id: nodeId });
  }

  showFindPathsDialog(nodeId) {
    this.pushEvent('show_find_paths_dialog', { id: nodeId });
  }

  showEnrichDialog(nodeId) {
    this.pushEvent('show_enrich_dialog', { id: nodeId });
  }

  showAddNoteDialog(nodeId) {
    this.pushEvent('show_add_note_dialog', { id: nodeId });
  }

  showAddEvidenceDialog(nodeId) {
    this.pushEvent('show_add_evidence_dialog', { id: nodeId });
  }

  // Export/Import methods
  exportGraph(format = 'json') {
    switch (format) {
      case 'json':
        return JSON.stringify(this.cy.json());
      case 'png':
        return this.cy.png({
          output: 'blob',
          bg: 'white',
          full: true,
          scale: 2,
        });
      case 'svg':
        return this.cy.svg({ full: true });
      default:
        throw new Error(`Unsupported export format: ${format}`);
    }
  }

  importGraph(data, format = 'json') {
    switch (format) {
      case 'json':
        this.cy.json(JSON.parse(data));
        break;
      default:
        throw new Error(`Unsupported import format: ${format}`);
    }
  }

  // Cleanup
  destroy() {
    if (this.cy) {
      this.cy.destroy();
    }
    if (this.contextMenu) {
      this.contextMenu.remove();
    }
  }
}
