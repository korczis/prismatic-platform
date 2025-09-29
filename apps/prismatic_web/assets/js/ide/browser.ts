/**
 * IDE Browser Hook
 *
 * Manages browser pane functionality:
 * - Tree navigation with keyboard
 * - Alt+Click for new panes
 * - Node expansion/collapse
 * - Selection handling
 */

interface BrowserHook {
  mounted(): void;
  destroyed(): void;
}

export const IdeBrowser = {
  mounted(this: any): void {
    this.setupTreeNavigation();
    this.setupNodeInteraction();
    this.setupKeyboardNavigation();
  },

  destroyed(this: any): void {
    // Cleanup event listeners
    this.el.removeEventListener('click', this.clickHandler);
    this.el.removeEventListener('keydown', this.keydownHandler);
  },

  setupTreeNavigation(this: any): void {
    this.selectedNode = null;
    this.paneId = this.el.dataset.paneId;
  },

  setupNodeInteraction(this: any): void {
    this.clickHandler = (event: MouseEvent) => {
      const target = event.target as HTMLElement;
      const nodeElement = target.closest('[phx-value-node_id]') as HTMLElement;

      if (!nodeElement) return;

      const nodeId = nodeElement.getAttribute('phx-value-node_id');
      const nodeType = nodeElement.getAttribute('phx-value-node_type');

      if (!nodeId || !nodeType) return;

      // Check for Alt+Click (new pane)
      if (event.altKey) {
        event.preventDefault();
        this.pushEvent('node:select', {
          node_id: nodeId,
          node_type: nodeType,
          alt_key: 'true',
        });
        return;
      }

      // Regular selection
      this.selectNode(nodeElement, nodeId, nodeType);
    };

    this.el.addEventListener('click', this.clickHandler);
  },

  setupKeyboardNavigation(this: any): void {
    this.keydownHandler = (event: KeyboardEvent) => {
      if (!this.el.contains(document.activeElement)) return;

      const nodes = Array.from(this.el.querySelectorAll('[phx-value-node_id]')) as HTMLElement[];
      const currentIndex = this.selectedNode ? nodes.indexOf(this.selectedNode) : -1;

      switch (event.key) {
        case 'ArrowDown':
          event.preventDefault();
          this.navigateToNode(nodes, currentIndex + 1);
          break;

        case 'ArrowUp':
          event.preventDefault();
          this.navigateToNode(nodes, currentIndex - 1);
          break;

        case 'Enter':
          if (this.selectedNode) {
            event.preventDefault();
            this.selectedNode.click();
          }
          break;

        case 'ArrowRight':
          if (this.selectedNode && this.isExpandable(this.selectedNode)) {
            event.preventDefault();
            this.expandNode(this.selectedNode);
          }
          break;

        case 'ArrowLeft':
          if (this.selectedNode && this.isExpanded(this.selectedNode)) {
            event.preventDefault();
            this.collapseNode(this.selectedNode);
          }
          break;
      }
    };

    this.el.addEventListener('keydown', this.keydownHandler);

    // Make browser focusable
    if (!this.el.hasAttribute('tabindex')) {
      this.el.setAttribute('tabindex', '0');
    }
  },

  selectNode(this: any, nodeElement: HTMLElement, nodeId: string, nodeType: string): void {
    // Remove previous selection
    if (this.selectedNode) {
      this.selectedNode.classList.remove('selected');
    }

    // Add new selection
    nodeElement.classList.add('selected');
    this.selectedNode = nodeElement;

    // Focus for keyboard navigation
    this.el.focus();

    // Notify parent component
    this.pushEvent('node:select', {
      node_id: nodeId,
      node_type: nodeType,
      alt_key: 'false',
    });
  },

  navigateToNode(this: any, nodes: HTMLElement[], index: number): void {
    if (index < 0 || index >= nodes.length) return;

    const nodeElement = nodes[index];
    const nodeId = nodeElement.getAttribute('phx-value-node_id');
    const nodeType = nodeElement.getAttribute('phx-value-node_type');

    if (nodeId && nodeType) {
      this.selectNode(nodeElement, nodeId, nodeType);

      // Scroll into view
      nodeElement.scrollIntoView({
        behavior: 'smooth',
        block: 'nearest',
      });
    }
  },

  isExpandable(this: any, nodeElement: HTMLElement): boolean {
    return nodeElement.querySelector('[phx-click="node:expand"]') !== null;
  },

  isExpanded(this: any, nodeElement: HTMLElement): boolean {
    const expandButton = nodeElement.querySelector('[phx-click="node:collapse"]');
    return expandButton !== null;
  },

  expandNode(this: any, nodeElement: HTMLElement): void {
    const expandButton = nodeElement.querySelector('[phx-click="node:expand"]') as HTMLElement;
    if (expandButton) {
      expandButton.click();
    }
  },

  collapseNode(this: any, nodeElement: HTMLElement): void {
    const collapseButton = nodeElement.querySelector('[phx-click="node:collapse"]') as HTMLElement;
    if (collapseButton) {
      collapseButton.click();
    }
  },
} as BrowserHook;
