/**
 * Cognitive System JavaScript Hooks
 * 
 * Provides interactive visualization components for the Prismatic cognitive system
 * including agent networks, modality heatmaps, and real-time event streams.
 */

// Agent Network Visualization Hook
const AgentNetworkVisualization = {
  mounted() {
    this.initializeNetwork();
    this.setupEventListeners();
  },

  updated() {
    this.updateNetwork();
  },

  destroyed() {
    this.cleanup();
  },

  initializeNetwork() {
    // d3 loaded dynamically by app.js - resolve from window at call time
    const d3 = window.d3;
    if (!d3) {
      this.el.innerHTML = '<div class="text-center p-4 text-gray-400">Network visualization loading...</div>';
      return;
    }

    // Initialize D3.js or similar network visualization
    this.networkData = {
      nodes: [],
      edges: []
    };

    // Create SVG container
    this.svg = d3.select(this.el)
      .append("svg")
      .attr("width", "100%")
      .attr("height", "100%")
      .attr("viewBox", "0 0 800 600");

    // Add zoom behavior
    this.zoom = d3.zoom()
      .scaleExtent([0.1, 4])
      .on("zoom", (event) => {
        this.container.attr("transform", event.transform);
      });

    this.svg.call(this.zoom);

    // Create container for network elements
    this.container = this.svg.append("g");

    // Initialize force simulation
    this.simulation = d3.forceSimulation()
      .force("link", d3.forceLink().id(d => d.id))
      .force("charge", d3.forceManyBody().strength(-300))
      .force("center", d3.forceCenter(400, 300));

    this.renderNetwork();
  },

  updateNetwork() {
    // Update network with new data
    if (this.el.dataset.networkData) {
      try {
        const newData = JSON.parse(this.el.dataset.networkData);
        this.networkData = newData;
        this.renderNetwork();
      } catch (error) {
        console.error("Failed to parse network data:", error);
      }
    }
  },

  renderNetwork() {
    // Render nodes
    const nodes = this.container.selectAll(".node")
      .data(this.networkData.nodes || [])
      .enter()
      .append("g")
      .attr("class", "node")
      .call(d3.drag()
        .on("start", this.dragStarted.bind(this))
        .on("drag", this.dragged.bind(this))
        .on("end", this.dragEnded.bind(this)));

    // Add circles for nodes
    nodes.append("circle")
      .attr("r", d => d.type === "society" ? 20 : 15)
      .attr("fill", d => this.getNodeColor(d))
      .attr("stroke", "#fff")
      .attr("stroke-width", 2);

    // Add labels
    nodes.append("text")
      .attr("dy", ".35em")
      .attr("text-anchor", "middle")
      .attr("fill", "#333")
      .attr("font-size", "12px")
      .text(d => d.label || d.id);

    // Render edges
    const links = this.container.selectAll(".link")
      .data(this.networkData.edges || [])
      .enter()
      .append("line")
      .attr("class", "link")
      .attr("stroke", "#999")
      .attr("stroke-opacity", 0.6)
      .attr("stroke-width", 2);

    // Update simulation
    this.simulation
      .nodes(this.networkData.nodes || [])
      .on("tick", () => {
        links
          .attr("x1", d => d.source.x)
          .attr("y1", d => d.source.y)
          .attr("x2", d => d.target.x)
          .attr("y2", d => d.target.y);

        nodes
          .attr("transform", d => `translate(${d.x},${d.y})`);
      });

    this.simulation.force("link")
      .links(this.networkData.edges || []);

    this.simulation.alpha(1).restart();
  },

  getNodeColor(node) {
    const colors = {
      society: "#4F46E5",
      agent: "#059669",
      blackboard: "#DC2626"
    };
    return colors[node.type] || "#6B7280";
  },

  dragStarted(event, d) {
    if (!event.active) this.simulation.alphaTarget(0.3).restart();
    d.fx = d.x;
    d.fy = d.y;
  },

  dragged(event, d) {
    d.fx = event.x;
    d.fy = event.y;
  },

  dragEnded(event, d) {
    if (!event.active) this.simulation.alphaTarget(0);
    d.fx = null;
    d.fy = null;
  },

  setupEventListeners() {
    // Listen for Phoenix Channel events
    if (window.cognitiveChannel) {
      window.cognitiveChannel.on("society_updated", (payload) => {
        this.updateNodeData(payload.society);
      });

      window.cognitiveChannel.on("agent_updated", (payload) => {
        this.updateNodeData(payload.agent);
      });
    }
  },

  updateNodeData(entityData) {
    // Update specific node in the network
    const nodeIndex = this.networkData.nodes.findIndex(n => n.id === entityData.id);
    if (nodeIndex !== -1) {
      this.networkData.nodes[nodeIndex] = { ...this.networkData.nodes[nodeIndex], ...entityData };
      this.renderNetwork();
    }
  },

  cleanup() {
    if (this.simulation) {
      this.simulation.stop();
    }
  }
};

// Modalities Heatmap Hook
const ModalitiesHeatmap = {
  mounted() {
    this.initializeHeatmap();
  },

  updated() {
    this.updateHeatmap();
  },

  initializeHeatmap() {
    // Initialize heatmap visualization
    this.margin = { top: 20, right: 20, bottom: 30, left: 40 };
    this.width = this.el.clientWidth - this.margin.left - this.margin.right;
    this.height = 300 - this.margin.top - this.margin.bottom;

    this.svg = d3.select(this.el)
      .append("svg")
      .attr("width", this.width + this.margin.left + this.margin.right)
      .attr("height", this.height + this.margin.top + this.margin.bottom);

    this.g = this.svg.append("g")
      .attr("transform", `translate(${this.margin.left},${this.margin.top})`);

    // Create scales
    this.xScale = d3.scaleTime().range([0, this.width]);
    this.yScale = d3.scaleBand().range([this.height, 0]).padding(0.1);
    this.colorScale = d3.scaleSequential(d3.interpolateViridis).domain([0, 1]);

    this.renderHeatmap();
  },

  updateHeatmap() {
    if (this.el.dataset.heatmapData) {
      try {
        const newData = JSON.parse(this.el.dataset.heatmapData);
        this.heatmapData = newData;
        this.renderHeatmap();
      } catch (error) {
        console.error("Failed to parse heatmap data:", error);
      }
    }
  },

  renderHeatmap() {
    // Render heatmap cells
    if (!this.heatmapData || !this.heatmapData.heatmap_data) {
      return;
    }

    const data = this.heatmapData.heatmap_data;
    
    // Update scales
    this.yScale.domain(data.map(d => d.modality));
    
    // Render modality rows
    const rows = this.g.selectAll(".modality-row")
      .data(data)
      .enter()
      .append("g")
      .attr("class", "modality-row")
      .attr("transform", (d, i) => `translate(0, ${this.yScale(d.modality)})`);

    // Add modality labels
    rows.append("text")
      .attr("x", -10)
      .attr("y", this.yScale.bandwidth() / 2)
      .attr("dy", ".35em")
      .attr("text-anchor", "end")
      .attr("font-size", "12px")
      .attr("fill", "#666")
      .text(d => d.name || d.modality);

    // Add heatmap cells
    rows.selectAll(".heatmap-cell")
      .data(d => d.bins || [])
      .enter()
      .append("rect")
      .attr("class", "heatmap-cell")
      .attr("x", (d, i) => i * (this.width / 24)) // 24 hour bins
      .attr("width", this.width / 24)
      .attr("height", this.yScale.bandwidth())
      .attr("fill", d => this.colorScale(d.avg_value || 0))
      .on("mouseover", this.showTooltip.bind(this))
      .on("mouseout", this.hideTooltip.bind(this));
  },

  showTooltip(event, d) {
    // Show tooltip with modality value details
    const tooltip = d3.select("body").append("div")
      .attr("class", "heatmap-tooltip")
      .style("position", "absolute")
      .style("background", "rgba(0,0,0,0.8)")
      .style("color", "white")
      .style("padding", "8px")
      .style("border-radius", "4px")
      .style("font-size", "12px")
      .style("pointer-events", "none")
      .style("z-index", "1000");

    tooltip.html(`
      <div>Time: ${d.time}</div>
      <div>Value: ${d.avg_value?.toFixed(2) || 'N/A'}</div>
      <div>Changes: ${d.change_count || 0}</div>
    `)
      .style("left", (event.pageX + 10) + "px")
      .style("top", (event.pageY - 10) + "px");
  },

  hideTooltip() {
    d3.selectAll(".heatmap-tooltip").remove();
  }
};

// Analytics Charts Hook
const AnalyticsCharts = {
  mounted() {
    this.initializeCharts();
  },

  updated() {
    this.updateCharts();
  },

  initializeCharts() {
    // Initialize Chart.js or similar charting library
    this.charts = {};
    
    // Create placeholder for charts
    this.el.innerHTML = `
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4 h-full">
        <div class="bg-white dark:bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Throughput</h3>
          <canvas id="throughput-chart"></canvas>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Error Rate</h3>
          <canvas id="error-rate-chart"></canvas>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Agent Activity</h3>
          <canvas id="agent-activity-chart"></canvas>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Modality Volatility</h3>
          <canvas id="modality-volatility-chart"></canvas>
        </div>
      </div>
    `;

    // Initialize individual charts
    this.initializeThroughputChart();
    this.initializeErrorRateChart();
    this.initializeAgentActivityChart();
    this.initializeModalityVolatilityChart();
  },

  initializeThroughputChart() {
    const ctx = document.getElementById('throughput-chart');
    if (!ctx) return;

    this.charts.throughput = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Events/min',
          data: this.generateMockData(24),
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true
          }
        }
      }
    });
  },

  initializeErrorRateChart() {
    const ctx = document.getElementById('error-rate-chart');
    if (!ctx) return;

    this.charts.errorRate = new Chart(ctx, {
      type: 'line',
      data: {
        labels: this.generateTimeLabels(),
        datasets: [{
          label: 'Error %',
          data: this.generateMockData(24, 0, 5),
          borderColor: 'rgb(239, 68, 68)',
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
          tension: 0.4
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            max: 10
          }
        }
      }
    });
  },

  initializeAgentActivityChart() {
    const ctx = document.getElementById('agent-activity-chart');
    if (!ctx) return;

    this.charts.agentActivity = new Chart(ctx, {
      type: 'bar',
      data: {
        labels: ['OSINT Alpha', 'Threat Analysis', 'Compliance'],
        datasets: [{
          label: 'Messages/hour',
          data: [45, 32, 18],
          backgroundColor: [
            'rgba(59, 130, 246, 0.8)',
            'rgba(16, 185, 129, 0.8)',
            'rgba(139, 92, 246, 0.8)'
          ]
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false
      }
    });
  },

  initializeModalityVolatilityChart() {
    const ctx = document.getElementById('modality-volatility-chart');
    if (!ctx) return;

    this.charts.modalityVolatility = new Chart(ctx, {
      type: 'radar',
      data: {
        labels: ['Focus', 'Energy', 'Stress', 'Confidence', 'Coordination'],
        datasets: [{
          label: 'Volatility Index',
          data: [0.3, 0.5, 0.7, 0.2, 0.4],
          borderColor: 'rgb(139, 92, 246)',
          backgroundColor: 'rgba(139, 92, 246, 0.2)',
          pointBackgroundColor: 'rgb(139, 92, 246)'
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          r: {
            beginAtZero: true,
            max: 1
          }
        }
      }
    });
  },

  updateCharts() {
    // Update charts with real-time data
    Object.values(this.charts).forEach(chart => {
      if (chart && chart.update) {
        chart.update();
      }
    });
  },

  generateTimeLabels() {
    const labels = [];
    for (let i = 23; i >= 0; i--) {
      const time = new Date();
      time.setHours(time.getHours() - i);
      labels.push(time.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' }));
    }
    return labels;
  },

  generateMockData(count, min = 0, max = 100) {
    return Array.from({ length: count }, () => 
      Math.random() * (max - min) + min
    );
  },

  setupEventListeners() {
    // Setup Phoenix Channel listeners for real-time updates
    if (window.cognitiveChannel) {
      window.cognitiveChannel.on("modality_changed", (payload) => {
        this.handleModalityChange(payload);
      });

      window.cognitiveChannel.on("society_updated", (payload) => {
        this.handleSocietyUpdate(payload);
      });
    }
  },

  handleModalityChange(payload) {
    // Update modality volatility chart
    if (this.charts.modalityVolatility) {
      // Add new data point and update chart
      console.debug("Modality changed:", payload);
    }
  },

  handleSocietyUpdate(payload) {
    // Update network visualization
    this.updateNodeData(payload.society);
  },

  cleanup() {
    // Cleanup charts and event listeners
    Object.values(this.charts).forEach(chart => {
      if (chart && chart.destroy) {
        chart.destroy();
      }
    });
  }
};

// Blackboard Event Stream Hook
const BlackboardEventStream = {
  mounted() {
    this.eventBuffer = [];
    this.maxEvents = 100;
    this.paused = false;
    this.setupEventStream();
  },

  updated() {
    this.updateEventStream();
  },

  setupEventStream() {
    // Subscribe to blackboard events
    if (window.cognitiveChannel) {
      window.cognitiveChannel.on("blackboard_update", (payload) => {
        this.addEvent(payload);
      });

      window.cognitiveChannel.on("system_event", (payload) => {
        this.addEvent(payload);
      });
    }

    // Setup auto-scroll
    this.setupAutoScroll();
  },

  addEvent(event) {
    if (this.paused) return;

    this.eventBuffer.unshift({
      ...event,
      id: Math.random().toString(36).substr(2, 9),
      timestamp: new Date()
    });

    // Keep only last N events
    if (this.eventBuffer.length > this.maxEvents) {
      this.eventBuffer = this.eventBuffer.slice(0, this.maxEvents);
    }

    this.renderEvents();
  },

  renderEvents() {
    // Render event list
    const eventsHtml = this.eventBuffer.map(event => `
      <div class="event-item p-3 border-b border-gray-200 dark:border-gray-700">
        <div class="flex justify-between items-start">
          <div class="flex-1">
            <div class="flex items-center space-x-2">
              <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-blue-100 text-blue-800">
                ${event.type || 'Event'}
              </span>
              <span class="text-xs text-gray-500">
                ${event.timestamp.toLocaleTimeString()}
              </span>
            </div>
            <div class="mt-1 text-sm text-gray-900 dark:text-white">
              ${this.formatEventDescription(event)}
            </div>
          </div>
        </div>
      </div>
    `).join('');

    this.el.innerHTML = `
      <div class="h-full overflow-y-auto">
        ${eventsHtml || '<div class="p-4 text-center text-gray-500">No events yet</div>'}
      </div>
    `;
  },

  formatEventDescription(event) {
    switch (event.type) {
      case 'modality_changed':
        return `${event.entity_type} ${event.entity_id}: ${event.modality} changed from ${event.old_value} to ${event.new_value}`;
      case 'society_updated':
        return `Society ${event.society?.name || event.society_id} updated`;
      case 'blackboard_update':
        return `Blackboard frame ${event.frame?.id} updated`;
      default:
        return JSON.stringify(event).substring(0, 100) + '...';
    }
  },

  updateEventStream() {
    // Handle updates from LiveView
    if (this.el.dataset.paused !== undefined) {
      this.paused = this.el.dataset.paused === 'true';
    }
  },

  setupAutoScroll() {
    // Auto-scroll to top when new events arrive
    this.el.addEventListener('DOMNodeInserted', () => {
      if (!this.paused) {
        this.el.scrollTop = 0;
      }
    });
  }
};

// Inspector Panel Hook
const InspectorPanel = {
  mounted() {
    this.setupInspector();
  },

  updated() {
    this.updateInspector();
  },

  setupInspector() {
    // Setup keyboard shortcuts
    document.addEventListener('keydown', this.handleKeydown.bind(this));
    
    // Setup resize observer
    this.resizeObserver = new ResizeObserver(() => {
      this.adjustLayout();
    });
    this.resizeObserver.observe(this.el);
  },

  updateInspector() {
    // Update inspector content based on selected entity
    if (this.el.dataset.entityData) {
      try {
        const entityData = JSON.parse(this.el.dataset.entityData);
        this.renderEntityDetails(entityData);
      } catch (error) {
        console.error("Failed to parse entity data:", error);
      }
    }
  },

  renderEntityDetails(entityData) {
    // Render detailed entity information
    const detailsHtml = `
      <div class="space-y-4">
        <div>
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Entity Info</h4>
          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
            <div class="text-xs font-mono text-gray-600 dark:text-gray-400">
              Type: ${entityData.entity_type}<br>
              ID: ${entityData.entity_id}<br>
              Last Updated: ${new Date(entityData.timestamp).toLocaleString()}
            </div>
          </div>
        </div>
        
        <div>
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Modalities</h4>
          <div class="space-y-2">
            ${this.renderModalities(entityData.modalities)}
          </div>
        </div>
        
        <div>
          <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Traits</h4>
          <div class="space-y-1">
            ${this.renderTraits(entityData.traits)}
          </div>
        </div>
      </div>
    `;

    const contentArea = this.el.querySelector('.inspector-content');
    if (contentArea) {
      contentArea.innerHTML = detailsHtml;
    }
  },

  renderModalities(modalities) {
    if (!modalities || typeof modalities !== 'object') {
      return '<div class="text-xs text-gray-500">No modalities</div>';
    }

    return Object.entries(modalities).map(([key, value]) => `
      <div class="flex justify-between items-center">
        <span class="text-xs text-gray-600 dark:text-gray-400">${key}</span>
        <span class="text-xs font-mono text-gray-900 dark:text-white">${value}</span>
      </div>
    `).join('');
  },

  renderTraits(traits) {
    if (!Array.isArray(traits)) {
      return '<div class="text-xs text-gray-500">No traits</div>';
    }

    return traits.map(trait => `
      <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-blue-100 text-blue-800">
        ${trait.trait || trait}
      </span>
    `).join(' ');
  },

  handleKeydown(event) {
    // ESC to close inspector
    if (event.key === 'Escape') {
      this.pushEvent('close_inspector', {});
    }
  },

  adjustLayout() {
    // Adjust layout based on container size
    const width = this.el.clientWidth;
    if (width < 400) {
      this.el.classList.add('compact-mode');
    } else {
      this.el.classList.remove('compact-mode');
    }
  }
};

// Export hooks for Phoenix LiveView
export default {
  AgentNetworkVisualization,
  ModalitiesHeatmap,
  AnalyticsCharts,
  BlackboardEventStream,
  InspectorPanel
};