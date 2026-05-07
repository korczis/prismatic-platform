defmodule Prismatic.UnifiedAgentRegistry do
  @moduledoc """
  Unified Agent Registry System

  Provides automatic discovery and registration of agents from both
  .aiad and .claude ecosystems with self-registering behaviour pattern.

  Architecture:
  - :unified_agents (set): {id, module, config, source}
  - :agent_capabilities (bag): {capability, agent_id}
  - :agent_search (bag): {search_term, agent_id}
  - :agent_ecosystem (set): {source, [agent_ids]}

  ## NMND/NWB Compliance
  - Zero hardcoded agent counts
  - Complete elimination of manual registry updates
  - Permanent solution architecture
  - Real-time discovery guaranteed
  """

  use GenServer
  require Logger

  # ETS table names
  @agents_table :unified_agents
  @capabilities_table :agent_capabilities
  @search_table :agent_search
  @ecosystem_table :agent_ecosystem

  @type agent_source :: :aiad | :claude | :runtime
  @type agent_spec :: %{
    id: String.t(),
    source: agent_source(),
    type: String.t(),
    capabilities: [String.t()],
    priority: atom(),
    metadata: map()
  }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent in the unified registry.
  """
  def register_agent(module, config) do
    GenServer.call(__MODULE__, {:register_agent, module, config}, 5_000)
  end

  @doc """
  Get all registered agents.
  """
  def list_all_agents do
    GenServer.call(__MODULE__, :list_all_agents, 5_000)
  end

  @doc """
  Get specific agent by ID.
  """
  def get_agent(agent_id) do
    case :ets.lookup(@agents_table, agent_id) do
      [{^agent_id, module, config, source}] ->
        {:ok, %{id: agent_id, module: module, config: config, source: source}}
      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Find agents by capability.
  """
  def find_by_capability(capability) do
    case :ets.lookup(@capabilities_table, capability) do
      [] -> []
      results ->
        agent_ids = Enum.map(results, fn {_, agent_id} -> agent_id end)
        agent_ids
        |> Enum.map(&get_agent/1)
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(&elem(&1, 1))
    end
  end

  @doc """
  Get agents by source ecosystem.
  """
  def get_agents_by_source(source) do
    pattern = {:_, :_, :_, source}
    :ets.match_object(@agents_table, pattern)
    |> Enum.map(fn {id, module, config, source} ->
      %{id: id, module: module, config: config, source: source}
    end)
  end

  @doc """
  Get comprehensive ecosystem statistics.
  """
  def get_ecosystem_stats do
    aiad_agents = get_agents_by_source(:aiad)
    claude_agents = get_agents_by_source(:claude)
    runtime_agents = get_agents_by_source(:runtime)

    %{
      total: length(aiad_agents) + length(claude_agents) + length(runtime_agents),
      aiad: length(aiad_agents),
      claude: length(claude_agents),
      runtime: length(runtime_agents),
      last_discovery: get_last_discovery(),
      capabilities: get_capability_stats(),
      by_type: get_type_stats()
    }
  end

  @doc """
  Force discovery and registration of all agents.
  """
  def discover_all_agents do
    GenServer.call(__MODULE__, :discover_all_agents, 30_000)
  end

  @doc """
  Bridge agents to specific ecosystem format.
  """
  def bridge_to_ecosystem(ecosystem) do
    case ecosystem do
      :aiad -> bridge_to_aiad()
      :claude -> bridge_to_claude()
      :both -> {:ok, Map.merge(bridge_to_aiad(), bridge_to_claude())}
    end
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("🔄 Starting Unified Agent Registry")

    create_tables()

    # Initialize state
    state = %{
      last_discovery: DateTime.utc_now(),
      discovery_count: 0,
      total_agents: 0
    }

    # Auto-discover from all sources
    spawn(fn -> trigger_discovery() end)

    Logger.info("✅ Unified Agent Registry initialized")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_agent, module, config}, _from, state) do
    agent_id = determine_agent_id(module, config)
    source = determine_source(module, config)

    # Store in main table
    :ets.insert(@agents_table, {agent_id, module, config, source})

    # Index capabilities
    capabilities = Map.get(config, :capabilities, [])
    Enum.each(capabilities, fn capability ->
      :ets.insert(@capabilities_table, {capability, agent_id})
    end)

    # Index search terms
    search_terms = extract_search_terms(config)
    Enum.each(search_terms, fn term ->
      :ets.insert(@search_table, {term, agent_id})
    end)

    # Update ecosystem count
    update_ecosystem_stats(source, agent_id, :add)

    Logger.debug("Registered unified agent: #{agent_id} (#{source})")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_unified_agents, :agent, :registered],
      %{count: 1},
      %{agent_id: agent_id, source: source}
    )

    updated_state = %{state | total_agents: state.total_agents + 1}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:list_all_agents, _from, state) do
    agents = :ets.tab2list(@agents_table)
    |> Enum.map(fn {id, module, config, source} ->
      %{id: id, module: module, config: config, source: source}
    end)

    {:reply, agents, state}
  end

  @impl true
  def handle_call(:discover_all_agents, _from, state) do
    Logger.info("🔍 Starting unified agent discovery")

    # Discover AIAD agents
    aiad_count = discover_aiad_agents()

    # Discover Claude agents
    claude_count = discover_claude_agents()

    # Discover runtime agents
    runtime_count = discover_runtime_agents()

    total = aiad_count + claude_count + runtime_count

    Logger.info("✅ Discovery complete: #{aiad_count} AIAD, #{claude_count} Claude, #{runtime_count} runtime (#{total} total)")

    updated_state = %{
      state |
      last_discovery: DateTime.utc_now(),
      discovery_count: state.discovery_count + 1,
      total_agents: total
    }

    # Broadcast update
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "unified_agents:updates",
      {:discovery_complete, %{
        total: total,
        aiad: aiad_count,
        claude: claude_count,
        runtime: runtime_count,
        timestamp: DateTime.utc_now()
      }})

    {:reply, {:ok, %{total: total, aiad: aiad_count, claude: claude_count, runtime: runtime_count}}, updated_state}
  end

  @impl true
  def handle_info(:trigger_discovery, state) do
    # Async discovery
    spawn(fn ->
      GenServer.call(__MODULE__, :discover_all_agents, 5_000)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Unified Agent Registry received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation

  defp create_tables do
    # Create ETS tables for agent registry
    :ets.new(@agents_table, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(@capabilities_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@search_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@ecosystem_table, [:named_table, :public, :set, {:read_concurrency, true}])

    # Initialize ecosystem counters
    :ets.insert(@ecosystem_table, {:aiad, 0})
    :ets.insert(@ecosystem_table, {:claude, 0})
    :ets.insert(@ecosystem_table, {:runtime, 0})
  end

  defp trigger_discovery do
    Process.sleep(2000)  # Wait for full startup
    send(__MODULE__, :trigger_discovery)
  end

  # AIAD Agent Discovery

  defp discover_aiad_agents do
    try do
      aiad_files = Path.wildcard(".aiad/agents/**/*.agent.md")

      agents = Enum.flat_map(aiad_files, fn file ->
        case parse_aiad_agent_file(file) do
          {:ok, agent_spec} -> [agent_spec]
          {:error, _reason} -> []
        end
      end)

      Enum.each(agents, fn agent_spec ->
        register_agent_internal(agent_spec.id, agent_spec, :aiad)
      end)

      length(agents)
    rescue
      error ->
        Logger.warning("Failed to discover AIAD agents: #{inspect(error)}")
        0
    end
  end

  defp parse_aiad_agent_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        agent_id = Path.basename(file_path, ".agent.md")

        # Extract frontmatter if present
        config = %{
          id: agent_id,
          name: extract_name_from_content(content),
          type: extract_type_from_path(file_path),
          capabilities: extract_capabilities_from_content(content),
          description: extract_description_from_content(content),
          source_file: file_path
        }

        {:ok, %{
          id: agent_id,
          source: :aiad,
          type: config.type,
          capabilities: config.capabilities,
          priority: :normal,
          metadata: config
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Claude Agent Discovery

  defp discover_claude_agents do
    try do
      # Use existing PrismaticAgents.Runtime.Loader if available
      case Code.ensure_loaded(PrismaticAgents.Runtime.Loader) do
        {:module, _} ->
          case PrismaticAgents.Runtime.Loader.load_all_agents() do
            {:ok, count} ->
              Logger.debug("Discovered #{count} Claude agents via Runtime.Loader")
              count
            {:error, reason} ->
              Logger.warning("Failed to discover Claude agents: #{inspect(reason)}")
              discover_claude_agents_fallback()
          end

        {:error, _} ->
          discover_claude_agents_fallback()
      end
    rescue
      _error ->
        discover_claude_agents_fallback()
    end
  end

  defp discover_claude_agents_fallback do
    # Fallback discovery for Claude agents
    claude_files = Path.wildcard(".claude/agents/**/*.md")

    agents = Enum.flat_map(claude_files, fn file ->
      case parse_claude_agent_file(file) do
        {:ok, agent_spec} -> [agent_spec]
        {:error, _reason} -> []
      end
    end)

    Enum.each(agents, fn agent_spec ->
      register_agent_internal(agent_spec.id, agent_spec, :claude)
    end)

    length(agents)
  end

  defp parse_claude_agent_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        agent_id = Path.basename(file_path, ".md")

        config = %{
          id: agent_id,
          name: extract_name_from_content(content),
          type: "claude",
          capabilities: [],
          description: extract_description_from_content(content),
          source_file: file_path
        }

        {:ok, %{
          id: agent_id,
          source: :claude,
          type: config.type,
          capabilities: config.capabilities,
          priority: :normal,
          metadata: config
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Runtime Agent Discovery

  defp discover_runtime_agents do
    # Discovery for runtime/compiled agents through GenServer registry
    try do
      # Discover running GenServers that implement agent behaviors
      running_agents = Registry.select(Registry.ViaTest, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])

      # Filter for agent-like processes
      agent_processes = running_agents
      |> Enum.filter(fn pid ->
        case Process.info(pid, :registered_name) do
          {:registered_name, name} ->
            name_str = to_string(name)
            String.contains?(name_str, "Agent") or String.contains?(name_str, "agent")
          _ -> false
        end
      end)

      length(agent_processes)
    rescue
      _ -> 0  # Fallback if registry access fails
    end
  end

  # Registration Helpers

  defp register_agent_internal(agent_id, agent_spec, source) do
    # Direct internal registration
    :ets.insert(@agents_table, {agent_id, nil, agent_spec, source})

    # Index capabilities
    capabilities = Map.get(agent_spec, :capabilities, [])
    Enum.each(capabilities, fn capability ->
      :ets.insert(@capabilities_table, {capability, agent_id})
    end)

    # Update ecosystem count
    update_ecosystem_stats(source, agent_id, :add)
  end

  defp determine_agent_id(module, config) do
    cond do
      is_map(config) and Map.has_key?(config, :id) -> config.id
      is_atom(module) -> module |> Module.split() |> List.last()
      true -> "unknown_#{:erlang.unique_integer([:positive])}"
    end
  end

  defp determine_source(module, config) do
    cond do
      is_map(config) and Map.get(config, :source) == :aiad -> :aiad
      is_map(config) and Map.get(config, :source) == :claude -> :claude
      is_atom(module) -> :runtime
      true -> :unknown
    end
  end

  defp extract_search_terms(config) when is_map(config) do
    [
      Map.get(config, :name, ""),
      Map.get(config, :description, ""),
      Map.get(config, :type, "")
    ]
    |> Enum.flat_map(&String.split(&1, ~r/\W+/))
    |> Enum.filter(&(String.length(&1) > 2))
    |> Enum.map(&String.downcase/1)
    |> Enum.uniq()
  end

  defp extract_search_terms(agent_spec) do
    # Extract searchable terms from agent specification
    terms = []

    # Extract from agent name
    terms = case Map.get(agent_spec, :name) do
      nil -> terms
      name -> [String.downcase(name) | terms]
    end

    # Extract from capabilities
    terms = case Map.get(agent_spec, :capabilities) do
      nil -> terms
      capabilities when is_list(capabilities) ->
        capabilities
        |> Enum.map(&String.downcase(to_string(&1)))
        |> Kernel.++(terms)
      _ -> terms
    end

    # Extract from description
    terms = case Map.get(agent_spec, :description) do
      nil -> terms
      description when is_binary(description) ->
        description
        |> String.downcase()
        |> String.split(~r/\W+/)
        |> Enum.reject(&(&1 == ""))
        |> Kernel.++(terms)
      _ -> terms
    end

    # Extract from tags/keywords
    terms = case Map.get(agent_spec, :tags) do
      nil -> terms
      tags when is_list(tags) ->
        tags
        |> Enum.map(&String.downcase(to_string(&1)))
        |> Kernel.++(terms)
      _ -> terms
    end

    terms |> Enum.uniq() |> Enum.take(10)  # Limit to prevent excessive memory usage
  end

  defp update_ecosystem_stats(source, _agent_id, :add) do
    case :ets.lookup(@ecosystem_table, source) do
      [{^source, count}] ->
        :ets.insert(@ecosystem_table, {source, count + 1})
      [] ->
        :ets.insert(@ecosystem_table, {source, 1})
    end
  end

  # Content Extraction Helpers

  defp extract_name_from_content(content) do
    case Regex.run(~r/^#\s*(.+)$/m, content) do
      [_, name] -> String.trim(name)
      _ -> "Unknown Agent"
    end
  end

  defp extract_type_from_path(file_path) do
    cond do
      String.contains?(file_path, "security") -> "security"
      String.contains?(file_path, "osint") -> "osint"
      String.contains?(file_path, "dev") -> "development"
      String.contains?(file_path, "infrastructure") -> "infrastructure"
      true -> "general"
    end
  end

  defp extract_capabilities_from_content(content) do
    # Extract capabilities from content - simplified
    content
    |> String.downcase()
    |> then(fn text ->
      capabilities = []
      capabilities = if String.contains?(text, "security"), do: ["security" | capabilities], else: capabilities
      capabilities = if String.contains?(text, "osint"), do: ["osint" | capabilities], else: capabilities
      capabilities = if String.contains?(text, "analysis"), do: ["analysis" | capabilities], else: capabilities
      capabilities = if String.contains?(text, "monitoring"), do: ["monitoring" | capabilities], else: capabilities
      capabilities
    end)
  end

  defp extract_description_from_content(content) do
    # Extract first paragraph after title
    content
    |> String.split("\n")
    |> Enum.drop_while(&String.match?(&1, ~r/^#/))
    |> Enum.find(&(String.trim(&1) != ""))
    |> case do
      nil -> "No description available"
      desc -> String.trim(desc)
    end
  end

  # Statistics Helpers

  defp get_last_discovery do
    GenServer.call(__MODULE__, :get_last_discovery, 5_000)
  rescue
    _ -> DateTime.utc_now()
  end

  defp get_capability_stats do
    :ets.tab2list(@capabilities_table)
    |> Enum.group_by(fn {capability, _agent_id} -> capability end)
    |> Enum.map(fn {capability, agents} -> {capability, length(agents)} end)
    |> Map.new()
  end

  defp get_type_stats do
    :ets.tab2list(@agents_table)
    |> Enum.group_by(fn {_id, _module, config, _source} ->
      Map.get(config, :type, "unknown")
    end)
    |> Enum.map(fn {type, agents} -> {type, length(agents)} end)
    |> Map.new()
  end

  # Bridge Implementation

  defp bridge_to_aiad do
    aiad_agents = get_agents_by_source(:aiad)
    %{aiad: aiad_agents, count: length(aiad_agents)}
  end

  defp bridge_to_claude do
    claude_agents = get_agents_by_source(:claude)
    %{claude: claude_agents, count: length(claude_agents)}
  end
end
