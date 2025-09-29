/**
 * IDE Transcript Hook
 *
 * Manages transcript functionality:
 * - Real-time event streaming
 * - Auto-scroll behavior
 * - Event filtering and search
 * - Export functionality
 */

interface TranscriptHook {
  mounted(): void;
  destroyed(): void;
}

export const IdeTranscript = {
  mounted(this: any): void {
    this.setupAutoScroll();
    this.setupSearch();
    this.setupExport();
    this.observeNewEvents();
  },

  destroyed(this: any): void {
    if (this.observer) {
      this.observer.disconnect();
    }
    document.removeEventListener('keydown', this.keydownHandler);
  },

  setupAutoScroll(this: any): void {
    this.eventsContainer = this.el.querySelector('#transcript-events');
    this.autoScrollEnabled = true;

    if (!this.eventsContainer) return;

    // Scroll to bottom when new events arrive
    this.scrollToBottom = () => {
      if (this.autoScrollEnabled && this.eventsContainer) {
        this.eventsContainer.scrollTop = this.eventsContainer.scrollHeight;
      }
    };

    // Detect manual scrolling
    this.eventsContainer.addEventListener('scroll', () => {
      if (!this.eventsContainer) return;

      const { scrollTop, scrollHeight, clientHeight } = this.eventsContainer;
      const isAtBottom = scrollTop + clientHeight >= scrollHeight - 10; // 10px tolerance

      // Update auto-scroll state based on user scrolling
      if (!isAtBottom) {
        this.autoScrollEnabled = false;
      } else {
        this.autoScrollEnabled = true;
      }
    });
  },

  setupSearch(this: any): void {
    this.keydownHandler = (event: KeyboardEvent) => {
      // F key to focus search
      if (event.key === 'f' && !this.isInputFocused()) {
        event.preventDefault();
        const searchInput = this.el.querySelector(
          'input[placeholder*="Search"]'
        ) as HTMLInputElement;
        if (searchInput) {
          searchInput.focus();
          searchInput.select();
        }
      }
    };

    document.addEventListener('keydown', this.keydownHandler);
  },

  setupExport(this: any): void {
    // Export functionality is handled by LiveView events
    // This hook just manages the UI interactions
  },

  observeNewEvents(this: any): void {
    if (!this.eventsContainer) return;

    // Observe for new event items being added
    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.type === 'childList' && mutation.addedNodes.length > 0) {
          // New events added, scroll to bottom if auto-scroll is enabled
          setTimeout(() => this.scrollToBottom(), 50);
        }
      });
    });

    this.observer.observe(this.eventsContainer, {
      childList: true,
      subtree: true,
    });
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

  // Public method to force scroll to bottom
  forceScrollToBottom(this: any): void {
    if (this.eventsContainer) {
      this.eventsContainer.scrollTop = this.eventsContainer.scrollHeight;
      this.autoScrollEnabled = true;
    }
  },

  // Public method to handle new stream chunks
  handleStreamChunk(this: any, chunkData: any): void {
    // This would be called from LiveView when new stream chunks arrive
    if (this.autoScrollEnabled) {
      setTimeout(() => this.scrollToBottom(), 10);
    }
  },
} as TranscriptHook;
