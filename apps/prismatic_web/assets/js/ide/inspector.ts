/**
 * IDE Inspector Hook
 *
 * Manages inspector functionality:
 * - Prompt editor with syntax highlighting
 * - Memory timeline virtualization
 * - Relations mini-graph
 * - History diff viewer
 */

interface InspectorHook {
  mounted(): void;
  destroyed(): void;
}

export const IdeInspector = {
  mounted(this: any): void {
    this.setupPromptEditor();
    this.setupMemoryTimeline();
    this.setupRelationsGraph();
    this.setupKeyboardShortcuts();
  },

  destroyed(this: any): void {
    if (this.relationsGraph) {
      this.relationsGraph.destroy();
    }
    document.removeEventListener('keydown', this.keydownHandler);
  },

  setupPromptEditor(this: any): void {
    // Basic text editor setup
    // In a real implementation, you might use CodeMirror or Monaco Editor
    const promptTextareas = this.el.querySelectorAll('textarea[placeholder*="prompt"]');

    promptTextareas.forEach((textarea: HTMLTextAreaElement) => {
      // Auto-resize textarea
      textarea.addEventListener('input', () => {
        textarea.style.height = 'auto';
        textarea.style.height = textarea.scrollHeight + 'px';
      });

      // Handle tab indentation
      textarea.addEventListener('keydown', (event: KeyboardEvent) => {
        if (event.key === 'Tab') {
          event.preventDefault();
          const start = textarea.selectionStart;
          const end = textarea.selectionEnd;

          // Insert tab character
          textarea.value =
            textarea.value.substring(0, start) + '  ' + textarea.value.substring(end);

          // Move cursor
          textarea.selectionStart = textarea.selectionEnd = start + 2;
        }
      });
    });
  },

  setupMemoryTimeline(this: any): void {
    // Memory timeline with virtualization for performance
    const memoryContainer = this.el.querySelector('[data-memory-timeline]');
    if (!memoryContainer) return;

    // Implement virtual scrolling for large memory lists
    this.memoryVirtualizer = {
      itemHeight: 80, // Estimated height per memory item
      containerHeight: 300,
      visibleItems: 0,
      scrollTop: 0,

      update: () => {
        const startIndex = Math.floor(
          this.memoryVirtualizer.scrollTop / this.memoryVirtualizer.itemHeight
        );
        const endIndex = Math.min(
          startIndex +
            Math.ceil(this.memoryVirtualizer.containerHeight / this.memoryVirtualizer.itemHeight) +
            1,
          this.memoryVirtualizer.visibleItems
        );

        // Update visible memory items (would be integrated with LiveView)
        this.updateVisibleMemoryItems(startIndex, endIndex);
      },
    };

    memoryContainer.addEventListener('scroll', (event: Event) => {
      const target = event.target as HTMLElement;
      this.memoryVirtualizer.scrollTop = target.scrollTop;
      this.memoryVirtualizer.update();
    });
  },

  setupRelationsGraph(this: any): void {
    const graphContainer = this.el.querySelector('#relations-graph');
    if (!graphContainer) return;

    // Initialize mini Cytoscape graph for relations
    // In a real implementation, you would use Cytoscape.js
    this.relationsGraph = {
      container: graphContainer,

      init: () => {
        graphContainer.innerHTML = `
          <div class="flex items-center justify-center h-full text-sm text-gray-500">
            <div class="text-center">
              <div class="w-8 h-8 mx-auto mb-2 bg-gray-200 rounded-full flex items-center justify-center">
                <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M12.586 4.586a2 2 0 112.828 2.828l-3 3a2 2 0 01-2.828 0 1 1 0 00-1.414 1.414 4 4 0 005.656 0l3-3a4 4 0 00-5.656-5.656l-1.5 1.5a1 1 0 101.414 1.414l1.5-1.5zm-5 5a2 2 0 012.828 0 1 1 0 101.414-1.414 4 4 0 00-5.656 0l-3 3a4 4 0 105.656 5.656l1.5-1.5a1 1 0 10-1.414-1.414l-1.5 1.5a2 2 0 11-2.828-2.828l3-3z" clip-rule="evenodd" />
                </svg>
              </div>
              <p>Relations graph placeholder</p>
              <p class="text-xs text-gray-400">Click "Where used?" to see connections</p>
            </div>
          </div>
        `;
      },

      destroy: () => {
        // Cleanup graph instance
      },
    };

    this.relationsGraph.init();
  },

  setupKeyboardShortcuts(this: any): void {
    this.keydownHandler = (event: KeyboardEvent) => {
      const isMeta = event.metaKey || event.ctrlKey;
      const isShift = event.shiftKey;

      // ⌘⇧S - Save prompt version
      if (isMeta && isShift && event.key === 'S') {
        event.preventDefault();
        this.savePromptVersion();
        return;
      }

      // ⌘Y - Do it (run)
      if (isMeta && event.key === 'y') {
        event.preventDefault();
        this.pushEvent('do:run', {});
        return;
      }
    };

    document.addEventListener('keydown', this.keydownHandler);
  },

  savePromptVersion(this: any): void {
    const contentTextarea = this.el.querySelector(
      'textarea[placeholder*="prompt content"]'
    ) as HTMLTextAreaElement;
    const frontMatterTextarea = this.el.querySelector(
      'textarea[placeholder*="title:"]'
    ) as HTMLTextAreaElement;

    if (!contentTextarea) return;

    const content = contentTextarea.value;
    const frontMatter = frontMatterTextarea ? frontMatterTextarea.value : '{}';

    this.pushEvent('prompt:save', {
      content: content,
      front_matter: frontMatter,
    });
  },

  updateVisibleMemoryItems(this: any, startIndex: number, endIndex: number): void {
    // This would integrate with LiveView to update visible memory items
    // For now, it's a placeholder for the virtualization logic
  },

  // Public method to handle tab changes
  handleTabChange(this: any, tabName: string): void {
    switch (tabName) {
      case 'prompt':
        // Refresh prompt editor
        setTimeout(() => this.setupPromptEditor(), 100);
        break;
      case 'memory':
        // Refresh memory timeline
        setTimeout(() => this.setupMemoryTimeline(), 100);
        break;
      case 'relations':
        // Refresh relations graph
        setTimeout(() => this.setupRelationsGraph(), 100);
        break;
    }
  },
} as InspectorHook;
