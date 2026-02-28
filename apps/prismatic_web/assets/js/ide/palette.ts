/**
 * IDE Command Palette Hook
 *
 * Manages command palette functionality:
 * - Fuzzy search for commands
 * - Keyboard navigation
 * - Command execution
 */

interface PaletteHook {
  mounted(): void;
  destroyed(): void;
}

interface Command {
  id: string;
  name: string;
  description: string;
  category: string;
  keywords: string[];
  action: string;
}

export const IdePalette = {
  mounted(this: any): void {
    this.setupCommands();
    this.setupSearch();
    this.setupKeyboardNavigation();
    this.focusInput();
  },

  destroyed(this: any): void {
    // Cleanup is handled by component unmount
  },

  setupCommands(this: any): void {
    this.commands = [
      {
        id: 'open_browser',
        name: 'Open Browser',
        description: 'Open new browser pane',
        category: 'Navigation',
        keywords: ['browser', 'pane', 'open', 'new'],
        action: 'open_browser',
      },
      {
        id: 'search_prompt',
        name: 'Search Prompts',
        description: 'Find prompts by name or content',
        category: 'Search',
        keywords: ['prompt', 'search', 'find'],
        action: 'search_prompt',
      },
      {
        id: 'create_agent',
        name: 'Create Agent',
        description: 'Create new LLM agent',
        category: 'Create',
        keywords: ['agent', 'create', 'new', 'llm'],
        action: 'create_agent',
      },
      {
        id: 'create_conversation',
        name: 'Create Conversation',
        description: 'Start new conversation',
        category: 'Create',
        keywords: ['conversation', 'chat', 'create', 'new'],
        action: 'create_conversation',
      },
      {
        id: 'replay_turn',
        name: 'Replay Turn',
        description: 'Replay selected turn',
        category: 'Debug',
        keywords: ['replay', 'turn', 'debug', 'repeat'],
        action: 'replay_turn',
      },
      {
        id: 'toggle_theme',
        name: 'Toggle Theme',
        description: 'Switch between light and dark theme',
        category: 'Settings',
        keywords: ['theme', 'dark', 'light', 'toggle'],
        action: 'toggle_theme',
      },
      {
        id: 'export_transcript',
        name: 'Export Transcript',
        description: 'Export transcript to file',
        category: 'Export',
        keywords: ['export', 'transcript', 'save', 'download'],
        action: 'export_transcript',
      },
    ] as Command[];

    this.filteredCommands = [...this.commands];
    this.selectedIndex = 0;
  },

  setupSearch(this: any): void {
    const searchInput = this.el.querySelector('#command-input') as HTMLInputElement;
    if (!searchInput) return;

    searchInput.addEventListener('input', (event: Event) => {
      const target = event.target as HTMLInputElement;
      const query = target.value.toLowerCase().trim();

      if (!query) {
        this.filteredCommands = [...this.commands];
      } else {
        this.filteredCommands = this.commands.filter((command: Command) => {
          const searchText = [
            command.name,
            command.description,
            command.category,
            ...command.keywords,
          ]
            .join(' ')
            .toLowerCase();

          return this.fuzzyMatch(searchText, query);
        });
      }

      this.selectedIndex = 0;
      this.updateCommandList();
    });
  },

  setupKeyboardNavigation(this: any): void {
    this.el.addEventListener('keydown', (event: KeyboardEvent) => {
      switch (event.key) {
        case 'ArrowDown':
          event.preventDefault();
          this.selectedIndex = Math.min(this.selectedIndex + 1, this.filteredCommands.length - 1);
          this.updateSelection();
          break;

        case 'ArrowUp':
          event.preventDefault();
          this.selectedIndex = Math.max(this.selectedIndex - 1, 0);
          this.updateSelection();
          break;

        case 'Enter':
          event.preventDefault();
          this.executeSelectedCommand();
          break;

        case 'Escape':
          event.preventDefault();
          this.pushEvent('command:close', {});
          break;
      }
    });
  },

  focusInput(this: any): void {
    const searchInput = this.el.querySelector('#command-input') as HTMLInputElement;
    if (searchInput) {
      // Focus with slight delay to ensure modal is fully rendered
      setTimeout(() => {
        searchInput.focus();
      }, 100);
    }
  },

  fuzzyMatch(this: any, text: string, query: string): boolean {
    // Simple fuzzy matching algorithm
    const textChars = text.toLowerCase().split('');
    const queryChars = query.toLowerCase().split('');

    let textIndex = 0;
    let queryIndex = 0;

    while (textIndex < textChars.length && queryIndex < queryChars.length) {
      if (textChars[textIndex] === queryChars[queryIndex]) {
        queryIndex++;
      }
      textIndex++;
    }

    return queryIndex === queryChars.length;
  },

  updateCommandList(this: any): void {
    // In a real implementation, this would update the DOM
    // For LiveView, we might push the filtered results to the server
    // For now, we'll use the existing static list and rely on CSS for filtering
  },

  updateSelection(this: any): void {
    const commandButtons = this.el.querySelectorAll('[phx-click="command:execute"]');

    commandButtons.forEach((button: HTMLElement, index: number) => {
      if (index === this.selectedIndex) {
        button.classList.add('bg-blue-50', 'dark:bg-blue-900');
        button.scrollIntoView({ block: 'nearest' });
      } else {
        button.classList.remove('bg-blue-50', 'dark:bg-blue-900');
      }
    });
  },

  executeSelectedCommand(this: any): void {
    if (this.selectedIndex >= 0 && this.selectedIndex < this.filteredCommands.length) {
      const selectedCommand = this.filteredCommands[this.selectedIndex];

      this.pushEvent('command:execute', {
        action: selectedCommand.action,
        command_id: selectedCommand.id,
      });
    }
  },

  // Public method to handle command suggestions from server
  updateCommands(this: any, commands: Command[]): void {
    this.commands = commands;
    this.filteredCommands = [...commands];
    this.selectedIndex = 0;
    this.updateCommandList();
  },
} as PaletteHook;
