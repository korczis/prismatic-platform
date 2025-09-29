/**
 * IDE Workspace Hook
 *
 * Manages the main IDE workspace including:
 * - Global keyboard shortcuts
 * - Theme management
 * - Pane management
 * - Command palette
 */

interface WorkspaceHook {
  mounted(): void;
  destroyed(): void;
}

export const IdeWorkspace = {
  mounted(this: any): void {
    this.handleKeyboard();
    this.handleTheme();
    this.setupCommandPalette();
  },

  destroyed(this: any): void {
    // Cleanup event listeners
    document.removeEventListener('keydown', this.keydownHandler);
  },

  handleKeyboard(this: any): void {
    this.keydownHandler = (event: KeyboardEvent) => {
      const isMeta = event.metaKey || event.ctrlKey;

      // ⌘K - Command Palette
      if (isMeta && event.key === 'k') {
        event.preventDefault();
        this.pushEvent('command:palette', {});
        return;
      }

      // ⌘Y - Do it (run)
      if (isMeta && event.key === 'y') {
        event.preventDefault();
        this.pushEvent('do:run', {});
        return;
      }

      // / - Focus search
      if (event.key === '/' && !this.isInputFocused()) {
        event.preventDefault();
        const searchInput = document.querySelector(
          'input[placeholder*="Search"]'
        ) as HTMLInputElement;
        if (searchInput) {
          searchInput.focus();
        }
        return;
      }

      // Escape - Close modals
      if (event.key === 'Escape') {
        this.pushEvent('command:close', {});
        this.pushEvent('where_used:close', {});
        return;
      }
    };

    document.addEventListener('keydown', this.keydownHandler);
  },

  handleTheme(this: any): void {
    const theme = this.el.dataset.theme || 'dark';
    document.documentElement.classList.toggle('dark', theme === 'dark');
  },

  setupCommandPalette(this: any): void {
    // Command palette will be handled by separate hook
  },

  isInputFocused(this: any): boolean {
    const activeElement = document.activeElement;
    return (
      activeElement &&
      (activeElement.tagName === 'INPUT' ||
        activeElement.tagName === 'TEXTAREA' ||
        activeElement.hasAttribute('contenteditable'))
    );
  },
} as WorkspaceHook;
