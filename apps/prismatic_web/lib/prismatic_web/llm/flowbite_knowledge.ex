defmodule PrismaticWeb.LLM.FlowbiteKnowledge do
  @moduledoc """
  Flowbite UI component knowledge base for LLM-powered UI generation.

  Provides structured access to the complete Flowbite documentation (40,692 lines)
  to enable LLMs to generate accurate, production-ready Flowbite/TailwindCSS components.

  ## Features

  - **Component Reference**: Complete documentation for all Flowbite components
  - **Best Practices**: TailwindCSS utility patterns and Flowbite conventions
  - **Dark Mode**: Dark mode support patterns for all components
  - **Accessibility**: ARIA attributes and keyboard navigation patterns
  - **Interactive Components**: JavaScript integration patterns for dynamic behavior

  ## Usage

      # Get complete Flowbite knowledge for LLM context
      knowledge = PrismaticWeb.LLM.FlowbiteKnowledge.get_full_knowledge()

      # Get component-specific documentation
      accordion_docs = PrismaticWeb.LLM.FlowbiteKnowledge.get_component(:accordion)

      # Get compact summary (133 lines) for quick reference
      summary = PrismaticWeb.LLM.FlowbiteKnowledge.get_summary()

      # Search for specific patterns
      modal_examples = PrismaticWeb.LLM.FlowbiteKnowledge.search("modal")

  ## Integration with LLM Gateway

  This module integrates with `PrismaticWeb.LLM.Gateway` to enhance LLM responses
  with Flowbite component knowledge. When generating UI components, the gateway
  automatically injects relevant Flowbite documentation into the context.

  ## Data Files

  - `priv/llm/flowbite-full.txt` - Complete documentation (40,692 lines)
  - `priv/llm/flowbite.txt` - Compact summary (133 lines)

  Source: https://github.com/themesberg/flowbite/blob/main/llms-full.txt
  """

  require Logger

  # Cache the parsed knowledge in ETS for performance
  @table_name :flowbite_knowledge_cache
  @cache_ttl to_timeout(day: 1)

  # Runtime path resolution - supports dev/test (source) and prod (build) environments
  defp priv_dir do
    if Application.get_env(:prismatic, :env, :prod) in [:dev, :test] do
      # In dev/test, use source directory (not copied to _build)
      [__DIR__, "..", "..", "..", "priv"]
      |> Path.join()
      |> Path.expand()
    else
      # In prod, use standard priv directory from build
      :code.priv_dir(:prismatic_web)
    end
  end

  defp full_path, do: Path.join([priv_dir(), "llm", "flowbite-full.txt"])
  defp summary_path, do: Path.join([priv_dir(), "llm", "flowbite.txt"])

  @doc """
  Start the Flowbite knowledge cache (called during application startup).
  """
  @spec start_link() :: {:ok, pid()} | {:error, term()}
  def start_link do
    :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
    load_knowledge_cache()
    {:ok, self()}
  end

  @doc """
  Get the complete Flowbite documentation (40,692 lines).

  Returns the full knowledge base suitable for comprehensive UI generation tasks.

  ## Options

  - `:format` - `:raw` (default) or `:structured` for parsed sections
  - `:cache` - Boolean, whether to use cache (default: true)

  ## Examples

      iex> knowledge = FlowbiteKnowledge.get_full_knowledge()
      iex> String.length(knowledge)
      2_487_000  # ~2.5MB of documentation

      iex> sections = FlowbiteKnowledge.get_full_knowledge(format: :structured)
      iex> Map.keys(sections)
      [:getting_started, :components, :forms, :typography, :plugins]
  """
  @spec get_full_knowledge(term()) :: {:ok, term()} | {:error, term()}
  def get_full_knowledge(opts \\ []) do
    format = Keyword.get(opts, :format, :raw)
    use_cache = Keyword.get(opts, :cache, true)

    case {use_cache, :ets.lookup(@table_name, :full_knowledge)} do
      {true, [{:full_knowledge, content, timestamp}]} ->
        current_time = System.system_time(:second)

        if timestamp > current_time - @cache_ttl do
          Logger.debug("[Flowbite] Cache hit for full knowledge")
          maybe_structure(content, format)
        else
          Logger.debug("[Flowbite] Cache expired, reloading full knowledge from disk")
          content = File.read!(full_path())
          :ets.insert(@table_name, {:full_knowledge, content, current_time})
          maybe_structure(content, format)
        end

      _ ->
        Logger.debug("[Flowbite] Loading full knowledge from disk")
        content = File.read!(full_path())
        :ets.insert(@table_name, {:full_knowledge, content, System.system_time(:second)})
        maybe_structure(content, format)
    end
  end

  @doc """
  Get the compact Flowbite summary (133 lines).

  Returns a condensed version suitable for quick reference or token-limited contexts.

  ## Examples

      iex> summary = FlowbiteKnowledge.get_summary()
      iex> String.length(summary)
      8_500  # ~8.5KB
  """
  @spec get_summary(term()) :: {:ok, term()} | {:error, term()}
  def get_summary(opts \\ []) do
    use_cache = Keyword.get(opts, :cache, true)

    case {use_cache, :ets.lookup(@table_name, :summary)} do
      {true, [{:summary, content, timestamp}]} ->
        current_time = System.system_time(:second)

        if timestamp > current_time - @cache_ttl do
          Logger.debug("[Flowbite] Cache hit for summary")
          content
        else
          Logger.debug("[Flowbite] Cache expired, reloading summary from disk")
          content = File.read!(summary_path())
          :ets.insert(@table_name, {:summary, content, current_time})
          content
        end

      _ ->
        Logger.debug("[Flowbite] Loading summary from disk")
        content = File.read!(summary_path())
        :ets.insert(@table_name, {:summary, content, System.system_time(:second)})
        content
    end
  end

  @doc """
  Get documentation for a specific component.

  Returns the relevant section from the full documentation.

  ## Supported Components

  `:accordion`, `:alert`, `:avatar`, `:badge`, `:banner`, `:breadcrumb`, `:button`,
  `:button_group`, `:card`, `:carousel`, `:checkbox`, `:datepicker`, `:device_mockup`,
  `:drawer`, `:dropdown`, `:footer`, `:form`, `:gallery`, `:indicator`, `:input`,
  `:kbd`, `:list`, `:list_group`, `:megamenu`, `:modal`, `:navbar`, `:pagination`,
  `:popover`, `:progress`, `:radio`, `:range`, `:rating`, `:search`, `:select`,
  `:sidebar`, `:skeleton`, `:spinner`, `:stepper`, `:table`, `:tabs`, `:textarea`,
  `:timeline`, `:toast`, `:toggle`, `:tooltip`, `:video`

  ## Examples

      iex> modal_docs = FlowbiteKnowledge.get_component(:modal)
      iex> String.contains?(modal_docs, "data-modal-toggle")
      true
  """
  @spec get_component(term()) :: {:ok, term()} | {:error, term()}
  def get_component(component) when is_atom(component) do
    component_str = component |> Atom.to_string() |> String.replace("_", "-")
    search("## #{component_str}")
  end

  @doc """
  Search for specific patterns in the Flowbite documentation.

  Performs case-insensitive search and returns all matching sections.

  ## Examples

      iex> results = FlowbiteKnowledge.search("dark mode")
      iex> String.contains?(results, "dark:")
      true

      iex> results = FlowbiteKnowledge.search("data-modal")
      iex> String.contains?(results, "data-modal-toggle")
      true
  """
  @spec search(term()) :: term()
  def search(query) when is_binary(query) do
    full_content = get_full_knowledge()

    full_content
    |> String.split("\n")
    |> Enum.with_index()
    |> Enum.filter(fn {line, _idx} ->
      String.contains?(String.downcase(line), String.downcase(query))
    end)
    |> Enum.map(fn {_line, idx} ->
      # Get context (5 lines before and after)
      lines = String.split(full_content, "\n")
      start_idx = max(0, idx - 5)
      end_idx = min(length(lines) - 1, idx + 5)

      lines
      |> Enum.slice(start_idx..end_idx)
      |> Enum.join("\n")
    end)
    |> Enum.uniq()
    |> Enum.join("\n\n---\n\n")
  end

  @doc """
  Get best practices for TailwindCSS and Flowbite.

  Returns curated guidelines for component generation.

  ## Examples

      iex> practices = FlowbiteKnowledge.get_best_practices()
      iex> String.contains?(practices, "utility-first")
      true
  """
  @spec get_best_practices() :: {:ok, term()} | {:error, term()}
  def get_best_practices do
    """
    # Flowbite & TailwindCSS Best Practices

    ## 1. Always Use Flowbite Components First
    - Prefer Flowbite pre-built components over custom implementations
    - Use data attributes for interactive components
    - Follow Flowbite naming conventions for consistency

    ## 2. TailwindCSS Utility-First Approach
    - Use utility classes instead of custom CSS
    - Leverage responsive modifiers (sm:, md:, lg:, xl:, 2xl:)
    - Use dark mode classes (dark:) for theme support

    ## 3. Component Structure Pattern
    ```html
    <!-- Outer container with spacing -->
    <div class="p-4 bg-white dark:bg-gray-800 rounded-lg shadow-sm">
      <!-- Content with proper typography -->
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Title</h3>
      <p class="text-sm text-gray-600 dark:text-gray-400">Description</p>
    </div>
    ```

    ## 4. Interactive Components
    - Always include data attributes for JavaScript behavior
    - Use proper ARIA attributes for accessibility
    - Follow Flowbite's event handling patterns

    ## 5. Color Scheme
    - Primary: indigo-600, blue-600
    - Success: green-600
    - Warning: yellow-600
    - Danger: red-600
    - Neutral: gray-50 to gray-900
    - Dark mode: gray-700 to gray-900 background, white text

    ## 6. Spacing and Layout
    - Use consistent spacing (p-4, p-6, gap-4, space-y-4)
    - Apply proper z-index layering (z-10, z-20, z-30, z-40, z-50)
    - Use flex and grid for responsive layouts

    ## 7. Typography
    - Headings: text-xl to text-3xl, font-bold or font-semibold
    - Body: text-sm to text-base
    - Labels: text-sm font-medium
    - Muted text: text-gray-600 dark:text-gray-400

    ## 8. Forms
    - Always wrap inputs in proper form structure
    - Include labels with 'for' attribute
    - Use Flowbite form validation classes
    - Add proper error/success states
    """
  end

  @doc """
  Get context-aware knowledge for specific UI generation task.

  Automatically selects relevant documentation based on the task description.

  ## Examples

      iex> context = FlowbiteKnowledge.get_context_for("create a modal dialog")
      iex> String.contains?(context, "modal")
      true

      iex> context = FlowbiteKnowledge.get_context_for("responsive navigation")
      iex> String.contains?(context, "navbar")
      true
  """
  @spec get_context_for(term()) :: {:ok, term()} | {:error, term()}
  def get_context_for(task_description) when is_binary(task_description) do
    # Detect relevant components from task description
    components = detect_components(task_description)

    # Build context from relevant sections
    context = [
      "# Flowbite Component Reference for: #{task_description}\n",
      get_best_practices(),
      "\n## Relevant Components\n"
    ]

    component_docs = Enum.map_join(components, "\n\n---\n\n", &get_component/1)

    Enum.join(context ++ [component_docs], "\n")
  end

  # Private Functions

  defp load_knowledge_cache do
    Logger.info("[Flowbite] Loading knowledge cache...")
    get_full_knowledge(cache: false)
    get_summary(cache: false)
    Logger.info("[Flowbite] Knowledge cache loaded successfully")
  end

  defp maybe_structure(content, :raw), do: content

  defp maybe_structure(content, :structured) do
    # Parse markdown sections into structured map
    # ARCHER SUPREME: Use string keys instead of atoms (memory safety - unbounded headings)
    content
    |> String.split("\n## ")
    |> Enum.reduce(%{}, fn section, acc ->
      case String.split(section, "\n", parts: 2) do
        [heading, body] ->
          key =
            heading
            |> String.trim()
            |> String.downcase()
            |> String.replace(~r/[^a-z0-9]+/, "_")
            # Keep as string - no atom creation from potentially unbounded input

          Map.put(acc, key, String.trim(body))

        _ ->
          acc
      end
    end)
  end

  defp detect_components(description) do
    component_keywords = %{
      "modal" => :modal,
      "dialog" => :modal,
      "popup" => :modal,
      "navigation" => :navbar,
      "navbar" => :navbar,
      "menu" => :navbar,
      "nav" => :navbar,
      "button" => :button,
      "dropdown" => :dropdown,
      "select" => :dropdown,
      "form" => :form,
      "input" => :input,
      "table" => :table,
      "card" => :card,
      "alert" => :alert,
      "notification" => :toast,
      "toast" => :toast,
      "tabs" => :tabs,
      "accordion" => :accordion,
      "collapse" => :accordion,
      "sidebar" => :sidebar,
      "drawer" => :drawer,
      "tooltip" => :tooltip,
      "popover" => :popover,
      "badge" => :badge,
      "avatar" => :avatar,
      "spinner" => :spinner,
      "loading" => :spinner,
      "progress" => :progress,
      "breadcrumb" => :breadcrumb,
      "pagination" => :pagination,
      "footer" => :footer,
      "carousel" => :carousel,
      "slider" => :carousel
    }

    description_lower = String.downcase(description)

    component_keywords
    |> Enum.filter(fn {keyword, _component} ->
      String.contains?(description_lower, keyword)
    end)
    |> Enum.map(fn {_keyword, component} -> component end)
    |> Enum.uniq()
    |> case do
      # Default to common components
      [] -> [:button, :card]
      components -> components
    end
  end
end
