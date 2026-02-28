defmodule PrismaticWeb.DevTools.Registry do
  @moduledoc """
  ETS-backed registry for developer tools.

  Discovers all modules implementing `PrismaticWeb.DevTool` behaviour
  at startup and provides fast read access to tool configurations.
  """

  use GenServer

  alias PrismaticWeb.DevTools.PerformanceCache

  require Logger

  @table :dev_tools

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec list_tools() :: [map()]
  def list_tools do
    case :ets.whereis(@table) do
      :undefined -> []
      _ref -> @table |> :ets.tab2list() |> Enum.map(fn {_slug, data} -> data end)
    end
  end

  @spec get_tool(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_tool(slug) when is_binary(slug) do
    case :ets.whereis(@table) do
      :undefined ->
        {:error, :not_found}

      _ref ->
        case :ets.lookup(@table, slug) do
          [{^slug, data}] -> {:ok, data}
          [] -> {:error, :not_found}
        end
    end
  end

  @spec register_tool(module(), map()) :: :ok
  def register_tool(module, config) when is_atom(module) and is_map(config) do
    case GenServer.whereis(__MODULE__) do
      nil ->
        :ok

      _pid ->
        GenServer.cast(__MODULE__, {:register_tool, module, config})
    end
  end

  @spec get_performance_summary() :: map()
  def get_performance_summary do
    tools = list_tools()
    tool_count = length(tools)

    # Check if any tools have health information
    healthy_tools =
      Enum.count(tools, fn tool ->
        case Map.get(tool, :summary, %{}) do
          %{health: :healthy} -> true
          %{health: :ok} -> true
          %{status: :ready} -> true
          %{status: :healthy} -> true
          summary when map_size(summary) > 0 -> true
          _ -> false
        end
      end)

    %{
      total_tools: tool_count,
      healthy_tools: healthy_tools,
      health_percentage: if(tool_count > 0, do: Float.round(healthy_tools / tool_count * 100, 1), else: 0.0)
    }
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    table =
      case :ets.whereis(@table) do
        :undefined ->
          :ets.new(@table, [:named_table, :public, :set, {:read_concurrency, true}])

        ref ->
          ref
      end

    discover_tools()

    {:ok, %{table: table}}
  end

  @impl true
  def handle_cast({:register_tool, module, config}, state) do
    slug = Map.fetch!(config, :slug)
    data = Map.put(config, :module, module)
    :ets.insert(@table, {slug, data})
    Logger.debug("[DevTools.Registry] Registered tool: #{slug} (#{inspect(module)})")

    # Invalidate performance cache when tools change
    case GenServer.whereis(PerformanceCache) do
      nil -> :ok
      _pid -> PerformanceCache.invalidate(:tools_with_summaries)
    end

    {:noreply, state}
  end

  # Discover all modules implementing DevTool behaviour at startup
  defp discover_tools do
    case Application.spec(:prismatic_web, :modules) do
      nil ->
        :ok

      modules ->
        modules
        |> Enum.filter(&implements_dev_tool?/1)
        |> Enum.each(fn module ->
          config = module.get_config()
          slug = Map.fetch!(config, :slug)
          data = Map.put(config, :module, module)
          :ets.insert(@table, {slug, data})
          Logger.info("[DevTools.Registry] Discovered tool: #{slug}")
        end)
    end
  end

  defp implements_dev_tool?(module) do
    Code.ensure_loaded?(module) and
      function_exported?(module, :get_config, 0) and
      function_exported?(module, :get_summary, 0) and
      function_exported?(module, :refresh, 0)
  end
end
