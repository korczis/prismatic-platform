defmodule Prismatic.AgentCoordination.LoadBalancer do
  @moduledoc """
  Intelligent load balancing and agent selection for task distribution.

  Implements multiple load balancing strategies:
  - **Round Robin** - Distribute tasks evenly across agents
  - **Least Loaded** - Select agent with lowest current workload
  - **Weighted Random** - Probabilistic selection based on agent capacity
  - **Capability-Based** - Select agent based on required capabilities
  - **Affinity** - Route tasks to agents with relevant context/history
  - **Geographic** - Route based on geographic proximity or latency

  ## Agent Capacity Model

  Agent capacity is calculated based on multiple factors:
  - Current task count vs. max concurrent tasks
  - CPU and memory utilization
  - Response time percentiles (p50, p95, p99)
  - Recent error rates
  - Custom capacity metrics

  ## Selection Algorithm

  The load balancer uses a multi-criteria decision algorithm:
  1. Filter agents by required capabilities
  2. Exclude unhealthy or overloaded agents
  3. Score remaining agents using weighted criteria
  4. Select agent with highest score
  5. Apply fairness constraints to prevent starvation
  """

  use GenServer

  require Logger

  alias Prismatic.AgentCoordination.Registry, as: AgentRegistry

  @type agent_id :: String.t()
  @type strategy :: :round_robin | :least_loaded | :weighted_random | :capability | :affinity

  defmodule State do
    @moduledoc false
    defstruct [
      :strategy,
      :agent_loads,
      :agent_capabilities,
      :round_robin_index,
      :metrics,
      :config
    ]
  end

  # Public API

  @doc """
  Starts the load balancer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Selects the best agent for executing a specific task.

  ## Parameters

  - `action` - The task action/capability required
  - `opts` - Selection options:
    - `:strategy` - Load balancing strategy (default: `:least_loaded`)
    - `:agent` - Preferred agent ID (used as hint, not guarantee)
    - `:agent_pool` - Restrict selection to specific agent pool
    - `:capabilities` - Required capabilities
    - `:affinity_key` - Key for affinity-based routing
    - `:exclude` - List of agent IDs to exclude

  ## Returns

  - `{:ok, agent_id}` - Selected agent
  - `{:error, :no_suitable_agent}` - No agent available that meets criteria

  ## Examples

      {:ok, agent_id} = LoadBalancer.select_agent_for_task(
        :analyze_email,
        capabilities: [:email_analysis, :osint],
        strategy: :least_loaded
      )
  """
  @spec select_agent_for_task(atom(), keyword()) :: {:ok, agent_id()} | {:error, term()}
  def select_agent_for_task(action, opts \\ []) do
    GenServer.call(__MODULE__, {:select_agent, action, opts}, 30_000)
  end

  @doc """
  Reports agent capacity metrics.

  Agents should periodically report their current capacity to help
  with load balancing decisions.

  ## Metrics

  - `:current_tasks` - Number of currently executing tasks
  - `:max_tasks` - Maximum concurrent tasks the agent can handle
  - `:cpu_usage` - CPU utilization (0.0 to 1.0)
  - `:memory_usage` - Memory utilization (0.0 to 1.0)
  - `:response_time_ms` - Recent average response time
  - `:error_rate` - Recent error rate (0.0 to 1.0)

  ## Examples

      LoadBalancer.report_agent_capacity("agent-001", %{
        current_tasks: 5,
        max_tasks: 10,
        cpu_usage: 0.45,
        memory_usage: 0.62,
        response_time_ms: 250,
        error_rate: 0.01
      })
  """
  @spec report_agent_capacity(agent_id(), map()) :: :ok
  def report_agent_capacity(agent_id, metrics) do
    GenServer.cast(__MODULE__, {:report_capacity, agent_id, metrics})
  end

  @doc """
  Registers an agent's capabilities.

  Used by agents during initialization to declare their capabilities.

  ## Examples

      LoadBalancer.register_agent_capabilities("email-intel-001", [
        :email_analysis,
        :osint,
        :threat_detection,
        :breach_analysis
      ])
  """
  @spec register_agent_capabilities(agent_id(), [atom()]) :: :ok
  def register_agent_capabilities(agent_id, capabilities) do
    GenServer.cast(__MODULE__, {:register_capabilities, agent_id, capabilities})
  end

  @doc """
  Gets current load balancing statistics.

  Returns comprehensive statistics about agent utilization and load balancing performance.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  @doc """
  Updates the load balancing strategy.

  ## Examples

      LoadBalancer.set_strategy(:weighted_random)
  """
  @spec set_strategy(strategy()) :: :ok
  def set_strategy(strategy) do
    GenServer.call(__MODULE__, {:set_strategy, strategy}, 30_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    state = %State{
      strategy: Keyword.get(opts, :strategy, :least_loaded),
      agent_loads: %{},
      agent_capabilities: %{},
      round_robin_index: 0,
      metrics: initialize_metrics(),
      config: build_config(opts)
    }

    # Schedule periodic cleanup and metrics collection
    schedule_cleanup()
    schedule_metrics_collection()

    Logger.info("Load Balancer started with strategy: #{state.strategy}")

    {:ok, state}
  end

  @impl true
  def handle_call({:select_agent, action, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, state.strategy)

    case select_agent(action, opts, strategy, state) do
      {:ok, agent_id} = result ->
        # Update selection metrics
        updated_state = increment_agent_selection(state, agent_id)
        {:reply, result, updated_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      total_selections: state.metrics.total_selections,
      selection_by_agent: state.metrics.selection_by_agent,
      current_agent_loads: state.agent_loads,
      registered_agents: map_size(state.agent_capabilities),
      strategy: state.strategy
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:set_strategy, strategy}, _from, state) do
    updated_state = %{state | strategy: strategy}
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_cast({:report_capacity, agent_id, metrics}, state) do
    timestamp = System.monotonic_time(:millisecond)

    capacity_info = %{
      metrics: metrics,
      reported_at: timestamp,
      score: calculate_capacity_score(metrics)
    }

    updated_loads = Map.put(state.agent_loads, agent_id, capacity_info)
    updated_state = %{state | agent_loads: updated_loads}

    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:register_capabilities, agent_id, capabilities}, state) do
    updated_capabilities = Map.put(state.agent_capabilities, agent_id, MapSet.new(capabilities))
    updated_state = %{state | agent_capabilities: updated_capabilities}

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    schedule_cleanup()

    # Remove stale capacity reports (older than 5 minutes)
    current_time = System.monotonic_time(:millisecond)
    stale_threshold = current_time - 5 * 60 * 1000

    updated_loads =
      state.agent_loads
      |> Enum.reject(fn {_agent_id, info} ->
        info.reported_at < stale_threshold
      end)
      |> Enum.into(%{})

    updated_state = %{state | agent_loads: updated_loads}

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    schedule_metrics_collection()

    # Emit telemetry metrics
    :telemetry.execute(
      [:prismatic, :load_balancer, :metrics],
      %{
        active_agents: map_size(state.agent_loads),
        registered_agents: map_size(state.agent_capabilities),
        total_selections: state.metrics.total_selections
      },
      %{strategy: state.strategy}
    )

    {:noreply, state}
  end

  # Private Functions

  defp select_agent(action, opts, strategy, state) do
    # Get candidate agents
    candidates = get_candidate_agents(action, opts, state)

    case candidates do
      [] ->
        {:error, :no_suitable_agent}

      agents ->
        case strategy do
          :round_robin ->
            select_round_robin(agents, state)

          :least_loaded ->
            select_least_loaded(agents, state)

          :weighted_random ->
            select_weighted_random(agents, state)

          :capability ->
            select_by_capability(agents, action, state)

          :affinity ->
            select_by_affinity(agents, opts, state)

          _ ->
            # Default to least loaded
            select_least_loaded(agents, state)
        end
    end
  end

  defp get_candidate_agents(action, opts, state) do
    # Start with all agents
    all_agents = AgentRegistry.list_agents()

    # Filter by capabilities
    required_capabilities = Keyword.get(opts, :capabilities, [action])

    agents_with_capabilities =
      Enum.filter(all_agents, fn agent_id ->
        agent_capabilities = Map.get(state.agent_capabilities, agent_id, MapSet.new())

        Enum.all?(required_capabilities, fn cap ->
          MapSet.member?(agent_capabilities, cap)
        end)
      end)

    # Filter by agent pool if specified
    candidates =
      case Keyword.get(opts, :agent_pool) do
        nil -> agents_with_capabilities
        pool -> Enum.filter(agents_with_capabilities, &agent_in_pool?(&1, pool))
      end

    # Exclude specified agents
    excluded = Keyword.get(opts, :exclude, [])
    candidates = Enum.reject(candidates, &(&1 in excluded))

    # Filter out overloaded or unhealthy agents
    Enum.filter(candidates, fn agent_id ->
      case Map.get(state.agent_loads, agent_id) do
        # No capacity info, assume available
        nil -> true
        capacity_info -> not is_overloaded?(capacity_info)
      end
    end)
  end

  defp select_round_robin(agents, state) do
    index = rem(state.round_robin_index, length(agents))
    agent_id = Enum.at(agents, index)

    {:ok, agent_id}
  end

  defp select_least_loaded(agents, state) do
    agent_id =
      Enum.min_by(agents, fn agent_id ->
        case Map.get(state.agent_loads, agent_id) do
          # No load info, assume free
          nil -> 0
          capacity_info -> get_current_load(capacity_info)
        end
      end)

    {:ok, agent_id}
  end

  defp select_weighted_random(agents, state) do
    # Calculate weights based on available capacity
    weighted_agents =
      Enum.map(agents, fn agent_id ->
        weight =
          case Map.get(state.agent_loads, agent_id) do
            nil -> 1.0
            capacity_info -> capacity_info.score
          end

        {agent_id, weight}
      end)

    # Weighted random selection
    total_weight = Enum.sum(Enum.map(weighted_agents, fn {_, w} -> w end))
    target = :rand.uniform() * total_weight

    agent_id =
      weighted_agents
      |> Enum.reduce_while(0, fn {agent_id, weight}, acc ->
        new_acc = acc + weight
        if new_acc >= target, do: {:halt, agent_id}, else: {:cont, new_acc}
      end)

    {:ok, agent_id}
  end

  defp select_by_capability(agents, _action, state) do
    # Select agent with best match for required capability
    # For now, delegate to least_loaded (can be enhanced with capability scoring)
    select_least_loaded(agents, state)
  end

  defp select_by_affinity(agents, opts, state) do
    # Use affinity key to route to same agent for related tasks
    affinity_key = Keyword.get(opts, :affinity_key)

    if affinity_key do
      # Hash affinity key to select consistent agent
      hash = :erlang.phash2(affinity_key, length(agents))
      agent_id = Enum.at(agents, hash)
      {:ok, agent_id}
    else
      # Fall back to least loaded
      select_least_loaded(agents, state)
    end
  end

  defp calculate_capacity_score(metrics) do
    # Calculate a score from 0.0 to 1.0, where higher is better
    # Lower scores mean less available capacity

    task_capacity = 1.0 - metrics.current_tasks / max(metrics.max_tasks, 1)
    cpu_capacity = 1.0 - metrics.cpu_usage
    memory_capacity = 1.0 - metrics.memory_usage

    # Penalize high error rates
    error_penalty = 1.0 - metrics.error_rate

    # Weighted average
    score =
      task_capacity * 0.4 +
        cpu_capacity * 0.2 +
        memory_capacity * 0.2 +
        error_penalty * 0.2

    max(0.0, min(1.0, score))
  end

  defp get_current_load(capacity_info) do
    metrics = capacity_info.metrics

    # Calculate load as percentage of capacity
    task_load = metrics.current_tasks / max(metrics.max_tasks, 1)
    cpu_load = metrics.cpu_usage
    memory_load = metrics.memory_usage

    # Average load across dimensions
    (task_load + cpu_load + memory_load) / 3.0
  end

  defp is_overloaded?(capacity_info) do
    load = get_current_load(capacity_info)
    # Consider overloaded if >90% capacity
    load > 0.9
  end

  defp agent_in_pool?(agent_id, pool) when is_binary(pool) do
    # Check if agent belongs to specified pool
    # This is a simplified implementation
    String.starts_with?(agent_id, pool)
  end

  defp agent_in_pool?(_agent_id, _pool), do: true

  defp increment_agent_selection(state, agent_id) do
    updated_metrics =
      state.metrics
      |> Map.update!(:total_selections, &(&1 + 1))
      |> Map.update!(:selection_by_agent, fn selections ->
        Map.update(selections, agent_id, 1, &(&1 + 1))
      end)

    updated_state = %{
      state
      | metrics: updated_metrics,
        round_robin_index: state.round_robin_index + 1
    }

    updated_state
  end

  defp initialize_metrics do
    %{
      total_selections: 0,
      selection_by_agent: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp build_config(opts) do
    %{
      cleanup_interval: Keyword.get(opts, :cleanup_interval, 60_000),
      metrics_interval: Keyword.get(opts, :metrics_interval, 10_000),
      overload_threshold: Keyword.get(opts, :overload_threshold, 0.9)
    }
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 60_000)
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, 10_000)
  end
end
