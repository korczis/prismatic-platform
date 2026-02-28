/**
 * JavaScript hooks for IRC-style LLM interface
 *
 * Provides client-side enhancements for the LLM chat interface:
 * - Auto-scroll to bottom on new messages
 * - Message input with Enter/Shift+Enter handling
 * - Typing indicators
 * - Connection status monitoring
 */

/**
 * ScrollToBottom Hook
 *
 * Automatically scrolls the messages container to the bottom when new messages arrive.
 * Preserves user scroll position if they've scrolled up to read history.
 */
export const ScrollToBottom = {
  mounted() {
    this.scrolledToBottom = true;
    this.observer = null;

    // Check if user is at the bottom
    this.checkScrollPosition();

    // Listen for scroll events
    this.el.addEventListener('scroll', () => {
      this.checkScrollPosition();
    });

    // Observe DOM mutations (new messages)
    this.observer = new MutationObserver(() => {
      if (this.scrolledToBottom) {
        this.scrollToBottom();
      }
    });

    this.observer.observe(this.el, {
      childList: true,
      subtree: true,
    });

    // Initial scroll to bottom
    this.scrollToBottom();
  },

  checkScrollPosition() {
    const threshold = 100; // pixels from bottom
    const isAtBottom =
      this.el.scrollHeight - this.el.scrollTop - this.el.clientHeight < threshold;

    this.scrolledToBottom = isAtBottom;
  },

  scrollToBottom() {
    requestAnimationFrame(() => {
      this.el.scrollTop = this.el.scrollHeight;
    });
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  },
};

/**
 * MessageInput Hook
 *
 * Handles message input textarea behavior:
 * - Enter sends message
 * - Shift+Enter inserts newline
 * - Auto-resize textarea based on content
 * - Typing indicators
 */
export const MessageInput = {
  mounted() {
    this.typingTimer = null;
    this.typingDelay = 1000; // ms to wait before stopping typing indicator

    // Handle keyboard shortcuts
    this.el.addEventListener('keydown', (e) => {
      // Enter without Shift = send message
      if (e.key === 'Enter' && !e.shiftKey) {
        e.preventDefault();
        const form = this.el.closest('form');
        if (form) {
          form.dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }));
          this.el.value = '';
          this.autoResize();
        }
      }
      // Shift+Enter = newline (default behavior)
    });

    // Auto-resize on input
    this.el.addEventListener('input', () => {
      this.autoResize();
      this.handleTyping();
    });

    // Initial resize
    this.autoResize();
  },

  autoResize() {
    // Reset height to recalculate
    this.el.style.height = 'auto';

    // Calculate new height (max 150px)
    const newHeight = Math.min(this.el.scrollHeight, 150);
    this.el.style.height = `${newHeight}px`;
  },

  handleTyping() {
    // Clear existing timer
    if (this.typingTimer) {
      clearTimeout(this.typingTimer);
    }

    // Send typing event to server
    this.pushEvent('typing', {});

    // Set timer to stop typing indicator
    this.typingTimer = setTimeout(() => {
      this.pushEvent('stop_typing', {});
    }, this.typingDelay);
  },

  destroyed() {
    if (this.typingTimer) {
      clearTimeout(this.typingTimer);
    }
  },
};

/**
 * ChannelSelector Hook
 *
 * Handles channel selection with keyboard navigation and search filtering.
 */
export const ChannelSelector = {
  mounted() {
    this.searchInput = this.el.querySelector('[data-channel-search]');
    this.channelList = this.el.querySelector('[data-channel-list]');

    if (this.searchInput) {
      // Filter channels on search input
      this.searchInput.addEventListener('input', (e) => {
        this.filterChannels(e.target.value);
      });

      // Keyboard navigation
      this.searchInput.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowDown') {
          e.preventDefault();
          this.focusFirstChannel();
        }
      });
    }
  },

  filterChannels(query) {
    const lowerQuery = query.toLowerCase();
    const channels = this.channelList.querySelectorAll('[data-channel-item]');

    channels.forEach((channel) => {
      const channelName = channel.dataset.channelName.toLowerCase();
      const societyName = channel.dataset.societyName.toLowerCase();

      if (channelName.includes(lowerQuery) || societyName.includes(lowerQuery)) {
        channel.style.display = '';
      } else {
        channel.style.display = 'none';
      }
    });
  },

  focusFirstChannel() {
    const firstVisible = this.channelList.querySelector(
      '[data-channel-item]:not([style*="display: none"])'
    );
    if (firstVisible) {
      firstVisible.focus();
    }
  },
};

/**
 * ConnectionMonitor Hook
 *
 * Monitors WebSocket connection status and displays indicator.
 */
export const ConnectionMonitor = {
  mounted() {
    this.updateStatus();

    // Listen for Phoenix connection events
    window.addEventListener('phx:page-loading-start', () => {
      this.setStatus('connecting');
    });

    window.addEventListener('phx:page-loading-stop', () => {
      this.setStatus('connected');
    });

    // Check connection periodically
    this.intervalId = setInterval(() => {
      this.updateStatus();
    }, 5000);
  },

  updateStatus() {
    // Check if LiveView socket is connected
    const isConnected = this.liveSocket?.isConnected();

    if (isConnected) {
      this.setStatus('connected');
    } else {
      this.setStatus('disconnected');
    }
  },

  setStatus(status) {
    this.el.dataset.status = status;

    // Update indicator color
    const indicator = this.el.querySelector('[data-connection-indicator]');
    if (indicator) {
      indicator.className = this.getIndicatorClass(status);
    }

    // Update status text
    const text = this.el.querySelector('[data-connection-text]');
    if (text) {
      text.textContent = this.getStatusText(status);
    }
  },

  getIndicatorClass(status) {
    const baseClasses = 'w-2 h-2 rounded-full';
    switch (status) {
      case 'connected':
        return `${baseClasses} bg-green-500`;
      case 'connecting':
        return `${baseClasses} bg-yellow-500 animate-pulse`;
      case 'disconnected':
        return `${baseClasses} bg-red-500`;
      default:
        return `${baseClasses} bg-gray-500`;
    }
  },

  getStatusText(status) {
    switch (status) {
      case 'connected':
        return 'Connected';
      case 'connecting':
        return 'Connecting...';
      case 'disconnected':
        return 'Disconnected';
      default:
        return 'Unknown';
    }
  },

  destroyed() {
    if (this.intervalId) {
      clearInterval(this.intervalId);
    }
  },
};

/**
 * CodeBlockCopy Hook
 *
 * Adds copy-to-clipboard functionality for code blocks in messages.
 */
export const CodeBlockCopy = {
  mounted() {
    this.addCopyButtons();
  },

  updated() {
    this.addCopyButtons();
  },

  addCopyButtons() {
    const codeBlocks = this.el.querySelectorAll('pre code');

    codeBlocks.forEach((block) => {
      // Skip if already has copy button
      if (block.parentElement.querySelector('.copy-button')) {
        return;
      }

      const button = document.createElement('button');
      button.className =
        'copy-button absolute top-2 right-2 px-2 py-1 text-xs bg-gray-700 hover:bg-gray-600 rounded text-white opacity-0 group-hover:opacity-100 transition-opacity';
      button.textContent = 'Copy';

      button.addEventListener('click', async () => {
        const code = block.textContent;

        try {
          await navigator.clipboard.writeText(code);
          button.textContent = 'Copied!';
          setTimeout(() => {
            button.textContent = 'Copy';
          }, 2000);
        } catch (err) {
          console.error('Failed to copy code:', err);
          button.textContent = 'Failed';
          setTimeout(() => {
            button.textContent = 'Copy';
          }, 2000);
        }
      });

      block.parentElement.classList.add('relative', 'group');
      block.parentElement.appendChild(button);
    });
  },
};

/**
 * MessageActions Hook
 *
 * Handles message action buttons (edit, delete, react, etc.)
 */
export const MessageActions = {
  mounted() {
    this.messageId = this.el.dataset.messageId;
  },

  handleAction(action) {
    this.pushEvent('message_action', {
      message_id: this.messageId,
      action: action,
    });
  },
};

/**
 * EmojiPicker Hook (Basic)
 *
 * Simple emoji picker for message reactions.
 */
export const EmojiPicker = {
  mounted() {
    this.isOpen = false;
    this.emojis = ['👍', '❤️', '😂', '🎉', '🚀', '👀', '🔥', '✅'];

    this.el.addEventListener('click', (e) => {
      e.stopPropagation();
      this.togglePicker();
    });

    // Close on outside click
    document.addEventListener('click', () => {
      if (this.isOpen) {
        this.closePicker();
      }
    });
  },

  togglePicker() {
    this.isOpen = !this.isOpen;

    if (this.isOpen) {
      this.openPicker();
    } else {
      this.closePicker();
    }
  },

  openPicker() {
    const picker = this.createPicker();
    this.el.appendChild(picker);
  },

  closePicker() {
    const picker = this.el.querySelector('[data-emoji-picker]');
    if (picker) {
      picker.remove();
    }
    this.isOpen = false;
  },

  createPicker() {
    const picker = document.createElement('div');
    picker.dataset.emojiPicker = '';
    picker.className =
      'absolute bottom-full mb-2 bg-gray-800 border border-gray-700 rounded-lg p-2 flex space-x-1 shadow-lg z-10';

    this.emojis.forEach((emoji) => {
      const button = document.createElement('button');
      button.textContent = emoji;
      button.className = 'text-2xl hover:scale-125 transition-transform';
      button.addEventListener('click', (e) => {
        e.stopPropagation();
        this.selectEmoji(emoji);
      });
      picker.appendChild(button);
    });

    return picker;
  },

  selectEmoji(emoji) {
    this.pushEvent('add_reaction', { emoji: emoji });
    this.closePicker();
  },

  destroyed() {
    // Cleanup is automatic
  },
};

// Export all hooks
export const LLMIRCHooks = {
  ScrollToBottom,
  MessageInput,
  ChannelSelector,
  ConnectionMonitor,
  CodeBlockCopy,
  MessageActions,
  EmojiPicker,
};
