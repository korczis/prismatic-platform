defmodule Prismatic.MCP.Background.CoordinationEngine do
  @moduledoc """
  Intelligent Coordination Engine for MCP multi-agent cooperation.

  Provides background intelligence for coordination with:
  - Session optimization based on historical patterns
  - Predictive workload balancing
  - Autonomous conflict resolution
  - Learning from coordination outcomes

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │               CoordinationEngine Intelligence               │
      │                                                              │
      │  ┌────────────────┐    ┌────────────────┐                  │
      │  │ Pattern        │───▶│ Predictor      │                  │
      │  │ Analyzer       │    │ (Load Balance) │                  │
      │  └────────────────┘    └────────────────┘                  │
      │          │                     │                            │
      │          ▼                     ▼                            │
      │  ┌────────────────┐    ┌────────────────┐                  │
      │  │ Conflict       │    │ Optimizer      │                  │
      │  │ Resolver       │    │ (Sessions)     │                  │
      │  └────────────────┘    └────────────────┘                  │
      │                                                              │
      └─────────────────────────────────────────────────────────────┘

  ## Features

  - **Pattern Learning**: Analyzes coordination patterns for optimization
  - **Workload Prediction**: Predicts optimal instance allocation
  - **Conflict Resolution**: Autonomous resolution with escalation
  - **Session Optimization**: Suggests session configuration improvements

  ## Usage

      # Get optimal instance for task
      {:ok, instance} = CoordinationEngine.suggest_instance(task_profile)

      # Resolve a conflict
      {:ok, resolution} = CoordinationEngine.resolve_conflict(conflict)

      # Get optimization suggestions
      suggestions = CoordinationEngine.get_optimization_suggestions(session_id)

      # Record outcome for learning
      :ok = CoordinationEngine.record_outcome(session_id, :success, metrics)
  """

  use GenServer
  require Logger

  @type instance_id :: String.t()
  @type session_id :: String.t()
  @type task_profile :: map()
  @type conflict :: map()
  @type resolution :: map()

  # Learning window in seconds for pattern analysis
  @learning_window_seconds 3600
  @analysis_interval 300_000
  @max_pattern_history 1000

  # Client API

  @doc """
  Starts the Coordination Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Suggests the optimal instance for a task based on learned patterns.

  ## Task Profile

  The task profile should include:
  - `:type` - Task type (e.g., :code_generation, :testing, :review)
  - `:complexity` - Estimated complexity (:low, :medium, :high)
  - `:priority` - Task priority (:high, :normal, :low)
  - `:estimated_duration` - Estimated duration in seconds (optional)

  ## Examples

      {:ok, instance} = CoordinationEngine.suggest_instance(%{
        type: :code_generation,
        complexity: :high,
        priority: :normal
      })
  """
  @spec suggest_instance(task_profile()) :: {:ok, instance_id()} | {:error, term()}
  def suggest_instance(task_profile) do
    GenServer.call(__MODULE__, {:suggest_instance, task_profile}, 30_000)
  end

  @doc """
  Resolves a coordination conflict autonomously.

  ## Conflict Structure

  A conflict should include:
  - `:type` - Conflict type (:resource, :ordering, :state, :task)
  - `:parties` - List of involved instance IDs
  - `:context` - Conflict context/details
  - `:severity` - Severity level (:low, :medium, :high, :critical)

  ## Examples

      {:ok, resolution} = CoordinationEngine.resolve_conflict(%{
        type: :resource,
        parties: ["instance-1", "instance-2"],
        context: %{resource: "file.ex"},
        severity: :medium
      })
  """
  @spec resolve_conflict(conflict()) :: {:ok, resolution()} | {:error, :escalate}
  def resolve_conflict(conflict) do
    GenServer.call(__MODULE__, {:resolve_conflict, conflict}, 30_000)
  end

  @doc """
  Gets optimization suggestions for a session.
  """
  @spec get_optimization_suggestions(session_id()) :: [map()]
  def get_optimization_suggestions(session_id) do
    GenServer.call(__MODULE__, {:get_suggestions, session_id}, 30_000)
  end

  @doc """
  Records a coordination outcome for learning.
  """
  @spec record_outcome(session_id(), atom(), map()) :: :ok
  def record_outcome(session_id, outcome, metrics) do
    GenServer.cast(__MODULE__, {:record_outcome, session_id, outcome, metrics})
  end

  @doc """
  Returns engine statistics and learned patterns.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Registers an instance with its capabilities.
  """
  @spec register_instance(instance_id(), map()) :: :ok
  def register_instance(instance_id, capabilities) do
    GenServer.cast(__MODULE__, {:register_instance, instance_id, capabilities})
  end

  @doc """
  Updates instance load metrics.
  """
  @spec update_instance_load(instance_id(), map()) :: :ok
  def update_instance_load(instance_id, load_metrics) do
    GenServer.cast(__MODULE__, {:update_load, instance_id, load_metrics})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      instances: %{},
      patterns: %{
        task_success: %{},
        instance_performance: %{},
        conflict_resolutions: []
      },
      outcomes: :queue.new(),
      conflicts_resolved: 0,
      suggestions_made: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic pattern analysis
    schedule_analysis()

    Logger.info("[MCP.CoordinationEngine] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:suggest_instance, task_profile}, _from, state) do
    result = do_suggest_instance(state, task_profile)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:resolve_conflict, conflict}, _from, state) do
    {result, state} = do_resolve_conflict(state, conflict)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_suggestions, session_id}, _from, state) do
    suggestions = generate_suggestions(state, session_id)

    updated_state = %{
      state
      | suggestions_made: Map.get(state, :suggestions_made, 0) + length(suggestions)
    }

    {:reply, suggestions, updated_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      instances_tracked: map_size(Map.get(state, :instances, %{})),
      patterns_learned: count_patterns(Map.get(state, :patterns, %{})),
      outcomes_recorded: :queue.len(Map.get(state, :outcomes, :queue.new())),
      conflicts_resolved: Map.get(state, :conflicts_resolved, 0),
      suggestions_made: Map.get(state, :suggestions_made, 0),
      uptime_seconds:
        DateTime.diff(DateTime.utc_now(), Map.get(state, :started_at, DateTime.utc_now()))
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record_outcome, session_id, outcome, metrics}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    outcome_record = %{
      session_id: session_id,
      outcome: outcome,
      metrics: metrics,
      timestamp: now
    }

    # Add to outcomes queue (bounded)
    updated_outcomes = :queue.in(outcome_record, Map.get(state, :outcomes, :queue.new()))

    updated_outcomes =
      if :queue.len(updated_outcomes) > @max_pattern_history do
        {_, q} = :queue.out(updated_outcomes)
        q
      else
        updated_outcomes
      end

    # Update patterns based on outcome
    updated_patterns = update_patterns(Map.get(state, :patterns, %{}), outcome_record)

    :telemetry.execute(
      [:mcp, :coordination, :outcome_recorded],
      %{},
      %{session_id: session_id, outcome: outcome}
    )

    {:noreply, %{state | outcomes: updated_outcomes, patterns: updated_patterns}}
  end

  @impl true
  def handle_cast({:register_instance, instance_id, capabilities}, state) do
    instance = %{
      id: instance_id,
      capabilities: capabilities,
      load: %{cpu: 0.0, memory: 0.0, active_tasks: 0},
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      performance_score: 1.0
    }

    updated_instances = Map.put(Map.get(state, :instances, %{}), instance_id, instance)

    Logger.debug("[MCP.CoordinationEngine] Registered instance: #{instance_id}")

    {:noreply, %{state | instances: updated_instances}}
  end

  @impl true
  def handle_cast({:update_load, instance_id, load_metrics}, state) do
    updated_instances =
      Map.update(Map.get(state, :instances, %{}), instance_id, nil, fn instance ->
        if instance do
          current_load = Map.get(instance, :load, %{})

          %{
            instance
            | load: Map.merge(current_load, load_metrics),
              last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end
      end)
      |> Map.reject(fn {_, v} -> is_nil(v) end)

    {:noreply, %{state | instances: updated_instances}}
  end

  @impl true
  def handle_info(:analyze_patterns, state) do
    state = analyze_and_optimize(state)
    schedule_analysis()
    {:noreply, state}
  end

  # Private Functions - Instance Suggestion

  defp do_suggest_instance(state, task_profile) do
    available_instances =
      Map.get(state, :instances, %{})
      |> Enum.filter(fn {_, inst} -> instance_available?(inst) end)

    case available_instances do
      [] ->
        {:error, :no_available_instances}

      instances ->
        # Score each instance based on task fit and current load
        scored =
          instances
          |> Enum.map(fn {id, inst} ->
            score = calculate_instance_score(inst, task_profile, Map.get(state, :patterns, %{}))
            {id, score}
          end)
          |> Enum.sort_by(fn {_, score} -> score end, :desc)

        case scored do
          [{best_id, _score} | _] ->
            task_type = Map.get(task_profile, :type, :unknown)

            Logger.debug(
              "[MCP.CoordinationEngine] Suggested instance: #{best_id} for task type: #{task_type}"
            )

            {:ok, best_id}

          [] ->
            {:error, :no_suitable_instance}
        end
    end
  end

  defp instance_available?(instance) do
    # Consider instance available if load is below threshold
    load = Map.get(instance, :load, %{})

    Map.get(load, :active_tasks, 0) < 10 &&
      Map.get(load, :cpu, 0.0) < 0.9 &&
      Map.get(load, :memory, 0.0) < 0.9
  end

  defp calculate_instance_score(instance, task_profile, patterns) do
    # Base score from performance history
    base_score = Map.get(instance, :performance_score, 1.0)

    # Capability match bonus
    capabilities = Map.get(instance, :capabilities, %{})
    task_type = Map.get(task_profile, :type)

    capability_bonus =
      if task_type in Map.get(capabilities, :specialties, []) do
        0.3
      else
        0.0
      end

    # Load penalty
    load = Map.get(instance, :load, %{})
    load_penalty = (Map.get(load, :cpu, 0.0) + Map.get(load, :memory, 0.0)) / 4

    # Historical success rate for this task type
    instance_id = Map.get(instance, :id)
    profile_task_type = Map.get(task_profile, :type)

    historical_bonus =
      case get_in(patterns, [:task_success, {instance_id, profile_task_type}]) do
        nil -> 0.0
        %{success_rate: rate} -> rate * 0.2
      end

    base_score + capability_bonus - load_penalty + historical_bonus
  end

  # Private Functions - Conflict Resolution

  defp do_resolve_conflict(state, conflict) do
    conflict_type = Map.get(conflict, :type)

    resolution =
      case conflict_type do
        :resource ->
          resolve_resource_conflict(conflict)

        :ordering ->
          resolve_ordering_conflict(conflict)

        :state ->
          resolve_state_conflict(conflict)

        :task ->
          resolve_task_conflict(conflict)

        _ ->
          {:error, :unknown_conflict_type}
      end

    case resolution do
      {:ok, res} ->
        # Record resolution for learning
        updated_patterns = record_resolution(Map.get(state, :patterns, %{}), conflict, res)

        updated_state = %{
          state
          | patterns: updated_patterns,
            conflicts_resolved: Map.get(state, :conflicts_resolved, 0) + 1
        }

        res_strategy = Map.get(res, :strategy)

        :telemetry.execute(
          [:mcp, :coordination, :conflict_resolved],
          %{},
          %{type: conflict_type, strategy: res_strategy}
        )

        Logger.info(
          "[MCP.CoordinationEngine] Resolved #{conflict_type} conflict with strategy: #{res_strategy}"
        )

        {{:ok, res}, updated_state}

      {:error, :escalate} ->
        # Conflict too complex for autonomous resolution
        Logger.warning(
          "[MCP.CoordinationEngine] Escalating #{conflict_type} conflict to human intervention"
        )

        {{:error, :escalate}, state}
    end
  end

  defp resolve_resource_conflict(conflict) do
    # Simple priority-based resolution
    severity = Map.get(conflict, :severity)
    parties = Map.get(conflict, :parties, [])

    case severity do
      :critical ->
        {:error, :escalate}

      _ ->
        # First party gets priority (FIFO)
        winner = List.first(parties)

        {:ok,
         %{
           strategy: :priority_fifo,
           winner: winner,
           action: :grant_exclusive,
           compensation: Enum.reject(parties, &(&1 == winner))
         }}
    end
  end

  defp resolve_ordering_conflict(conflict) do
    # Dependency-based ordering
    parties = Map.get(conflict, :parties, [])

    {:ok,
     %{
       strategy: :dependency_order,
       ordered_parties: parties,
       action: :reorder_execution
     }}
  end

  defp resolve_state_conflict(_conflict) do
    # Last-write-wins with merge attempt
    {:ok,
     %{
       strategy: :last_write_wins,
       action: :merge_states,
       merge_policy: :deep_merge
     }}
  end

  defp resolve_task_conflict(conflict) do
    severity = Map.get(conflict, :severity)

    case severity do
      sev when sev in [:high, :critical] ->
        {:error, :escalate}

      _ ->
        {:ok,
         %{
           strategy: :redistribute,
           action: :reassign_tasks,
           distribution: :round_robin
         }}
    end
  end

  defp record_resolution(patterns, conflict, resolution) do
    resolution_record = %{
      conflict_type: Map.get(conflict, :type),
      severity: Map.get(conflict, :severity),
      strategy: Map.get(resolution, :strategy),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    conflict_resolutions = Map.get(patterns, :conflict_resolutions, [])

    updated_resolutions =
      [resolution_record | conflict_resolutions]
      |> Enum.take(100)

    Map.put(patterns, :conflict_resolutions, updated_resolutions)
  end

  # Private Functions - Suggestions

  defp generate_suggestions(state, _session_id) do
    suggestions = []

    # Check for load imbalance
    suggestions =
      if load_imbalanced?(Map.get(state, :instances, %{})) do
        [
          %{type: :load_balance, message: "Consider redistributing tasks across instances"}
          | suggestions
        ]
      else
        suggestions
      end

    # Check for underutilized instances
    underutilized = find_underutilized(Map.get(state, :instances, %{}))

    suggestions =
      if underutilized != [] do
        [
          %{
            type: :utilize_instances,
            message: "Instances #{inspect(underutilized)} are underutilized",
            instances: underutilized
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  defp load_imbalanced?(instances) when map_size(instances) < 2, do: false

  defp load_imbalanced?(instances) do
    loads =
      Enum.map(instances, fn {_, inst} ->
        load = Map.get(inst, :load, %{})
        Map.get(load, :active_tasks, 0)
      end)

    max_load = Enum.max(loads)
    min_load = Enum.min(loads)
    max_load - min_load > 5
  end

  defp find_underutilized(instances) do
    instances
    |> Enum.filter(fn {_, inst} ->
      load = Map.get(inst, :load, %{})
      Map.get(load, :active_tasks, 0) == 0 && Map.get(load, :cpu, 0.0) < 0.1
    end)
    |> Enum.map(fn {id, _} -> id end)
  end

  # Private Functions - Pattern Learning

  defp update_patterns(patterns, outcome_record) do
    # Update task success patterns
    metrics = Map.get(outcome_record, :metrics, %{})
    metrics_instance_id = Map.get(metrics, :instance_id)
    metrics_task_type = Map.get(metrics, :task_type)
    task_key = {metrics_instance_id, metrics_task_type}

    task_success = Map.get(patterns, :task_success, %{})

    updated_task_success =
      Map.update(task_success, task_key, initial_stats(outcome_record), fn stats ->
        update_stats(stats, outcome_record)
      end)

    # Update instance performance
    instance_id = Map.get(metrics, :instance_id)

    instance_performance = Map.get(patterns, :instance_performance, %{})

    updated_performance =
      if instance_id do
        Map.update(instance_performance, instance_id, %{score: 1.0, samples: 0}, fn perf ->
          outcome = Map.get(outcome_record, :outcome)
          score_delta = if outcome == :success, do: 0.01, else: -0.02
          perf_score = Map.get(perf, :score, 1.0)
          perf_samples = Map.get(perf, :samples, 0)
          new_score = max(0.1, min(2.0, perf_score + score_delta))
          %{score: new_score, samples: perf_samples + 1}
        end)
      else
        instance_performance
      end

    %{patterns | task_success: updated_task_success, instance_performance: updated_performance}
  end

  defp initial_stats(outcome_record) do
    outcome = Map.get(outcome_record, :outcome)
    metrics = Map.get(outcome_record, :metrics, %{})

    %{
      success_count: if(outcome == :success, do: 1, else: 0),
      failure_count: if(outcome == :success, do: 0, else: 1),
      total_count: 1,
      success_rate: if(outcome == :success, do: 1.0, else: 0.0),
      avg_duration: Map.get(metrics, :duration, 0)
    }
  end

  defp update_stats(stats, outcome_record) do
    outcome = Map.get(outcome_record, :outcome)
    success_count = Map.get(stats, :success_count, 0)
    failure_count = Map.get(stats, :failure_count, 0)
    total_count = Map.get(stats, :total_count, 0)

    new_success = if outcome == :success, do: success_count + 1, else: success_count
    new_failure = if outcome == :success, do: failure_count, else: failure_count + 1
    new_total = total_count + 1

    %{
      stats
      | success_count: new_success,
        failure_count: new_failure,
        total_count: new_total,
        success_rate: new_success / new_total
    }
  end

  defp analyze_and_optimize(state) do
    # Periodic analysis for pattern optimization
    # Filter outcomes within learning window
    now = DateTime.utc_now()
    cutoff = DateTime.add(now, -@learning_window_seconds, :second)

    outcomes = Map.get(state, :outcomes, :queue.new())

    recent_outcomes =
      outcomes
      |> :queue.to_list()
      |> Enum.filter(fn o ->
        timestamp = Map.get(o, :timestamp)
        timestamp && DateTime.compare(timestamp, cutoff) == :gt
      end)

    Logger.debug(
      "[MCP.CoordinationEngine] Running pattern analysis (#{length(recent_outcomes)} recent outcomes)"
    )

    state
  end

  defp count_patterns(patterns) do
    task_success = Map.get(patterns, :task_success, %{})
    instance_performance = Map.get(patterns, :instance_performance, %{})
    conflict_resolutions = Map.get(patterns, :conflict_resolutions, [])

    map_size(task_success) +
      map_size(instance_performance) +
      length(conflict_resolutions)
  end

  defp schedule_analysis do
    Process.send_after(self(), :analyze_patterns, @analysis_interval)
  end
end
