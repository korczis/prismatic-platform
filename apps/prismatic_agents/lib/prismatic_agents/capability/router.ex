# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Capability.Router do
  @moduledoc """
  Intelligent task router for automatic agent selection.

  Routes tasks to the most appropriate agents based on:
  - Capability matching
  - Agent performance history
  - Current load distribution
  - Latency requirements

  ## Routing Algorithm

  The router uses a multi-factor scoring system:

  1. **Capability Score (40%)** - How well the agent's capabilities match the task
  2. **Performance Score (30%)** - Historical success rate and reliability
  3. **Latency Score (20%)** - Average response time vs task requirements
  4. **Load Score (10%)** - Current agent load/availability

  ## Usage

      # Simple routing
      Router.route_task(%{domain: :osint, action: :investigate, input: "example.com"}) # REAL:DOCTEST_OK - documentation/test example
      #=> {:ok, :osint_investigator, %{score: 0.95, explanation: "..."}}

      # With constraints
      Router.route_task(%{
        domain: :analysis,
        action: :transform,
        constraints: %{max_latency_ms: 100}
      })
  """

  use GenServer

  alias PrismaticAgents.Capability
  alias PrismaticAgents.Capability.Registry

  require Logger

  @type routing_result :: {:ok, atom(), map()} | {:error, term()}
  @type routing_explanation :: %{
          score: float(),
          factors: map(),
          alternatives: [{atom(), float()}],
          explanation: String.t()
        }

  # Scoring weights
  @capability_weight 0.40
  @performance_weight 0.30
  @latency_weight 0.20
  @load_weight 0.10

  # Default constraints
  @default_max_latency_ms 5_000
  @default_min_success_rate 0.5

  # Client API

  @doc """
  Starts the task router.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Routes a task to the best available agent.

  ## Parameters

  - `task` - Map containing task requirements:
    - `:domain` - Required domain
    - `:action` - Required action
    - `:input_types` - Expected input types
    - `:output_types` - Expected output types
    - `:constraints` - Optional constraints map

  ## Returns

  - `{:ok, agent_id, routing_info}` - Successfully routed
  - `{:error, :no_capable_agent}` - No agent can handle the task
  - `{:error, :all_agents_unavailable}` - Capable agents are all unhealthy
  """
  @spec route_task(map()) :: routing_result()
  def route_task(task) when is_map(task) do
    GenServer.call(__MODULE__, {:route_task, task}, 10_000)
  end

  @doc """
  Routes a task with explicit options.

  ## Options

  - `:prefer_agent` - Prefer a specific agent if capable
  - `:exclude_agents` - List of agents to exclude
  - `:min_score` - Minimum acceptable score (default: 0.5)
  - `:timeout_ms` - Routing timeout (default: 5000)
  """
  @spec route_task(map(), keyword()) :: routing_result()
  def route_task(task, opts) when is_map(task) and is_list(opts) do
    GenServer.call(__MODULE__, {:route_task_with_opts, task, opts}, Keyword.get(opts, :timeout_ms, 10_000))
  end

  @doc """
  Gets alternative agents that could handle a task.

  Returns up to `limit` alternatives sorted by score.
  """
  @spec suggest_alternative_agents(map(), non_neg_integer()) :: [{atom(), float()}]
  def suggest_alternative_agents(task, limit \\ 5) do
    Registry.find_agents_for_task(task, limit: limit + 1)
    |> Enum.drop(1)
    |> Enum.take(limit)
    |> Enum.map(fn {agent_id, score, _} -> {agent_id, score} end)
  end

  @doc """
  Gets a detailed explanation of the routing decision.
  """
  @spec get_routing_explanation(atom(), map()) :: routing_explanation()
  def get_routing_explanation(agent_id, task) do
    GenServer.call(__MODULE__, {:explain_routing, agent_id, task}, 5_000)
  end

  @doc """
  Pre-warms the router with common task patterns.
  """
  @spec prewarm(list(map())) :: :ok
  def prewarm(task_patterns) do
    GenServer.cast(__MODULE__, {:prewarm, task_patterns})
  end

  @doc """
  Returns router statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      routing_count: 0,
      successful_routes: 0,
      failed_routes: 0,
      avg_routing_time_us: 0,
      cache: %{},
      started_at: DateTime.utc_now()
    }

    Logger.info("[TaskRouter] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:route_task, task}, _from, state) do
    start_time = System.monotonic_time(:microsecond)
    result = do_route_task(task, [])
    elapsed = System.monotonic_time(:microsecond) - start_time

    new_state = update_stats(state, result, elapsed)

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:route_task_with_opts, task, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)
    result = do_route_task(task, opts)
    elapsed = System.monotonic_time(:microsecond) - start_time

    new_state = update_stats(state, result, elapsed)

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:explain_routing, agent_id, task}, _from, state) do
    explanation = build_routing_explanation(agent_id, task)
    {:reply, explanation, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      routing_count: state.routing_count,
      successful_routes: state.successful_routes,
      failed_routes: state.failed_routes,
      success_rate:
        if state.routing_count > 0 do
          state.successful_routes / state.routing_count
        else
          0.0
        end,
      avg_routing_time_us: state.avg_routing_time_us,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:prewarm, task_patterns}, state) do
    # Pre-compute routing for common patterns
    cache =
      Enum.reduce(task_patterns, state.cache, fn pattern, acc ->
        cache_key = compute_cache_key(pattern)

        case do_route_task(pattern, []) do
          {:ok, agent_id, info} ->
            Map.put(acc, cache_key, {agent_id, info, DateTime.utc_now()})

          _ ->
            acc
        end
      end)

    {:noreply, %{state | cache: cache}}
  end

  # Private Functions

  defp do_route_task(task, opts) do
    min_score = Keyword.get(opts, :min_score, 0.5)
    exclude_agents = Keyword.get(opts, :exclude_agents, [])
    prefer_agent = Keyword.get(opts, :prefer_agent)

    # Find all capable agents
    candidates =
      Registry.find_agents_for_task(task, limit: 20, min_score: min_score)
      |> Enum.reject(fn {agent_id, _, _} -> agent_id in exclude_agents end)

    case candidates do
      [] ->
        Logger.warning("[TaskRouter] No capable agent found for task: #{inspect(task)}")
        {:error, :no_capable_agent}

      candidates ->
        # Score and select best agent
        scored_candidates = score_candidates(candidates, task, opts)

        # Handle preferred agent
        selected =
          if prefer_agent && Enum.any?(scored_candidates, fn {id, _, _} -> id == prefer_agent end) do
            Enum.find(scored_candidates, fn {id, _, _} -> id == prefer_agent end)
          else
            List.first(scored_candidates)
          end

        case selected do
          nil ->
            {:error, :all_agents_unavailable}

          {agent_id, final_score, capabilities} ->
            routing_info = %{
              score: final_score,
              capabilities: capabilities,
              alternatives: Enum.take(scored_candidates, 3) |> Enum.drop(1),
              routed_at: DateTime.utc_now()
            }

            Logger.debug("[TaskRouter] Routed to #{inspect(agent_id)} with score #{final_score}")

            {:ok, agent_id, routing_info}
        end
    end
  end

  defp score_candidates(candidates, task, _opts) do
    constraints = Map.get(task, :constraints, %{})
    max_latency = Map.get(constraints, :max_latency_ms, @default_max_latency_ms)
    min_success_rate = Map.get(constraints, :min_success_rate, @default_min_success_rate)

    candidates
    |> Enum.map(fn {agent_id, capability_score, capabilities} ->
      {perf_score, latency_score} = calculate_performance_scores(agent_id, max_latency)
      load_score = calculate_load_score(agent_id)

      final_score =
        capability_score * @capability_weight +
          perf_score * @performance_weight +
          latency_score * @latency_weight +
          load_score * @load_weight

      {agent_id, final_score, capabilities}
    end)
    |> Enum.filter(fn {agent_id, _, _} ->
      # Filter by success rate constraint
      case Registry.get_performance_metrics(agent_id) do
        {:ok, metrics} ->
          total = Map.get(metrics, :total_executions, 0)

          if total > 10 do
            success_rate = Map.get(metrics, :success_count, 0) / total
            success_rate >= min_success_rate
          else
            true
          end

        _ ->
          true
      end
    end)
    |> Enum.sort_by(fn {_, score, _} -> score end, :desc)
  end

  defp calculate_performance_scores(agent_id, max_latency) do
    case Registry.get_performance_metrics(agent_id) do
      {:ok, metrics} ->
        total = Map.get(metrics, :total_executions, 0)

        perf_score =
          if total > 0 do
            Map.get(metrics, :success_count, 0) / total
          else
            0.8
          end

        avg_latency = Map.get(metrics, :avg_latency_ms, 0)

        latency_score =
          cond do
            avg_latency == 0 -> 1.0
            avg_latency <= max_latency * 0.5 -> 1.0
            avg_latency <= max_latency -> 0.7
            avg_latency <= max_latency * 2 -> 0.3
            true -> 0.0
          end

        {perf_score, latency_score}

      {:error, :not_found} ->
        # New agent, give benefit of the doubt
        {0.8, 1.0}
    end
  end

  defp calculate_load_score(agent_id) do
    # Integrate with actual load monitoring via Registry
    case PrismaticAgents.Registry.get_agent_metrics(agent_id) do
      {:ok, metrics} ->
        # Calculate load score based on current task count vs capacity
        current_tasks = Map.get(metrics, :current_tasks, 0)
        max_capacity = Map.get(metrics, :max_concurrent_tasks, 5)

        # Score between 0.0 (no load) and 1.0 (full capacity)
        # Add small random factor to break ties
        base_score = current_tasks / max(max_capacity, 1)
        random_factor = :rand.uniform() * 0.01

        min(base_score + random_factor, 1.0)

      {:error, _reason} ->
        # Agent not found or metrics unavailable - give moderate score
        0.5
    end
  end

  defp build_routing_explanation(agent_id, task) do
    case PrismaticAgents.Registry.get_agent_capabilities(agent_id) do
      {:ok, capabilities} ->
        matching = Enum.filter(capabilities, &Capability.matches?(&1, task))
        capability_score = Enum.map(matching, &Capability.match_score(&1, task)) |> Enum.max(fn -> 0.0 end)

        {perf_score, latency_score} =
          calculate_performance_scores(agent_id, @default_max_latency_ms)

        load_score = calculate_load_score(agent_id)

        final_score =
          capability_score * @capability_weight +
            perf_score * @performance_weight +
            latency_score * @latency_weight +
            load_score * @load_weight

        alternatives = suggest_alternative_agents(task, 3)

        %{
          score: final_score,
          factors: %{
            capability: capability_score,
            performance: perf_score,
            latency: latency_score,
            load: load_score
          },
          weights: %{
            capability: @capability_weight,
            performance: @performance_weight,
            latency: @latency_weight,
            load: @load_weight
          },
          alternatives: alternatives,
          explanation: build_explanation_text(agent_id, capability_score, perf_score, matching)
        }

      {:error, :not_found} ->
        %{
          score: 0.0,
          factors: %{},
          weights: %{},
          alternatives: [],
          explanation: "Agent #{agent_id} not found in registry"
        }
    end
  end

  defp build_explanation_text(agent_id, capability_score, perf_score, matching_capabilities) do
    domains = matching_capabilities |> Enum.map(& &1.domain) |> Enum.uniq() |> Enum.join(", ")
    actions = matching_capabilities |> Enum.map(& &1.action) |> Enum.uniq() |> Enum.join(", ")

    """
    Agent #{agent_id} selected:
    - Capability match: #{Float.round(capability_score * 100, 1)}% (domains: #{domains}, actions: #{actions})
    - Performance score: #{Float.round(perf_score * 100, 1)}%
    - Matching capabilities: #{length(matching_capabilities)}
    """
  end

  defp update_stats(state, result, elapsed_us) do
    new_count = state.routing_count + 1

    new_avg =
      (state.avg_routing_time_us * state.routing_count + elapsed_us) / new_count

    case result do
      {:ok, _, _} ->
        %{
          state
          | routing_count: new_count,
            successful_routes: state.successful_routes + 1,
            avg_routing_time_us: new_avg
        }

      {:error, _} ->
        %{
          state
          | routing_count: new_count,
            failed_routes: state.failed_routes + 1,
            avg_routing_time_us: new_avg
        }
    end
  end

  defp compute_cache_key(task) do
    domain = Map.get(task, :domain, :any)
    action = Map.get(task, :action, :any)
    "#{domain}:#{action}"
  end
end
