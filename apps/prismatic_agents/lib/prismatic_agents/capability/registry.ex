defmodule PrismaticAgents.Capability.Registry do
  @moduledoc """
  ETS-backed capability registry for agent discovery.

  Provides fast capability lookups with:
  - O(1) agent capability retrieval
  - Indexed capability search by domain/action
  - Performance metrics tracking
  - Circuit breaker pattern for unhealthy agents

  ## Architecture

  Uses three ETS tables:
  - `:agent_capabilities` - Maps agent_id to list of capabilities
  - `:capability_index` - Indexes capabilities by domain:action for fast lookup
  - `:capability_performance_metrics` - Tracks agent performance statistics

  ## Usage

      # Register agent capabilities
      Registry.register_agent(:osint_investigator, [
        Capability.new!(%{domain: :osint, action: :investigate}),
        Capability.new!(%{domain: :osint, action: :report})
      ])

      # Find agents for a task
      Registry.find_agents_for_task(%{domain: :osint, action: :investigate})
      #=> [{:osint_investigator, 0.95, [%Capability{}]}]
  """

  use GenServer

  alias PrismaticAgents.Capability

  require Logger

  @type agent_id :: atom() | String.t()
  @type score :: float()
  @type agent_match :: {agent_id(), score(), [Capability.t()]}

  @agent_capabilities_table :prismatic_agent_capabilities
  @capability_index_table :prismatic_capability_index
  @performance_metrics_table :prismatic_capability_performance_metrics

  @circuit_breaker_threshold 5
  @circuit_breaker_reset_ms 30_000

  # Client API

  @doc """
  Starts the capability registry.
  """
  @impl true
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers an agent with its capabilities.

  ## Parameters

  - `agent_id` - Unique identifier for the agent
  - `capabilities` - List of Capability structs

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec register_agent(agent_id(), [Capability.t()]) :: :ok | {:error, term()}
  def register_agent(agent_id, capabilities) when is_list(capabilities) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, capabilities}, 5_000)
  end

  @doc """
  Unregisters an agent and removes all its capabilities.
  """
  @spec unregister_agent(agent_id()) :: :ok
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 5_000)
  end

  @doc """
  Gets all capabilities for an agent.
  """
  @spec get_agent_capabilities(agent_id()) :: {:ok, [Capability.t()]} | {:error, :not_found}
  def get_agent_capabilities(agent_id) do
    case :ets.lookup(@agent_capabilities_table, agent_id) do
      [{^agent_id, capabilities}] -> {:ok, capabilities}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Finds agents that can handle a given task.

  Returns a list of {agent_id, score, matching_capabilities} tuples
  sorted by score (highest first).

  ## Options

  - `:limit` - Maximum number of results (default: 10)
  - `:min_score` - Minimum match score (default: 0.0)
  - `:exclude_unhealthy` - Exclude agents with open circuit breakers (default: true)
  """
  @spec find_agents_for_task(map(), keyword()) :: [agent_match()]
  def find_agents_for_task(task, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    min_score = Keyword.get(opts, :min_score, 0.0)
    exclude_unhealthy = Keyword.get(opts, :exclude_unhealthy, true)

    # First try indexed lookup by domain:action
    candidate_agents = find_candidates_by_index(task)

    candidate_agents
    |> Enum.map(fn agent_id -> score_agent_for_task(agent_id, task) end)
    |> Enum.filter(fn {_, score, _} -> score >= min_score end)
    |> maybe_filter_unhealthy(exclude_unhealthy)
    |> Enum.sort_by(fn {_, score, _} -> score end, :desc)
    |> Enum.take(limit)
  end

  @doc """
  Gets all registered agents.
  """
  @spec list_agents() :: [agent_id()]
  def list_agents do
    :ets.foldl(fn {agent_id, _}, acc -> [agent_id | acc] end, [], @agent_capabilities_table)
  end

  @doc """
  Updates performance metrics for an agent.
  """
  @spec update_performance_metrics(agent_id(), :success | :failure, non_neg_integer()) :: :ok
  def update_performance_metrics(agent_id, result, latency_ms) do
    GenServer.cast(__MODULE__, {:update_metrics, agent_id, result, latency_ms})
  end

  @doc """
  Gets performance metrics for an agent.
  """
  @spec get_performance_metrics(agent_id()) :: {:ok, map()} | {:error, :not_found}
  def get_performance_metrics(agent_id) do
    case :ets.lookup(@performance_metrics_table, agent_id) do
      [{^agent_id, metrics}] -> {:ok, metrics}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Checks if an agent's circuit breaker is open.
  """
  @spec circuit_breaker_open?(agent_id()) :: boolean()
  def circuit_breaker_open?(agent_id) do
    case get_performance_metrics(agent_id) do
      {:ok, metrics} ->
        consecutive_failures = Map.get(metrics, :consecutive_failures, 0)
        last_failure = Map.get(metrics, :last_failure_at)

        if consecutive_failures >= @circuit_breaker_threshold do
          # Check if reset period has passed
          if last_failure && DateTime.diff(DateTime.utc_now(), last_failure, :millisecond) < @circuit_breaker_reset_ms do
            true
          else
            false
          end
        else
          false
        end

      {:error, :not_found} ->
        false
    end
  end

  @doc """
  Returns registry statistics.
  """
  @spec stats() :: map()
  def stats do
    %{
      total_agents: :ets.info(@agent_capabilities_table, :size),
      total_index_entries: :ets.info(@capability_index_table, :size),
      total_metrics_entries: :ets.info(@performance_metrics_table, :size)
    }
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables with concurrent access (handle already existing tables)
    ensure_ets_table(@agent_capabilities_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    ensure_ets_table(@capability_index_table, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    ensure_ets_table(@performance_metrics_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("[CapabilityRegistry] Started with ETS tables initialized")

    {:ok, %{}}
  end

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, opts)

      _tid ->
        # Table already exists, clear it for fresh state
        :ets.delete_all_objects(name)
        name
    end
  end

  @impl true
  def handle_call({:register_agent, agent_id, capabilities}, _from, state) do
    # Validate all capabilities
    valid_capabilities =
      Enum.filter(capabilities, fn
        %Capability{} -> true
        _ -> false
      end)

    # Store in agent table
    :ets.insert(@agent_capabilities_table, {agent_id, valid_capabilities})

    # Index by domain:action
    Enum.each(valid_capabilities, fn capability ->
      index_key = Capability.capability_id(capability)
      :ets.insert(@capability_index_table, {index_key, agent_id})
    end)

    # Initialize performance metrics
    :ets.insert(@performance_metrics_table, {
      agent_id,
      %{
        total_executions: 0,
        success_count: 0,
        failure_count: 0,
        consecutive_failures: 0,
        avg_latency_ms: 0,
        last_execution_at: nil,
        last_failure_at: nil,
        registered_at: DateTime.utc_now()
      }
    })

    Logger.debug("[CapabilityRegistry] Registered agent #{inspect(agent_id)} with #{length(valid_capabilities)} capabilities")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    # Get capabilities to clean up index
    case :ets.lookup(@agent_capabilities_table, agent_id) do
      [{^agent_id, capabilities}] ->
        # Remove from index
        Enum.each(capabilities, fn capability ->
          index_key = Capability.capability_id(capability)
          :ets.delete_object(@capability_index_table, {index_key, agent_id})
        end)

      [] ->
        :ok
    end

    # Remove from all tables
    :ets.delete(@agent_capabilities_table, agent_id)
    :ets.delete(@performance_metrics_table, agent_id)

    Logger.debug("[CapabilityRegistry] Unregistered agent #{inspect(agent_id)}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:update_metrics, agent_id, result, latency_ms}, state) do
    now = DateTime.utc_now()

    case :ets.lookup(@performance_metrics_table, agent_id) do
      [{^agent_id, metrics}] ->
        updated_metrics =
          metrics
          |> Map.update(:total_executions, 1, &(&1 + 1))
          |> update_result_metrics(result, now)
          |> update_latency_metrics(latency_ms)
          |> Map.put(:last_execution_at, now)

        :ets.insert(@performance_metrics_table, {agent_id, updated_metrics})

      [] ->
        # Agent not registered, ignore
        :ok
    end

    {:noreply, state}
  end

  # Private Functions

  defp find_candidates_by_index(task) do
    domain = Map.get(task, :domain)
    action = Map.get(task, :action)

    cond do
      domain && action ->
        # Exact match lookup
        index_key = "#{domain}:#{action}"

        :ets.lookup(@capability_index_table, index_key)
        |> Enum.map(fn {_, agent_id} -> agent_id end)
        |> Enum.uniq()

      domain ->
        # Scan for domain matches
        :ets.foldl(
          fn {key, agent_id}, acc ->
            if String.starts_with?(key, "#{domain}:"), do: [agent_id | acc], else: acc
          end,
          [],
          @capability_index_table
        )
        |> Enum.uniq()

      true ->
        # Return all agents
        list_agents()
    end
  end

  defp score_agent_for_task(agent_id, task) do
    case get_agent_capabilities(agent_id) do
      {:ok, capabilities} ->
        matching_capabilities =
          capabilities
          |> Enum.filter(&Capability.matches?(&1, task))

        best_score =
          matching_capabilities
          |> Enum.map(&Capability.match_score(&1, task))
          |> Enum.max(fn -> 0.0 end)

        # Adjust score based on performance metrics
        adjusted_score = adjust_score_by_performance(agent_id, best_score)

        {agent_id, adjusted_score, matching_capabilities}

      {:error, :not_found} ->
        {agent_id, 0.0, []}
    end
  end

  defp adjust_score_by_performance(agent_id, base_score) do
    case get_performance_metrics(agent_id) do
      {:ok, metrics} ->
        total = Map.get(metrics, :total_executions, 0)

        if total > 0 do
          success_rate = Map.get(metrics, :success_count, 0) / total
          latency_penalty = calculate_latency_penalty(metrics)

          # Blend base score with performance
          base_score * 0.7 + success_rate * 0.2 - latency_penalty * 0.1
        else
          base_score
        end

      {:error, :not_found} ->
        base_score
    end
  end

  defp calculate_latency_penalty(metrics) do
    avg_latency = Map.get(metrics, :avg_latency_ms, 0)

    cond do
      avg_latency < 100 -> 0.0
      avg_latency < 500 -> 0.1
      avg_latency < 1000 -> 0.2
      avg_latency < 5000 -> 0.4
      true -> 0.6
    end
  end

  defp maybe_filter_unhealthy(agents, false), do: agents

  defp maybe_filter_unhealthy(agents, true) do
    Enum.filter(agents, fn {agent_id, _, _} ->
      not circuit_breaker_open?(agent_id)
    end)
  end

  defp update_result_metrics(metrics, :success, _now) do
    metrics
    |> Map.update(:success_count, 1, &(&1 + 1))
    |> Map.put(:consecutive_failures, 0)
  end

  defp update_result_metrics(metrics, :failure, now) do
    metrics
    |> Map.update(:failure_count, 1, &(&1 + 1))
    |> Map.update(:consecutive_failures, 1, &(&1 + 1))
    |> Map.put(:last_failure_at, now)
  end

  defp update_latency_metrics(metrics, latency_ms) do
    current_avg = Map.get(metrics, :avg_latency_ms, 0)
    total = Map.get(metrics, :total_executions, 1)

    # Rolling average
    new_avg = (current_avg * (total - 1) + latency_ms) / total

    Map.put(metrics, :avg_latency_ms, new_avg)
  end
end
