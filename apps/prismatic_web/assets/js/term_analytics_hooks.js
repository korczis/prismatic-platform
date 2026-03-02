/**
 * Chart.js Hooks for Glossary Term Analytics
 *
 * Provides interactive visualizations for individual glossary terms including:
 * - Usage trends over time (line charts)
 * - Complexity distribution (doughnut charts)
 * - Interconnections network (force-directed graph)
 * - Domain analytics (bar charts)
 *
 * Hooks:
 * - TermAnalyticsChart: General Chart.js integration for term metrics
 * - InterconnectionsNetwork: D3.js force-directed network visualization
 */

import Chart from 'chart.js/auto';
import * as d3 from 'd3';

/**
 * TermAnalyticsChart Hook
 *
 * Creates Chart.js visualizations for term analytics data.
 * Supports line, doughnut, and bar chart types.
 */
export const TermAnalyticsChart = {
  mounted() {
    const chartType = this.el.dataset.chartType;
    const chartData = JSON.parse(this.el.dataset.chartData || '{}');

    // Configure chart based on type
    const config = this.getChartConfig(chartType, chartData);

    // Initialize Chart.js
    this.chart = new Chart(this.el.getContext('2d'), config);

    // Handle responsive behavior
    this.handleResize = () => {
      if (this.chart) {
        this.chart.resize();
      }
    };

    window.addEventListener('resize', this.handleResize);
  },

  updated() {
    const chartData = JSON.parse(this.el.dataset.chartData || '{}');

    if (this.chart && chartData.labels) {
      // Update chart data
      this.chart.data = chartData;
      this.chart.update('active');
    }
  },

  destroyed() {
    if (this.handleResize) {
      window.removeEventListener('resize', this.handleResize);
    }

    if (this.chart) {
      this.chart.destroy();
    }
  },

  getChartConfig(type, data) {
    const baseConfig = {
      type: type,
      data: data,
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            labels: {
              color: 'rgba(255, 255, 255, 0.8)',
              font: {
                family: 'Inter, sans-serif'
              }
            }
          },
          tooltip: {
            backgroundColor: 'rgba(17, 24, 39, 0.95)',
            titleColor: 'rgba(255, 255, 255, 0.9)',
            bodyColor: 'rgba(255, 255, 255, 0.8)',
            borderColor: 'rgba(99, 102, 241, 0.5)',
            borderWidth: 1,
            cornerRadius: 8,
            displayColors: true
          }
        },
        layout: {
          padding: 10
        }
      }
    };

    // Type-specific configurations
    switch (type) {
      case 'line':
        return {
          ...baseConfig,
          options: {
            ...baseConfig.options,
            scales: {
              x: {
                grid: {
                  color: 'rgba(255, 255, 255, 0.1)'
                },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)'
                }
              },
              y: {
                grid: {
                  color: 'rgba(255, 255, 255, 0.1)'
                },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)'
                },
                beginAtZero: true
              }
            },
            elements: {
              line: {
                borderWidth: 3
              },
              point: {
                radius: 5,
                hoverRadius: 8,
                borderWidth: 2,
                backgroundColor: 'rgba(99, 102, 241, 0.1)'
              }
            }
          }
        };

      case 'doughnut':
        return {
          ...baseConfig,
          options: {
            ...baseConfig.options,
            cutout: '60%',
            plugins: {
              ...baseConfig.options.plugins,
              legend: {
                ...baseConfig.options.plugins.legend,
                position: 'bottom',
                labels: {
                  ...baseConfig.options.plugins.legend.labels,
                  padding: 20,
                  usePointStyle: true
                }
              }
            }
          }
        };

      case 'bar':
        return {
          ...baseConfig,
          options: {
            ...baseConfig.options,
            scales: {
              x: {
                grid: {
                  color: 'rgba(255, 255, 255, 0.1)'
                },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)'
                }
              },
              y: {
                grid: {
                  color: 'rgba(255, 255, 255, 0.1)'
                },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)'
                },
                beginAtZero: true
              }
            },
            elements: {
              bar: {
                borderRadius: 4,
                borderSkipped: false
              }
            }
          }
        };

      default:
        return baseConfig;
    }
  }
};

/**
 * InterconnectionsNetwork Hook
 *
 * Creates an interactive D3.js force-directed network graph showing
 * relationships between glossary terms.
 */
export const InterconnectionsNetwork = {
  mounted() {
    this.initializeNetwork();
  },

  updated() {
    this.updateNetwork();
  },

  destroyed() {
    if (this.simulation) {
      this.simulation.stop();
    }

    if (this.handleResize) {
      window.removeEventListener('resize', this.handleResize);
    }
  },

  initializeNetwork() {
    const interconnections = JSON.parse(this.el.dataset.interconnections || '[]');
    const currentTerm = this.el.dataset.currentTerm;

    // Clear any existing content
    d3.select(this.el).selectAll("*").remove();

    // Set up dimensions
    const rect = this.el.getBoundingClientRect();
    const width = rect.width;
    const height = rect.height || 400;

    // Create SVG
    const svg = d3.select(this.el)
      .append('svg')
      .attr('width', width)
      .attr('height', height)
      .style('background', 'transparent');

    // Create container for zoom/pan
    const container = svg.append('g');

    // Process data for D3
    const { nodes, links } = this.processNetworkData(interconnections, currentTerm);

    // Create force simulation
    this.simulation = d3.forceSimulation(nodes)
      .force('link', d3.forceLink(links).id(d => d.id).distance(80))
      .force('charge', d3.forceManyBody().strength(-200))
      .force('center', d3.forceCenter(width / 2, height / 2))
      .force('collision', d3.forceCollide().radius(25));

    // Create links
    const link = container.append('g')
      .attr('class', 'links')
      .selectAll('line')
      .data(links)
      .enter().append('line')
      .attr('stroke', 'rgba(99, 102, 241, 0.6)')
      .attr('stroke-width', d => Math.sqrt(d.strength || 1) * 2);

    // Create nodes
    const node = container.append('g')
      .attr('class', 'nodes')
      .selectAll('g')
      .data(nodes)
      .enter().append('g')
      .attr('class', 'node');

    // Add circles to nodes
    node.append('circle')
      .attr('r', d => d.id === currentTerm ? 12 : 8)
      .attr('fill', d => d.id === currentTerm ? '#6366f1' : this.getNodeColor(d))
      .attr('stroke', '#fff')
      .attr('stroke-width', 2)
      .style('cursor', 'pointer');

    // Add labels to nodes
    node.append('text')
      .text(d => d.label)
      .attr('dx', 15)
      .attr('dy', 4)
      .style('font-size', '12px')
      .style('fill', 'rgba(255, 255, 255, 0.9)')
      .style('font-family', 'Inter, sans-serif')
      .style('cursor', 'pointer');

    // Add drag behavior
    node.call(d3.drag()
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
      }));

    // Add click behavior for navigation
    node.on('click', (event, d) => {
      if (d.id !== currentTerm) {
        window.location.href = `/glossary/${d.id}`;
      }
    });

    // Add hover effects
    node.on('mouseenter', function(event, d) {
      d3.select(this).select('circle')
        .transition()
        .duration(200)
        .attr('r', d.id === currentTerm ? 15 : 12);
    });

    node.on('mouseleave', function(event, d) {
      d3.select(this).select('circle')
        .transition()
        .duration(200)
        .attr('r', d.id === currentTerm ? 12 : 8);
    });

    // Update positions on simulation tick
    this.simulation.on('tick', () => {
      link
        .attr('x1', d => d.source.x)
        .attr('y1', d => d.source.y)
        .attr('x2', d => d.target.x)
        .attr('y2', d => d.target.y);

      node
        .attr('transform', d => `translate(${d.x},${d.y})`);
    });

    // Add zoom behavior
    const zoom = d3.zoom()
      .scaleExtent([0.5, 3])
      .on('zoom', (event) => {
        container.attr('transform', event.transform);
      });

    svg.call(zoom);

    // Handle window resize
    this.handleResize = () => {
      this.initializeNetwork();
    };

    window.addEventListener('resize', this.handleResize);

    // Store references
    this.svg = svg;
    this.nodes = nodes;
    this.links = links;
  },

  updateNetwork() {
    const interconnections = JSON.parse(this.el.dataset.interconnections || '[]');
    const currentTerm = this.el.dataset.currentTerm;

    if (this.simulation && interconnections.length > 0) {
      const { nodes, links } = this.processNetworkData(interconnections, currentTerm);

      // Update simulation with new data
      this.simulation.nodes(nodes);
      this.simulation.force('link').links(links);
      this.simulation.alpha(1).restart();
    }
  },

  processNetworkData(interconnections, currentTerm) {
    const nodes = new Map();
    const links = [];

    // Add current term as central node
    nodes.set(currentTerm, {
      id: currentTerm,
      label: currentTerm.replace(/-/g, ' ').replace(/\b\w/g, l => l.toUpperCase()),
      type: 'current'
    });

    // Process interconnections
    interconnections.forEach(connection => {
      const sourceId = connection.from || currentTerm;
      const targetId = connection.to;

      // Add nodes if they don't exist
      if (!nodes.has(sourceId)) {
        nodes.set(sourceId, {
          id: sourceId,
          label: sourceId.replace(/-/g, ' ').replace(/\b\w/g, l => l.toUpperCase()),
          type: connection.type || 'related',
          domain: connection.domain
        });
      }

      if (targetId && !nodes.has(targetId)) {
        nodes.set(targetId, {
          id: targetId,
          label: connection.label || targetId.replace(/-/g, ' ').replace(/\b\w/g, l => l.toUpperCase()),
          type: connection.type || 'related',
          domain: connection.domain
        });
      }

      // Add link (only if both source and target exist)
      if (sourceId && targetId) {
        links.push({
          source: sourceId,
          target: targetId,
          strength: connection.strength || 1,
          type: connection.type
        });
      }
    });

    return {
      nodes: Array.from(nodes.values()),
      links: links
    };
  },

  getNodeColor(node) {
    switch (node.type) {
      case 'current':
        return '#6366f1';
      case 'related':
        return '#10b981';
      case 'reference':
        return '#f59e0b';
      case 'dependency':
        return '#ef4444';
      default:
        return '#6b7280';
    }
  }
};

// Social sharing and utility functions
export const SocialSharing = {
  mounted() {
    this.el.addEventListener('share-term', this.handleShareTerm.bind(this));
    this.el.addEventListener('share-twitter', this.handleShareTwitter.bind(this));
    this.el.addEventListener('copy-link', this.handleCopyLink.bind(this));
  },

  destroyed() {
    this.el.removeEventListener('share-term', this.handleShareTerm);
    this.el.removeEventListener('share-twitter', this.handleShareTwitter);
    this.el.removeEventListener('copy-link', this.handleCopyLink);
  },

  handleShareTerm(event) {
    const { title, url } = event.detail;

    if (navigator.share) {
      navigator.share({
        title: `${title} - Prismatic Platform`,
        text: `Check out this glossary term: ${title}`,
        url: url
      });
    } else {
      this.handleCopyLink(event);
    }
  },

  handleShareTwitter(event) {
    const { text, url } = event.detail;
    const twitterUrl = `https://twitter.com/intent/tweet?text=${encodeURIComponent(text)}&url=${encodeURIComponent(url)}`;
    window.open(twitterUrl, '_blank', 'width=550,height=420');
  },

  handleCopyLink(event) {
    const { url } = event.detail;

    navigator.clipboard.writeText(url).then(() => {
      // Show success message
      this.showToast('Link copied to clipboard!');
    }).catch(() => {
      // Fallback for older browsers
      this.fallbackCopyToClipboard(url);
    });
  },

  fallbackCopyToClipboard(text) {
    const textArea = document.createElement('textarea');
    textArea.value = text;
    textArea.style.top = '0';
    textArea.style.left = '0';
    textArea.style.position = 'fixed';

    document.body.appendChild(textArea);
    textArea.focus();
    textArea.select();

    try {
      document.execCommand('copy');
      this.showToast('Link copied to clipboard!');
    } catch (err) {
      console.error('Could not copy text: ', err);
      this.showToast('Failed to copy link', 'error');
    }

    document.body.removeChild(textArea);
  },

  showToast(message, type = 'success') {
    // Simple toast notification
    const toast = document.createElement('div');
    toast.className = `fixed bottom-4 right-4 px-6 py-3 rounded-lg text-white font-medium z-50 ${
      type === 'error' ? 'bg-red-500' : 'bg-green-500'
    }`;
    toast.textContent = message;

    document.body.appendChild(toast);

    // Fade in
    toast.style.opacity = '0';
    toast.style.transform = 'translateY(20px)';
    requestAnimationFrame(() => {
      toast.style.transition = 'all 0.3s ease';
      toast.style.opacity = '1';
      toast.style.transform = 'translateY(0)';
    });

    // Remove after delay
    setTimeout(() => {
      toast.style.opacity = '0';
      toast.style.transform = 'translateY(-20px)';
      setTimeout(() => {
        document.body.removeChild(toast);
      }, 300);
    }, 3000);
  }
};

export default {
  TermAnalyticsChart,
  InterconnectionsNetwork,
  SocialSharing
};