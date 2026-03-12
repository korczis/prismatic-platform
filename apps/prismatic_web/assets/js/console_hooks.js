// Console LiveView Hooks
// Enhanced functionality for the Code Console interface

export const ConsoleHooks = {
  // Auto-scroll to bottom of message area
  ScrollToBottom: {
    mounted() {
      this.scrollToBottom();
    },
    updated() {
      this.scrollToBottom();
    },
    scrollToBottom() {
      this.el.scrollTop = this.el.scrollHeight;
    }
  },

  // Submit form on Cmd+Enter / Ctrl+Enter
  SubmitOnCmdEnter: {
    mounted() {
      this.handleKeydown = (e) => {
        if ((e.metaKey || e.ctrlKey) && e.key === 'Enter') {
          e.preventDefault();
          const form = this.el.closest('form');
          if (form && !this.el.disabled) {
            form.requestSubmit();
          }
        }
      };
      this.el.addEventListener('keydown', this.handleKeydown);
    },
    destroyed() {
      if (this.handleKeydown) {
        this.el.removeEventListener('keydown', this.handleKeydown);
      }
    }
  },

  // Auto-resize textarea based on content
  AutoResize: {
    mounted() {
      this.resize();
      this.el.addEventListener('input', () => this.resize());
    },
    resize() {
      this.el.style.height = 'auto';
      this.el.style.height = this.el.scrollHeight + 'px';
    }
  },

  // Syntax highlighting for code blocks (optional enhancement)
  SyntaxHighlight: {
    mounted() {
      this.highlightCode();
    },
    updated() {
      this.highlightCode();
    },
    highlightCode() {
      // Basic syntax highlighting for code blocks
      const codeBlocks = this.el.querySelectorAll('code, pre');
      codeBlocks.forEach(block => {
        if (!block.classList.contains('highlighted')) {
          this.applyBasicHighlighting(block);
          block.classList.add('highlighted');
        }
      });
    },
    applyBasicHighlighting(element) {
      // Simple highlighting for common patterns
      let content = element.textContent;

      // Highlight function definitions
      content = content.replace(/\b(def|function|class|const|let|var)\b/g, '<span class="text-blue-600 font-semibold">$1</span>');

      // Highlight strings
      content = content.replace(/"([^"]*)"/g, '<span class="text-green-600">"$1"</span>');
      content = content.replace(/'([^']*)'/g, '<span class="text-green-600">\'$1\'</span>');

      // Highlight comments
      content = content.replace(/\/\/.*$/gm, '<span class="text-gray-500 italic">$&</span>');
      content = content.replace(/#.*$/gm, '<span class="text-gray-500 italic">$&</span>');

      element.innerHTML = content;
    }
  },

  // Copy to clipboard functionality
  CopyToClipboard: {
    mounted() {
      this.el.addEventListener('click', () => {
        const target = document.querySelector(this.el.dataset.target);
        if (target) {
          navigator.clipboard.writeText(target.textContent).then(() => {
            // Show brief success feedback
            const originalText = this.el.textContent;
            this.el.textContent = 'Copied!';
            setTimeout(() => {
              this.el.textContent = originalText;
            }, 1000);
          });
        }
      });
    }
  },

  // Local storage for preserving console state
  PersistentState: {
    mounted() {
      this.loadState();
      this.saveStateDebounced = this.debounce(this.saveState.bind(this), 500);

      // Save state on input changes
      this.el.addEventListener('input', this.saveStateDebounced);
      this.el.addEventListener('change', this.saveStateDebounced);
    },

    saveState() {
      const providerEl = document.querySelector('[name="provider"]');
      const modelEl = document.querySelector('[name="model"]');
      const temperatureEl = document.querySelector('[name="temperature"]');
      const maxTokensEl = document.querySelector('[name="max_tokens"]');
      const systemPromptEl = document.querySelector('[name="system_prompt"]');
      const fileContextEl = document.querySelector('[name="file_context"]');

      const state = {
        provider: providerEl && providerEl.value,
        model: modelEl && modelEl.value,
        temperature: temperatureEl && temperatureEl.value,
        maxTokens: maxTokensEl && maxTokensEl.value,
        systemPrompt: systemPromptEl && systemPromptEl.value,
        fileContext: fileContextEl && fileContextEl.value
      };

      localStorage.setItem('prismatic_console_state', JSON.stringify(state));
    },

    loadState() {
      const saved = localStorage.getItem('prismatic_console_state');
      if (saved) {
        try {
          const state = JSON.parse(saved);
          Object.keys(state).forEach(key => {
            const element = document.querySelector(`[name="${this.camelToSnake(key)}"]`);
            if (element && state[key]) {
              element.value = state[key];
              // Trigger change event for LiveView
              element.dispatchEvent(new Event('change', { bubbles: true }));
            }
          });
        } catch (e) {
        }
      }
    },

    camelToSnake(str) {
      return str.replace(/[A-Z]/g, letter => `_${letter.toLowerCase()}`);
    },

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
  },

  // Token counter for input estimation
  TokenCounter: {
    mounted() {
      this.updateCount();
      this.el.addEventListener('input', () => this.updateCount());
    },

    updateCount() {
      const text = this.el.value || '';
      const estimatedTokens = Math.ceil(text.length / 4); // Rough estimation
      const counter = document.querySelector(this.el.dataset.counterTarget);
      if (counter) {
        counter.textContent = `~${estimatedTokens} tokens`;
      }
    }
  }
};

// Add hooks to LiveSocket
if (window.liveSocket) {
  Object.keys(ConsoleHooks).forEach(hookName => {
    window.liveSocket.addHook(hookName, ConsoleHooks[hookName]);
  });
}
