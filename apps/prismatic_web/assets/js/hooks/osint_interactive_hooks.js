/**
 * OSINT Interactive Hooks
 *
 * Alpine.js and LiveView hooks for OSINT tool pages providing:
 * - Copy-to-clipboard functionality
 * - Client-side form validation
 * - Keyboard shortcuts
 * - Result tabbed views
 * - Favorites/bookmarks (localStorage)
 */

// =============================================================================
// Copy to Clipboard Hook
// =============================================================================

export const CopyToClipboard = {
  mounted() {
    this.el.addEventListener('click', () => {
      const target = this.el.dataset.copyTarget;
      const text = this.el.dataset.copyText;
      let content = '';

      if (text) {
        content = text;
      } else if (target) {
        const el = document.getElementById(target) || document.querySelector(target);
        content = el ? (el.textContent || el.value || '') : '';
      }

      if (content.trim()) {
        navigator.clipboard.writeText(content.trim()).then(() => {
          const originalText = this.el.textContent;
          this.el.textContent = 'Copied!';
          this.el.classList.add('text-green-500');

          setTimeout(() => {
            this.el.textContent = originalText;
            this.el.classList.remove('text-green-500');
          }, 2000);
        });
      }
    });
  }
};

// =============================================================================
// OSINT Form Validator Hook
// =============================================================================

export const OsintFormValidator = {
  mounted() {
    this.validationRules = {
      email: /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/,
      url: /^https?:\/\/[^\s/$.?#].[^\s]*$/i,
      ip: /^(?:(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d\d?)$/,
      domain: /^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$/,
      hash_md5: /^[a-fA-F0-9]{32}$/,
      hash_sha1: /^[a-fA-F0-9]{40}$/,
      hash_sha256: /^[a-fA-F0-9]{64}$/,
      phone: /^\+?[1-9]\d{1,14}$/,
      ico: /^\d{8}$/,
    };

    const form = this.el;
    const inputs = form.querySelectorAll('input[data-validate]');

    inputs.forEach((input) => {
      input.addEventListener('input', () => this.validateInput(input));
      input.addEventListener('blur', () => this.validateInput(input));
    });
  },

  validateInput(input) {
    const type = input.dataset.validate;
    const value = input.value.trim();
    const errorEl = input.parentElement.querySelector('.validation-error');

    if (!value) {
      this.clearError(input, errorEl);
      return;
    }

    const rule = this.validationRules[type];
    if (rule && !rule.test(value)) {
      this.showError(input, errorEl, `Invalid ${type} format`);
    } else {
      this.clearError(input, errorEl);
    }
  },

  showError(input, errorEl, message) {
    input.classList.add('border-red-500', 'dark:border-red-500');
    input.classList.remove('border-gray-300', 'dark:border-gray-600');

    if (errorEl) {
      errorEl.textContent = message;
      errorEl.classList.remove('hidden');
    }
  },

  clearError(input, errorEl) {
    input.classList.remove('border-red-500', 'dark:border-red-500');
    input.classList.add('border-gray-300', 'dark:border-gray-600');

    if (errorEl) {
      errorEl.textContent = '';
      errorEl.classList.add('hidden');
    }
  }
};

// =============================================================================
// OSINT Keyboard Shortcuts Hook
// =============================================================================

export const OsintKeyboardShortcuts = {
  mounted() {
    this.handleKeydown = (e) => {
      // Ctrl/Cmd + K: Focus search
      if ((e.ctrlKey || e.metaKey) && e.key === 'k') {
        e.preventDefault();
        const searchInput = document.getElementById('search') ||
                           document.querySelector('input[name="search"]');
        if (searchInput) {
          searchInput.focus();
          searchInput.select();
        }
      }

      // Escape: Clear search/filters
      if (e.key === 'Escape') {
        const searchInput = document.getElementById('search');
        if (searchInput && document.activeElement === searchInput) {
          searchInput.value = '';
          searchInput.dispatchEvent(new Event('input', { bubbles: true }));
          searchInput.blur();
        }
      }

      // Ctrl/Cmd + Enter: Execute tool (on detail pages)
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        const executeBtn = document.querySelector('button[type="submit"]');
        if (executeBtn && !executeBtn.disabled) {
          executeBtn.click();
        }
      }
    };

    document.addEventListener('keydown', this.handleKeydown);
  },

  destroyed() {
    document.removeEventListener('keydown', this.handleKeydown);
  }
};

// =============================================================================
// OSINT Tool Favorites Hook (localStorage)
// =============================================================================

export const OsintFavorites = {
  mounted() {
    this.storageKey = 'osint_favorites';
    this.updateFavoriteButtons();
  },

  updated() {
    this.updateFavoriteButtons();
  },

  updateFavoriteButtons() {
    const favorites = this.loadFavorites();
    const buttons = this.el.querySelectorAll('[data-favorite-slug]');

    buttons.forEach((btn) => {
      const slug = btn.dataset.favoriteSlug;
      if (favorites.includes(slug)) {
        btn.classList.add('text-yellow-500');
        btn.title = 'Remove from favorites';
      } else {
        btn.classList.remove('text-yellow-500');
        btn.title = 'Add to favorites';
      }
    });

    this.el.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-favorite-slug]');
      if (!btn) return;

      const slug = btn.dataset.favoriteSlug;
      this.toggleFavorite(slug, btn);
    });
  },

  loadFavorites() {
    try {
      return JSON.parse(localStorage.getItem(this.storageKey) || '[]');
    } catch {
      return [];
    }
  },

  toggleFavorite(slug, btn) {
    const favorites = this.loadFavorites();
    const index = favorites.indexOf(slug);

    if (index === -1) {
      favorites.push(slug);
      btn.classList.add('text-yellow-500');
      btn.title = 'Remove from favorites';
    } else {
      favorites.splice(index, 1);
      btn.classList.remove('text-yellow-500');
      btn.title = 'Add to favorites';
    }

    localStorage.setItem(this.storageKey, JSON.stringify(favorites));
  }
};

// =============================================================================
// JSON Result Viewer Hook
// =============================================================================

export const JsonResultViewer = {
  mounted() {
    this.handleEvent('tool_result', ({ result }) => {
      this.renderResult(result);
    });
  },

  renderResult(result) {
    const container = this.el;
    try {
      const formatted = JSON.stringify(
        typeof result === 'string' ? JSON.parse(result) : result,
        null,
        2
      );
      container.textContent = formatted;
    } catch {
      container.textContent = String(result);
    }
  }
};
