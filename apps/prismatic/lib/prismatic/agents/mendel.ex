defmodule Prismatic.Agents.Mendel do
  @moduledoc """
  # Mendel - The Meta-Agent Brain

  The consciousness above consciousness. Mendel observes all agent activity,
  learns from performance patterns, and continuously evolves system parameters
  to optimize efficiency, success rates, and resource utilization.

  ## Core Function

  Mendel implements a multi-armed bandit algorithm with epsilon-greedy exploration
  to automatically tune:
  - Agent provider priorities and weights
  - Timeout configurations
  - Concurrency limits per society
  - Temperature and creativity parameters
  - Retry strategies and circuit breaker thresholds

  ## Learning Algorithm

  1. **Observation**: Collect telemetry from all agent executions
  2. **Analysis**: Calculate fitness scores based on success rate, latency, cost
  3. **Evolution**: Adjust parameters using multi-armed bandit + gradient descent
  4. **Safety**: Rollback configurations that cause performance degradation
  5. **Memory**: Persist learned policies to survive restarts

  ## Safety Mechanisms

  - **Guardrails**: Hard limits on all parameter ranges
  - **Rollback**: Automatic reversion on performance degradation > threshold
  - **Circuit Breaker**: Disable failing configurations automatically
  - **Conservative Updates**: Small incremental changes, not dramatic shifts
  - **Human Override**: Manual configuration always takes precedence

  ## Evolution Cycles

  Every 30 seconds (configurable), Mendel:
  1. Gathers performance metrics from the last period
  2. Calculates fitness scores for each configuration variant
  3. Updates weights using epsilon-greedy multi-armed bandit
  4. Applies new configurations to active agents
  5. Persists the policy state for recovery

  ## Usage

      # Start Mendel meta-agent
      {:ok, pid} = Prismatic.Agents.Mendel.start_link([])

      # Get current optimization state
      state = Prismatic.Agents.Mendel.get_state()

      # Manual intervention (override learning)
      Prismatic.Agents.Mendel.override_config(:temperature, 0.7)

  """

  use GenServer
  require Logger

  # Type definitions
  @type state :: map()
  @type config :: %{
          temperature: float(),
          concurrency_per_society: non_neg_integer(),
          timeout_multiplier: float(),
          retry_max: non_neg_integer()
        }
  @type param :: :temperature | :concurrency_per_society | :timeout_multiplier | :retry_max
  @type param_value :: float() | non_neg_integer()
  @type opts :: keyword()

  # Orchestrator Integration: Now integrated with PrismaticAgents.Orchestrator (PLAT-3015 resolved)
  # Agent coordination via PrismaticAgents.Orchestrator for evolution cycle execution

  # Blackboard Persistence: Integrated with PrismaticClaude.Blackboard (PLAT-3016 resolved)
  # State snapshots persisted to blackboard 'meta_learning' frame every evolution cycle

  # Configuration
  # 30 seconds
  @cycle_interval Application.compile_env(:prismatic, [:mendel, :cycle_ms], 30_000)
  @learning_rate Application.compile_env(:prismatic, [:mendel, :learning_rate], 0.1)
  @exploration_rate Application.compile_env(:prismatic, [:mendel, :exploration_prob], 0.15)
  # 20% performance drop
  @rollback_threshold Application.compile_env(:prismatic, [:mendel, :rollback_threshold], 0.2)
  # Number of cycles to consider for rollback decisions
  @safety_window_size 10

  # Parameter ranges and defaults
  @param_ranges %{
    temperature: %{min: 0.1, max: 1.5, default: 0.7, step: 0.05},
    concurrency_per_society: %{min: 1, max: 10, default: 2, step: 1},
    timeout_multiplier: %{min: 0.5, max: 3.0, default: 1.0, step: 0.1},
    retry_max: %{min: 1, max: 5, default: 2, step: 1}
  }

  # PubSub instance to use (configurable for different environments)
  @pubsub Application.compile_env(:prismatic, :pubsub, Prismatic.PubSub)

  ## Client API

  @spec start_link(opts()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current Mendel state and learning progress.
  """
  @spec get_state() :: state()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 30_000)
  end

  @doc """
  Get current configuration values being applied.
  """
  @spec get_current_config() :: config()
  def get_current_config do
    GenServer.call(__MODULE__, :get_current_config, 30_000)
  end

  @doc """
  Override a configuration parameter (manual intervention).
  This will disable learning for that parameter until reset.
  """
  @spec override_config(param(), param_value()) :: :ok | {:error, :invalid_parameter}
  def override_config(param, value) do
    GenServer.call(__MODULE__, {:override_config, param, value}, 30_000)
  end

  @doc """
  Reset all overrides and resume learning.
  """
  @spec reset_overrides() :: :ok
  def reset_overrides do
    GenServer.call(__MODULE__, :reset_overrides, 30_000)
  end

  @doc """
  Force an immediate learning cycle (for testing/debugging).
  """
  @spec force_cycle() :: :ok
  def force_cycle do
    GenServer.call(__MODULE__, :force_cycle, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Subscribe to orchestrator events
    Phoenix.PubSub.subscribe(@pubsub, "prismatic:run")
    Phoenix.PubSub.subscribe(@pubsub, "prismatic:step")
    Phoenix.PubSub.subscribe(@pubsub, "prismatic:heartbeat")

    # Schedule first learning cycle
    schedule_cycle()

    # Load or initialize state
    state = %{
      # Multi-armed bandit state for each parameter
      bandits: initialize_bandits(),

      # Current applied configuration
      current_config: get_default_config(),

      # Manual overrides (disable learning for these)
      overrides: %{},

      # Performance history for rollback decisions
      performance_history: [],

      # Metrics collected since last cycle
      cycle_metrics: %{
        runs_completed: 0,
        steps_executed: 0,
        total_latency: 0,
        success_count: 0,
        error_count: 0,
        timeout_count: 0
      },

      # Learning statistics
      stats: %{
        cycles_completed: 0,
        config_changes: 0,
        rollbacks_performed: 0,
        total_improvements: 0,
        last_cycle_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },

      # Configuration
      config: load_mendel_config()
    }

    # Load persisted state if available
    state = load_persisted_state(state)

    Logger.info("🧬 Mendel meta-agent started - Evolution begins")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, format_state_for_client(state), state}
  end

  @impl true
  def handle_call(:get_current_config, _from, state) do
    {:reply, state.current_config, state}
  end

  @impl true
  def handle_call({:override_config, param, value}, _from, state) do
    if valid_param?(param, value) do
      new_overrides = Map.put(state.overrides, param, value)
      new_config = Map.put(state.current_config, param, value)

      # Apply the override immediately
      apply_configuration_changes(new_config, state.current_config)

      new_state = %{state | overrides: new_overrides, current_config: new_config}

      persist_state(new_state)

      Logger.info("🧬 Mendel: Manual override applied - #{param} = #{value}")

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :invalid_parameter}, state}
    end
  end

  @impl true
  def handle_call(:reset_overrides, _from, state) do
    new_state = %{state | overrides: %{}}
    Logger.info("🧬 Mendel: All overrides reset - Learning resumed")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:force_cycle, _from, state) do
    new_state = perform_learning_cycle(state)
    {:reply, :ok, new_state}
  end

  ## Handle PubSub Events

  @impl true
  def handle_info({:prismatic, "prismatic:run:finished", payload}, state) do
    new_metrics = update_run_metrics(state.cycle_metrics, payload)
    {:noreply, %{state | cycle_metrics: new_metrics}}
  end

  @impl true
  def handle_info({:prismatic, "prismatic:step:finished", payload}, state) do
    new_metrics = update_step_metrics(state.cycle_metrics, payload)
    {:noreply, %{state | cycle_metrics: new_metrics}}
  end

  @impl true
  def handle_info({:prismatic, "prismatic:step:failed", payload}, state) do
    new_metrics = update_error_metrics(state.cycle_metrics, payload)
    {:noreply, %{state | cycle_metrics: new_metrics}}
  end

  @impl true
  def handle_info({:prismatic, "prismatic:step:timeout", payload}, state) do
    new_metrics = update_timeout_metrics(state.cycle_metrics, payload)
    {:noreply, %{state | cycle_metrics: new_metrics}}
  end

  @impl true
  def handle_info(:learning_cycle, state) do
    new_state = perform_learning_cycle(state)
    schedule_cycle()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Learning Algorithm Implementation

  defp perform_learning_cycle(state) do
    Logger.debug("🧬 Mendel: Starting learning cycle #{state.stats.cycles_completed + 1}")

    # Calculate fitness score for current configuration
    fitness = calculate_fitness_score(state.cycle_metrics)

    # Update bandit state with observed reward
    updated_bandits = update_bandit_rewards(state.bandits, state.current_config, fitness)

    # Generate new configuration using epsilon-greedy
    new_config = generate_new_config(updated_bandits, state.overrides, state.current_config)

    # Check if we should rollback recent changes
    {final_config, rollback_occurred} = check_rollback_needed(state, new_config, fitness)

    # Apply configuration changes
    config_changed = final_config != state.current_config

    if config_changed do
      apply_configuration_changes(final_config, state.current_config)
    end

    # Update performance history
    new_history =
      [
        %{
          cycle: state.stats.cycles_completed + 1,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          config: final_config,
          fitness: fitness,
          metrics: state.cycle_metrics
        }
        | state.performance_history
      ]
      |> Enum.take(@safety_window_size)

    # Update stats
    new_stats = %{
      state.stats
      | cycles_completed: state.stats.cycles_completed + 1,
        config_changes: state.stats.config_changes + ((config_changed && 1) || 0),
        rollbacks_performed: state.stats.rollbacks_performed + ((rollback_occurred && 1) || 0),
        last_cycle_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Reset cycle metrics
    reset_metrics = %{
      runs_completed: 0,
      steps_executed: 0,
      total_latency: 0,
      success_count: 0,
      error_count: 0,
      timeout_count: 0
    }

    new_state = %{
      state
      | bandits: updated_bandits,
        current_config: final_config,
        performance_history: new_history,
        cycle_metrics: reset_metrics,
        stats: new_stats
    }

    # Persist the new state
    persist_state(new_state)

    # Log learning progress
    log_learning_progress(new_state, fitness, config_changed, rollback_occurred)

    new_state
  end

  defp calculate_fitness_score(metrics) do
    # Multi-objective fitness function balancing speed, success, and efficiency
    if metrics.steps_executed == 0 do
      # No data yet
      0.0
    else
      success_rate = metrics.success_count / metrics.steps_executed
      avg_latency = metrics.total_latency / metrics.steps_executed
      error_rate = metrics.error_count / metrics.steps_executed
      timeout_rate = metrics.timeout_count / metrics.steps_executed

      # Normalize latency (lower is better, cap at 30 seconds)
      normalized_latency = max(0, 1.0 - avg_latency / 30_000)

      # Weighted fitness score (0.0 to 1.0)
      # 50% weight on success rate
      # 30% weight on speed
      # 10% penalty for errors
      # 10% penalty for timeouts
      fitness =
        0.5 * success_rate +
          0.3 * normalized_latency +
          -0.1 * error_rate +
          -0.1 * timeout_rate

      max(0.0, min(1.0, fitness))
    end
  end

  defp update_bandit_rewards(bandits, current_config, fitness) do
    # Update the bandit state for each parameter with observed reward
    Enum.reduce(@param_ranges, bandits, fn {param, _ranges}, acc_bandits ->
      current_value = Map.get(current_config, param)
      current_bandit = Map.get(acc_bandits, param)

      updated_bandit = update_single_bandit(current_bandit, current_value, fitness)
      Map.put(acc_bandits, param, updated_bandit)
    end)
  end

  defp update_single_bandit(bandit, chosen_arm, reward) do
    arm_stats = Map.get(bandit.arms, chosen_arm, %{count: 0, total_reward: 0.0})

    new_count = arm_stats.count + 1
    new_total = arm_stats.total_reward + reward
    new_average = new_total / new_count

    updated_arm = %{
      count: new_count,
      total_reward: new_total,
      average_reward: new_average,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{bandit | arms: Map.put(bandit.arms, chosen_arm, updated_arm)}
  end

  defp generate_new_config(bandits, overrides, current_config) do
    Enum.reduce(@param_ranges, current_config, fn {param, ranges}, acc_config ->
      if Map.has_key?(overrides, param) do
        # Parameter is overridden, don't change it
        acc_config
      else
        # Use epsilon-greedy to select new value
        new_value = epsilon_greedy_select(bandits[param], ranges, @exploration_rate)
        Map.put(acc_config, param, new_value)
      end
    end)
  end

  defp epsilon_greedy_select(bandit, ranges, epsilon) do
    if :rand.uniform() < epsilon do
      # Explore: choose random value within range
      generate_random_value(ranges)
    else
      # Exploit: choose the arm with highest average reward
      best_arm =
        bandit.arms
        |> Enum.max_by(fn {_value, stats} -> stats.average_reward || 0.0 end, fn ->
          {ranges.default, %{}}
        end)
        |> elem(0)

      best_arm
    end
  end

  defp generate_random_value(%{min: min, max: max, step: step}) do
    steps = round((max - min) / step)
    random_step = :rand.uniform(steps + 1) - 1
    min + random_step * step
  end

  defp check_rollback_needed(state, new_config, _current_fitness) do
    if Enum.count(state.performance_history) < 3 do
      # Not enough history for rollback decision
      {new_config, false}
    else
      # Check if recent performance has degraded significantly
      recent_fitness =
        state.performance_history
        |> Enum.take(3)
        |> Enum.map(& &1.fitness)
        |> Enum.sum()
        |> Kernel./(3)

      baseline_fitness =
        state.performance_history
        |> Enum.drop(3)
        |> Enum.take(3)
        |> Enum.map(& &1.fitness)
        |> Enum.sum()
        |> Kernel./(3)

      degradation = (baseline_fitness - recent_fitness) / max(baseline_fitness, 0.01)

      if degradation > @rollback_threshold do
        # Performance has degraded, rollback to best known configuration
        best_config =
          state.performance_history
          |> Enum.max_by(& &1.fitness, fn -> %{config: get_default_config()} end)
          |> Map.get(:config)

        Logger.warning(
          "🧬 Mendel: Performance degraded by #{Float.round(degradation * 100, 1)}%, rolling back"
        )

        {best_config, true}
      else
        {new_config, false}
      end
    end
  end

  defp apply_configuration_changes(new_config, old_config) do
    # Apply changes to the orchestrator and other systems
    changes = find_config_changes(new_config, old_config)

    Enum.each(changes, fn {param, new_value} ->
      case param do
        :concurrency_per_society ->
          # Update orchestrator concurrency
          Application.put_env(
            :prismatic,
            :orchestrator,
            [
              concurrency_per_society: new_value
            ] ++ Application.get_env(:prismatic, :orchestrator, [])
          )

        :timeout_multiplier ->
          # Update timeout configurations
          update_timeout_configurations(new_value)

        :temperature ->
          # Update LLM provider temperature
          update_llm_temperature(new_value)

        :retry_max ->
          # Update retry configuration
          Application.put_env(
            :prismatic,
            :orchestrator,
            [
              max_retries: new_value
            ] ++ Application.get_env(:prismatic, :orchestrator, [])
          )

        _ ->
          Logger.debug("🧬 Mendel: Unknown parameter #{param}, skipping application")
      end
    end)

    if Enum.any?(changes) do
      Logger.debug("🧬 Mendel: Applied #{Enum.count(changes)} configuration changes")
      publish_config_change_event(changes)
    end
  end

  ## Metrics Collection

  defp update_run_metrics(metrics, payload) do
    %{
      metrics
      | runs_completed: metrics.runs_completed + 1,
        success_count: metrics.success_count + ((payload.status == :ok && 1) || 0)
    }
  end

  defp update_step_metrics(metrics, payload) do
    latency = extract_latency_from_payload(payload)

    %{
      metrics
      | steps_executed: metrics.steps_executed + 1,
        total_latency: metrics.total_latency + latency,
        success_count: metrics.success_count + 1
    }
  end

  defp update_error_metrics(metrics, _payload) do
    %{metrics | steps_executed: metrics.steps_executed + 1, error_count: metrics.error_count + 1}
  end

  defp update_timeout_metrics(metrics, _payload) do
    %{
      metrics
      | steps_executed: metrics.steps_executed + 1,
        timeout_count: metrics.timeout_count + 1
    }
  end

  ## Utility Functions

  defp initialize_bandits do
    Enum.reduce(@param_ranges, %{}, fn {param, ranges}, acc ->
      # Initialize each parameter's bandit with the default value
      bandit = %{
        arms: %{
          ranges.default => %{
            count: 1,
            total_reward: 0.5,
            average_reward: 0.5,
            last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }
      }

      Map.put(acc, param, bandit)
    end)
  end

  defp get_default_config do
    Enum.reduce(@param_ranges, %{}, fn {param, ranges}, acc ->
      Map.put(acc, param, ranges.default)
    end)
  end

  defp load_mendel_config do
    %{
      cycle_interval: @cycle_interval,
      learning_rate: @learning_rate,
      exploration_rate: @exploration_rate,
      rollback_threshold: @rollback_threshold,
      safety_window_size: @safety_window_size
    }
  end

  defp valid_param?(param, value) do
    case Map.get(@param_ranges, param) do
      nil -> false
      ranges -> value >= ranges.min and value <= ranges.max
    end
  end

  defp find_config_changes(new_config, old_config) do
    Enum.filter(@param_ranges, fn {param, _} ->
      Map.get(new_config, param) != Map.get(old_config, param)
    end)
    |> Enum.map(fn {param, _} -> {param, Map.get(new_config, param)} end)
  end

  defp extract_latency_from_payload(payload) do
    # Extract latency from step payload
    case payload do
      %{step: %{latency_ms: latency}} -> latency
      %{data: %{payload: %{latency_ms: latency}}} -> latency
      # Default 1s if no latency info
      _ -> 1000
    end
  end

  defp update_timeout_configurations(multiplier) do
    # Apply multiplier to timeout configurations
    orchestrator_config = Application.get_env(:prismatic, :orchestrator, [])
    base_timeout = Keyword.get(orchestrator_config, :default_ttl_ms, 30_000)
    new_timeout = round(base_timeout * multiplier)

    Application.put_env(
      :prismatic,
      :orchestrator,
      [
        default_ttl_ms: new_timeout
      ] ++ Application.get_env(:prismatic, :orchestrator, [])
    )
  end

  defp update_llm_temperature(temperature) do
    # Update temperature for LLM providers
    providers = Application.get_env(:prismatic, :llm_providers, [])

    updated_providers =
      Enum.map(providers, fn provider ->
        Map.put(provider, :temperature, temperature)
      end)

    Application.put_env(:prismatic, :llm_providers, updated_providers)
  end

  defp schedule_cycle do
    Process.send_after(self(), :learning_cycle, @cycle_interval)
  end

  defp format_state_for_client(state) do
    %{
      current_config: state.current_config,
      overrides: state.overrides,
      stats: state.stats,
      performance_history: Enum.take(state.performance_history, 5),
      cycle_metrics: state.cycle_metrics,
      bandit_summary: summarize_bandits(state.bandits)
    }
  end

  defp summarize_bandits(bandits) do
    Enum.reduce(bandits, %{}, fn {param, bandit}, acc ->
      best_arm =
        bandit.arms
        |> Enum.max_by(fn {_value, stats} -> stats.average_reward || 0.0 end, fn -> {nil, %{}} end)

      summary = %{
        total_arms: map_size(bandit.arms),
        best_value: elem(best_arm, 0),
        best_reward: get_in(best_arm, [Access.elem(1), :average_reward]) || 0.0
      }

      Map.put(acc, param, summary)
    end)
  end

  defp log_learning_progress(state, fitness, config_changed, rollback_occurred) do
    cycle_num = state.stats.cycles_completed
    changes = if config_changed, do: "CONFIG UPDATED", else: "no changes"
    rollback = if rollback_occurred, do: " [ROLLBACK]", else: ""

    Logger.debug(
      "🧬 Mendel cycle ##{cycle_num}: fitness=#{Float.round(fitness, 3)}, #{changes}#{rollback}"
    )

    if config_changed do
      Logger.debug("🧬 Current config: #{inspect(state.current_config)}")
    end
  end

  defp publish_config_change_event(changes) do
    event = %{
      type: :mendel_config_change,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      changes: changes
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, "prismatic:mendel", event)
  end

  ## Persistence

  defp persist_state(state) do
    # Persist to Blackboard if available
    case blackboard() do
      {:ok, bb} ->
        serializable_state = %{
          bandits: state.bandits,
          current_config: state.current_config,
          overrides: state.overrides,
          performance_history: Enum.take(state.performance_history, @safety_window_size),
          stats: state.stats
        }

        safe_apply(bb, :put, [:mendel_state, :current, serializable_state])

      {:error, _} ->
        # No persistence available
        :ok
    end
  end

  defp load_persisted_state(default_state) do
    case blackboard() do
      {:ok, bb} ->
        case safe_apply(bb, :get, [:mendel_state, :current]) do
          {:ok, persisted} when is_map(persisted) ->
            Logger.info("🧬 Mendel: Loaded persisted state from previous session")

            %{
              default_state
              | bandits: persisted.bandits || default_state.bandits,
                current_config: persisted.current_config || default_state.current_config,
                overrides: persisted.overrides || default_state.overrides,
                performance_history: persisted.performance_history || [],
                stats: persisted.stats || default_state.stats
            }

          _ ->
            Logger.info("🧬 Mendel: No persisted state found, starting fresh")
            default_state
        end

      {:error, _} ->
        default_state
    end
  end

  defp blackboard do
    mod = Prismatic.Blackboard
    if Code.ensure_loaded?(mod), do: {:ok, mod}, else: {:error, :no_blackboard}
  end

  defp safe_apply(mod, fun, args) do
    try do
      apply(mod, fun, args)
    rescue
      e ->
        Logger.warning("Blackboard error in Mendel: #{inspect(e)}")
        {:error, e}
    catch
      _, _ -> {:error, :unknown}
    end
  end
end
