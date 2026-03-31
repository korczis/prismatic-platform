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

// Chart.js and D3 loaded dynamically via app.js to prevent SES lockdown crashes
// (MetaMask extension). Access via window.Chart / window.d3 at call time.

/**
 * TermAnalyticsChart Hook
 *
 * Creates Chart.js visualizations for term analytics data.
 * Supports line, doughnut, and bar chart types.
 */
export const TermAnalyticsChart = {
  mounted() {
    const ChartJS = window.Chart;
    if (!ChartJS) {
      // Chart.js not yet loaded via dynamic import - wait for it
      this._chartjsHandler = () => {
        this.mounted();
      };
      window.addEventListener('chartjs:loaded', this._chartjsHandler, { once: true });
      return;
    }

    try {
      const chartType = this.el.dataset.chartType;
      const chartData = this.el.dataset.chartData;

      if (!chartData || chartData === '{}') {
        this.el.textContent = 'No data available';
        this.el.classList.add('text-center', 'p-4', 'text-gray-400');
        return;
      }

      const parsedData = JSON.parse(chartData);

      if (!parsedData.labels && !parsedData.datasets) {
        this.el.textContent = 'Invalid chart data';
        this.el.classList.add('text-center', 'p-4', 'text-gray-400');
        return;
      }

      const config = this.getChartConfig(chartType, parsedData);
      this.chart = new ChartJS(this.el.getContext('2d'), config);

      this.handleResize = () => {
        if (this.chart) {
          this.chart.resize();
        }
      };

      window.addEventListener('resize', this.handleResize);
    } catch (_error) {
      this.el.textContent = 'Chart unavailable';
      this.el.classList.add('text-center', 'p-4', 'text-gray-400');
    }
  },

  updated() {
    try {
      const chartData = JSON.parse(this.el.dataset.chartData || '{}');

      if (this.chart && chartData.labels) {
        this.chart.data = chartData;
        this.chart.update('active');
      }
    } catch (_error) {
      // Silently handle update errors
    }
  },

  destroyed() {
    if (this._chartjsHandler) {
      window.removeEventListener('chartjs:loaded', this._chartjsHandler);
    }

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

    switch (type) {
      case 'line':
        return {
          ...baseConfig,
          options: {
            ...baseConfig.options,
            scales: {
              x: {
                grid: { color: 'rgba(255, 255, 255, 0.1)' },
                ticks: { color: 'rgba(255, 255, 255, 0.7)' }
              },
              y: {
                grid: { color: 'rgba(255, 255, 255, 0.1)' },
                ticks: { color: 'rgba(255, 255, 255, 0.7)' },
                beginAtZero: true
              }
            },
            elements: {
              line: { borderWidth: 3 },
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
                grid: { color: 'rgba(255, 255, 255, 0.1)' },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)',
                  maxRotation: 45,
                  minRotation: 0,
                  font: { size: window.innerWidth < 640 ? 9 : 12 }
                }
              },
              y: {
                grid: { color: 'rgba(255, 255, 255, 0.1)' },
                ticks: {
                  color: 'rgba(255, 255, 255, 0.7)',
                  font: { size: window.innerWidth < 640 ? 9 : 12 }
                },
                beginAtZero: true
              }
            },
            elements: {
              bar: { borderRadius: 4, borderSkipped: false }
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
    if (this._d3Handler) {
      window.removeEventListener('d3:loaded', this._d3Handler);
    }
    if (this._d3UnavailableHandler) {
      window.removeEventListener('d3:unavailable', this._d3UnavailableHandler);
    }

    if (this.simulation) {
      this.simulation.stop();
    }

    if (this.handleResize) {
      window.removeEventListener('resize', this.handleResize);
    }
  },

  initializeNetwork() {
    // d3 loaded dynamically by app.js - resolve from window at call time
    const d3 = window.d3;
    if (!d3) {
      // D3 not yet loaded - wait for dynamic import to complete
      this._d3Handler = () => {
        this.initializeNetwork();
      };
      this._d3UnavailableHandler = () => {
        this.el.textContent = 'Network visualization unavailable (D3.js blocked by browser extension)';
        this.el.classList.add('text-center', 'p-4', 'text-gray-400');
      };
      window.addEventListener('d3:loaded', this._d3Handler, { once: true });
      window.addEventListener('d3:unavailable', this._d3UnavailableHandler, { once: true });
      return;
    }

    try {
      const interconnectionsData = this.el.dataset.interconnections;
      const currentTerm = this.el.dataset.currentTerm;

      if (!interconnectionsData || interconnectionsData === '[]') {
        this.el.textContent = 'No connections to display';
        this.el.classList.add('text-center', 'p-4', 'text-gray-400');
        return;
      }

      const interconnections = JSON.parse(interconnectionsData);

      if (!Array.isArray(interconnections) || interconnections.length === 0) {
        this.el.textContent = 'No connections to display';
        this.el.classList.add('text-center', 'p-4', 'text-gray-400');
        return;
      }

      // Clear any existing content
      d3.select(this.el).selectAll('*').remove();

      // Set up dimensions (responsive)
      const rect = this.el.getBoundingClientRect();
      const width = rect.width;
      const height = rect.height || 400;
      const isMobile = width < 640;

      // Create SVG with viewBox for proper scaling
      const svg = d3.select(this.el)
        .append('svg')
        .attr('width', width)
        .attr('height', height)
        .attr('viewBox', `0 0 ${width} ${height}`)
        .style('background', 'transparent')
        .style('touch-action', 'none');

      // Create container for zoom/pan
      const container = svg.append('g');

      // Process data for D3
      const { nodes, links } = this.processNetworkData(interconnections, currentTerm);

      // Create force simulation (adjusted for screen size)
      const linkDist = isMobile ? 50 : 80;
      const chargeStr = isMobile ? -120 : -200;
      const collisionR = isMobile ? 18 : 25;

      this.simulation = d3.forceSimulation(nodes)
        .force('link', d3.forceLink(links).id(d => d.id).distance(linkDist))
        .force('charge', d3.forceManyBody().strength(chargeStr))
        .force('center', d3.forceCenter(width / 2, height / 2))
        .force('collision', d3.forceCollide().radius(collisionR));

      // Create links
      const link = container.append('g')
        .attr('class', 'links')
        .selectAll('line')
        .data(links)
        .enter().append('line')
        .attr('stroke', 'rgba(99, 102, 241, 0.6)')
        .attr('stroke-width', d => Math.sqrt(d.strength || 1) * (isMobile ? 1.5 : 2));

      // Create nodes
      const node = container.append('g')
        .attr('class', 'nodes')
        .selectAll('g')
        .data(nodes)
        .enter().append('g')
        .attr('class', 'node');

      // Add circles to nodes (smaller on mobile)
      const mainR = isMobile ? 8 : 12;
      const otherR = isMobile ? 6 : 8;

      node.append('circle')
        .attr('r', d => d.id === currentTerm ? mainR : otherR)
        .attr('fill', d => d.id === currentTerm ? '#6366f1' : this.getNodeColor(d))
        .attr('stroke', '#fff')
        .attr('stroke-width', isMobile ? 1.5 : 2)
        .style('cursor', 'pointer');

      // Add labels to nodes (responsive: smaller font, truncated on mobile)
      const fontSize = isMobile ? '9px' : '12px';
      const maxLen = isMobile ? 10 : 30;

      node.append('text')
        .text(d => {
          const lbl = d.label || '';
          return lbl.length > maxLen ? lbl.substring(0, maxLen) + '\u2026' : lbl;
        })
        .attr('dx', isMobile ? 9 : 15)
        .attr('dy', 4)
        .style('font-size', fontSize)
        .style('fill', 'rgba(255, 255, 255, 0.9)')
        .style('font-family', 'Inter, sans-serif')
        .style('pointer-events', 'none');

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
    } catch (_error) {
      this.el.textContent = 'Network visualization unavailable';
      this.el.classList.add('text-center', 'p-4', 'text-gray-400');
    }
  },

  updateNetwork() {
    try {
      const interconnections = JSON.parse(this.el.dataset.interconnections || '[]');
      const currentTerm = this.el.dataset.currentTerm;

      if (this.simulation && interconnections.length > 0) {
        const { nodes, links } = this.processNetworkData(interconnections, currentTerm);

        this.simulation.nodes(nodes);
        this.simulation.force('link').links(links);
        this.simulation.alpha(1).restart();
      }
    } catch (_error) {
      // Silently handle update errors
    }
  },

  processNetworkData(interconnections, currentTerm) {
    const nodes = new Map();
    const links = [];

    nodes.set(currentTerm, {
      id: currentTerm,
      label: currentTerm.replace(/-/g, ' ').replace(/\b\w/g, l => l.toUpperCase()),
      type: 'current'
    });

    interconnections.forEach(connection => {
      const sourceId = connection.from || currentTerm;
      const targetId = connection.to;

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

/**
 * SocialSharing Hook
 *
 * Handles social sharing and clipboard operations for glossary terms.
 */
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
      this.showToast('Link copied to clipboard!');
    }).catch(() => {
      this.fallbackCopyToClipboard(url);
    });
  },

  fallbackCopyToClipboard(text) {
    const textArea = document.createElement('textarea');
    textArea.value = text;
    textArea.classList.add('fixed', 'top-0', 'left-0', 'opacity-0');

    document.body.appendChild(textArea);
    textArea.focus();
    textArea.select();

    try {
      document.execCommand('copy');
      this.showToast('Link copied to clipboard!');
    } catch (_err) {
      this.showToast('Failed to copy link', 'error');
    }

    document.body.removeChild(textArea);
  },

  showToast(message, type = 'success') {
    const toast = document.createElement('div');
    const bgClass = type === 'error' ? 'bg-red-500' : 'bg-green-500';
    toast.classList.add(
      'fixed', 'bottom-4', 'right-4', 'px-6', 'py-3', 'rounded-lg',
      'text-white', 'font-medium', 'z-50', bgClass,
      'transition-all', 'duration-300', 'ease-in-out',
      'opacity-0', 'translate-y-5'
    );
    toast.textContent = message;

    document.body.appendChild(toast);

    requestAnimationFrame(() => {
      toast.classList.remove('opacity-0', 'translate-y-5');
      toast.classList.add('opacity-100', 'translate-y-0');
    });

    setTimeout(() => {
      toast.classList.remove('opacity-100', 'translate-y-0');
      toast.classList.add('opacity-0', '-translate-y-5');
      setTimeout(() => {
        if (toast.parentNode) {
          document.body.removeChild(toast);
        }
      }, 300);
    }, 3000);
  }
};

export default {
  TermAnalyticsChart,
  InterconnectionsNetwork,
  SocialSharing
};