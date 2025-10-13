/**
 * LLM Hub JavaScript hooks for Phoenix LiveView
 *
 * This module provides client-side functionality for the LLM Hub interface,
 * including chat interactions, memory management, search, and inspector features.
 *
 * Features:
 * - Auto-scrolling chat interface
 * - Auto-resizing text areas
 * - File drag-and-drop support
 * - Real-time typing indicators
 * - Memory visualization
 * - Search result highlighting
 * - Inspector data visualization
 */

// Auto-scroll chat messages to bottom
const ScrollToBottom = {
  mounted() {
    this.scrollToBottom();
    this.observer = new MutationObserver(() => {
      this.scrollToBottom();
    });
    this.observer.observe(this.el, { childList: true, subtree: true });
  },

  updated() {
    this.scrollToBottom();
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  },

  scrollToBottom() {
    // Smooth scroll to bottom with a slight delay to handle DOM updates
    requestAnimationFrame(() => {
      this.el.scrollTop = this.el.scrollHeight;
    });
  },
};

// Auto-resize textarea based on content
const AutoResize = {
  mounted() {
    this.resize();
    this.el.addEventListener('input', () => this.resize());
  },

  updated() {
    this.resize();
  },

  resize() {
    const element = this.el;
    const minHeight = 48;
    const maxHeight = 200;

    // Reset height to auto to get the correct scrollHeight
    element.style.height = 'auto';

    // Calculate new height based on content
    const newHeight = Math.max(minHeight, Math.min(maxHeight, element.scrollHeight));

    // Set the new height
    element.style.height = newHeight + 'px';

    // Show/hide scrollbar based on content
    element.style.overflowY = newHeight >= maxHeight ? 'auto' : 'hidden';
  },
};

// File drag and drop support
const FileDropZone = {
  mounted() {
    this.setupDragAndDrop();
  },

  setupDragAndDrop() {
    const dropZone = this.el;
    const container = dropZone.closest('.relative');

    ['dragenter', 'dragover', 'dragleave', 'drop'].forEach((eventName) => {
      container.addEventListener(eventName, this.preventDefaults, false);
    });

    ['dragenter', 'dragover'].forEach((eventName) => {
      container.addEventListener(eventName, () => this.highlight(dropZone), false);
    });

    ['dragleave', 'drop'].forEach((eventName) => {
      container.addEventListener(eventName, () => this.unhighlight(dropZone), false);
    });

    container.addEventListener('drop', (e) => this.handleDrop(e), false);
  },

  preventDefaults(e) {
    e.preventDefault();
    e.stopPropagation();
  },

  highlight(dropZone) {
    dropZone.style.opacity = '1';
    dropZone.style.pointerEvents = 'auto';
  },

  unhighlight(dropZone) {
    dropZone.style.opacity = '0';
    dropZone.style.pointerEvents = 'none';
  },

  handleDrop(e) {
    const files = e.dataTransfer.files;

    if (files.length > 0) {
      // Convert FileList to Array and process files
      const fileArray = Array.from(files);
      const fileData = fileArray.map((file) => ({
        id: this.generateFileId(),
        name: file.name,
        size: file.size,
        type: file.type,
        lastModified: file.lastModified,
      }));

      // Send file data to LiveView
      this.pushEvent('files_dropped', { files: fileData });
    }
  },

  generateFileId() {
    return Date.now().toString(36) + Math.random().toString(36).substr(2);
  },
};

// Real-time typing indicator
const TypingIndicator = {
  mounted() {
    this.animateDots();
  },

  animateDots() {
    const dots = this.el.querySelectorAll('.animate-pulse');
    let currentDot = 0;

    this.interval = setInterval(() => {
      dots.forEach((dot, index) => {
        if (index === currentDot) {
          dot.style.opacity = '1';
        } else {
          dot.style.opacity = '0.4';
        }
      });
      currentDot = (currentDot + 1) % dots.length;
    }, 500);
  },

  destroyed() {
    if (this.interval) {
      clearInterval(this.interval);
    }
  },
};

// Memory usage visualization
const MemoryVisualization = {
  mounted() {
    this.updateMemoryBars();
  },

  updated() {
    this.updateMemoryBars();
  },

  updateMemoryBars() {
    const memoryBars = this.el.querySelectorAll('.memory-bar');

    memoryBars.forEach((bar) => {
      if (!bar) {
        return;
      }
      const percentage = parseFloat(bar.dataset.percentage) || 0;
      const fill = bar.querySelector('.memory-fill');

      if (fill) {
        // Animate the memory bar fill
        fill.style.transition = 'width 0.5s ease-in-out';
        fill.style.width = `${Math.min(percentage, 100)}%`;

        // Add color coding based on usage
        fill.classList.remove('bg-green-500', 'bg-yellow-500', 'bg-red-500');
        if (percentage < 60) {
          fill.classList.add('bg-green-500');
        } else if (percentage < 80) {
          fill.classList.add('bg-yellow-500');
        } else {
          fill.classList.add('bg-red-500');
        }
      }
    });
  },
};

// Search result highlighting
const SearchHighlight = {
  mounted() {
    this.highlightSearchTerms();
  },

  updated() {
    this.highlightSearchTerms();
  },

  highlightSearchTerms() {
    const searchQuery = this.el.dataset.searchQuery;
    if (!searchQuery) {
      return;
    }

    const results = this.el.querySelectorAll('.search-result-content');

    results.forEach((result) => {
      if (!result) {
        return;
      }
      const originalText = result.textContent;
      const highlightedText = this.highlightText(originalText, searchQuery);
      result.innerHTML = highlightedText;
    });
  },

  highlightText(text, query) {
    if (!query || !text) {
      return text;
    }

    const regex = new RegExp(`(${this.escapeRegExp(query)})`, 'gi');
    return text.replace(regex, '<mark class="bg-yellow-200 dark:bg-yellow-800">$1</mark>');
  },

  escapeRegExp(string) {
    return string.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  },
};

// Performance metrics chart
const PerformanceChart = {
  mounted() {
    this.initChart();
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
    const ctx = this.el.getContext('2d');
    const data = JSON.parse(this.el.dataset.chartData || '[]');

    this.chart = new Chart(ctx, {
      type: 'line',
      data: {
        labels: data.map((d) => d.timestamp),
        datasets: [
          {
            label: 'Response Time (ms)',
            data: data.map((d) => d.responseTime),
            borderColor: 'rgb(59, 130, 246)',
            backgroundColor: 'rgba(59, 130, 246, 0.1)',
            tension: 0.1,
          },
          {
            label: 'Tokens/sec',
            data: data.map((d) => d.tokensPerSecond),
            borderColor: 'rgb(16, 185, 129)',
            backgroundColor: 'rgba(16, 185, 129, 0.1)',
            tension: 0.1,
            yAxisID: 'y1',
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            type: 'linear',
            display: true,
            position: 'left',
            title: {
              display: true,
              text: 'Response Time (ms)',
            },
          },
          y1: {
            type: 'linear',
            display: true,
            position: 'right',
            title: {
              display: true,
              text: 'Tokens/sec',
            },
            grid: {
              drawOnChartArea: false,
            },
          },
        },
        plugins: {
          legend: {
            display: true,
            position: 'top',
          },
        },
      },
    });
  },

  updateChart() {
    if (!this.chart) {
      return;
    }

    const data = JSON.parse(this.el.dataset.chartData || '[]');

    this.chart.data.labels = data.map((d) => d.timestamp);
    this.chart.data.datasets[0].data = data.map((d) => d.responseTime);
    this.chart.data.datasets[1].data = data.map((d) => d.tokensPerSecond);

    this.chart.update('none'); // No animation for real-time updates
  },
};

// Cost tracking visualization
const CostTracker = {
  mounted() {
    this.updateCostDisplay();
  },

  updated() {
    this.updateCostDisplay();
  },

  updateCostDisplay() {
    const totalCost = parseFloat(this.el.dataset.totalCost) || 0;
    const budget = parseFloat(this.el.dataset.budget) || 100;
    const percentage = (totalCost / budget) * 100;

    const progressBar = this.el.querySelector('.cost-progress');
    const costText = this.el.querySelector('.cost-text');
    const budgetText = this.el.querySelector('.budget-text');

    if (progressBar) {
      progressBar.style.width = `${Math.min(percentage, 100)}%`;

      // Color coding based on budget usage
      progressBar.classList.remove('bg-green-500', 'bg-yellow-500', 'bg-red-500');
      if (percentage < 50) {
        progressBar.classList.add('bg-green-500');
      } else if (percentage < 80) {
        progressBar.classList.add('bg-yellow-500');
      } else {
        progressBar.classList.add('bg-red-500');
      }
    }

    if (costText) {
      costText.textContent = `$${totalCost.toFixed(4)}`;
    }

    if (budgetText) {
      budgetText.textContent = `/ $${budget.toFixed(2)}`;
    }
  },
};

// Token usage visualization
const TokenUsage = {
  mounted() {
    this.initTokenChart();
  },

  updated() {
    this.updateTokenChart();
  },

  destroyed() {
    if (this.tokenChart) {
      this.tokenChart.destroy();
    }
  },

  initTokenChart() {
    const ctx = this.el.getContext('2d');
    const data = JSON.parse(this.el.dataset.tokenData || '{}');

    this.tokenChart = new Chart(ctx, {
      type: 'doughnut',
      data: {
        labels: ['Input Tokens', 'Output Tokens'],
        datasets: [
          {
            data: [data.inputTokens || 0, data.outputTokens || 0],
            backgroundColor: ['rgba(59, 130, 246, 0.8)', 'rgba(16, 185, 129, 0.8)'],
            borderColor: ['rgb(59, 130, 246)', 'rgb(16, 185, 129)'],
            borderWidth: 2,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: {
            position: 'bottom',
          },
        },
      },
    });
  },

  updateTokenChart() {
    if (!this.tokenChart) {
      return;
    }

    const data = JSON.parse(this.el.dataset.tokenData || '{}');
    this.tokenChart.data.datasets[0].data = [data.inputTokens || 0, data.outputTokens || 0];
    this.tokenChart.update();
  },
};

// Agent status indicator
const AgentStatus = {
  mounted() {
    this.updateStatus();
  },

  updated() {
    this.updateStatus();
  },

  updateStatus() {
    const status = this.el.dataset.status;
    const indicator = this.el.querySelector('.status-indicator');

    if (indicator) {
      indicator.classList.remove(
        'animate-pulse',
        'bg-gray-400',
        'bg-green-400',
        'bg-yellow-400',
        'bg-red-400'
      );

      switch (status) {
        case 'idle':
          indicator.classList.add('bg-gray-400');
          break;
        case 'thinking':
          indicator.classList.add('bg-yellow-400', 'animate-pulse');
          break;
        case 'responding':
          indicator.classList.add('bg-green-400', 'animate-pulse');
          break;
        case 'error':
          indicator.classList.add('bg-red-400');
          break;
        default:
          indicator.classList.add('bg-gray-400');
      }
    }
  },
};

// Conversation export functionality
const ConversationExport = {
  mounted() {
    this.el.addEventListener('click', () => this.exportConversation());
  },

  exportConversation() {
    const format = this.el.dataset.format;
    const conversationId = this.el.dataset.conversationId;

    if (!conversationId) {
      console.warn('No conversation ID provided for export');
      return;
    }

    // Push event to LiveView for server-side export generation
    this.pushEvent('export_conversation', {
      conversation_id: conversationId,
      format: format,
    });
  },
};

// Real-time connection status
const ConnectionStatus = {
  mounted() {
    this.updateConnectionStatus();

    // Listen for Phoenix connection events
    if (window.liveSocket) {
      window.liveSocket.onOpen(() => this.setStatus('connected'));
      window.liveSocket.onError(() => this.setStatus('error'));
      window.liveSocket.onClose(() => this.setStatus('disconnected'));
    }
  },

  updateConnectionStatus() {
    const isConnected = this.el.dataset.connected === 'true';
    this.setStatus(isConnected ? 'connected' : 'disconnected');
  },

  setStatus(status) {
    const indicator = this.el.querySelector('.connection-indicator');
    const text = this.el.querySelector('.connection-text');

    if (indicator) {
      indicator.classList.remove('bg-green-400', 'bg-yellow-400', 'bg-red-400', 'animate-pulse');

      switch (status) {
        case 'connected':
          indicator.classList.add('bg-green-400');
          if (text) {
            text.textContent = 'Connected';
          }
          break;
        case 'connecting':
          indicator.classList.add('bg-yellow-400', 'animate-pulse');
          if (text) {
            text.textContent = 'Connecting...';
          }
          break;
        case 'disconnected':
        case 'error':
          indicator.classList.add('bg-red-400');
          if (text) {
            text.textContent = 'Disconnected';
          }
          break;
      }
    }
  },
};

// Markdown rendering hook for streaming content
const MarkdownRenderer = {
  mounted() {
    this.renderMarkdown();
  },

  updated() {
    this.renderMarkdown();
  },

  renderMarkdown() {
    // Get content from data attribute or textContent
    const content = this.el.dataset.content || this.el.textContent;

    if (!content) {
      return;
    }

    // Basic markdown patterns
    let html = content
      .replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>')  // Bold
      .replace(/\*(.*?)\*/g, '<em>$1</em>')              // Italic
      .replace(/`(.*?)`/g, '<code class="px-1 py-0.5 bg-gray-100 dark:bg-gray-800 rounded text-sm">$1</code>')  // Inline code
      .replace(/\n\n/g, '<br><br>')                      // Paragraph breaks
      .replace(/\n/g, '<br>')                            // Line breaks
      .replace(/^### (.*$)/gim, '<h3 class="text-lg font-semibold mt-4 mb-2">$1</h3>')  // H3
      .replace(/^## (.*$)/gim, '<h2 class="text-xl font-semibold mt-4 mb-2">$1</h2>')   // H2
      .replace(/^# (.*$)/gim, '<h1 class="text-2xl font-bold mt-4 mb-2">$1</h1>');      // H1

    this.el.innerHTML = html;
  },
};

// Export all hooks
export {
  ScrollToBottom,
  AutoResize,
  FileDropZone,
  TypingIndicator,
  MemoryVisualization,
  SearchHighlight,
  PerformanceChart,
  CostTracker,
  TokenUsage,
  AgentStatus,
  ConversationExport,
  ConnectionStatus,
  MarkdownRenderer,
};
