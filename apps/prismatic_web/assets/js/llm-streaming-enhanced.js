/**
 * Enhanced LLM Streaming Hooks for Production-Grade Chat Interface
 *
 * Provides smooth token-by-token streaming, provider health monitoring,
 * typing animations, and ChatGPT-quality user experience.
 *
 * Features:
 * - Smooth character-by-character streaming with cursor animation
 * - Provider health status indicators (green/yellow/red)
 * - Model selection per provider with auto-fallback
 * - Connection latency display
 * - Message state transitions (preparing → streaming → complete)
 * - Word/character counters
 * - Progress indicators for long responses
 * - Typing indicators with AI "thinking" animation
 * - Efficient DOM updates with RAF batching
 * - Memory-efficient chunk buffering
 */

/**
 * StreamingMessageRenderer Hook
 *
 * Renders streaming AI responses with smooth character-by-character animation,
 * typing cursor, and progress indicators.
 */
export const StreamingMessageRenderer = {
  mounted() {
    this.messageId = this.el.dataset.messageId;
    this.streamBuffer = '';
    this.displayedContent = '';
    this.isStreaming = false;
    this.rafId = null;
    this.charIndex = 0;
    this.lastUpdateTime = 0;
    this.charsPerFrame = 2; // Adjust for speed (ChatGPT-like: 2-3 chars/frame at 60fps)

    // Listen for streaming events from server
    this.handleStreamChunk = this.handleStreamChunk.bind(this);
    this.handleStreamComplete = this.handleStreamComplete.bind(this);

    // Subscribe to streaming events
    window.addEventListener(`stream:chunk:${this.messageId}`, this.handleStreamChunk);
    window.addEventListener(`stream:complete:${this.messageId}`, this.handleStreamComplete);

    // Initialize state UI
    this.updateState('preparing');
  },

  handleStreamChunk(event) {
    const { chunk } = event.detail;

    // Buffer incoming chunks
    this.streamBuffer += chunk;

    // Start streaming animation if not already running
    if (!this.isStreaming) {
      this.isStreaming = true;
      this.updateState('streaming');
      this.streamNextChars();
    }
  },

  streamNextChars() {
    const now = performance.now();
    const timeDelta = now - this.lastUpdateTime;

    // Throttle to ~60fps for smooth animation
    if (timeDelta < 16) {
      this.rafId = requestAnimationFrame(() => this.streamNextChars());
      return;
    }

    this.lastUpdateTime = now;

    // Calculate how many chars to display this frame
    const charsToAdd = Math.min(
      this.charsPerFrame,
      this.streamBuffer.length - this.charIndex
    );

    if (charsToAdd > 0) {
      // Add characters to displayed content
      this.displayedContent = this.streamBuffer.substring(0, this.charIndex + charsToAdd);
      this.charIndex += charsToAdd;

      // Update DOM efficiently
      this.updateContent(this.displayedContent);

      // Update metrics
      this.updateMetrics();

      // Continue animation
      this.rafId = requestAnimationFrame(() => this.streamNextChars());
    } else if (this.charIndex < this.streamBuffer.length) {
      // More chars in buffer, continue
      this.rafId = requestAnimationFrame(() => this.streamNextChars());
    } else {
      // All buffered content displayed, wait for more chunks
      this.isStreaming = false;
    }
  },

  handleStreamComplete() {
    // Ensure all buffered content is displayed
    this.displayedContent = this.streamBuffer;
    this.updateContent(this.displayedContent);
    this.updateState('complete');
    this.isStreaming = false;

    // Cancel any pending animation frames
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }

    // Remove cursor
    this.removeCursor();

    // Final metrics update
    this.updateMetrics();
  },

  updateContent(content) {
    const contentEl = this.el.querySelector('[data-message-content]');
    if (contentEl) {
      contentEl.textContent = content;

      // Add cursor during streaming
      if (this.isStreaming) {
        this.addCursor(contentEl);
      }
    }
  },

  addCursor(element) {
    let cursor = element.querySelector('[data-typing-cursor]');
    if (!cursor) {
      cursor = document.createElement('span');
      cursor.dataset.typingCursor = '';
      cursor.className = 'inline-block w-0.5 h-4 bg-blue-500 ml-0.5 animate-pulse';
      element.appendChild(cursor);
    }
  },

  removeCursor() {
    const cursor = this.el.querySelector('[data-typing-cursor]');
    if (cursor) {
      cursor.remove();
    }
  },

  updateState(state) {
    const stateEl = this.el.querySelector('[data-message-state]');
    if (stateEl) {
      stateEl.textContent = this.getStateText(state);
      stateEl.className = this.getStateClass(state);
    }
  },

  getStateText(state) {
    switch (state) {
      case 'preparing':
        return 'Preparing...';
      case 'streaming':
        return 'Generating...';
      case 'complete':
        return 'Complete';
      default:
        return '';
    }
  },

  getStateClass(state) {
    const base = 'text-xs px-2 py-0.5 rounded-full';
    switch (state) {
      case 'preparing':
        return `${base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200`;
      case 'streaming':
        return `${base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200 animate-pulse`;
      case 'complete':
        return `${base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200`;
      default:
        return base;
    }
  },

  updateMetrics() {
    // Update word count
    const wordCount = this.displayedContent.split(/\s+/).filter(w => w.length > 0).length;
    const wordCountEl = this.el.querySelector('[data-word-count]');
    if (wordCountEl) {
      wordCountEl.textContent = `${wordCount} words`;
    }

    // Update character count
    const charCountEl = this.el.querySelector('[data-char-count]');
    if (charCountEl) {
      charCountEl.textContent = `${this.displayedContent.length} chars`;
    }

    // Update progress bar
    const progress = this.streamBuffer.length > 0
      ? (this.charIndex / this.streamBuffer.length) * 100
      : 0;
    const progressEl = this.el.querySelector('[data-stream-progress]');
    if (progressEl) {
      progressEl.style.width = `${progress}%`;
    }
  },

  destroyed() {
    // Cleanup
    window.removeEventListener(`stream:chunk:${this.messageId}`, this.handleStreamChunk);
    window.removeEventListener(`stream:complete:${this.messageId}`, this.handleStreamComplete);

    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
    }
  }
};

/**
 * ProviderHealthMonitor Hook
 *
 * Monitors health status of LLM providers (Ollama, LlamaCPP, LMStudio)
 * and displays real-time indicators with latency metrics.
 */
export const ProviderHealthMonitor = {
  mounted() {
    this.providerId = this.el.dataset.providerId;
    this.healthCheckInterval = null;
    this.latencyHistory = [];
    this.maxHistorySize = 10;

    // Initial health check
    this.checkHealth();

    // Periodic health checks (every 30 seconds)
    this.healthCheckInterval = setInterval(() => {
      this.checkHealth();
    }, 30000);
  },

  async checkHealth() {
    const startTime = performance.now();

    try {
      // Call server-side health check via pushEvent
      this.pushEvent('check_provider_health', { provider: this.providerId }, (reply, ref) => {
        const latency = Math.round(performance.now() - startTime);

        if (reply.status === 'healthy') {
          this.updateHealthStatus('healthy', latency, reply);
        } else if (reply.status === 'degraded') {
          this.updateHealthStatus('degraded', latency, reply);
        } else {
          this.updateHealthStatus('unhealthy', latency, reply);
        }
      });
    } catch (error) {
      const latency = Math.round(performance.now() - startTime);
      this.updateHealthStatus('unhealthy', latency, { error: error.message });
    }
  },

  updateHealthStatus(status, latency, details) {
    // Update latency history
    this.latencyHistory.push(latency);
    if (this.latencyHistory.length > this.maxHistorySize) {
      this.latencyHistory.shift();
    }

    const avgLatency = Math.round(
      this.latencyHistory.reduce((sum, l) => sum + l, 0) / this.latencyHistory.length
    );

    // Update status indicator
    const indicator = this.el.querySelector('[data-health-indicator]');
    if (indicator) {
      indicator.className = this.getHealthIndicatorClass(status);
    }

    // Update status text
    const statusText = this.el.querySelector('[data-health-status]');
    if (statusText) {
      statusText.textContent = this.getHealthStatusText(status);
    }

    // Update latency display
    const latencyEl = this.el.querySelector('[data-health-latency]');
    if (latencyEl) {
      latencyEl.textContent = `${avgLatency}ms`;
      latencyEl.className = this.getLatencyClass(avgLatency);
    }

    // Update version info if available
    if (details.version) {
      const versionEl = this.el.querySelector('[data-provider-version]');
      if (versionEl) {
        versionEl.textContent = `v${details.version}`;
      }
    }
  },

  getHealthIndicatorClass(status) {
    const base = 'w-3 h-3 rounded-full';
    switch (status) {
      case 'healthy':
        return `${base} bg-green-500`;
      case 'degraded':
        return `${base} bg-yellow-500 animate-pulse`;
      case 'unhealthy':
        return `${base} bg-red-500`;
      default:
        return `${base} bg-gray-500`;
    }
  },

  getHealthStatusText(status) {
    switch (status) {
      case 'healthy':
        return 'Healthy';
      case 'degraded':
        return 'Degraded';
      case 'unhealthy':
        return 'Unhealthy';
      default:
        return 'Unknown';
    }
  },

  getLatencyClass(latency) {
    const base = 'text-xs';
    if (latency < 100) {
      return `${base} text-green-600 dark:text-green-400`;
    } else if (latency < 500) {
      return `${base} text-yellow-600 dark:text-yellow-400`;
    } else {
      return `${base} text-red-600 dark:text-red-400`;
    }
  },

  destroyed() {
    if (this.healthCheckInterval) {
      clearInterval(this.healthCheckInterval);
    }
  }
};

/**
 * ProviderSelector Hook
 *
 * Handles provider selection dropdown with health-aware recommendations
 * and automatic fallback to healthy providers.
 */
export const ProviderSelector = {
  mounted() {
    this.currentProvider = this.el.dataset.currentProvider;
    this.providers = JSON.parse(this.el.dataset.providers || '[]');
    this.autoFallback = this.el.dataset.autoFallback === 'true';

    // Listen for provider health updates
    this.handleHealthUpdate = this.handleHealthUpdate.bind(this);
    window.addEventListener('provider:health:update', this.handleHealthUpdate);

    // Setup dropdown event listeners
    this.setupDropdown();
  },

  setupDropdown() {
    const dropdown = this.el.querySelector('[data-provider-dropdown]');
    const trigger = this.el.querySelector('[data-provider-trigger]');

    if (trigger && dropdown) {
      trigger.addEventListener('click', () => {
        dropdown.classList.toggle('hidden');
      });

      // Close on outside click
      document.addEventListener('click', (e) => {
        if (!this.el.contains(e.target)) {
          dropdown.classList.add('hidden');
        }
      });
    }

    // Provider selection
    const options = this.el.querySelectorAll('[data-provider-option]');
    options.forEach(option => {
      option.addEventListener('click', () => {
        const provider = option.dataset.providerOption;
        this.selectProvider(provider);
      });
    });
  },

  selectProvider(provider) {
    // Send selection to server
    this.pushEvent('select_provider', { provider: provider });

    // Update UI
    this.currentProvider = provider;
    const trigger = this.el.querySelector('[data-provider-trigger]');
    if (trigger) {
      trigger.textContent = this.getProviderDisplayName(provider);
    }

    // Close dropdown
    const dropdown = this.el.querySelector('[data-provider-dropdown]');
    if (dropdown) {
      dropdown.classList.add('hidden');
    }
  },

  handleHealthUpdate(event) {
    const { provider, status } = event.detail;

    // If current provider becomes unhealthy and auto-fallback is enabled
    if (this.autoFallback && provider === this.currentProvider && status === 'unhealthy') {
      // Find next healthy provider
      const healthyProvider = this.findHealthyProvider();
      if (healthyProvider && healthyProvider !== this.currentProvider) {
        // Auto-switch to healthy provider
        this.selectProvider(healthyProvider);

        // Show notification
        this.showNotification(`Switched to ${this.getProviderDisplayName(healthyProvider)} (${provider} unavailable)`);
      }
    }

    // Update provider status in dropdown
    const option = this.el.querySelector(`[data-provider-option="${provider}"]`);
    if (option) {
      const indicator = option.querySelector('[data-health-indicator]');
      if (indicator) {
        indicator.className = this.getHealthIndicatorClass(status);
      }
    }
  },

  findHealthyProvider() {
    // Look for first healthy provider (excluding current)
    for (const provider of this.providers) {
      if (provider !== this.currentProvider) {
        const option = this.el.querySelector(`[data-provider-option="${provider}"]`);
        if (option) {
          const indicator = option.querySelector('[data-health-indicator]');
          if (indicator && indicator.classList.contains('bg-green-500')) {
            return provider;
          }
        }
      }
    }
    return null;
  },

  getProviderDisplayName(provider) {
    const names = {
      ollama: 'Ollama',
      llamacpp: 'LlamaCPP',
      lmstudio: 'LM Studio'
    };
    return names[provider] || provider;
  },

  getHealthIndicatorClass(status) {
    const base = 'w-2 h-2 rounded-full inline-block mr-2';
    switch (status) {
      case 'healthy':
        return `${base} bg-green-500`;
      case 'degraded':
        return `${base} bg-yellow-500`;
      case 'unhealthy':
        return `${base} bg-red-500`;
      default:
        return `${base} bg-gray-500`;
    }
  },

  showNotification(message) {
    // Create toast notification
    const toast = document.createElement('div');
    toast.className = 'fixed top-4 right-4 bg-blue-600 text-white px-4 py-2 rounded-lg shadow-lg z-50 animate-slide-in';
    toast.textContent = message;
    document.body.appendChild(toast);

    // Auto-remove after 3 seconds
    setTimeout(() => {
      toast.classList.add('animate-slide-out');
      setTimeout(() => toast.remove(), 300);
    }, 3000);
  },

  destroyed() {
    window.removeEventListener('provider:health:update', this.handleHealthUpdate);
  }
};

/**
 * ConversationManager Hook
 *
 * Handles conversation management features: export, clear, search, etc.
 */
export const ConversationManager = {
  mounted() {
    this.conversationId = this.el.dataset.conversationId;

    // Setup action handlers
    this.setupActions();
  },

  setupActions() {
    // Export conversation
    const exportBtn = this.el.querySelector('[data-action="export"]');
    if (exportBtn) {
      exportBtn.addEventListener('click', () => this.exportConversation());
    }

    // Clear conversation
    const clearBtn = this.el.querySelector('[data-action="clear"]');
    if (clearBtn) {
      clearBtn.addEventListener('click', () => this.clearConversation());
    }

    // Search messages
    const searchInput = this.el.querySelector('[data-action="search"]');
    if (searchInput) {
      searchInput.addEventListener('input', (e) => this.searchMessages(e.target.value));
    }
  },

  exportConversation() {
    // Request export from server
    this.pushEvent('export_conversation', {
      conversation_id: this.conversationId,
      format: 'json' // or 'markdown'
    }, (reply, ref) => {
      if (reply.data) {
        this.downloadFile(reply.data, `conversation-${this.conversationId}.json`, 'application/json');
      }
    });
  },

  clearConversation() {
    if (confirm('Are you sure you want to clear this conversation?')) {
      this.pushEvent('clear_conversation', { conversation_id: this.conversationId });
    }
  },

  searchMessages(query) {
    // Debounced search
    clearTimeout(this.searchTimeout);
    this.searchTimeout = setTimeout(() => {
      this.pushEvent('search_messages', { query: query });
    }, 300);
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
  },

  destroyed() {
    clearTimeout(this.searchTimeout);
  }
};

/**
 * MessageActions Hook
 *
 * Handles individual message actions: edit, delete, copy, regenerate
 */
export const MessageActions = {
  mounted() {
    this.messageId = this.el.dataset.messageId;

    // Setup action buttons
    this.setupActions();
  },

  setupActions() {
    // Edit message
    const editBtn = this.el.querySelector('[data-action="edit"]');
    if (editBtn) {
      editBtn.addEventListener('click', () => this.editMessage());
    }

    // Delete message
    const deleteBtn = this.el.querySelector('[data-action="delete"]');
    if (deleteBtn) {
      deleteBtn.addEventListener('click', () => this.deleteMessage());
    }

    // Copy message
    const copyBtn = this.el.querySelector('[data-action="copy"]');
    if (copyBtn) {
      copyBtn.addEventListener('click', () => this.copyMessage());
    }

    // Regenerate response
    const regenerateBtn = this.el.querySelector('[data-action="regenerate"]');
    if (regenerateBtn) {
      regenerateBtn.addEventListener('click', () => this.regenerateResponse());
    }
  },

  editMessage() {
    this.pushEvent('edit_message', { message_id: this.messageId });
  },

  deleteMessage() {
    if (confirm('Delete this message?')) {
      this.pushEvent('delete_message', { message_id: this.messageId });
    }
  },

  async copyMessage() {
    const content = this.el.querySelector('[data-message-content]');
    if (content) {
      try {
        await navigator.clipboard.writeText(content.textContent);
        this.showCopyFeedback();
      } catch (err) {
        console.error('Failed to copy:', err);
      }
    }
  },

  regenerateResponse() {
    this.pushEvent('regenerate_response', { message_id: this.messageId });
  },

  showCopyFeedback() {
    const copyBtn = this.el.querySelector('[data-action="copy"]');
    if (copyBtn) {
      const originalText = copyBtn.textContent;
      copyBtn.textContent = 'Copied!';
      setTimeout(() => {
        copyBtn.textContent = originalText;
      }, 2000);
    }
  }
};

// Export all hooks
export const LLMStreamingEnhancedHooks = {
  StreamingMessageRenderer,
  ProviderHealthMonitor,
  ProviderSelector,
  ConversationManager,
  MessageActions
};
