/**
 * JavaScript Hooks for Glossary Lab Interactive Components
 *
 * Provides client-side functionality for:
 * - Network visualization with D3.js force simulation
 * - Interactive chart rendering for performance metrics
 * - Real-time data export functionality
 * - Dynamic filtering and search enhancements
 */

// Network Visualization Hook using D3.js
export const NetworkVisualization = {
  mounted() {
    console.debug("NetworkVisualization hook mounted");
    this.initializeVisualization();

    // Bind resize handler to preserve reference for removal
    this.handleResize = () => {
      this.resizeVisualization();
    };

    // Listen for network data updates from LiveView
    this.handleEvent("update_network", (data) => {
      this.updateVisualization(data);
    });

    // Handle window resize with bound handler
    window.addEventListener('resize', this.handleResize);
  },

  destroyed() {
    // Cleanup D3 elements and event listeners
    if (this.simulation) {
      this.simulation.stop();
    }
    if (this.handleResize) {
      window.removeEventListener('resize', this.handleResize);
    }
  },

  initializeVisualization() {
    // d3 loaded dynamically by app.js - resolve from window at call time
    const d3 = window.d3;
    if (!d3) {
      this.el.innerHTML = '<div class="text-center p-4 text-gray-400">Network visualization loading...</div>';
      return;
    }

    const container = this.el;
    const width = container.clientWidth;
    const height = container.clientHeight || 400;

    // Clear any existing content safely
    while (container.firstChild) {
      container.removeChild(container.firstChild);
    }

    // Create SVG
    this.svg = d3.select(container)
      .append('svg')
      .attr('width', width)
      .attr('height', height)
      .style('background-color', '#1f2937'); // gray-800

    // Create zoom behavior
    const zoom = d3.zoom()
      .scaleExtent([0.1, 4])
      .on('zoom', (event) => {
        this.g.attr('transform', event.transform);
      });

    this.svg.call(zoom);

    // Create main group for zoomable content
    this.g = this.svg.append('g');

    // Initialize force simulation
    this.simulation = d3.forceSimulation()
      .force('link', d3.forceLink().id(d => d.id).distance(100))
      .force('charge', d3.forceManyBody().strength(-300))
      .force('center', d3.forceCenter(width / 2, height / 2))
      .force('collision', d3.forceCollide().radius(30));

    // Add loading message
    this.showLoadingMessage();
  },

  updateVisualization(data) {
    if (!data || !data.nodes || !data.links) {
      console.warn("Invalid network data received");
      return;
    }

    console.debug(`Updating network with ${data.nodes.length} nodes and ${data.links.length} links`);

    // Remove loading message
    this.g.selectAll('.loading-message').remove();

    const nodes = data.nodes.map(d => ({...d}));
    const links = data.links.map(d => ({...d}));

    // Color scale for categories
    const colorScale = d3.scaleOrdinal()
      .domain(['architecture', 'security', 'storage', 'osint', 'quality', 'agents', 'epistemic'])
      .range(['#3b82f6', '#ef4444', '#10b981', '#f59e0b', '#8b5cf6', '#06b6d4', '#f97316']);

    // Size scale for cross-reference count
    const sizeScale = d3.scaleLinear()
      .domain(d3.extent(nodes, d => d.cross_ref_count))
      .range([8, 25]);

    // Update links
    const link = this.g.selectAll('.link')
      .data(links, d => `${d.source.id || d.source}-${d.target.id || d.target}`);

    link.exit().remove();

    const linkEnter = link.enter()
      .append('line')
      .attr('class', 'link')
      .style('stroke', '#4b5563') // gray-600
      .style('stroke-opacity', 0.6)
      .style('stroke-width', 2);

    const linkUpdate = linkEnter.merge(link);

    // Update nodes
    const node = this.g.selectAll('.node')
      .data(nodes, d => d.id);

    node.exit().remove();

    const nodeEnter = node.enter()
      .append('g')
      .attr('class', 'node')
      .call(this.createDragBehavior());

    // Add circles to nodes
    nodeEnter.append('circle')
      .attr('r', d => sizeScale(d.cross_ref_count))
      .style('fill', d => colorScale(d.category))
      .style('stroke', '#ffffff')
      .style('stroke-width', 2)
      .style('cursor', 'pointer');

    // Add labels to nodes
    nodeEnter.append('text')
      .text(d => d.title.length > 20 ? d.title.substring(0, 20) + '...' : d.title)
      .attr('dx', d => sizeScale(d.cross_ref_count) + 5)
      .attr('dy', 4)
      .style('font-size', '12px')
      .style('fill', '#d1d5db') // gray-300
      .style('pointer-events', 'none');

    const nodeUpdate = nodeEnter.merge(node);

    // Add hover effects
    nodeUpdate.select('circle')
      .on('mouseover', (event, d) => {
        this.showTooltip(event, d);
        // Highlight connected nodes
        this.highlightConnectedNodes(d.id);
      })
      .on('mouseout', () => {
        this.hideTooltip();
        this.clearHighlights();
      })
      .on('click', (event, d) => {
        this.pushEvent("select_term_from_network", {term_id: d.id});
      });

    // Update simulation
    this.simulation.nodes(nodes);
    this.simulation.force('link').links(links);
    this.simulation.alpha(1).restart();

    // Update positions on tick
    this.simulation.on('tick', () => {
      linkUpdate
        .attr('x1', d => d.source.x)
        .attr('y1', d => d.source.y)
        .attr('x2', d => d.target.x)
        .attr('y2', d => d.target.y);

      nodeUpdate
        .attr('transform', d => `translate(${d.x},${d.y})`);
    });
  },

  createDragBehavior() {
    return d3.drag()
      .on('start', (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0.3).restart();
        d.fx = d.x;
        d.fy = d.y;
      })
      .on('drag', (event, d) => {
        d.fx = event.x;
        d.fy = event.y;
      })
      .on('end', (event, d) => {
        if (!event.active) this.simulation.alphaTarget(0);
        d.fx = null;
        d.fy = null;
      });
  },

  showTooltip(event, d) {
    const tooltip = d3.select('body')
      .append('div')
      .attr('class', 'network-tooltip')
      .style('position', 'absolute')
      .style('background', '#1f2937')
      .style('color', '#ffffff')
      .style('padding', '10px')
      .style('border-radius', '6px')
      .style('border', '1px solid #4b5563')
      .style('font-size', '12px')
      .style('pointer-events', 'none')
      .style('z-index', '1000');

    // Safely set tooltip content
    const titleElement = document.createElement('strong');
    titleElement.textContent = d.title;

    const categoryText = document.createTextNode(`Category: ${d.category}`);
    const complexityText = document.createTextNode(`Complexity: ${d.complexity}`);
    const crossRefsText = document.createTextNode(`Cross-refs: ${d.cross_ref_count}`);

    const tooltipDiv = tooltip.node();
    tooltipDiv.appendChild(titleElement);
    tooltipDiv.appendChild(document.createElement('br'));
    tooltipDiv.appendChild(categoryText);
    tooltipDiv.appendChild(document.createElement('br'));
    tooltipDiv.appendChild(complexityText);
    tooltipDiv.appendChild(document.createElement('br'));
    tooltipDiv.appendChild(crossRefsText);

    tooltip
      .style('left', (event.pageX + 10) + 'px')
      .style('top', (event.pageY - 10) + 'px');
  },

  hideTooltip() {
    d3.selectAll('.network-tooltip').remove();
  },

  highlightConnectedNodes(nodeId) {
    // Dim all nodes and links
    this.g.selectAll('.node circle')
      .style('opacity', 0.3);
    this.g.selectAll('.link')
      .style('opacity', 0.1);

    // Highlight selected node
    this.g.selectAll('.node')
      .filter(d => d.id === nodeId)
      .select('circle')
      .style('opacity', 1)
      .style('stroke-width', 3);

    // Highlight connected nodes and links
    this.g.selectAll('.link')
      .filter(d => d.source.id === nodeId || d.target.id === nodeId)
      .style('opacity', 0.8)
      .each(function(d) {
        // Highlight connected nodes
        const connectedId = d.source.id === nodeId ? d.target.id : d.source.id;
        d3.selectAll('.node')
          .filter(node => node.id === connectedId)
          .select('circle')
          .style('opacity', 0.8);
      });
  },

  clearHighlights() {
    this.g.selectAll('.node circle')
      .style('opacity', 1)
      .style('stroke-width', 2);
    this.g.selectAll('.link')
      .style('opacity', 0.6);
  },

  showLoadingMessage() {
    this.g.append('text')
      .attr('class', 'loading-message')
      .attr('x', this.svg.attr('width') / 2)
      .attr('y', this.svg.attr('height') / 2)
      .attr('text-anchor', 'middle')
      .style('fill', '#9ca3af')
      .style('font-size', '16px')
      .text('Click "Analyze Network" to generate visualization');
  },

  resizeVisualization() {
    if (!this.svg) return;

    const container = this.el;
    const width = container.clientWidth;
    const height = container.clientHeight || 400;

    this.svg
      .attr('width', width)
      .attr('height', height);

    if (this.simulation) {
      this.simulation
        .force('center', d3.forceCenter(width / 2, height / 2))
        .alpha(0.3)
        .restart();
    }
  }
};

// Performance Chart Hook
export const PerformanceChart = {
  mounted() {
    console.debug("PerformanceChart hook mounted");
    this.initializeChart();

    this.handleEvent("update_performance_data", (data) => {
      this.updateChart(data);
    });
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Response Time (ms)',
          data: [],
          borderColor: '#3b82f6',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            labels: {
              color: '#d1d5db'
            }
          }
        },
        scales: {
          x: {
            ticks: {
              color: '#9ca3af'
            },
            grid: {
              color: 'rgba(156, 163, 175, 0.1)'
            }
          },
          y: {
            ticks: {
              color: '#9ca3af'
            },
            grid: {
              color: 'rgba(156, 163, 175, 0.1)'
            }
          }
        }
      }
    });
  },

  updateChart(data) {
    if (!this.chart || !data) return;

    this.chart.data.labels = data.labels;
    this.chart.data.datasets[0].data = data.values;
    this.chart.update('none'); // No animation for real-time updates
  }
};

// Export Download Hook
export const ExportDownload = {
  mounted() {
    this.handleEvent("download_json", ({data, filename}) => {
      this.downloadFile(data, filename, 'application/json');
    });

    this.handleEvent("download_csv", ({data, filename}) => {
      this.downloadFile(data, filename, 'text/csv');
    });

    this.handleEvent("download_html", ({data, filename}) => {
      this.downloadFile(data, filename, 'text/html');
    });
  },

  downloadFile(data, filename, mimeType) {
    const blob = new Blob([data], { type: mimeType });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    window.URL.revokeObjectURL(url);
  }
};

// Search Enhancement Hook
export const SearchEnhancement = {
  mounted() {
    console.debug("SearchEnhancement hook mounted");

    // Add keyboard shortcuts
    this.el.addEventListener('keydown', (event) => {
      if (event.ctrlKey || event.metaKey) {
        switch (event.key) {
          case 'k':
            event.preventDefault();
            this.focusSearchInput();
            break;
          case 'Enter':
            event.preventDefault();
            this.triggerSearch();
            break;
        }
      }
    });

    // Add search suggestions
    this.setupSearchSuggestions();
  },

  focusSearchInput() {
    const searchInput = this.el.querySelector('input[name="query"]');
    if (searchInput) {
      searchInput.focus();
      searchInput.select();
    }
  },

  triggerSearch() {
    const form = this.el.querySelector('form');
    if (form) {
      form.dispatchEvent(new Event('submit', { bubbles: true }));
    }
  },

  setupSearchSuggestions() {
    const searchInput = this.el.querySelector('input[name="query"]');
    if (!searchInput) return;

    const suggestions = [
      'agent', 'security', 'storage', 'elixir', 'otp', 'beam',
      'quality', 'architecture', 'osint', 'epistemic', 'trinity',
      'supervisor', 'genserver', 'phoenix', 'liveview'
    ];

    searchInput.addEventListener('input', (event) => {
      const value = event.target.value.toLowerCase();
      if (value.length < 2) return;

      const matches = suggestions.filter(s => s.includes(value));
      this.showSuggestions(matches.slice(0, 5), searchInput);
    });

    searchInput.addEventListener('blur', () => {
      // Delay hiding to allow for suggestion clicks
      setTimeout(() => this.hideSuggestions(), 150);
    });
  },

  showSuggestions(suggestions, input) {
    this.hideSuggestions();

    if (suggestions.length === 0) return;

    const dropdown = document.createElement('div');
    dropdown.className = 'search-suggestions absolute z-50 mt-1 w-full bg-gray-800 border border-gray-600 rounded-lg shadow-lg max-h-48 overflow-y-auto';

    suggestions.forEach(suggestion => {
      const item = document.createElement('div');
      item.className = 'px-4 py-2 hover:bg-gray-700 cursor-pointer text-gray-200 text-sm';
      item.textContent = suggestion;
      item.addEventListener('click', () => {
        input.value = suggestion;
        this.triggerSearch();
        this.hideSuggestions();
      });
      dropdown.appendChild(item);
    });

    input.parentElement.style.position = 'relative';
    input.parentElement.appendChild(dropdown);
  },

  hideSuggestions() {
    const existing = document.querySelector('.search-suggestions');
    if (existing) {
      existing.remove();
    }
  }
};

// Main hooks object for Phoenix LiveView
export default {
  NetworkVisualization,
  PerformanceChart,
  ExportDownload,
  SearchEnhancement
};