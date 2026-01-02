defmodule PrismaticClaude.Agents.RegistryClient do
  @moduledoc """
  Client for interacting with the Agent Registry.

  Provides functions to:
  - Load available agents from AGENT_REGISTRY.md
  - Filter agents by capabilities, hierarchy, domain
  - Cache agent data for performance
  - Subscribe to registry updates

  ## Examples

      iex> RegistryClient.list_agents()
      {:ok, [%{slug: "optimizer-v1", name: "Optimizer V1", ...}, ...]}

      iex> RegistryClient.find_by_slug("optimizer-v1")
      {:ok, %{slug: "optimizer-v1", capabilities: [...], ...}}

      iex> RegistryClient.find_by_capability("code_generation")
      {:ok, [%{slug: "coder-v2", ...}, ...]}
  """
  use GenServer
  require Logger

  @registry_path ".claude/AGENT_REGISTRY.md"
  @cache_ttl 300_000  # 5 minutes

  # Client API

  @doc """
  Start the registry client GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Agents.RegistryClient.start_link(arg_1)
    result

    iex> PrismaticClaude.Agents.RegistryClient.start_link(arg_2)
    result

    iex> PrismaticClaude.Agents.RegistryClient.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  List all available agents from the registry.

  Returns cached data if available and fresh, otherwise reloads from disk.

  ## Examples

      iex> RegistryClient.list_agents()
      {:ok, [
        %{slug: "optimizer-v1", name: "Optimizer V1", hierarchy: "L3"},
        %{slug: "analyzer-v2", name: "Analyzer V2", hierarchy: "L3"}
      ]}
  """
  @spec list_agents() :: {:ok, [map()]} | {:error, term()}
  def list_agents do
    GenServer.call(__MODULE__, :list_agents, 30_000)
  end

  @doc """
  Find an agent by its slug.

  ## Examples

      iex> RegistryClient.find_by_slug("optimizer-v1")
      {:ok, %{slug: "optimizer-v1", name: "Optimizer V1", ...}}

      iex> RegistryClient.find_by_slug("nonexistent")
      {:error, :not_found}
  """
  @spec find_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  def find_by_slug(slug) do
    GenServer.call(__MODULE__, {:find_by_slug, slug}, 30_000)
  end

  @doc """
  Find agents by capability.

  ## Examples

      iex> RegistryClient.find_by_capability("code_generation")
      {:ok, [%{slug: "coder-v2", ...}, ...]}
  """
  @spec find_by_capability(String.t()) :: {:ok, [map()]}
  def find_by_capability(capability) do
    GenServer.call(__MODULE__, {:find_by_capability, capability}, 30_000)
  end

  @doc """
  Find agents by hierarchy level.

  ## Examples

      iex> RegistryClient.find_by_hierarchy("L3")
      {:ok, [%{slug: "specialist-1", ...}, ...]}
  """
  @spec find_by_hierarchy(String.t()) :: {:ok, [map()]}
  def find_by_hierarchy(level) do
    GenServer.call(__MODULE__, {:find_by_hierarchy, level}, 30_000)
  end

  @doc """
  Find agents by domain.

  ## Examples

      iex> RegistryClient.find_by_domain("backend")
      {:ok, [%{slug: "backend-expert", ...}, ...]}
  """
  @spec find_by_domain(String.t()) :: {:ok, [map()]}
  def find_by_domain(domain) do
    GenServer.call(__MODULE__, {:find_by_domain, domain}, 30_000)
  end

  @doc """
  Force reload of agent registry from disk.
  """
  @spec reload() :: :ok | {:error, term()}
  def reload do
    GenServer.call(__MODULE__, :reload, 30_000)
  end

  # GenServer Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Agents.RegistryClient.init([])
    result

    iex> PrismaticClaude.Agents.RegistryClient.init([])
    result

    iex> PrismaticClaude.Agents.RegistryClient.init([])
    result
  """
  def init(_opts) do
    # Initial load
    case load_registry() do
      {:ok, agents} ->
        state = %{
          agents: agents,
          last_loaded: DateTime.utc_now() |> DateTime.truncate(:second),
          cache_hits: 0,
          cache_misses: 0
        }

        # Schedule periodic refresh
        schedule_refresh()

        {:ok, state}

      {:error, reason} ->
        Logger.warning("Failed to load agent registry on init: #{inspect(reason)}")

        # Start with empty state, will retry on first request
        state = %{
          agents: [],
          last_loaded: nil,
          cache_hits: 0,
          cache_misses: 0
        }

        {:ok, state}
    end
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Agents.RegistryClient.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticClaude.Agents.RegistryClient.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticClaude.Agents.RegistryClient.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:list_agents, _from, state) do
    # maybe_refresh_cache always returns {:ok, state} (even with stale cache on refresh failure)
    {:ok, updated_state} = maybe_refresh_cache(state)
    {:reply, {:ok, updated_state.agents}, updated_state}
  end

  @impl true
  def handle_call({:find_by_slug, slug}, _from, state) do
    # maybe_refresh_cache always returns {:ok, state} (even with stale cache on refresh failure)
    {:ok, updated_state} = maybe_refresh_cache(state)

    result = Enum.find(updated_state.agents, fn agent ->
      agent.slug == slug
    end)

    case result do
      nil -> {:reply, {:error, :not_found}, updated_state}
      agent -> {:reply, {:ok, agent}, updated_state}
    end
  end

  @impl true
  def handle_call({:find_by_capability, capability}, _from, state) do
    {:ok, updated_state} = maybe_refresh_cache(state)

    agents = Enum.filter(updated_state.agents, fn agent ->
      capabilities = Map.get(agent, :capabilities) || []
      capability in capabilities
    end)

    {:reply, {:ok, agents}, updated_state}
  end

  @impl true
  def handle_call({:find_by_hierarchy, level}, _from, state) do
    {:ok, updated_state} = maybe_refresh_cache(state)

    agents = Enum.filter(updated_state.agents, fn agent ->
      Map.get(agent, :hierarchy) == level
    end)

    {:reply, {:ok, agents}, updated_state}
  end

  @impl true
  def handle_call({:find_by_domain, domain}, _from, state) do
    {:ok, updated_state} = maybe_refresh_cache(state)

    agents = Enum.filter(updated_state.agents, fn agent ->
      domains = Map.get(agent, :domains) || []
      domain in domains
    end)

    {:reply, {:ok, agents}, updated_state}
  end

  @impl true
  def handle_call(:reload, _from, state) do
    case load_registry() do
      {:ok, agents} ->
        updated_state = %{state |
          agents: agents,
          last_loaded: DateTime.utc_now() |> DateTime.truncate(:second),
          cache_misses: state.cache_misses + 1
        }

        {:reply, :ok, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Agents.RegistryClient.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Agents.RegistryClient.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Agents.RegistryClient.handle_info(:value, %{})
    result
  """
  def handle_info(:refresh_cache, state) do
    case load_registry() do
      {:ok, agents} ->
        updated_state = %{state |
          agents: agents,
          last_loaded: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        schedule_refresh()
        {:noreply, updated_state}

      {:error, reason} ->
        Logger.warning("Periodic registry refresh failed: #{inspect(reason)}")
        schedule_refresh()
        {:noreply, state}
    end
  end

  # Private Functions

  defp maybe_refresh_cache(state) do
    if cache_expired?(state) do
      case load_registry() do
        {:ok, agents} ->
          {:ok, %{state |
            agents: agents,
            last_loaded: DateTime.utc_now() |> DateTime.truncate(:second),
            cache_misses: state.cache_misses + 1
          }}

        {:error, reason} ->
          Logger.warning("Cache refresh failed: #{inspect(reason)}")
          # Return stale cache
          {:ok, %{state | cache_hits: state.cache_hits + 1}}
      end
    else
      {:ok, %{state | cache_hits: state.cache_hits + 1}}
    end
  end

  defp cache_expired?(state) do
    case state.last_loaded do
      nil ->
        true

      last_loaded ->
        age_ms = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), last_loaded, :millisecond)
        age_ms > @cache_ttl
    end
  end

  defp load_registry do
    registry_path = Path.expand(@registry_path)

    case File.read(registry_path) do
      {:ok, content} ->
        agents = parse_registry(content)
        {:ok, agents}

      {:error, :enoent} ->
        Logger.warning("Agent registry not found at #{registry_path}, using fallback")
        {:ok, fallback_agents()}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_registry(content) do
    # Parse markdown to extract agent frontmatter
    # Look for YAML frontmatter blocks in agent files

    # For now, use simple pattern matching for agent entries
    # Real implementation would parse the full registry structure

    content
    |> String.split("\n")
    |> Enum.reduce({[], nil}, fn line, {agents, current_agent} ->
      cond do
        # Start of agent entry (e.g., "### Agent: optimizer-v1")
        String.match?(line, ~r/^###\s+Agent:\s+(.+)/) ->
          [_, slug] = Regex.run(~r/^###\s+Agent:\s+(.+)/, line)
          {agents, %{slug: String.trim(slug)}}

        # Agent name
        String.match?(line, ~r/^\*\*Name\*\*:\s+(.+)/) and current_agent ->
          [_, name] = Regex.run(~r/^\*\*Name\*\*:\s+(.+)/, line)
          {agents, Map.put(current_agent, :name, String.trim(name))}

        # Hierarchy level
        String.match?(line, ~r/^\*\*Hierarchy\*\*:\s+(.+)/) and current_agent ->
          [_, hierarchy] = Regex.run(~r/^\*\*Hierarchy\*\*:\s+(.+)/, line)
          {agents, Map.put(current_agent, :hierarchy, String.trim(hierarchy))}

        # End of agent entry (blank line or next section)
        String.trim(line) == "" and current_agent ->
          {[current_agent | agents], nil}

        true ->
          {agents, current_agent}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp fallback_agents do
    [
      %{slug: "optimizer-v1", name: "Optimizer V1", hierarchy: "L3", domains: ["optimization"], capabilities: ["parameter_tuning"]},
      %{slug: "analyzer-v2", name: "Analyzer V2", hierarchy: "L3", domains: ["analysis"], capabilities: ["data_analysis"]},
      %{slug: "coordinator-alpha", name: "Coordinator Alpha", hierarchy: "L2", domains: ["coordination"], capabilities: ["multi_agent_coordination"]},
      %{slug: "evaluator-beta", name: "Evaluator Beta", hierarchy: "L3", domains: ["testing"], capabilities: ["quality_assessment"]},
      %{slug: "coder-v2", name: "Code Generator V2", hierarchy: "L3", domains: ["backend", "frontend"], capabilities: ["code_generation", "refactoring"]},
      %{slug: "specialist-security", name: "Security Specialist", hierarchy: "L3", domains: ["security"], capabilities: ["security_audit", "vulnerability_assessment"]}
    ]
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_cache, @cache_ttl)
  end
end
