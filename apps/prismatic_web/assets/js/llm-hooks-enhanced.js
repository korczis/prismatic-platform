/**
 * 🚀 Enhanced LLM Hub JavaScript hooks for WOW-level UX with Flowbite mastery
 *
 * This module provides premium client-side functionality for the LLM Hub interface,
 * featuring modern animations, smooth interactions, and beautiful Flowbite components.
 *
 * Features:
 * - Modern chat interface with typing animations
 * - Smooth auto-scrolling and keyboard shortcuts
 * - Enhanced search and filtering
 * - Syntax highlighting for code blocks
 * - Real-time streaming content display
 * - Mobile-responsive sidebar management
 * - Toast notifications with animations
 * - Auto-expanding text areas
 * - Command palette integration
 */

// 💬 Enhanced Chat Interface Hook
const ChatInterface = {
  mounted() {
    this.setupAutoScroll();
    this.setupKeyboardShortcuts();
    this.initializeTheme();
    this.setupScrollIndicator();
  },

  updated() {
    this.scrollToBottom();
    this.updateScrollIndicator();
  },

  setupAutoScroll() {
    const container = this.el;
    this.isUserScrolling = false;

    // Track user scrolling
    container.addEventListener('scroll', () => {
      const isAtBottom =
        container.scrollTop + container.clientHeight >= container.scrollHeight - 50;
      this.isUserScrolling = !isAtBottom;
      this.updateScrollIndicator();
    });

    // Auto-scroll observer
    this.observer = new MutationObserver(() => {
      if (!this.isUserScrolling) {
        this.scrollToBottom();
      }
    });

    this.observer.observe(container, {
      childList: true,
      subtree: true,
    });
  },

  scrollToBottom(smooth = true) {
    const container = this.el;
    container.scrollTo({
      top: container.scrollHeight,
      behavior: smooth ? 'smooth' : 'auto',
    });
    this.isUserScrolling = false;
  },

  setupScrollIndicator() {
    this.scrollIndicator = document.getElementById('scroll-indicator');
  },

  updateScrollIndicator() {
    if (this.scrollIndicator) {
      const container = this.el;
      const isAtBottom =
        container.scrollTop + container.clientHeight >= container.scrollHeight - 50;

      if (isAtBottom || this.isUserScrolling === false) {
        this.scrollIndicator.classList.add('hidden');
      } else {
        this.scrollIndicator.classList.remove('hidden');
      }
    }
  },

  setupKeyboardShortcuts() {
    document.addEventListener('keydown', (e) => {
      if (e.metaKey || e.ctrlKey) {
        switch (e.key) {
          case 'k':
            e.preventDefault();
            this.pushEvent('command_palette:toggle');
            break;
          case 'p':
            e.preventDefault();
            this.pushEvent('prompt_picker:toggle');
            break;
          case 'Enter':
            if (e.target.tagName === 'TEXTAREA') {
              e.preventDefault();
              const form = e.target.closest('form');
              if (form) {
                form.dispatchEvent(new Event('submit', { bubbles: true }));
              }
            }
            break;
        }
      }

      // Escape key handling
      if (e.key === 'Escape') {
        this.pushEvent('modal:close_all');
      }
    });
  },

  initializeTheme() {
    // Initialize Flowbite dark mode
    const isDark =
      (document.documentElement && document.documentElement.classList.contains('dark')) ||
      (!localStorage.getItem('theme') && window.matchMedia('(prefers-color-scheme: dark)').matches);

    if (isDark) {
      if (document.documentElement) {
        document.documentElement.classList.add('dark');
      }
    } else {
      if (document.documentElement) {
        document.documentElement.classList.remove('dark');
      }
    }
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  },
};

// 🎨 Auto-expanding Textarea Hook
const AutoExpandTextarea = {
  mounted() {
    this.setupAutoExpand();
    this.setupKeyboardHandlers();
    this.setupCharacterCounter();
    this.setupFocusHandling();
  },

  setupAutoExpand() {
    const minHeight = 60;
    const maxHeight = 128;

    this.el.addEventListener('input', () => {
      this.el.style.height = 'auto';
      const newHeight = Math.min(Math.max(this.el.scrollHeight, minHeight), maxHeight);
      this.el.style.height = newHeight + 'px';

      // Add scroll if content exceeds max height
      this.el.style.overflowY = this.el.scrollHeight > maxHeight ? 'auto' : 'hidden';
    });

    // Set initial height
    this.el.style.height = minHeight + 'px';
  },

  setupKeyboardHandlers() {
    this.el.addEventListener('keydown', (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        e.preventDefault();
        const form = this.el.closest('form');
        if (form) {
          form.dispatchEvent(new Event('submit', { bubbles: true }));
        }
      }

      // Handle Tab for indentation in code blocks
      if (e.key === 'Tab') {
        const start = this.el.selectionStart;
        const end = this.el.selectionEnd;
        const value = this.el.value;

        if (start === end) {
          e.preventDefault();
          this.el.value = value.substring(0, start) + '  ' + value.substring(end);
          this.el.selectionStart = this.el.selectionEnd = start + 2;
        }
      }
    });
  },

  setupCharacterCounter() {
    const counter = document.getElementById('char-counter');
    if (counter) {
      this.el.addEventListener('input', () => {
        const length = this.el.value.length;
        const words = this.el.value
          .trim()
          .split(/\s+/)
          .filter((word) => word.length > 0).length;

        counter.innerHTML = `${length} chars • ${words} words`;

        // Color coding based on length
        counter.className = 'text-xs transition-colors duration-200';
        if (length > 2000) {
          counter.classList.add('text-red-500');
        } else if (length > 1000) {
          counter.classList.add('text-yellow-500');
        } else {
          counter.classList.add('text-gray-400', 'dark:text-gray-500');
        }
      });

      // Trigger initial count
      this.el.dispatchEvent(new Event('input'));
    }
  },

  setupFocusHandling() {
    this.el.addEventListener('focus', () => {
      this.el.parentElement.classList.add('ring-2', 'ring-indigo-500');
    });

    this.el.addEventListener('blur', () => {
      this.el.parentElement.classList.remove('ring-2', 'ring-indigo-500');
    });
  },
};

// 🔍 Enhanced Search Filter Hook
const SearchFilter = {
  mounted() {
    this.setupSearch();
    this.setupSearchHighlighting();
  },

  setupSearch() {
    let debounceTimeout;

    this.el.addEventListener('input', (e) => {
      clearTimeout(debounceTimeout);
      debounceTimeout = setTimeout(() => {
        const query = e.target.value.toLowerCase().trim();
        const targetList = this.getTargetList();

        if (targetList) {
          this.filterItems(targetList, query);
          this.updateSearchStats(targetList, query);
        }
      }, 150);
    });

    // Clear search on escape
    this.el.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        this.el.value = '';
        this.el.dispatchEvent(new Event('input'));
        this.el.blur();
      }
    });
  },

  setupSearchHighlighting() {
    this.el.addEventListener('focus', () => {
      this.el.classList.add('ring-2', 'ring-indigo-500', 'border-indigo-500');
    });

    this.el.addEventListener('blur', () => {
      this.el.classList.remove('ring-2', 'ring-indigo-500', 'border-indigo-500');
    });
  },

  getTargetList() {
    const searchId = this.el.id;
    if (searchId.includes('agent')) {
      return document.getElementById('agents-list');
    } else if (searchId.includes('conversation')) {
      return document.getElementById('conversations-list');
    }
    return null;
  },

  filterItems(container, query) {
    const items = container.querySelectorAll('[data-agent-name], [data-conversation-title]');
    let visibleCount = 0;

    items.forEach((item) => {
      const name = item.dataset.agentName || item.dataset.conversationTitle || '';
      const category = item.dataset.agentCategory || '';
      const searchText = `${name} ${category}`.toLowerCase();

      if (!query || searchText.includes(query)) {
        item.style.display = 'block';
        item.classList.add('search-match');
        visibleCount++;

        // Highlight matching text
        if (query) {
          this.highlightText(item, query);
        } else {
          this.removeHighlight(item);
        }
      } else {
        item.style.display = 'none';
        item.classList.remove('search-match');
      }
    });

    return visibleCount;
  },

  highlightText(item, query) {
    const textElements = item.querySelectorAll('h4, p');
    textElements.forEach((el) => {
      const originalText = el.dataset.originalText || el.textContent;
      if (!el.dataset.originalText) {
        el.dataset.originalText = originalText;
      }

      const highlighted = originalText.replace(
        new RegExp(`(${query})`, 'gi'),
        '<mark class="bg-yellow-200 dark:bg-yellow-800 px-1 rounded">$1</mark>'
      );
      el.innerHTML = highlighted;
    });
  },

  removeHighlight(item) {
    const textElements = item.querySelectorAll('h4, p');
    textElements.forEach((el) => {
      if (el.dataset.originalText) {
        el.textContent = el.dataset.originalText;
      }
    });
  },

  updateSearchStats(container, query) {
    const badge = container.parentElement.querySelector('.search-stats');
    if (badge) {
      const visibleCount = container.querySelectorAll(
        '[style*="display: block"], [style=""]'
      ).length;
      const totalCount = container.querySelectorAll(
        '[data-agent-name], [data-conversation-title]'
      ).length;

      if (query) {
        badge.textContent = `${visibleCount} of ${totalCount}`;
        badge.classList.remove('hidden');
      } else {
        badge.classList.add('hidden');
      }
    }
  },
};

// 🎯 Syntax Highlighter Hook
const SyntaxHighlighter = {
  mounted() {
    this.highlightCode();
    this.setupCopyButtons();
  },

  updated() {
    this.highlightCode();
    this.setupCopyButtons();
  },

  highlightCode() {
    const codeBlocks = this.el.querySelectorAll('pre code, code');

    codeBlocks.forEach((block) => {
      // Add language detection
      const text = block.textContent;
      const language = this.detectLanguage(text);

      if (language) {
        block.className = `language-${language}`;
      }

      // Apply syntax highlighting if Prism is available
      if (typeof Prism !== 'undefined') {
        Prism.highlightElement(block);
      } else {
        // Fallback basic highlighting
        this.basicHighlight(block);
      }
    });
  },

  detectLanguage(text) {
    // Simple language detection
    if (text.includes('def ') || text.includes('import ')) {
      return 'python';
    }
    if (text.includes('function ') || text.includes('const ')) {
      return 'javascript';
    }
    if (text.includes('<?php')) {
      return 'php';
    }
    if (text.includes('def ') && text.includes('end')) {
      return 'ruby';
    }
    if (text.includes('#include') || text.includes('int main')) {
      return 'c';
    }
    if (text.includes('pub fn') || text.includes('fn main')) {
      return 'rust';
    }
    if (text.includes('SELECT') || text.includes('FROM')) {
      return 'sql';
    }
    return null;
  },

  basicHighlight(block) {
    let html = block.innerHTML;

    // Basic keyword highlighting
    const keywords = [
      'function',
      'const',
      'let',
      'var',
      'if',
      'else',
      'for',
      'while',
      'return',
      'class',
      'def',
      'import',
    ];
    keywords.forEach((keyword) => {
      const regex = new RegExp(`\\b${keyword}\\b`, 'g');
      html = html.replace(
        regex,
        `<span class="text-purple-600 dark:text-purple-400 font-semibold">${keyword}</span>`
      );
    });

    // String highlighting
    html = html.replace(
      /"([^"]*)"/g,
      '<span class="text-green-600 dark:text-green-400">"$1"</span>'
    );
    html = html.replace(
      /'([^']*)'/g,
      '<span class="text-green-600 dark:text-green-400">\'$1\'</span>'
    );

    block.innerHTML = html;
  },

  setupCopyButtons() {
    const codeBlocks = this.el.querySelectorAll('pre');

    codeBlocks.forEach((block) => {
      if (block.querySelector('.copy-button')) {
        return;
      } // Already has button

      const button = document.createElement('button');
      button.className =
        'copy-button absolute top-2 right-2 p-2 bg-gray-700 hover:bg-gray-600 text-white rounded-md opacity-0 group-hover:opacity-100 transition-opacity';
      button.innerHTML = `
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"/>
        </svg>
      `;

      button.addEventListener('click', () => {
        const code = block.querySelector('code').textContent;
        navigator.clipboard.writeText(code).then(() => {
          button.innerHTML = `
            <svg class="w-4 h-4 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"/>
            </svg>
          `;
          setTimeout(() => {
            button.innerHTML = `
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"/>
              </svg>
            `;
          }, 2000);
        });
      });

      block.style.position = 'relative';
      block.classList.add('group');
      block.appendChild(button);
    });
  },
};

// 📊 Streaming Content Hook
const StreamingContent = {
  mounted() {
    this.content = '';
    this.setupStreamingAnimation();
    this.setupStreamingCursor();
  },

  setupStreamingAnimation() {
    this.el.classList.add('streaming-active');

    // Listen for streaming events
    this.handleEvent('stream_chunk', (chunk) => {
      this.content += chunk.text;
      this.updateContent();
    });

    this.handleEvent('stream_complete', () => {
      this.el.classList.remove('streaming-active');
      this.removeCursor();
    });

    this.handleEvent('stream_error', () => {
      this.el.classList.remove('streaming-active');
      this.showError();
    });
  },

  setupStreamingCursor() {
    this.cursor = document.createElement('span');
    this.cursor.className =
      'streaming-cursor inline-block w-2 h-5 bg-indigo-500 ml-1 animate-pulse';
    this.el.appendChild(this.cursor);
  },

  updateContent() {
    // Remove cursor temporarily
    if (this.cursor) {
      this.cursor.remove();
    }

    // Update content
    this.el.textContent = this.content;

    // Re-add cursor
    if (this.el.classList.contains('streaming-active')) {
      this.el.appendChild(this.cursor);
    }

    // Scroll into view
    this.el.scrollIntoView({ behavior: 'smooth', block: 'end' });
  },

  removeCursor() {
    if (this.cursor) {
      this.cursor.remove();
    }
  },

  showError() {
    this.removeCursor();
    const errorMsg = document.createElement('span');
    errorMsg.className = 'text-red-500 italic';
    errorMsg.textContent = ' [Error occurred during streaming]';
    this.el.appendChild(errorMsg);
  },
};

// 🎛️ LLM Hub Interface Hook
const LLMHubInterface = {
  mounted() {
    this.setupMobileHandlers();
    this.setupFlowbiteComponents();
    this.setupToastNotifications();
    this.setupGlobalKeyboardShortcuts();
    this.initializeAnimations();
  },

  setupMobileHandlers() {
    this.handleEvent('sidebar:toggle', () => {
      const sidebar = document.getElementById('llm-sidebar');
      const backdrop = document.getElementById('mobile-sidebar-backdrop');

      if (sidebar && backdrop) {
        sidebar.classList.toggle('-translate-x-full');
        backdrop.classList.toggle('hidden');
      }
    });

    // Close sidebar when clicking backdrop
    const backdrop = document.getElementById('mobile-sidebar-backdrop');
    if (backdrop) {
      backdrop.addEventListener('click', () => {
        this.pushEvent('sidebar:toggle');
      });
    }
  },

  setupFlowbiteComponents() {
    // Initialize Flowbite components
    if (typeof window.Flowbite !== 'undefined') {
      window.Flowbite.initAll();
    }

    // Enhanced dropdown handling
    this.setupDropdowns();
    this.setupModals();
    this.setupTooltips();
  },

  setupDropdowns() {
    document.querySelectorAll('[data-dropdown-toggle]').forEach((trigger) => {
      const targetId = trigger.getAttribute('data-dropdown-toggle');
      const target = document.getElementById(targetId);

      if (target) {
        trigger.addEventListener('click', (e) => {
          e.stopPropagation();

          // Close other dropdowns
          document.querySelectorAll('[id$="-dropdown"]').forEach((dropdown) => {
            if (dropdown !== target) {
              dropdown.classList.add('hidden');
            }
          });

          // Toggle current dropdown
          target.classList.toggle('hidden');
        });

        // Close dropdown when clicking outside
        document.addEventListener('click', (e) => {
          if (!trigger.contains(e.target) && !target.contains(e.target)) {
            target.classList.add('hidden');
          }
        });
      }
    });
  },

  setupModals() {
    // Enhanced modal handling with animations
    this.handleEvent('modal:show', (data) => {
      this.showModal(data.id);
    });

    this.handleEvent('modal:hide', (data) => {
      this.hideModal(data.id);
    });

    this.handleEvent('modal:close_all', () => {
      document.querySelectorAll('[data-modal]').forEach((modal) => {
        this.hideModal(modal.id);
      });
    });
  },

  showModal(modalId) {
    const modal = document.getElementById(modalId);
    if (modal) {
      modal.classList.remove('hidden');
      modal.classList.add('animate-fade-in');
      document.body.classList.add('overflow-hidden');
    }
  },

  hideModal(modalId) {
    const modal = document.getElementById(modalId);
    if (modal) {
      modal.classList.add('animate-fade-out');
      setTimeout(() => {
        modal.classList.add('hidden');
        modal.classList.remove('animate-fade-in', 'animate-fade-out');
        document.body.classList.remove('overflow-hidden');
      }, 200);
    }
  },

  setupTooltips() {
    // Simple tooltip implementation
    document.querySelectorAll('[title]').forEach((element) => {
      element.addEventListener('mouseenter', this.showTooltip);
      element.addEventListener('mouseleave', this.hideTooltip);
    });
  },

  showTooltip(e) {
    const title = e.target.getAttribute('title');
    if (!title) {
      return;
    }

    const tooltip = document.createElement('div');
    tooltip.className =
      'absolute z-50 px-2 py-1 text-xs text-white bg-gray-900 rounded shadow-lg pointer-events-none';
    tooltip.textContent = title;
    tooltip.id = 'active-tooltip';

    document.body.appendChild(tooltip);

    const rect = e.target.getBoundingClientRect();
    tooltip.style.left = rect.left + rect.width / 2 - tooltip.offsetWidth / 2 + 'px';
    tooltip.style.top = rect.top - tooltip.offsetHeight - 5 + 'px';

    // Remove title to prevent browser tooltip
    e.target.setAttribute('data-title', title);
    e.target.removeAttribute('title');
  },

  hideTooltip(e) {
    const tooltip = document.getElementById('active-tooltip');
    if (tooltip) {
      tooltip.remove();
    }

    // Restore title
    const title = e.target.getAttribute('data-title');
    if (title) {
      e.target.setAttribute('title', title);
    }
  },

  setupToastNotifications() {
    this.handleEvent('show_toast', (data) => {
      this.showToast(data.message, data.type || 'info', data.duration || 5000);
    });
  },

  showToast(message, type, duration) {
    const toastContainer = this.getOrCreateToastContainer();
    const toast = document.createElement('div');

    const typeConfig = {
      success: {
        bg: 'bg-green-50 dark:bg-green-900/20',
        border: 'border-green-200 dark:border-green-700',
        text: 'text-green-800 dark:text-green-300',
        icon: `<svg class="w-5 h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"/>
        </svg>`,
      },
      error: {
        bg: 'bg-red-50 dark:bg-red-900/20',
        border: 'border-red-200 dark:border-red-700',
        text: 'text-red-800 dark:text-red-300',
        icon: `<svg class="w-5 h-5 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
        </svg>`,
      },
      warning: {
        bg: 'bg-yellow-50 dark:bg-yellow-900/20',
        border: 'border-yellow-200 dark:border-yellow-700',
        text: 'text-yellow-800 dark:text-yellow-300',
        icon: `<svg class="w-5 h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"/>
        </svg>`,
      },
      info: {
        bg: 'bg-blue-50 dark:bg-blue-900/20',
        border: 'border-blue-200 dark:border-blue-700',
        text: 'text-blue-800 dark:text-blue-300',
        icon: `<svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>
        </svg>`,
      },
    };

    const config = typeConfig[type] || typeConfig.info;

    toast.className = `p-4 mb-3 border rounded-lg shadow-lg transition-all duration-300 transform translate-x-full opacity-0 ${config.bg} ${config.border} ${config.text}`;
    toast.innerHTML = `
      <div class="flex items-center">
        <div class="flex-shrink-0">
          ${config.icon}
        </div>
        <div class="ml-3 flex-1">
          <p class="text-sm font-medium">${message}</p>
        </div>
        <button type="button" class="ml-3 flex-shrink-0 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300" onclick="this.parentElement.parentElement.remove()">
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"/>
          </svg>
        </button>
      </div>
    `;

    toastContainer.appendChild(toast);

    // Animate in
    requestAnimationFrame(() => {
      toast.classList.remove('translate-x-full', 'opacity-0');
    });

    // Auto remove
    setTimeout(() => {
      toast.classList.add('translate-x-full', 'opacity-0');
      setTimeout(() => toast.remove(), 300);
    }, duration);
  },

  getOrCreateToastContainer() {
    let container = document.getElementById('toast-container');
    if (!container) {
      container = document.createElement('div');
      container.id = 'toast-container';
      container.className = 'fixed top-4 right-4 z-50 w-80';
      document.body.appendChild(container);
    }
    return container;
  },

  setupGlobalKeyboardShortcuts() {
    document.addEventListener('keydown', (e) => {
      // Global shortcuts
      if (e.metaKey || e.ctrlKey) {
        switch (e.key) {
          case '/':
            e.preventDefault();
            this.focusSearch();
            break;
          case 'b':
            e.preventDefault();
            this.pushEvent('sidebar:toggle');
            break;
        }
      }
    });
  },

  focusSearch() {
    const searchInput = document.querySelector('#agent-search, #conversation-search');
    if (searchInput) {
      searchInput.focus();
    }
  },

  initializeAnimations() {
    // Add custom animation classes
    const style = document.createElement('style');
    style.textContent = `
      .animate-fade-in {
        animation: fadeIn 0.2s ease-out forwards;
      }
      .animate-fade-out {
        animation: fadeOut 0.2s ease-out forwards;
      }
      @keyframes fadeIn {
        from { opacity: 0; transform: scale(0.95); }
        to { opacity: 1; transform: scale(1); }
      }
      @keyframes fadeOut {
        from { opacity: 1; transform: scale(1); }
        to { opacity: 0; transform: scale(0.95); }
      }
      .streaming-active::after {
        content: '';
        display: inline-block;
        width: 2px;
        height: 1.2em;
        background: #6366f1;
        margin-left: 2px;
        animation: blink 1s infinite;
      }
      @keyframes blink {
        0%, 50% { opacity: 1; }
        51%, 100% { opacity: 0; }
      }
    `;
    document.head.appendChild(style);
  },
};

// Export individual hooks for selective importing
export { ChatInterface };
export { AutoExpandTextarea };
export { SearchFilter };
export { SyntaxHighlighter };
export { StreamingContent };
export { LLMHubInterface };

// Export all hooks for use in main hooks file
export const LLMHooks = {
  ChatInterface,
  AutoExpandTextarea,
  SearchFilter,
  SyntaxHighlighter,
  StreamingContent,
  LLMHubInterface,
};
