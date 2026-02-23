defmodule PrismaticWeb.DevTools.EnhancedRegistry do
  @moduledoc """
  Enhanced DevTool registry with widget support, real-time updates, and performance monitoring.

  Manages enhanced tools with features like:
  - Widget configurations
  - Real-time data subscriptions
  - Keyboard shortcut mappings
  - Performance metrics
  - Cross-tool search
  - User preferences
  """

  use GenServer

  alias PrismaticWeb.DevToolEnhanced

  require Logger

  @enhanced_tools_table :enhanced_dev_tools
  @widgets_table :dev_tool_widgets
  @shortcuts_table :dev_tool_shortcuts
  @performance_table :dev_tool_performance

  @type tool_category :: :testing | :performance | :documentation | :quality | :security | :analytics | :deployment

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec list_enhanced_tools(keyword()) :: [map()]
  def list_enhanced_tools(opts \\ []) do
    category = Keyword.get(opts, :category, :all)
    performance_sort = Keyword.get(opts, :sort_by_performance, false)

    tools =
      case :ets.whereis(@enhanced_tools_table) do
        :undefined -> []
        _ref -> @enhanced_tools_table |> :ets.tab2list() |> Enum.map(fn {_slug, data} -> data end)
      end

    tools = filter_by_category(tools, category)

    if performance_sort do
      sort_by_performance(tools)
    else
      Enum.sort_by(tools, & &1.title)
    end
  end

  @spec get_enhanced_tool(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_enhanced_tool(slug) when is_binary(slug) do
    case :ets.whereis(@enhanced_tools_table) do
      :undefined ->
        {:error, :not_found}

      _ref ->
        case :ets.lookup(@enhanced_tools_table, slug) do
          [{^slug, data}] -> {:ok, data}
          [] -> {:error, :not_found}
        end
    end
  end

  @spec get_tool_widgets(String.t()) :: [map()]
  def get_tool_widgets(slug) when is_binary(slug) do
    case :ets.whereis(@widgets_table) do
      :undefined ->
        []

      _ref ->
        case :ets.lookup(@widgets_table, slug) do
          [{^slug, widgets}] -> widgets
          [] -> []
        end
    end
  end

  @spec get_tool_shortcuts(String.t()) :: [map()]
  def get_tool_shortcuts(slug) when is_binary(slug) do
    case :ets.whereis(@shortcuts_table) do
      :undefined ->
        []

      _ref ->
        case :ets.lookup(@shortcuts_table, slug) do
          [{^slug, shortcuts}] -> shortcuts
          [] -> []
        end
    end
  end

  @spec get_all_shortcuts() :: %{String.t() => [map()]}
  def get_all_shortcuts do
    case :ets.whereis(@shortcuts_table) do
      :undefined ->
        %{}

      _ref ->
        @shortcuts_table
        |> :ets.tab2list()
        |> Map.new()
    end
  end

  @spec search_tools(String.t()) :: [map()]
  def search_tools(query) when is_binary(query) and query != "" do
    query_lower = String.downcase(query)

    Enum.filter(list_enhanced_tools(), fn tool ->
      searchable_text =
        [
          tool.title,
          tool.description,
          Atom.to_string(tool.category),
          tool.slug
        ]
        |> Enum.join(" ")
        |> String.downcase()

      String.contains?(searchable_text, query_lower)
    end)
  end

  def search_tools(_query), do: []

  @spec get_performance_metrics(String.t()) :: map()
  def get_performance_metrics(slug) when is_binary(slug) do
    case :ets.whereis(@performance_table) do
      :undefined ->
        %{avg_response_time: 0, total_calls: 0, error_rate: 0.0}

      _ref ->
        case :ets.lookup(@performance_table, slug) do
          [{^slug, metrics}] -> metrics
          [] -> %{avg_response_time: 0, total_calls: 0, error_rate: 0.0}
        end
    end
  end

  @spec register_enhanced_tool(module(), map()) :: :ok
  def register_enhanced_tool(module, config) when is_atom(module) and is_map(config) do
    case GenServer.whereis(__MODULE__) do
      nil -> :ok
      _pid -> GenServer.cast(__MODULE__, {:register_enhanced_tool, module, config})
    end
  end

  @spec get_dashboard_layout(String.t()) :: [map()]
  def get_dashboard_layout(_user_id \\ "default") do
    # For now, return default layout - later integrate with user preferences
    tools = list_enhanced_tools()

    Enum.flat_map(tools, fn tool ->
      Enum.map(get_tool_widgets(tool.slug), fn widget ->
        %{
          tool_slug: tool.slug,
          widget_type: widget.type,
          widget_title: widget.title,
          size: widget.size,
          # Default positions
          position: %{x: 0, y: 0},
          realtime: Map.get(widget, :realtime, false)
        }
      end)
    end)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    init_tables()
    discover_enhanced_tools()
    {:ok, %{}}
  end

  @impl true
  def handle_cast({:register_enhanced_tool, module, config}, state) do
    slug = Map.fetch!(config, :slug)

    # Validate configuration
    case DevToolEnhanced.validate_enhanced_config(config) do
      :ok ->
        data = Map.put(config, :module, module)
        :ets.insert(@enhanced_tools_table, {slug, data})

        # Store widgets and shortcuts in separate tables
        widgets = Map.get(config, :widgets, [])
        shortcuts = Map.get(config, :shortcuts, [])

        :ets.insert(@widgets_table, {slug, widgets})
        :ets.insert(@shortcuts_table, {slug, shortcuts})

        # Initialize performance metrics
        :ets.insert(
          @performance_table,
          {slug,
           %{
             avg_response_time: 0,
             total_calls: 0,
             error_rate: 0.0,
             last_called: nil
           }}
        )

        Logger.info("[EnhancedRegistry] Registered enhanced tool: #{slug} (#{inspect(module)})")

      {:error, reason} ->
        Logger.warning("[EnhancedRegistry] Failed to register #{slug}: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  # Private functions

  defp init_tables do
    for table <- [@enhanced_tools_table, @widgets_table, @shortcuts_table, @performance_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:named_table, :public, :set, {:read_concurrency, true}])

        _ref ->
          table
      end
    end
  end

  defp discover_enhanced_tools do
    case Application.spec(:prismatic_web, :modules) do
      nil ->
        :ok

      modules ->
        modules
        |> Enum.filter(&implements_enhanced_dev_tool?/1)
        |> Enum.each(fn module ->
          try do
            config = module.get_enhanced_config()
            slug = Map.fetch!(config, :slug)
            data = Map.put(config, :module, module)

            :ets.insert(@enhanced_tools_table, {slug, data})
            :ets.insert(@widgets_table, {slug, Map.get(config, :widgets, [])})
            :ets.insert(@shortcuts_table, {slug, Map.get(config, :shortcuts, [])})

            :ets.insert(
              @performance_table,
              {slug,
               %{
                 avg_response_time: 0,
                 total_calls: 0,
                 error_rate: 0.0
               }}
            )

            Logger.info("[EnhancedRegistry] Discovered enhanced tool: #{slug}")
          rescue
            error ->
              Logger.warning("[EnhancedRegistry] Failed to discover #{inspect(module)}: #{inspect(error)}")
          end
        end)
    end
  end

  defp implements_enhanced_dev_tool?(module) do
    Code.ensure_loaded?(module) and
      function_exported?(module, :get_enhanced_config, 0) and
      function_exported?(module, :get_enhanced_summary, 0)
  end

  defp filter_by_category(tools, :all), do: tools

  defp filter_by_category(tools, category) do
    Enum.filter(tools, fn tool -> tool.category == category end)
  end

  defp sort_by_performance(tools) do
    # Sort by response time (lower is better)
    Enum.sort_by(tools, fn tool ->
      metrics = get_performance_metrics(tool.slug)
      metrics.avg_response_time
    end)
  end
end
