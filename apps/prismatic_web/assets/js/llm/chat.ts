/**
 * Chat TypeScript hooks for LLM Hub
 * Handles real-time streaming, auto-scroll, copy-to-clipboard, and UX interactions
 */

interface ChatHook {
  mounted(): void;
  updated(): void;
  destroyed(): void;
}

interface MessageInputHook {
  mounted(): void;
  destroyed(): void;
}

interface CommandPaletteHook {
  mounted(): void;
  destroyed(): void;
}

interface PromptPickerHook {
  mounted(): void;
  destroyed(): void;
}

// Chat Hook - Manages chat messages and streaming
export const ChatHook: ChatHook = {
  mounted() {
    this.streamingContent = this.el.querySelector('#streaming-content');
    this.messagesContainer = this.el;

    // Handle streaming chunks
    this.handleEvent('chat:append', (data: { content: string; accumulated: string }) => {
      if (this.streamingContent) {
        this.streamingContent.textContent = data.accumulated;
        this.scrollToBottom();
      }
    });

    // Handle input clearing
    this.handleEvent('chat:clear_input', () => {
      const input = document.getElementById('message-input') as HTMLTextAreaElement;
      if (input) {
        input.value = '';
        input.focus();
      }
    });

    // Add copy buttons to code blocks
    this.addCopyButtons();

    // Auto-scroll to bottom
    this.scrollToBottom();
  },

  updated() {
    this.addCopyButtons();
    this.scrollToBottom();
  },

  destroyed() {
    // Cleanup if needed
  },

  addCopyButtons() {
    const codeBlocks = this.el.querySelectorAll('pre code');
    codeBlocks.forEach((block: Element) => {
      if (!block.parentElement || !block.parentElement.querySelector('.copy-button')) {
        const copyButton = document.createElement('button');
        copyButton.className =
          'copy-button absolute top-2 right-2 p-2 text-gray-400 hover:text-gray-600 bg-white rounded shadow';
        copyButton.innerHTML = `
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"></path>
          </svg>
        `;

        copyButton.addEventListener('click', () => {
          navigator.clipboard.writeText(block.textContent || '').then(() => {
            copyButton.innerHTML = `
              <svg class="w-4 h-4 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"></path>
              </svg>
            `;
            setTimeout(() => {
              copyButton.innerHTML = `
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"></path>
                </svg>
              `;
            }, 2000);
          });
        });

        block.parentElement!.style.position = 'relative';
        block.parentElement!.appendChild(copyButton);
      }
    });
  },

  scrollToBottom() {
    requestAnimationFrame(() => {
      this.messagesContainer.scrollTop = this.messagesContainer.scrollHeight;
    });
  },
};

// Message Input Hook - Enhanced textarea with keyboard shortcuts
export const MessageInputHook: MessageInputHook = {
  mounted() {
    this.textarea = this.el as HTMLTextAreaElement;

    // Auto-resize textarea
    this.textarea.addEventListener('input', () => {
      this.autoResize();
    });

    // Keyboard shortcuts
    this.textarea.addEventListener('keydown', (e: KeyboardEvent) => {
      // Submit on Ctrl+Enter or Cmd+Enter
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        e.preventDefault();
        const form = this.textarea.closest('form');
        if (form) {
          form.dispatchEvent(new Event('submit', { bubbles: true }));
        }
      }

      // Command palette on Cmd+K
      if ((e.ctrlKey || e.metaKey) && e.key === 'k') {
        e.preventDefault();
        this.pushEvent('command_palette:toggle', {});
      }
    });

    // Handle prompt insertion
    this.handleEvent('prompt:insert', (data: { content: string }) => {
      const cursorPos = this.textarea.selectionStart;
      const textBefore = this.textarea.value.substring(0, cursorPos);
      const textAfter = this.textarea.value.substring(this.textarea.selectionEnd);

      this.textarea.value = textBefore + data.content + textAfter;
      this.textarea.setSelectionRange(
        cursorPos + data.content.length,
        cursorPos + data.content.length
      );
      this.textarea.focus();
      this.autoResize();
    });

    this.autoResize();
  },

  destroyed() {
    // Cleanup if needed
  },

  autoResize() {
    this.textarea.style.height = 'auto';
    this.textarea.style.height = Math.min(this.textarea.scrollHeight, 200) + 'px';
  },
};

// Command Palette Hook - Fuzzy search and keyboard navigation
export const CommandPaletteHook: CommandPaletteHook = {
  mounted() {
    this.input = this.el as HTMLInputElement;
    this.commandList = this.el.parentElement && this.el.parentElement.querySelector('.command-list');
    this.selectedIndex = 0;

    // Focus the input
    this.input.focus();

    // Keyboard navigation
    this.input.addEventListener('keydown', (e: KeyboardEvent) => {
      switch (e.key) {
        case 'ArrowDown':
          e.preventDefault();
          this.navigateDown();
          break;
        case 'ArrowUp':
          e.preventDefault();
          this.navigateUp();
          break;
        case 'Enter':
          e.preventDefault();
          this.executeSelected();
          break;
        case 'Escape':
          e.preventDefault();
          this.pushEvent('command_palette:close', {});
          break;
      }
    });

    // Search filtering
    this.input.addEventListener('input', () => {
      this.filterCommands();
    });
  },

  destroyed() {
    // Cleanup if needed
  },

  navigateDown() {
    const commands = this.getVisibleCommands();
    this.selectedIndex = Math.min(this.selectedIndex + 1, commands.length - 1);
    this.updateSelection();
  },

  navigateUp() {
    this.selectedIndex = Math.max(this.selectedIndex - 1, 0);
    this.updateSelection();
  },

  executeSelected() {
    const commands = this.getVisibleCommands();
    const selectedCommand = commands[this.selectedIndex];
    if (selectedCommand) {
      selectedCommand.click();
    }
  },

  filterCommands() {
    const query = this.input.value.toLowerCase();
    const commands = (this.el.parentElement && this.el.parentElement.querySelectorAll('button')) || [];

    commands.forEach((command: Element) => {
      const text = (command.textContent && command.textContent.toLowerCase()) || '';
      const isVisible = text.includes(query);
      (command as HTMLElement).style.display = isVisible ? 'block' : 'none';
    });

    this.selectedIndex = 0;
    this.updateSelection();
  },

  getVisibleCommands(): HTMLElement[] {
    const commands = (this.el.parentElement && this.el.parentElement.querySelectorAll('button')) || [];
    return Array.from(commands).filter(
      (cmd: Element) => (cmd as HTMLElement).style.display !== 'none'
    ) as HTMLElement[];
  },

  updateSelection() {
    const commands = this.getVisibleCommands();
    commands.forEach((cmd: HTMLElement, index: number) => {
      if (index === this.selectedIndex) {
        cmd.classList.add('bg-blue-50', 'dark:bg-blue-900');
      } else {
        cmd.classList.remove('bg-blue-50', 'dark:bg-blue-900');
      }
    });
  },
};

// Prompt Picker Hook - Search and preview prompts
export const PromptPickerHook: PromptPickerHook = {
  mounted() {
    this.input = this.el as HTMLInputElement;
    this.input.focus();

    // Search filtering
    this.input.addEventListener('input', () => {
      this.filterPrompts();
    });

    // Keyboard shortcuts
    this.input.addEventListener('keydown', (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        this.pushEvent('prompt_picker:toggle', {});
      }
    });
  },

  destroyed() {
    // Cleanup if needed
  },

  filterPrompts() {
    const query = this.input.value.toLowerCase();
    const promptGrid = this.el.parentElement && this.el.parentElement.querySelector('.grid');
    const prompts = (promptGrid && promptGrid.querySelectorAll('button')) || [];

    prompts.forEach((prompt: Element) => {
      const text = (prompt.textContent && prompt.textContent.toLowerCase()) || '';
      const isVisible = text.includes(query);
      (prompt as HTMLElement).style.display = isVisible ? 'block' : 'none';
    });
  },
};

// Download trigger hook
export const DownloadHook = {
  mounted() {
    this.handleEvent('download:trigger', (data: { content: string; filename: string }) => {
      const blob = new Blob([data.content], { type: 'text/plain' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = data.filename;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    });
  },
};

// Export all hooks for use in main hooks file
export { ChatHook, MessageInputHook, CommandPaletteHook, PromptPickerHook, DownloadHook };
