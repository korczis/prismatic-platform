/**
 * Global Command Palette Hook
 *
 * Provides Cmd+K / Ctrl+K navigation across the entire platform.
 * Works with Alpine.js for client-side search and keyboard navigation.
 */
export const GlobalCommandPalette = {
  mounted() {
    // Focus search input when palette opens
    this.el.addEventListener('palette:opened', () => {
      const input = this.el.querySelector('input[x-ref="searchInput"]');
      if (input) {
        requestAnimationFrame(() => input.focus());
      }
    });
  },

  destroyed() {
    // Cleanup handled by Alpine.js
  }
};

/**
 * Alpine.js command palette component.
 *
 * Usage: x-data="commandPalette(items)"
 * where items is a JSON array of {label, path, section, icon} objects.
 */
window.commandPalette = function(items) {
  return {
    open: false,
    query: '',
    results: items,
    allItems: items,
    selectedIndex: 0,

    toggle() {
      this.open = !this.open;
      if (this.open) {
        this.query = '';
        this.results = this.allItems;
        this.selectedIndex = 0;
        this.$nextTick(() => {
          const input = this.$refs.searchInput;
          if (input) input.focus();
        });
      }
    },

    close() {
      this.open = false;
      this.query = '';
    },

    search() {
      const q = this.query.toLowerCase().trim();
      if (q === '') {
        this.results = this.allItems;
      } else {
        this.results = this.allItems.filter(item =>
          item.label.toLowerCase().includes(q) ||
          item.section.toLowerCase().includes(q) ||
          item.path.toLowerCase().includes(q)
        );
      }
      this.selectedIndex = 0;
    },

    selectNext() {
      if (this.results.length > 0) {
        this.selectedIndex = (this.selectedIndex + 1) % this.results.length;
      }
    },

    selectPrev() {
      if (this.results.length > 0) {
        this.selectedIndex = (this.selectedIndex - 1 + this.results.length) % this.results.length;
      }
    },

    executeSelected() {
      const selected = this.results[this.selectedIndex];
      if (selected) {
        this.close();
        window.location.href = selected.path;
      }
    }
  };
};
