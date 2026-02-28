defmodule PrismaticCodeComponents.CodeBlock do
  @moduledoc """
  Prismatic Code Block Component - Universal Syntax Highlighting

  A Phoenix LiveView component that provides rich syntax highlighting with
  copy-to-clipboard, line numbers, themes, and mobile-optimized interactions.

  This component works seamlessly across both static sites (via JavaScript bridge)
  and dynamic Phoenix LiveView applications.

  ## Usage

  ```elixir
  <.prismatic_code_block
    language="elixir"
    code={@generated_code}
    theme="github-dark"
    features={[:copy, :line_numbers, :badge]}
    highlight_lines={[5, 8, 12]}
  />
  ```

  ## Performance Features

  - Progressive enhancement (works without JavaScript)
  - Lazy loading of language definitions
  - Optimized bundle sizes
  - Server-side rendering support
  - Minimal DOM footprint
  """

  use Phoenix.Component

  @doc """
  Renders a syntax-highlighted code block with advanced features.

  ## Attributes

    * `language` (required) - Programming language for syntax highlighting
    * `code` (required) - Source code content to display
    * `theme` - Theme name (default: "github-dark")
    * `features` - List of features to enable (default: [:copy, :line_numbers, :badge])
    * `highlight_lines` - List of line numbers to highlight (default: [])
    * `id` - Unique identifier for the code block
    * `class` - Additional CSS classes to apply
    * `title` - Optional title displayed above the code block
    * `filename` - Optional filename to display in header
    * `max_height` - Maximum height in CSS units (default: none)
    * `show_language` - Whether to show language badge (default: true)

  ## Features

    * `:copy` - Copy-to-clipboard button with visual feedback
    * `:line_numbers` - Display line numbers
    * `:badge` - Show language badge
    * `:highlight_lines` - Support for highlighting specific lines
    * `:theme_selector` - Allow theme switching (experimental)

  ## Examples

      <.prismatic_code_block
        language="elixir"
        code="defmodule Example do\n  def hello, do: :world\nend"
      />

      <.prismatic_code_block
        language="typescript"
        code={@api_example}
        features={[:copy, :line_numbers, :badge]}
        highlight_lines={[3, 7]}
        title="API Client Example"
        filename="client.ts"
      />
  """
  attr :language, :string, required: true, doc: "Programming language for syntax highlighting"
  attr :code, :string, required: true, doc: "Source code content to display"
  attr :theme, :string, default: "github-dark", doc: "Theme name for syntax highlighting"
  attr :features, :list, default: [:copy, :line_numbers, :badge], doc: "List of features to enable"
  attr :highlight_lines, :list, default: [], doc: "List of line numbers to highlight"
  attr :id, :string, default: nil, doc: "Unique identifier for the code block"
  attr :class, :string, default: "", doc: "Additional CSS classes"
  attr :title, :string, default: nil, doc: "Optional title displayed above code block"
  attr :filename, :string, default: nil, doc: "Optional filename displayed in header"
  attr :max_height, :string, default: nil, doc: "Maximum height in CSS units"
  attr :show_language, :boolean, default: true, doc: "Whether to show language badge"

  def prismatic_code_block(assigns) do
    # Validate inputs and set defaults
    assigns = assign_validated_attributes(assigns)

    ~H"""
    <div
      id={@id}
      class={[
        "prismatic-code-block",
        "relative",
        "group",
        "rounded-lg",
        "border",
        "border-gray-700",
        "bg-gray-900",
        "overflow-hidden",
        @class
      ]}
      data-language={@language}
      data-theme={@theme}
      data-features={Jason.encode!(@features)}
      data-highlight-lines={Jason.encode!(@highlight_lines)}
    >
      <%= if @title || @filename || @show_language do %>
        <div class="flex items-center justify-between px-4 py-2 bg-gray-800 border-b border-gray-700">
          <div class="flex items-center space-x-3">
            <%= if @title do %>
              <span class="text-sm font-medium text-gray-200"><%= @title %></span>
            <% end %>
            <%= if @filename do %>
              <span class="text-sm text-gray-400 font-mono"><%= @filename %></span>
            <% end %>
          </div>

          <div class="flex items-center space-x-2">
            <%= if @show_language && :badge in @features do %>
              <span class="inline-flex items-center px-2 py-1 text-xs font-medium rounded-full bg-gray-700 text-gray-300">
                <%= display_language(@language) %>
              </span>
            <% end %>

            <%= if :copy in @features do %>
              <button
                type="button"
                class="prismatic-copy-button inline-flex items-center px-2 py-1 text-xs rounded hover:bg-gray-700 transition-colors"
                data-copy-target={"##{@id} code"}
                title="Copy code"
              >
                <svg
                  class="prismatic-copy-icon w-4 h-4 text-gray-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M8 16H6a2 2 0 01-2-2V6a2 2 0 012-2h8a2 2 0 012 2v2m-6 12h8a2 2 0 002-2v-8a2 2 0 00-2-2h-8a2 2 0 00-2 2v8a2 2 0 002 2z"
                  />
                </svg>
                <svg
                  class="prismatic-check-icon w-4 h-4 text-green-400 hidden"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M5 13l4 4L19 7"
                  />
                </svg>
              </button>
            <% end %>
          </div>
        </div>
      <% end %>

      <div
        class="relative overflow-x-auto"
        style={if @max_height, do: "max-height: #{@max_height}; overflow-y: auto;", else: ""}
      >
        <pre class={[
          "prismatic-pre",
          line_numbers_class(@features),
          "p-4",
          "text-sm",
          "leading-relaxed",
          "font-mono",
          "text-gray-100",
          "whitespace-pre",
          "overflow-x-auto"
        ]}><code
          class={["language-#{@language}", "prismatic-code"]}
          data-lang={@language}
        ><%= @code %></code></pre>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp assign_validated_attributes(assigns) do
    # Validate language
    language = case PrismaticCodeComponents.validate_language(assigns.language) do
      {:ok, validated} -> validated
      {:error, _} -> "plaintext"
    end

    # Validate theme
    theme = case PrismaticCodeComponents.validate_theme(assigns.theme) do
      {:ok, validated} -> validated
      {:error, _} -> "github-dark"
    end

    # Validate features
    features = case PrismaticCodeComponents.validate_features(assigns.features) do
      {:ok, validated} -> validated
      {:error, _} -> [:copy, :line_numbers, :badge]
    end

    # Generate unique ID if not provided
    id = assigns.id || "prismatic-code-#{:erlang.unique_integer([:positive])}"

    # Validate highlight_lines
    highlight_lines = if is_list(assigns.highlight_lines) do
      assigns.highlight_lines
      |> Enum.filter(&(is_integer(&1) && &1 > 0))
      |> Enum.uniq()
      |> Enum.sort()
    else
      []
    end

    assigns
    |> assign(:language, language)
    |> assign(:theme, theme)
    |> assign(:features, features)
    |> assign(:id, id)
    |> assign(:highlight_lines, highlight_lines)
  end

  defp display_language("javascript"), do: "JavaScript"
  defp display_language("typescript"), do: "TypeScript"
  defp display_language("elixir"), do: "Elixir"
  defp display_language("python"), do: "Python"
  defp display_language("rust"), do: "Rust"
  defp display_language("go"), do: "Go"
  defp display_language("bash"), do: "Bash"
  defp display_language("shell"), do: "Shell"
  defp display_language("sh"), do: "Shell"
  defp display_language("zsh"), do: "Zsh"
  defp display_language("html"), do: "HTML"
  defp display_language("css"), do: "CSS"
  defp display_language("scss"), do: "SCSS"
  defp display_language("json"), do: "JSON"
  defp display_language("yaml"), do: "YAML"
  defp display_language("yml"), do: "YAML"
  defp display_language("markdown"), do: "Markdown"
  defp display_language("md"), do: "Markdown"
  defp display_language("sql"), do: "SQL"
  defp display_language("postgresql"), do: "PostgreSQL"
  defp display_language("lean"), do: "Lean"
  defp display_language("lean4"), do: "Lean 4"
  defp display_language("prolog"), do: "Prolog"
  defp display_language("dockerfile"), do: "Dockerfile"
  defp display_language("docker"), do: "Docker"
  defp display_language("nginx"), do: "Nginx"
  defp display_language("plaintext"), do: "Plain Text"
  defp display_language(lang), do: String.capitalize(lang)

  defp line_numbers_class(features) do
    if :line_numbers in features do
      "prismatic-line-numbers"
    else
      ""
    end
  end
end