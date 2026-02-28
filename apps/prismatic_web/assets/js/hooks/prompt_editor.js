/**
 * Monaco Editor Hook for Prompt IDE
 *
 * Integrates Monaco Editor (VS Code's editor) for advanced prompt editing.
 *
 * Features:
 * - Syntax highlighting for various languages
 * - Auto-completion and IntelliSense
 * - Multi-cursor editing
 * - Find/Replace with regex support
 * - Command palette (Cmd+K)
 * - Minimap and scrollbar
 *
 * Usage in LiveView:
 * ```heex
 * <div
 *   id="prompt-editor"
 *   phx-hook="PromptEditor"
 *   data-content={@content}
 *   data-theme={@theme}
 *   data-font-size={@font_size}
 * ></div>
 * ```
 */

export const PromptEditor = {
  mounted() {
    this.initializeMonaco();
  },

  updated() {
    // Update editor content if it changed from server
    if (this.editor && this.el.dataset.content !== this.editor.getValue()) {
      const position = this.editor.getPosition();
      this.editor.setValue(this.el.dataset.content);
      this.editor.setPosition(position); // Restore cursor position
    }

    // Update theme if changed
    if (this.editor && this.el.dataset.theme !== this.currentTheme) {
      this.updateTheme(this.el.dataset.theme);
    }

    // Update font size if changed
    if (this.editor && parseInt(this.el.dataset.fontSize) !== this.currentFontSize) {
      this.updateFontSize(parseInt(this.el.dataset.fontSize));
    }
  },

  destroyed() {
    if (this.editor) {
      this.editor.dispose();
    }
  },

  initializeMonaco() {
    // Load Monaco from CDN or local assets
    require.config({ paths: { vs: '/assets/monaco-editor/min/vs' } });

    require(['vs/editor/editor.main'], () => {
      this.editor = monaco.editor.create(this.el, {
        value: this.el.dataset.content || '',
        language: 'markdown', // Default language for prompts
        theme: this.el.dataset.theme || 'vs-dark',
        fontSize: parseInt(this.el.dataset.fontSize) || 14,
        minimap: { enabled: true },
        scrollBeyondLastLine: false,
        automaticLayout: true,
        wordWrap: 'on',
        lineNumbers: 'on',
        renderLineHighlight: 'all',
        scrollbar: {
          verticalScrollbarSize: 10,
          horizontalScrollbarSize: 10
        }
      });

      this.currentTheme = this.el.dataset.theme;
      this.currentFontSize = parseInt(this.el.dataset.fontSize);

      // Send content changes to LiveView
      this.editor.onDidChangeModelContent(() => {
        this.pushEvent('prompt_changed', { content: this.editor.getValue() });
      });

      // Custom keybindings
      this.setupKeybindings();
    });
  },

  setupKeybindings() {
    // Cmd+K / Ctrl+K - Command palette
    this.editor.addAction({
      id: 'open-command-palette',
      label: 'Open Command Palette',
      keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.KeyK],
      run: () => {
        this.pushEvent('command_palette_open', {});
      }
    });

    // Cmd+Enter / Ctrl+Enter - Execute prompt
    this.editor.addAction({
      id: 'execute-prompt',
      label: 'Execute Prompt',
      keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Enter],
      run: () => {
        this.pushEvent('execute_prompt', {});
      }
    });

    // Cmd+Shift+P / Ctrl+Shift+P - Analyze plan
    this.editor.addAction({
      id: 'analyze-plan',
      label: 'Analyze Plan',
      keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyMod.Shift | monaco.KeyCode.KeyP],
      run: () => {
        this.pushEvent('analyze_plan', {});
      }
    });
  },

  updateTheme(theme) {
    monaco.editor.setTheme(theme);
    this.currentTheme = theme;
  },

  updateFontSize(fontSize) {
    this.editor.updateOptions({ fontSize });
    this.currentFontSize = fontSize;
  }
};

/**
 * Events Auto-Scroll Hook
 *
 * Automatically scrolls the events stream to the bottom when new events arrive,
 * but respects manual user scrolling.
 */
export const EventsAutoScroll = {
  mounted() {
    this.isUserScrolling = false;
    this.scrollToBottom();

    // Detect manual scrolling
    this.el.addEventListener('scroll', () => {
      const { scrollTop, scrollHeight, clientHeight } = this.el;
      const isAtBottom = Math.abs(scrollHeight - clientHeight - scrollTop) < 10;

      if (!isAtBottom && !this.programmaticScroll) {
        this.isUserScrolling = true;
      } else if (isAtBottom) {
        this.isUserScrolling = false;
      }

      this.programmaticScroll = false;
    });
  },

  updated() {
    if (!this.isUserScrolling) {
      this.scrollToBottom();
    }
  },

  scrollToBottom() {
    this.programmaticScroll = true;
    this.el.scrollTop = this.el.scrollHeight;
  },

  handleEvent(event, payload) {
    if (event === 'toggle_auto_scroll') {
      this.isUserScrolling = !payload.enabled;
    }
  }
};

/**
 * Diff Viewer Hook
 *
 * Monaco Diff Editor integration for side-by-side code comparison.
 */
export const DiffViewer = {
  mounted() {
    this.initializeDiffEditor();
  },

  updated() {
    if (this.diffEditor) {
      this.updateDiffContent();
    }
  },

  destroyed() {
    if (this.diffEditor) {
      this.diffEditor.dispose();
    }
  },

  initializeDiffEditor() {
    require(['vs/editor/editor.main'], () => {
      const original = monaco.editor.createModel(
        this.el.dataset.before || '',
        this.el.dataset.language || 'plaintext'
      );

      const modified = monaco.editor.createModel(
        this.el.dataset.after || '',
        this.el.dataset.language || 'plaintext'
      );

      this.diffEditor = monaco.editor.createDiffEditor(this.el, {
        theme: 'vs-dark',
        automaticLayout: true,
        readOnly: true,
        renderSideBySide: true
      });

      this.diffEditor.setModel({
        original,
        modified
      });
    });
  },

  updateDiffContent() {
    const model = this.diffEditor.getModel();

    if (model) {
      model.original.setValue(this.el.dataset.before || '');
      model.modified.setValue(this.el.dataset.after || '');
    }
  }
};

/**
 * Chart Hook for Real-Time Metrics
 *
 * Chart.js integration for visualizing execution metrics.
 */
export const MetricsChart = {
  mounted() {
    this.initializeChart();
  },

  updated() {
    if (this.chart) {
      this.updateChart();
    }
  },

  destroyed() {
    if (this.chart) {
      this.chart.destroy();
    }
  },

  initializeChart() {
    const ctx = this.el.getContext('2d');
    const chartData = JSON.parse(this.el.dataset.chartData || '{}');

    this.chart = new Chart(ctx, {
      type: chartData.type || 'line',
      data: chartData.data || { labels: [], datasets: [] },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: {
          duration: 300
        },
        scales: {
          y: {
            beginAtZero: true
          }
        }
      }
    });
  },

  updateChart() {
    const chartData = JSON.parse(this.el.dataset.chartData || '{}');

    if (chartData.data) {
      this.chart.data = chartData.data;
      this.chart.update('none'); // Update without animation for real-time feel
    }
  }
};

export default {
  PromptEditor,
  EventsAutoScroll,
  DiffViewer,
  MetricsChart
};
