defmodule Prismatic.Mendel.MCP.Registry do
  # Suppress warnings for optional cross-app dependencies (umbrella apps)
  @compile {:no_warn_undefined, [PrismaticWeb.LLM.Gateway]}

  @moduledoc """
  🧬 Mendel MCP Registry - Mycelial Tool Discovery & Capability Mapping

  The living registry that breathes with the MCP ecosystem, discovering tools,
  mapping capabilities, and maintaining a real-time catalog of available
  executors across the mycelial network.

  ## Mycelial Network Principles 🍄

  1. **Living Discovery**: Continuous tool detection and capability updates
  2. **Organic Growth**: Registry expands automatically as new tools appear
  3. **Symbiotic Relationships**: Tools benefit each other through shared capabilities
  4. **Resilient Network**: Self-healing when tools become unavailable
  5. **Nutrient Flow**: Information flows seamlessly across the network

  ## Registry Structure

  ```elixir
  %{
    tools: %{
      tool_name => %{
        name: String.t(),
        description: String.t(),
        capabilities: [String.t()],
        category: String.t(),
        health: :healthy | :degraded | :unhealthy,
        last_seen: DateTime.t(),
        metadata: map()
      }
    },
    capabilities: %{
      capability_name => [tool_names]
    },
    categories: %{
      category_name => [tool_names]
    }
  }
  ```

  ## Discovery Mechanisms

  - **Active Scanning**: Periodic health checks and capability updates
  - **Event-Driven Updates**: Real-time tool registration/deregistration
  - **Capability Inference**: Smart capability detection from tool metadata
  - **Health Monitoring**: Continuous availability assessment

  ## Integration Points

  - **Prismatic.MCP.Tools**: Native tool registry
  - **Prismatic.MCP.Exec.Server**: Tool execution engine
  - **PrismaticWeb.LLM.Gateway**: LLM adapter capabilities
  - **Mendel Assignment Engine**: Capability-based routing
  """

  use GenServer
  require Logger

  # 30 seconds
  @discovery_interval_ms 30_000
  # 1 minute
  @health_check_interval_ms 60_000
  # 5 minutes
  @capability_inference_interval_ms 300_000

  defstruct [
    :tools,
    :capabilities,
    :categories,
    :discovery_timer,
    :health_timer,
    :inference_timer,
    :statistics
  ]

  # ===== Public API =====

  @doc """
  Start the MCP Registry.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all available tools with their capabilities.

  ## Returns

  Map of tool_name to tool details
  """
  @spec get_all_tools() :: map()
  def get_all_tools do
    GenServer.call(__MODULE__, :get_all_tools, 1_000)
  end

  @doc """
  Get tools by capability.

  ## Parameters

  - `capability` - Capability to search for

  ## Returns

  List of tool names that provide the capability
  """
  @spec get_tools_by_capability(String.t()) :: [String.t()]
  def get_tools_by_capability(capability) do
    GenServer.call(__MODULE__, {:get_tools_by_capability, capability}, 1_000)
  end

  @doc """
  Get tools by category.

  ## Parameters

  - `category` - Category to search for

  ## Returns

  List of tool names in the category
  """
  @spec get_tools_by_category(String.t()) :: [String.t()]
  def get_tools_by_category(category) do
    GenServer.call(__MODULE__, {:get_tools_by_category, category}, 1_000)
  end

  @doc """
  Get tool details by name.

  ## Parameters

  - `tool_name` - Name of the tool

  ## Returns

  - `{:ok, tool_details}` - Tool found
  - `{:error, :not_found}` - Tool not found
  """
  @spec get_tool(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_tool(tool_name) do
    GenServer.call(__MODULE__, {:get_tool, tool_name}, 1_000)
  end

  @doc """
  Register a new tool or update existing tool.

  ## Parameters

  - `tool_name` - Name of the tool
  - `tool_details` - Tool metadata and capabilities

  ## Returns

  `:ok`
  """
  @spec register_tool(String.t(), map()) :: :ok
  def register_tool(tool_name, tool_details) do
    GenServer.call(__MODULE__, {:register_tool, tool_name, tool_details}, 5_000)
  end

  @doc """
  Unregister a tool.

  ## Parameters

  - `tool_name` - Name of the tool to remove

  ## Returns

  `:ok`
  """
  @spec unregister_tool(String.t()) :: :ok
  def unregister_tool(tool_name) do
    GenServer.call(__MODULE__, {:unregister_tool, tool_name}, 5_000)
  end

  @doc """
  Force discovery of all available tools.

  ## Returns

  `:ok`
  """
  @spec force_discovery() :: :ok
  def force_discovery do
    GenServer.call(__MODULE__, :force_discovery, 10_000)
  end

  @doc """
  Get registry statistics.

  ## Returns

  Map with registry statistics
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 1_000)
  end

  @doc """
  Search tools by query.

  ## Parameters

  - `query` - Search query string

  ## Returns

  List of matching tool names
  """
  @spec search_tools(String.t()) :: [String.t()]
  def search_tools(query) do
    GenServer.call(__MODULE__, {:search_tools, query}, 5_000)
  end

  # ===== GenServer Callbacks =====

  @impl true
  def init(_opts) do
    Logger.info("🧬 MCP Registry: Starting mycelial tool discovery")

    state = %__MODULE__{
      tools: %{},
      capabilities: %{},
      categories: %{},
      discovery_timer: nil,
      health_timer: nil,
      inference_timer: nil,
      statistics: init_statistics()
    }

    # Perform initial discovery
    updated_state = perform_tool_discovery(state)

    # Schedule periodic operations
    discovery_timer = schedule_discovery()
    health_timer = schedule_health_check()
    inference_timer = schedule_capability_inference()

    final_state = %{
      updated_state
      | discovery_timer: discovery_timer,
        health_timer: health_timer,
        inference_timer: inference_timer
    }

    {:ok, final_state}
  end

  @impl true
  def handle_call(:get_all_tools, _from, state) do
    {:reply, state.tools, state}
  end

  @impl true
  def handle_call({:get_tools_by_capability, capability}, _from, state) do
    tools = Map.get(state.capabilities, capability, [])
    {:reply, tools, state}
  end

  @impl true
  def handle_call({:get_tools_by_category, category}, _from, state) do
    tools = Map.get(state.categories, category, [])
    {:reply, tools, state}
  end

  @impl true
  def handle_call({:get_tool, tool_name}, _from, state) do
    case Map.get(state.tools, tool_name) do
      nil -> {:reply, {:error, :not_found}, state}
      tool -> {:reply, {:ok, tool}, state}
    end
  end

  @impl true
  def handle_call({:register_tool, tool_name, tool_details}, _from, state) do
    updated_state = register_tool_internal(state, tool_name, tool_details)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:unregister_tool, tool_name}, _from, state) do
    updated_state = unregister_tool_internal(state, tool_name)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:force_discovery, _from, state) do
    updated_state = perform_tool_discovery(state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    {:reply, state.statistics, state}
  end

  @impl true
  def handle_call({:search_tools, query}, _from, state) do
    matching_tools = search_tools_internal(state, query)
    {:reply, matching_tools, state}
  end

  @impl true
  def handle_info(:discovery, state) do
    Logger.debug("🧬 MCP Registry: Performing periodic tool discovery")

    updated_state = perform_tool_discovery(state)
    discovery_timer = schedule_discovery()

    {:noreply, %{updated_state | discovery_timer: discovery_timer}}
  end

  @impl true
  def handle_info(:health_check, state) do
    Logger.debug("🧬 MCP Registry: Performing health checks")

    updated_state = perform_health_checks(state)
    health_timer = schedule_health_check()

    {:noreply, %{updated_state | health_timer: health_timer}}
  end

  @impl true
  def handle_info(:capability_inference, state) do
    Logger.debug("🧬 MCP Registry: Performing capability inference")

    updated_state = perform_capability_inference(state)
    inference_timer = schedule_capability_inference()

    {:noreply, %{updated_state | inference_timer: inference_timer}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("🧬 MCP Registry: Unhandled message - #{inspect(msg)}")
    {:noreply, state}
  end

  # ===== Private Functions =====

  defp init_statistics do
    %{
      total_tools: 0,
      total_capabilities: 0,
      total_categories: 0,
      healthy_tools: 0,
      discovery_count: 0,
      last_discovery: nil,
      last_health_check: nil
    }
  end

  defp perform_tool_discovery(state) do
    Logger.debug("🧬 MCP Registry: Discovering available tools")

    # Discover from different sources
    mcp_tools = discover_mcp_tools()
    llm_adapters = discover_llm_adapters()
    custom_tools = discover_custom_tools()

    # Combine all discovered tools
    all_tools = Map.merge(mcp_tools, Map.merge(llm_adapters, custom_tools))

    # Update registry
    updated_state =
      Enum.reduce(all_tools, state, fn {tool_name, tool_details}, acc_state ->
        register_tool_internal(acc_state, tool_name, tool_details)
      end)

    # Update statistics
    stats = %{
      updated_state.statistics
      | discovery_count: updated_state.statistics.discovery_count + 1,
        last_discovery: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{updated_state | statistics: stats}
  end

  defp discover_mcp_tools do
    # Discover tools from Prismatic.MCP.Tools
    try do
      tools = Prismatic.MCP.Tools.registry()

      Enum.reduce(tools, %{}, fn tool, acc ->
        tool_name = tool.name

        tool_details = %{
          name: tool_name,
          description: tool.description,
          capabilities: infer_tool_capabilities(tool),
          category: tool.category || "mcp",
          health: :healthy,
          last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{
            source: :mcp_tools,
            requires_auth: tool.requires_auth || false,
            requires_exec: tool.requires_exec_permission || false
          }
        }

        Map.put(acc, tool_name, tool_details)
      end)
    rescue
      e ->
        Logger.error("🧬 MCP Registry: Error discovering MCP tools - #{inspect(e)}")
        %{}
    end
  end

  defp discover_llm_adapters do
    # Discover LLM adapters from Gateway (optional module - may not be loaded)
    if Code.ensure_loaded?(PrismaticWeb.LLM.Gateway) do
      try do
        runtimes = PrismaticWeb.LLM.Gateway.get_available_runtimes()

        Enum.reduce(runtimes, %{}, fn runtime, acc ->
          tool_name = "llm_#{runtime}"

          tool_details = %{
            name: tool_name,
            description: "LLM adapter for #{runtime}",
            capabilities: ["generation", "inference", "analysis", "reasoning"],
            category: "llm",
            health: get_llm_health(runtime),
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{
              source: :llm_gateway,
              runtime: runtime,
              adapter_type: :llm
            }
          }

          Map.put(acc, tool_name, tool_details)
        end)
      rescue
        e ->
          Logger.error("🧬 MCP Registry: Error discovering LLM adapters - #{inspect(e)}")
          %{}
      end
    else
      # Gateway not loaded - skip LLM adapter discovery
      %{}
    end
  end

  defp discover_custom_tools do
    # Discover custom tools (placeholder for extensibility)
    %{
      "mendel_planner" => %{
        name: "mendel_planner",
        description: "Strategic task planning and DAG generation",
        capabilities: ["planning", "strategy", "analysis", "orchestration"],
        category: "mendel",
        health: :healthy,
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          source: :mendel_internal,
          module: Prismatic.Mendel.Planner
        }
      },
      "mendel_assignment" => %{
        name: "mendel_assignment",
        description: "Intelligent task routing and executor selection",
        capabilities: ["routing", "assignment", "optimization", "coordination"],
        category: "mendel",
        health: :healthy,
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          source: :mendel_internal,
          module: Prismatic.Mendel.Assignment
        }
      }
    }
  end

  defp infer_tool_capabilities(tool) do
    # Infer capabilities from tool name and description
    name_lower = String.downcase(tool.name)
    desc_lower = String.downcase(tool.description || "")
    combined_text = "#{name_lower} #{desc_lower}"

    capabilities = []

    # Analysis capabilities
    capabilities =
      if String.contains?(combined_text, ["analyze", "analysis", "scan", "inspect"]) do
        ["analysis" | capabilities]
      else
        capabilities
      end

    # Storage capabilities
    capabilities =
      if String.contains?(combined_text, ["storage", "store", "save", "persist"]) do
        ["storage" | capabilities]
      else
        capabilities
      end

    # Query capabilities
    capabilities =
      if String.contains?(combined_text, ["query", "search", "find", "get"]) do
        ["query" | capabilities]
      else
        capabilities
      end

    # System capabilities
    capabilities =
      if String.contains?(combined_text, ["system", "health", "status", "info"]) do
        ["system" | capabilities]
      else
        capabilities
      end

    # Orchestration capabilities
    capabilities =
      if String.contains?(combined_text, ["spawn", "orchestrat", "coordinat", "manage"]) do
        ["orchestration" | capabilities]
      else
        capabilities
      end

    # Default to generic if no specific capabilities found
    if capabilities == [] do
      ["tool"]
    else
      Enum.reverse(capabilities)
    end
  end

  defp get_llm_health(runtime) do
    # Gateway module should be loaded when this is called (from discover_llm_adapters)
    # but add safety check anyway
    if Code.ensure_loaded?(PrismaticWeb.LLM.Gateway) do
      try do
        health = PrismaticWeb.LLM.Gateway.get_health_status(runtime)

        case health.status do
          :healthy -> :healthy
          :degraded -> :degraded
          _ -> :unhealthy
        end
      rescue
        _ -> :unhealthy
      end
    else
      :unhealthy
    end
  end

  defp register_tool_internal(state, tool_name, tool_details) do
    # Normalize tool details
    normalized_tool = normalize_tool_details(tool_details)

    # Update tools registry
    updated_tools = Map.put(state.tools, tool_name, normalized_tool)

    # Update capabilities index
    updated_capabilities =
      update_capabilities_index(
        state.capabilities,
        tool_name,
        normalized_tool.capabilities
      )

    # Update categories index
    updated_categories =
      update_categories_index(
        state.categories,
        tool_name,
        normalized_tool.category
      )

    # Update statistics
    updated_stats = update_statistics_for_registration(state.statistics, updated_tools)

    %{
      state
      | tools: updated_tools,
        capabilities: updated_capabilities,
        categories: updated_categories,
        statistics: updated_stats
    }
  end

  defp unregister_tool_internal(state, tool_name) do
    case Map.get(state.tools, tool_name) do
      nil ->
        # Tool not found, no change
        state

      tool ->
        # Remove from tools
        updated_tools = Map.delete(state.tools, tool_name)

        # Remove from capabilities index
        updated_capabilities =
          remove_from_capabilities_index(
            state.capabilities,
            tool_name,
            tool.capabilities
          )

        # Remove from categories index
        updated_categories =
          remove_from_categories_index(
            state.categories,
            tool_name,
            tool.category
          )

        # Update statistics
        updated_stats = update_statistics_for_unregistration(state.statistics, updated_tools)

        %{
          state
          | tools: updated_tools,
            capabilities: updated_capabilities,
            categories: updated_categories,
            statistics: updated_stats
        }
    end
  end

  defp normalize_tool_details(tool_details) do
    %{
      name: Map.get(tool_details, :name) || Map.get(tool_details, "name") || "unknown",
      description:
        Map.get(tool_details, :description) || Map.get(tool_details, "description") || "",
      capabilities:
        List.wrap(
          Map.get(tool_details, :capabilities) || Map.get(tool_details, "capabilities") || []
        ),
      category:
        Map.get(tool_details, :category) || Map.get(tool_details, "category") || "general",
      health: Map.get(tool_details, :health) || Map.get(tool_details, "health") || :unknown,
      last_seen:
        Map.get(tool_details, :last_seen) || Map.get(tool_details, "last_seen") ||
          DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(tool_details, :metadata) || Map.get(tool_details, "metadata") || %{}
    }
  end

  defp update_capabilities_index(capabilities, tool_name, tool_capabilities) do
    Enum.reduce(tool_capabilities, capabilities, fn capability, acc ->
      existing_tools = Map.get(acc, capability, [])
      updated_tools = [tool_name | existing_tools] |> Enum.uniq()
      Map.put(acc, capability, updated_tools)
    end)
  end

  defp update_categories_index(categories, tool_name, tool_category) do
    existing_tools = Map.get(categories, tool_category, [])
    updated_tools = [tool_name | existing_tools] |> Enum.uniq()
    Map.put(categories, tool_category, updated_tools)
  end

  defp remove_from_capabilities_index(capabilities, tool_name, tool_capabilities) do
    Enum.reduce(tool_capabilities, capabilities, fn capability, acc ->
      existing_tools = Map.get(acc, capability, [])
      updated_tools = List.delete(existing_tools, tool_name)

      if updated_tools == [] do
        Map.delete(acc, capability)
      else
        Map.put(acc, capability, updated_tools)
      end
    end)
  end

  defp remove_from_categories_index(categories, tool_name, tool_category) do
    existing_tools = Map.get(categories, tool_category, [])
    updated_tools = List.delete(existing_tools, tool_name)

    if updated_tools == [] do
      Map.delete(categories, tool_category)
    else
      Map.put(categories, tool_category, updated_tools)
    end
  end

  defp update_statistics_for_registration(stats, tools) do
    healthy_count = Enum.count(tools, fn {_name, tool} -> tool.health == :healthy end)

    %{stats | total_tools: map_size(tools), healthy_tools: healthy_count}
  end

  defp update_statistics_for_unregistration(stats, tools) do
    healthy_count = Enum.count(tools, fn {_name, tool} -> tool.health == :healthy end)

    %{stats | total_tools: map_size(tools), healthy_tools: healthy_count}
  end

  defp perform_health_checks(state) do
    Logger.debug("🧬 MCP Registry: Checking tool health")

    updated_tools =
      Enum.reduce(state.tools, %{}, fn {tool_name, tool}, acc ->
        updated_health = check_tool_health(tool)

        updated_tool = %{
          tool
          | health: updated_health,
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        Map.put(acc, tool_name, updated_tool)
      end)

    # Update statistics
    healthy_count = Enum.count(updated_tools, fn {_name, tool} -> tool.health == :healthy end)

    updated_stats = %{
      state.statistics
      | healthy_tools: healthy_count,
        last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{state | tools: updated_tools, statistics: updated_stats}
  end

  defp check_tool_health(tool) do
    case Map.get(tool.metadata, :source) do
      :mcp_tools ->
        # Check MCP tool availability
        check_mcp_tool_health(tool.name)

      :llm_gateway ->
        # Check LLM adapter health
        runtime = Map.get(tool.metadata, :runtime)
        get_llm_health(runtime)

      :mendel_internal ->
        # Internal tools are always healthy
        :healthy

      _ ->
        # Unknown source, assume unhealthy
        :unhealthy
    end
  end

  defp check_mcp_tool_health(tool_name) do
    try do
      # Simple health check by attempting to get tool info
      case Prismatic.MCP.Tools.get_tool(tool_name) do
        {:ok, _tool} -> :healthy
        {:error, _} -> :unhealthy
      end
    rescue
      _ -> :unhealthy
    end
  end

  defp perform_capability_inference(state) do
    # Enhanced capability inference based on usage patterns
    #
    # Current implementation: Placeholder for future ML-based capability learning
    #
    # Future enhancement (PLAT-3013): Sophisticated capability learning system:
    # - Track MCP tool usage frequency and success rates
    # - Identify common tool chaining patterns
    # - Learn tool effectiveness for specific query types
    # - Auto-suggest capabilities based on historical usage
    # - Update tool metadata with inferred capabilities
    # - Provide confidence scores for capability matches
    #
    # Machine learning approach: Time-series analysis of tool invocations,
    # clustering similar usage patterns, and collaborative filtering for
    # capability recommendations.
    #
    # Priority: Low (optimization, not blocking core functionality)
    Logger.debug("🧬 MCP Registry: Performing capability inference (placeholder)")
    state
  end

  defp search_tools_internal(state, query) do
    query_lower = String.downcase(query)

    state.tools
    |> Enum.filter(fn {tool_name, tool} ->
      name_match = String.contains?(String.downcase(tool_name), query_lower)
      desc_match = String.contains?(String.downcase(tool.description), query_lower)

      cap_match =
        Enum.any?(tool.capabilities, fn cap ->
          String.contains?(String.downcase(cap), query_lower)
        end)

      name_match or desc_match or cap_match
    end)
    |> Enum.map(fn {tool_name, _tool} -> tool_name end)
  end

  defp schedule_discovery do
    Process.send_after(self(), :discovery, @discovery_interval_ms)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval_ms)
  end

  defp schedule_capability_inference do
    Process.send_after(self(), :capability_inference, @capability_inference_interval_ms)
  end
end
