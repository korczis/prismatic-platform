defmodule PrismaticWeb.DevToolEnhanced do
  @moduledoc """
  Enhanced DevTool behaviour with widget support, real-time updates, and configuration.

  Extends the basic DevTool behaviour with:
  - Dashboard widgets (draggable, configurable)
  - Real-time data streams via PubSub
  - Keyboard shortcuts
  - Interactive charts with Chart.js
  - Persistent user preferences
  - Cross-tool search integration
  - Performance monitoring

  ## Usage

      defmodule PrismaticWeb.DevTools.TestRunner do
        use PrismaticWeb.DevToolEnhanced

        register_enhanced_tool(%{
          slug: "test-runner",
          title: "Test Runner",
          icon: "hero-beaker",
          description: "Real-time test execution and results",
          category: :testing,
          widgets: [
            %{type: :chart, title: "Test Results", size: :large, realtime: true},
            %{type: :metrics, title: "Performance", size: :small, realtime: false}
          ],
          shortcuts: [
            %{key: "t", action: :run_tests, description: "Run all tests"},
            %{key: "f", action: :run_failed, description: "Run failed tests"}
          ],
          pubsub_topics: ["test_results", "test_progress"],
          search_indexes: ["test_names", "file_paths"]
        })

        @impl true
        def get_realtime_data(topic), do: fetch_test_data(topic)

        @impl true
        def handle_shortcut(:run_tests), do: run_all_tests()
      end
  """

  @type widget_type :: :chart | :metrics | :table | :terminal | :graph | :heatmap
  @type widget_size :: :small | :medium | :large | :full
  @type shortcut_key :: String.t()
  @type action_atom :: atom()

  @type widget_config :: %{
          type: widget_type(),
          title: String.t(),
          size: widget_size(),
          realtime: boolean(),
          chart_type: String.t(),
          refresh_interval: pos_integer(),
          data_source: atom()
        }

  @type shortcut_config :: %{
          key: shortcut_key(),
          action: action_atom(),
          description: String.t(),
          modifier: :ctrl | :alt | :shift | nil
        }

  @type enhanced_tool_config :: %{
          slug: String.t(),
          title: String.t(),
          icon: String.t(),
          description: String.t(),
          category: atom(),
          widgets: [widget_config()],
          shortcuts: [shortcut_config()],
          pubsub_topics: [String.t()],
          search_indexes: [String.t()],
          performance_critical: boolean(),
          mobile_optimized: boolean(),
          pwa_enabled: boolean()
        }

  @doc """
  Enhanced get_config callback.
  """
  @callback get_enhanced_config() :: enhanced_tool_config()

  @doc """
  Get current summary with performance metrics.
  """
  @callback get_enhanced_summary() :: {:ok, map()} | {:error, term()}

  @doc """
  Refresh data with performance tracking.
  """
  @callback refresh_enhanced() :: :ok | {:error, term()}

  @doc """
  Get real-time data for PubSub streaming.
  """
  @callback get_realtime_data(String.t()) :: {:ok, map()} | {:error, term()}

  @doc """
  Handle keyboard shortcuts.
  """
  @callback handle_shortcut(action_atom()) :: :ok | {:error, term()}

  @doc """
  Get widget-specific data.
  """
  @callback get_widget_data(atom(), map()) :: {:ok, map()} | {:error, term()}

  @doc """
  Search within tool data.
  """
  @callback search(String.t()) :: {:ok, [map()]} | {:error, term()}

  @doc """
  Get tool performance metrics.
  """
  @callback get_performance_metrics() :: map()

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticWeb.DevToolEnhanced

      # Import the enhanced registration macro
      import PrismaticWeb.DevToolEnhanced, only: [register_enhanced_tool: 1]

      # Default implementations
      def get_enhanced_summary, do: get_summary()
      def refresh_enhanced, do: refresh()
      def get_realtime_data(_topic), do: {:error, :not_implemented}
      def handle_shortcut(_action), do: {:error, :not_implemented}
      def get_widget_data(_widget_type, _params), do: {:error, :not_implemented}
      def search(_query), do: {:ok, []}
      def get_performance_metrics, do: %{last_response_time: 0, memory_usage: 0}

      defoverridable get_enhanced_summary: 0,
                     refresh_enhanced: 0,
                     get_realtime_data: 1,
                     handle_shortcut: 1,
                     get_widget_data: 2,
                     search: 1,
                     get_performance_metrics: 0
    end
  end

  @doc """
  Enhanced registration macro with widget and real-time support.
  """
  defmacro register_enhanced_tool(config) do
    quote do
      @enhanced_tool_config unquote(config)

      @impl true
      def get_enhanced_config, do: @enhanced_tool_config

      # For backward compatibility with basic DevTool
      def get_config, do: Map.take(@enhanced_tool_config, [:slug, :title, :icon, :description])

      def get_summary, do: get_enhanced_summary()
      def refresh, do: refresh_enhanced()

      # Register with both registries
      @after_compile PrismaticWeb.DevToolEnhanced
      @after_compile PrismaticWeb.DevTool
    end
  end

  @doc """
  After-compile hook for enhanced tool registration.
  """
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :enhanced_tool_config) do
          [config] when is_map(config) ->
            # Register in both basic and enhanced registries
            basic_config = Map.take(config, [:slug, :title, :icon, :description])
            PrismaticWeb.DevTools.Registry.register_tool(module, basic_config)
            PrismaticWeb.DevTools.EnhancedRegistry.register_enhanced_tool(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @doc """
  Performance monitoring wrapper for tool operations.
  """
  def with_performance_monitoring(tool_module, operation, args \\ []) do
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        apply(tool_module, operation, args)
      rescue
        error -> {:error, error}
      end

    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    # Record performance metric
    PrismaticWeb.DevTools.PerformanceMonitor.record_operation(
      tool_module,
      operation,
      duration,
      result
    )

    result
  end

  @doc """
  Validate enhanced tool configuration.
  """
  def validate_enhanced_config(%{slug: slug, widgets: widgets} = config) when is_binary(slug) do
    with :ok <- validate_widgets(widgets),
         :ok <- validate_shortcuts(Map.get(config, :shortcuts, [])) do
      validate_pubsub_topics(Map.get(config, :pubsub_topics, []))
    end
  end

  def validate_enhanced_config(_config) do
    {:error, :invalid_enhanced_config}
  end

  # Private validation functions

  defp validate_widgets(widgets) when is_list(widgets) do
    valid_types = [:chart, :metrics, :table, :terminal, :graph, :heatmap]
    valid_sizes = [:small, :medium, :large, :full]

    invalid_widget =
      Enum.find(widgets, fn widget ->
        not is_map(widget) or
          not Map.has_key?(widget, :type) or
          not Map.has_key?(widget, :title) or
          widget.type not in valid_types or
          (Map.has_key?(widget, :size) and widget.size not in valid_sizes)
      end)

    if invalid_widget do
      {:error, {:invalid_widget, invalid_widget}}
    else
      :ok
    end
  end

  defp validate_shortcuts(shortcuts) when is_list(shortcuts) do
    invalid_shortcut =
      Enum.find(shortcuts, fn shortcut ->
        not is_map(shortcut) or
          not Map.has_key?(shortcut, :key) or
          not Map.has_key?(shortcut, :action) or
          not is_binary(shortcut.key) or
          not is_atom(shortcut.action)
      end)

    if invalid_shortcut do
      {:error, {:invalid_shortcut, invalid_shortcut}}
    else
      :ok
    end
  end

  defp validate_pubsub_topics(topics) when is_list(topics) do
    if Enum.all?(topics, &is_binary/1) do
      :ok
    else
      {:error, :invalid_pubsub_topics}
    end
  end
end
