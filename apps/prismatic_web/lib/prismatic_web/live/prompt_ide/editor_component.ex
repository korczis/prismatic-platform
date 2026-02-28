defmodule PrismaticWeb.PromptIde.EditorComponent do
  @moduledoc """
  Live Component for the Monaco-based prompt editor.

  Provides:
  - Syntax highlighting for prompt templates
  - Auto-completion for variables and functions
  - Real-time validation
  - Undo/redo support
  - Multi-cursor editing
  - Minimap and scrollbar customization

  ## JavaScript Hook Integration

  Requires the `PromptEditor` hook in `assets/js/hooks/prompt_editor.js`:

  ```javascript
  export const PromptEditor = {
    mounted() {
      require.config({ paths: { vs: '/assets/monaco-editor/min/vs' } });
      require(['vs/editor/editor.main'], () => {
        this.editor = monaco.editor.create(this.el, {
          value: this.el.dataset.content,
          language: 'markdown',
          theme: this.el.dataset.theme,
          fontSize: parseInt(this.el.dataset.fontSize),
          minimap: { enabled: true },
          scrollBeyondLastLine: false,
          automaticLayout: true
        });

        this.editor.onDidChangeModelContent(() => {
          this.pushEvent('prompt_changed', { content: this.editor.getValue() });
        });
      });
    },
    updated() {
      if (this.editor && this.el.dataset.content !== this.editor.getValue()) {
        this.editor.setValue(this.el.dataset.content);
      }
    },
    destroyed() {
      if (this.editor) {
        this.editor.dispose();
      }
    }
  };
  ```
  """

  use PrismaticWeb, :live_component

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:content, fn -> "" end)
     |> assign_new(:theme, fn -> "vs-dark" end)
     |> assign_new(:font_size, fn -> 14 end)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="editor-container h-full">
      <div
        id={"#{@id}-monaco"}
        phx-hook="PromptEditor"
        phx-update="ignore"
        data-content={@content}
        data-theme={@theme}
        data-font-size={@font_size}
        class="h-full"
      >
      </div>
    </div>
    """
  end
end
