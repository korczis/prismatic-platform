defmodule PrismaticWeb.PromptEditorLive.Components.PromptPreviewComponent do
  @moduledoc """
  Component for live prompt preview with EEx rendering in the Prompt Hub editor.

  This component provides real-time preview of prompt templates with variable substitution,
  syntax highlighting, and comprehensive statistics. It supports multiple output formats
  and handles rendering errors gracefully.

  ## Features

  - **Live EEx rendering**: Show rendered prompt with current variable values
  - **Syntax highlighting**: Highlight variable injections in rendered output
  - **Word/character/token estimates**: Display prompt statistics
  - **Error handling**: Show rendering errors with helpful messages
  - **Multiple output formats**: Text, HTML, raw modes
  - **Performance metrics**: Show rendering time and token estimates
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders the prompt preview component.

  ## Assigns

  - `content` - The rendered content to display
  - `mode` - Preview mode (:rendered, :raw, :html)
  - `variables` - Variable specifications
  - `variable_values` - Current variable values
  - `body` - Original prompt body (optional)
  - `errors` - Rendering errors (optional)
  """
  attr :content, :string, default: "", doc: "Rendered content to display"
  attr :mode, :string, default: "rendered", doc: "Preview mode (rendered, raw, html)"
  attr :variables, :map, default: %{}, doc: "Variable specifications"
  attr :variable_values, :map, default: %{}, doc: "Current variable values"
  attr :body, :string, default: "", doc: "Original prompt body"
  attr :errors, :list, default: [], doc: "Rendering errors"

  @spec prompt_preview_component(term()) :: term()
  def prompt_preview_component(assigns) do
    stats = calculate_content_stats(assigns.content)
    assigns = assign(assigns, :stats, stats)

    ~H"""
    <div class="space-y-4">
      <!-- Preview content -->
      <div class="bg-gray-50 dark:bg-gray-900 rounded-lg border border-gray-200 dark:border-gray-700 min-h-[300px]">
        <div
          :if={@content == "" and @errors == []}
          class="flex items-center justify-center h-64 text-gray-500 dark:text-gray-400"
        >
          <div class="text-center">
            <.icon name="hero-eye" class="mx-auto h-12 w-12 mb-3 text-gray-300 dark:text-gray-600" />
            <h3 class="text-sm font-medium mb-1">Preview will appear here</h3>
            <p class="text-xs">Start typing your prompt to see the live preview</p>
          </div>
        </div>
        
    <!-- Error display -->
        <div :if={@errors != []} class="p-4">
          <div class="bg-red-50 border border-red-200 rounded-md p-3 dark:bg-red-900/20 dark:border-red-800">
            <div class="flex">
              <div class="flex-shrink-0">
                <.icon name="hero-exclamation-triangle" class="h-4 w-4 text-red-400" />
              </div>
              <div class="ml-2">
                <h4 class="text-xs font-medium text-red-800 dark:text-red-200">
                  Rendering Errors
                </h4>
                <div class="mt-1 text-xs text-red-700 dark:text-red-300">
                  <ul class="list-disc pl-4 space-y-1">
                    <li :for={error <- @errors}>{error}</li>
                  </ul>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Content display -->
        <div :if={@content != "" and @errors == []} class="p-4">
          <%= case @mode do %>
            <% "raw" -> %>
              <.raw_preview content={@content} />
            <% "html" -> %>
              <.html_preview content={@content} />
            <% _ -> %>
              <.rendered_preview
                content={@content}
                variables={@variables}
                variable_values={@variable_values}
              />
          <% end %>
        </div>
      </div>
      
    <!-- Statistics and metadata -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-xs">
        <div class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-3">
          <div class="text-gray-500 dark:text-gray-400 mb-1">Variables</div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            {map_size(@variables)}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-3">
          <div class="text-gray-500 dark:text-gray-400 mb-1">Characters</div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            {@stats.characters}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-3">
          <div class="text-gray-500 dark:text-gray-400 mb-1">Words</div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            {@stats.words}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-3">
          <div class="text-gray-500 dark:text-gray-400 mb-1">Est. Tokens</div>
          <div class="text-lg font-semibold text-gray-900 dark:text-white">
            {@stats.estimated_tokens}
          </div>
        </div>
      </div>
      
    <!-- Variable status indicators -->
      <div
        :if={map_size(@variables) > 0}
        class="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-3"
      >
        <h4 class="text-xs font-medium text-gray-700 dark:text-gray-300 mb-2">Variable Status</h4>
        <div class="flex flex-wrap gap-2">
          <div
            :for={{var_name, var_spec} <- @variables}
            class={[
              "inline-flex items-center px-2 py-1 rounded-full text-xs",
              get_variable_status_class(var_name, var_spec, @variable_values)
            ]}
          >
            <span
              class="w-1.5 h-1.5 rounded-full mr-1.5"
              class={get_variable_dot_class(var_name, var_spec, @variable_values)}
            >
            </span>
            {var_name}
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Preview mode components

  attr :content, :string, required: true

  @spec raw_preview(term()) :: term()
  def raw_preview(assigns) do
    ~H"""
    <div class="space-y-2">
      <h4 class="text-xs font-medium text-gray-700 dark:text-gray-300">Raw Output</h4>
      <pre class="whitespace-pre-wrap font-mono text-xs bg-gray-100 dark:bg-gray-800 p-3 rounded border overflow-auto max-h-96">{@content}</pre>
    </div>
    """
  end

  attr :content, :string, required: true

  @spec html_preview(term()) :: term()
  def html_preview(assigns) do
    ~H"""
    <div class="space-y-2">
      <h4 class="text-xs font-medium text-gray-700 dark:text-gray-300">HTML Output</h4>
      <div class="bg-white dark:bg-gray-800 border rounded p-3 max-h-96 overflow-auto">
        <div class="prose prose-sm max-w-none dark:prose-invert">
          {Phoenix.HTML.raw(@content)}
        </div>
      </div>
    </div>
    """
  end

  attr :content, :string, required: true
  attr :variables, :map, default: %{}
  attr :variable_values, :map, default: %{}

  @spec rendered_preview(term()) :: term()
  def rendered_preview(assigns) do
    highlighted_content = highlight_variables(assigns.content, assigns.variables)
    assigns = assign(assigns, :highlighted_content, highlighted_content)

    ~H"""
    <div class="space-y-2">
      <h4 class="text-xs font-medium text-gray-700 dark:text-gray-300">Rendered Output</h4>
      <div class="bg-white dark:bg-gray-800 border rounded p-3 max-h-96 overflow-auto">
        <div class="prose prose-sm max-w-none dark:prose-invert">
          <div class="whitespace-pre-wrap text-sm leading-relaxed">
            {Phoenix.HTML.raw(@highlighted_content)}
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp calculate_content_stats(content) when is_binary(content) do
    characters = String.length(content)
    words = content |> String.split(~r/\s+/, trim: true) |> length()
    # Rough token estimation: ~4 characters per token for English text
    estimated_tokens = max(1, div(characters, 4))

    %{
      characters: characters,
      words: words,
      estimated_tokens: estimated_tokens
    }
  end

  defp calculate_content_stats(_), do: %{characters: 0, words: 0, estimated_tokens: 0}

  defp highlight_variables(content, variables) when is_binary(content) and is_map(variables) do
    # Highlight variable substitutions in the rendered content
    # This is a simple implementation - could be enhanced with more sophisticated highlighting
    Enum.reduce(variables, content, fn {variable_name, _spec}, acc ->
      # Look for the variable name in the content and wrap it with highlighting
      String.replace(
        acc,
        variable_name,
        "<mark class=\"bg-blue-100 dark:bg-blue-900 px-1 rounded\">#{variable_name}</mark>"
      )
    end)
  end

  defp highlight_variables(content, _), do: content || ""

  defp get_variable_status_class(var_name, var_spec, variable_values) do
    has_value = Map.has_key?(variable_values, var_name) and variable_values[var_name] != ""
    is_required = Map.get(var_spec, "required", false)
    has_default = Map.has_key?(var_spec, "default")

    cond do
      has_value -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
      is_required -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
      has_default -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
      true -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp get_variable_dot_class(var_name, var_spec, variable_values) do
    has_value = Map.has_key?(variable_values, var_name) and variable_values[var_name] != ""
    is_required = Map.get(var_spec, "required", false)
    has_default = Map.has_key?(var_spec, "default")

    cond do
      has_value -> "bg-green-500"
      is_required -> "bg-red-500"
      has_default -> "bg-blue-500"
      true -> "bg-gray-400"
    end
  end
end
