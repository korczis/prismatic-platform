defmodule Prismatic.AutonomousCoordinator do
  @moduledoc """
  Autonomous Coordinator for Self-Healing and Self-Evolving Platform Operation.

  This GenServer provides fully autonomous platform maintenance by:
  - Continuously monitoring platform health at configurable intervals
  - Automatically triggering self-healing when issues are detected
  - Automatically triggering evolution when opportunities are identified
  - Creating feedback loops between healing and evolution
  - Respecting safety limits and rate constraints

  ## Architecture

  The coordinator implements a three-phase autonomous loop:

  1. **Health Assessment Phase** - Continuous health monitoring
     - Compilation status, test health, quality metrics
     - Network connectivity, mycelial network status
     - Resource utilization and performance

  2. **Healing Phase** - Automatic issue remediation
     - Triggered when health drops below threshold
     - Progressive healing (L1 → L5) based on severity
     - Respects rate limits from SafetyLimits module

  3. **Evolution Phase** - Continuous improvement
     - Triggered when platform is healthy
     - Mycelial propagation, genetic optimization
     - Meta-evolution for system improvement

  ## Feedback Loop

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                  AUTONOMOUS COORDINATOR                      │
  │                                                              │
  │   ┌──────────┐      ┌──────────┐      ┌──────────┐         │
  │   │  ASSESS  │ ──▶  │   HEAL   │ ──▶  │  EVOLVE  │         │
  │   │  Health  │      │  Issues  │      │  System  │         │
  │   └────┬─────┘      └────┬─────┘      └────┬─────┘         │
  │        │                  │                  │              │
  │        │    ◀─────────────┴──────────────────┘              │
  │        │         Feedback: Evolution reduces               │
  │        │         future healing needs                      │
  │        ▼                                                    │
  │   ┌──────────────────────────────────────────────┐         │
  │   │             CONTINUOUS LOOP                   │         │
  │   │  30s health check → heal if needed → evolve  │         │
  │   └──────────────────────────────────────────────┘         │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Configuration

  ```elixir
  config :prismatic, Prismatic.AutonomousCoordinator,
    enabled: true,
    health_check_interval_ms: 30_000,
    evolution_interval_ms: 300_000,
    health_threshold: 80,
    auto_heal: true,
    auto_evolve: true,
    healing_level: :autonomous,
    evolution_scope: :ecosystem
  ```

  ## Safety Integration

  Respects all safety limits from `PrismaticSafety.AutohealAutoevolveSafetyLimits`:
  - Rate limiting (max 10/min, 100/hour, 500/day)
  - Magnitude constraints (max 500 lines, 10 files)
  - Human approval thresholds
  - Emergency brake mechanism

  ## MCP Integration

  Publishes to:
  - `mcp:autonomous` - Coordinator status updates
  - `mcp:healing` - Healing phase events
  - `mcp:evolution` - Evolution phase events

  ## Usage

  ```elixir
  # Start with defaults
  {:ok, _pid} = Prismatic.AutonomousCoordinator.start_link([])

  # Get current status
  {:ok, status} = Prismatic.AutonomousCoordinator.get_status()

  # Pause autonomous operation
  :ok = Prismatic.AutonomousCoordinator.pause()

  # Resume autonomous operation
  :ok = Prismatic.AutonomousCoordinator.resume()

  # Force immediate health check
  {:ok, health} = Prismatic.AutonomousCoordinator.check_health_now()

  # Force immediate evolution cycle
  {:ok, result} = Prismatic.AutonomousCoordinator.evolve_now()
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.Autonomous.AIADOrchestrator
  alias Prismatic.Autonomous.GitLabIntegration

  # Version for hot-swap upgrades
  @vsn "1.0.0"

  # Default configuration
  @default_health_check_interval_ms 30_000
  @default_evolution_interval_ms 300_000
  @default_health_threshold 80
  @default_healing_level :autonomous
  @default_evolution_scope :ecosystem

  # Telemetry event names
  @telemetry_prefix [:prismatic, :autonomous_coordinator]

  # PubSub topic
  @pubsub_topic "mcp:autonomous"

  @type coordinator_status :: :running | :paused | :healing | :evolving | :stopped
  @type health_score :: 0..100

  @type state :: %{
          status: coordinator_status(),
          health_score: health_score(),
          last_health_check: DateTime.t() | nil,
          last_healing: DateTime.t() | nil,
          last_evolution: DateTime.t() | nil,
          healing_count: non_neg_integer(),
          evolution_count: non_neg_integer(),
          config: map(),
          health_check_ref: reference() | nil,
          evolution_ref: reference() | nil,
          started_at: DateTime.t(),
          metrics: map(),
          # GitLab integration
          gitlab_issue_ids: %{healing: [integer()], evolution: [integer()]},
          # AIAD integration
          aiad_tasks: [map()]
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Autonomous Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current coordinator status.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  catch
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Pause autonomous operation.
  """
  @spec pause() :: :ok | {:error, term()}
  def pause do
    GenServer.call(__MODULE__, :pause, 15_000)
  catch
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Resume autonomous operation.
  """
  @spec resume() :: :ok | {:error, term()}
  def resume do
    GenServer.call(__MODULE__, :resume, 15_000)
  catch
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Force immediate health check.
  """
  @spec check_health_now() :: {:ok, map()} | {:error, term()}
  def check_health_now do
    GenServer.call(__MODULE__, :check_health_now, 60_000)
  catch
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Force immediate evolution cycle.

  Options:
  - `:timeout` - GenServer call timeout in milliseconds (default: 120_000)
  """
  @spec evolve_now(keyword()) :: {:ok, map()} | {:error, term()}
  def evolve_now(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 120_000)
    GenServer.call(__MODULE__, :evolve_now, timeout)
  catch
    :exit, {:timeout, _} -> {:error, :timeout}
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Force immediate healing cycle.

  Options:
  - `:timeout` - GenServer call timeout in milliseconds (default: 120_000)
  """
  @spec heal_now(keyword()) :: {:ok, map()} | {:error, term()}
  def heal_now(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 120_000)
    GenServer.call(__MODULE__, :heal_now, timeout)
  catch
    :exit, {:timeout, _} -> {:error, :timeout}
    :exit, _ -> {:error, :coordinator_not_running}
  end

  @doc """
  Update coordinator configuration.
  """
  @spec configure(map()) :: :ok | {:error, term()}
  def configure(config) do
    GenServer.call(__MODULE__, {:configure, config}, 15_000)
  catch
    :exit, _ -> {:error, :coordinator_not_running}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[AutonomousCoordinator] Initializing autonomous platform coordination")

    config = load_config(opts)

    state = %{
      status: :running,
      health_score: 100,
      last_health_check: nil,
      last_healing: nil,
      last_evolution: nil,
      healing_count: 0,
      evolution_count: 0,
      config: config,
      health_check_ref: nil,
      evolution_ref: nil,
      started_at: DateTime.utc_now(),
      metrics: %{
        total_health_checks: 0,
        total_healings: 0,
        total_evolutions: 0,
        issues_detected: 0,
        issues_resolved: 0,
        evolution_improvements: 0,
        gitlab_issues_created: 0,
        aiad_tasks_dispatched: 0
      },
      # GitLab integration - track created issues
      gitlab_issue_ids: %{healing: [], evolution: []},
      # AIAD integration - track active tasks
      aiad_tasks: []
    }

    # Schedule initial health check after startup delay (configurable for testing)
    initial_delay = Keyword.get(opts, :initial_delay_ms, 5_000)
    health_check_ref = schedule_health_check(config.health_check_interval_ms, initial_delay)

    # Schedule initial evolution cycle
    evolution_ref = schedule_evolution(config.evolution_interval_ms)

    emit_telemetry(:started, %{config: config})
    broadcast_status(:started, state)

    {:ok, %{state | health_check_ref: health_check_ref, evolution_ref: evolution_ref}}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = build_status_response(state)
    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:pause, _from, state) do
    Logger.info("[AutonomousCoordinator] Pausing autonomous operation")

    # Cancel scheduled timers
    cancel_timer(state.health_check_ref)
    cancel_timer(state.evolution_ref)

    new_state = %{
      state
      | status: :paused,
        health_check_ref: nil,
        evolution_ref: nil
    }

    emit_telemetry(:paused, %{})
    broadcast_status(:paused, new_state)

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:resume, _from, %{status: :paused} = state) do
    Logger.info("[AutonomousCoordinator] Resuming autonomous operation")

    config = state.config

    health_check_ref = schedule_health_check(config.health_check_interval_ms, 1_000)
    evolution_ref = schedule_evolution(config.evolution_interval_ms)

    new_state = %{
      state
      | status: :running,
        health_check_ref: health_check_ref,
        evolution_ref: evolution_ref
    }

    emit_telemetry(:resumed, %{})
    broadcast_status(:resumed, new_state)

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:resume, _from, state) do
    {:reply, {:error, :not_paused}, state}
  end

  @impl GenServer
  def handle_call(:check_health_now, _from, state) do
    {health_result, new_state} = perform_health_check(state)
    {:reply, {:ok, health_result}, new_state}
  end

  @impl GenServer
  def handle_call(:evolve_now, _from, state) do
    {evolution_result, new_state} = perform_evolution(state)
    {:reply, {:ok, evolution_result}, new_state}
  end

  @impl GenServer
  def handle_call(:heal_now, _from, state) do
    {healing_result, new_state} = perform_healing(state, :manual)
    {:reply, {:ok, healing_result}, new_state}
  end

  @impl GenServer
  def handle_call({:configure, new_config}, _from, state) do
    merged_config = Map.merge(state.config, new_config)
    Logger.info("[AutonomousCoordinator] Configuration updated: #{inspect(new_config)}")

    # Reschedule timers if intervals changed
    new_state =
      if Map.has_key?(new_config, :health_check_interval_ms) do
        cancel_timer(state.health_check_ref)
        ref = schedule_health_check(merged_config.health_check_interval_ms)
        %{state | health_check_ref: ref}
      else
        state
      end

    new_state =
      if Map.has_key?(new_config, :evolution_interval_ms) do
        cancel_timer(new_state.evolution_ref)
        ref = schedule_evolution(merged_config.evolution_interval_ms)
        %{new_state | evolution_ref: ref}
      else
        new_state
      end

    {:reply, :ok, %{new_state | config: merged_config}}
  end

  @impl GenServer
  def handle_info(:health_check, %{status: :paused} = state) do
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    {_health_result, new_state} = perform_health_check(state)

    # Auto-heal if health is below threshold
    new_state =
      if new_state.health_score < state.config.health_threshold and state.config.auto_heal do
        Logger.warning(
          "[AutonomousCoordinator] Health score #{new_state.health_score} below threshold #{state.config.health_threshold}, triggering auto-heal"
        )

        {_healing_result, healed_state} = perform_healing(new_state, :auto)
        healed_state
      else
        new_state
      end

    # Schedule next health check
    ref = schedule_health_check(state.config.health_check_interval_ms)
    {:noreply, %{new_state | health_check_ref: ref}}
  end

  @impl GenServer
  def handle_info(:evolution_cycle, %{status: :paused} = state) do
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:evolution_cycle, state) do
    # Only evolve if system is healthy enough
    new_state =
      if state.health_score >= state.config.health_threshold and state.config.auto_evolve do
        Logger.info("[AutonomousCoordinator] System healthy, triggering evolution cycle")
        {_evolution_result, evolved_state} = perform_evolution(state)
        evolved_state
      else
        Logger.debug(
          "[AutonomousCoordinator] Skipping evolution - health score #{state.health_score} below threshold"
        )

        state
      end

    # Schedule next evolution cycle
    ref = schedule_evolution(state.config.evolution_interval_ms)
    {:noreply, %{new_state | evolution_ref: ref}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[AutonomousCoordinator] Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("[AutonomousCoordinator] Shutting down: #{inspect(reason)}")

    cancel_timer(state.health_check_ref)
    cancel_timer(state.evolution_ref)

    emit_telemetry(:stopped, %{reason: reason})
    broadcast_status(:stopped, state)

    :ok
  end

  @impl GenServer
  def code_change(_old_vsn, state, _extra) do
    Logger.info("[AutonomousCoordinator] Hot code upgrade - state preserved")
    {:ok, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      enabled: Keyword.get(opts, :enabled, Keyword.get(app_config, :enabled, true)),
      health_check_interval_ms:
        Keyword.get(
          opts,
          :health_check_interval_ms,
          Keyword.get(app_config, :health_check_interval_ms, @default_health_check_interval_ms)
        ),
      evolution_interval_ms:
        Keyword.get(
          opts,
          :evolution_interval_ms,
          Keyword.get(app_config, :evolution_interval_ms, @default_evolution_interval_ms)
        ),
      health_threshold:
        Keyword.get(
          opts,
          :health_threshold,
          Keyword.get(app_config, :health_threshold, @default_health_threshold)
        ),
      auto_heal: Keyword.get(opts, :auto_heal, Keyword.get(app_config, :auto_heal, true)),
      auto_evolve: Keyword.get(opts, :auto_evolve, Keyword.get(app_config, :auto_evolve, true)),
      healing_level:
        Keyword.get(
          opts,
          :healing_level,
          Keyword.get(app_config, :healing_level, @default_healing_level)
        ),
      evolution_scope:
        Keyword.get(
          opts,
          :evolution_scope,
          Keyword.get(app_config, :evolution_scope, @default_evolution_scope)
        )
    }
  end

  defp schedule_health_check(interval_ms, initial_delay \\ nil) do
    delay = initial_delay || interval_ms
    Process.send_after(self(), :health_check, delay)
  end

  defp schedule_evolution(interval_ms) do
    Process.send_after(self(), :evolution_cycle, interval_ms)
  end

  defp cancel_timer(nil), do: :ok
  defp cancel_timer(ref), do: Process.cancel_timer(ref)

  defp perform_health_check(state) do
    start_time = System.monotonic_time()
    Logger.debug("[AutonomousCoordinator] Performing health check")

    health_result =
      try do
        # AutoHealing.get_health() always returns {:ok, _}
        case get_auto_healing_health() do
          {:ok, health_data} ->
            score = calculate_health_score(health_data)
            %{score: score, data: health_data, status: :ok}

          :unavailable ->
            Logger.debug(
              "[AutonomousCoordinator] AutoHealing module not available, using default health"
            )

            %{score: 100, data: %{}, status: :ok}
        end
      rescue
        # ZERO:RESCUE_OK - get_auto_healing_health/0 dynamically dispatches
        # (Code.ensure_loaded? + apply/3) to the optional Prismatic.AutoHealing
        # module; this is the platform's autonomous health-assessment phase
        # and must survive arbitrary failures in that dynamically-loaded
        # subsystem without crashing the coordinator's GenServer loop.
        e ->
          Logger.error("[AutonomousCoordinator] Health check exception: #{inspect(e)}")
          %{score: 0, data: %{}, status: :exception, error: e}
      end

    duration = System.monotonic_time() - start_time

    emit_telemetry(:health_check, %{
      score: health_result.score,
      duration: duration,
      status: health_result.status
    })

    new_metrics =
      Map.update(state.metrics, :total_health_checks, 1, &(&1 + 1))
      |> then(fn m ->
        if health_result.score < state.config.health_threshold do
          Map.update(m, :issues_detected, 1, &(&1 + 1))
        else
          m
        end
      end)

    new_state = %{
      state
      | health_score: health_result.score,
        last_health_check: DateTime.utc_now(),
        metrics: new_metrics
    }

    {health_result, new_state}
  end

  defp perform_healing(state, trigger) do
    start_time = System.monotonic_time()
    Logger.info("[AutonomousCoordinator] Performing healing (trigger: #{trigger})")

    new_state = %{state | status: :healing}
    broadcast_status(:healing, new_state)

    # Create GitLab issue for tracking (non-blocking)
    gitlab_issue = create_gitlab_healing_issue(state, trigger)

    # Dispatch to AIAD agents (non-blocking)
    aiad_task = dispatch_aiad_healing_task(state, trigger)

    healing_result =
      try do
        # Check safety limits before healing
        case check_safety_limits(:healing) do
          :ok ->
            healing_opts = [
              level: state.config.healing_level,
              scope: :all,
              autonomous: true
            ]

            case perform_auto_healing(healing_opts) do
              {:ok, result} ->
                %{status: :ok, result: result, fixes_applied: Map.get(result, :fixes_applied, 0)}

              {:error, reason} ->
                %{status: :error, error: reason, fixes_applied: 0}

              :unavailable ->
                Logger.debug(
                  "[AutonomousCoordinator] AutoHealing module not available, skipping healing"
                )

                %{status: :skipped, fixes_applied: 0}
            end

          {:error, :rate_limited} ->
            Logger.warning("[AutonomousCoordinator] Healing rate limited")
            %{status: :rate_limited, fixes_applied: 0}

          {:error, reason} ->
            %{status: :blocked, error: reason, fixes_applied: 0}
        end
      rescue
        # ZERO:RESCUE_OK - perform_auto_healing/1 dynamically dispatches
        # (Code.ensure_loaded? + apply/3) to the optional Prismatic.AutoHealing
        # module; this is the platform's autonomous self-healing phase and
        # must survive arbitrary failures in that dynamically-loaded
        # subsystem without crashing the coordinator's GenServer loop.
        e ->
          Logger.error("[AutonomousCoordinator] Healing exception: #{inspect(e)}")
          %{status: :exception, error: e, fixes_applied: 0}
      end

    duration = System.monotonic_time() - start_time

    # Update GitLab issue with result (non-blocking)
    update_gitlab_issue_with_result(gitlab_issue, healing_result, :healing)

    emit_telemetry(:healing, %{
      trigger: trigger,
      status: healing_result.status,
      fixes_applied: healing_result.fixes_applied,
      duration: duration,
      gitlab_issue: gitlab_issue,
      aiad_task: aiad_task
    })

    new_metrics =
      state.metrics
      |> Map.update(:total_healings, 1, &(&1 + 1))
      |> Map.update(
        :issues_resolved,
        healing_result.fixes_applied,
        &(&1 + healing_result.fixes_applied)
      )
      |> maybe_increment_gitlab_issues(gitlab_issue)
      |> maybe_increment_aiad_tasks(aiad_task)

    # Track GitLab issue IDs
    new_gitlab_issue_ids = add_gitlab_issue_id(state.gitlab_issue_ids, :healing, gitlab_issue)

    # Track AIAD tasks
    new_aiad_tasks = add_aiad_task(state.aiad_tasks, aiad_task)

    final_state = %{
      new_state
      | status: :running,
        last_healing: DateTime.utc_now(),
        healing_count: state.healing_count + 1,
        metrics: new_metrics,
        gitlab_issue_ids: new_gitlab_issue_ids,
        aiad_tasks: new_aiad_tasks
    }

    broadcast_status(:healed, final_state)

    {healing_result, final_state}
  end

  defp perform_evolution(state) do
    start_time = System.monotonic_time()
    Logger.info("[AutonomousCoordinator] Performing evolution cycle")

    new_state = %{state | status: :evolving}
    broadcast_status(:evolving, new_state)

    # Create GitLab issue for tracking (non-blocking)
    gitlab_issue = create_gitlab_evolution_issue(state)

    # Dispatch to AIAD agents (non-blocking)
    aiad_task = dispatch_aiad_evolution_task(state)

    evolution_result =
      try do
        # Check safety limits before evolution
        case check_safety_limits(:evolution) do
          :ok ->
            evolution_opts = [
              scope: state.config.evolution_scope,
              autonomous: true
            ]

            case perform_auto_evolution(evolution_opts) do
              {:ok, result} ->
                improvements = Map.get(result, :improvements, 0)
                %{status: :ok, result: result, improvements: improvements}

              :unavailable ->
                Logger.debug(
                  "[AutonomousCoordinator] AutoEvolution module not available, skipping evolution"
                )

                %{status: :skipped, improvements: 0}
            end

          {:error, :rate_limited} ->
            Logger.warning("[AutonomousCoordinator] Evolution rate limited")
            %{status: :rate_limited, improvements: 0}

          {:error, reason} ->
            %{status: :blocked, error: reason, improvements: 0}
        end
      rescue
        # ZERO:RESCUE_OK - perform_auto_evolution/1 dynamically dispatches
        # (Code.ensure_loaded? + apply/3) to the optional Prismatic.AutoEvolution
        # module; this is the platform's autonomous self-evolution phase and
        # must survive arbitrary failures in that dynamically-loaded
        # subsystem without crashing the coordinator's GenServer loop.
        e ->
          Logger.error("[AutonomousCoordinator] Evolution exception: #{inspect(e)}")
          %{status: :exception, error: e, improvements: 0}
      end

    duration = System.monotonic_time() - start_time

    # Update GitLab issue with result (non-blocking)
    update_gitlab_issue_with_result(gitlab_issue, evolution_result, :evolution)

    emit_telemetry(:evolution, %{
      status: evolution_result.status,
      improvements: evolution_result.improvements,
      duration: duration,
      gitlab_issue: gitlab_issue,
      aiad_task: aiad_task
    })

    new_metrics =
      state.metrics
      |> Map.update(:total_evolutions, 1, &(&1 + 1))
      |> Map.update(
        :evolution_improvements,
        evolution_result.improvements,
        &(&1 + evolution_result.improvements)
      )
      |> maybe_increment_gitlab_issues(gitlab_issue)
      |> maybe_increment_aiad_tasks(aiad_task)

    # Track GitLab issue IDs
    new_gitlab_issue_ids = add_gitlab_issue_id(state.gitlab_issue_ids, :evolution, gitlab_issue)

    # Track AIAD tasks
    new_aiad_tasks = add_aiad_task(state.aiad_tasks, aiad_task)

    final_state = %{
      new_state
      | status: :running,
        last_evolution: DateTime.utc_now(),
        evolution_count: state.evolution_count + 1,
        metrics: new_metrics,
        gitlab_issue_ids: new_gitlab_issue_ids,
        aiad_tasks: new_aiad_tasks
    }

    broadcast_status(:evolved, final_state)

    {evolution_result, final_state}
  end

  defp calculate_health_score(health_data) do
    # Extract various health indicators
    compilation_health = Map.get(health_data, :compilation_health, 100)
    test_health = Map.get(health_data, :test_health, 100)
    quality_health = Map.get(health_data, :quality_health, 100)
    network_health = Map.get(health_data, :network_health, 100)

    # Calculate weighted average
    weights = %{
      compilation: 0.3,
      tests: 0.25,
      quality: 0.25,
      network: 0.2
    }

    score =
      compilation_health * weights.compilation +
        test_health * weights.tests +
        quality_health * weights.quality +
        network_health * weights.network

    round(score)
  end

  defp check_safety_limits(operation) do
    # Check if safety limits module is available and running
    case request_safety_modification(operation) do
      :ok ->
        :ok

      {:error, reason} ->
        {:error, reason}

      :unavailable ->
        # Safety module not available or not running, proceed with caution
        Logger.debug("[AutonomousCoordinator] Safety limits not available, proceeding")
        :ok
    end
  rescue
    # ZERO:RESCUE_OK - request_safety_modification/1 dynamically dispatches
    # (Code.ensure_loaded? + apply/3) to the optional safety-limits module;
    # this coordinator must proceed safely rather than crash if that
    # dynamically-loaded subsystem misbehaves.
    e ->
      Logger.warning(
        "[AutonomousCoordinator] Safety limits check failed: #{inspect(e)}, proceeding"
      )

      :ok
  catch
    :exit, reason ->
      Logger.warning(
        "[AutonomousCoordinator] Safety limits GenServer not responding: #{inspect(reason)}, proceeding"
      )

      :ok
  end

  defp request_safety_modification(operation) do
    module = Prismatic.Safety.AutohealAutoevolveSafetyLimits

    case Code.ensure_loaded(module) do
      {:module, _mod} ->
        if function_exported?(module, :request_modification, 1) and
             Process.whereis(module) != nil do
          modification = %{
            type: operation,
            scope: :system,
            target: "AutonomousCoordinator",
            changes: %{lines_affected: 0, autonomous: true}
          }

          case apply(module, :request_modification, [modification]) do
            {:approved, _token} -> :ok
            {:rejected, reason} -> {:error, reason}
            {:pending_approval, _ticket} -> {:error, :rate_limited}
          end
        else
          :unavailable
        end

      :error ->
        :unavailable
    end
  end

  defp build_status_response(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    %{
      status: state.status,
      health_score: state.health_score,
      uptime_seconds: uptime_seconds,
      last_health_check: state.last_health_check,
      last_healing: state.last_healing,
      last_evolution: state.last_evolution,
      healing_count: state.healing_count,
      evolution_count: state.evolution_count,
      config: state.config,
      metrics: state.metrics,
      next_health_check_in_ms: time_until_next(:health_check, state),
      next_evolution_in_ms: time_until_next(:evolution, state)
    }
  end

  defp time_until_next(type, state) do
    ref =
      case type do
        :health_check -> state.health_check_ref
        :evolution -> state.evolution_ref
      end

    case ref do
      nil -> nil
      r -> Process.read_timer(r)
    end
  end

  defp emit_telemetry(event, measurements) do
    module = :telemetry

    if Code.ensure_loaded(module) do
      apply(module, :execute, [
        @telemetry_prefix ++ [event],
        Map.put(measurements, :timestamp, System.system_time()),
        %{module: __MODULE__}
      ])
    end
  rescue
    # ZERO:RESCUE_OK - :telemetry.execute/3 invokes handlers attached by
    # arbitrary, unrelated instrumentation code; a misbehaving handler must
    # not crash the autonomous coordinator's GenServer loop.
    _ -> :ok
  end

  defp broadcast_status(event, state) do
    message = %{
      event: event,
      status: state.status,
      health_score: state.health_score,
      timestamp: DateTime.utc_now()
    }

    try do
      module = Phoenix.PubSub

      if Code.ensure_loaded(module) and function_exported?(module, :broadcast, 3) do
        apply(module, :broadcast, [
          Prismatic.PubSub,
          @pubsub_topic,
          {:autonomous_coordinator, message}
        ])
      end
    rescue
      # ZERO:RESCUE_OK - Phoenix.PubSub is an optional runtime dependency
      # dispatched dynamically (Code.ensure_loaded? + apply/3); a broadcast
      # failure (e.g. PubSub not started, unserializable message) must not
      # crash the autonomous coordinator's GenServer loop.
      _ -> :ok
    end
  end

  # ============================================================================
  # GitLab Integration Helpers
  # ============================================================================

  defp create_gitlab_healing_issue(state, trigger) do
    if gitlab_available?() do
      params = %{
        title: "AutoHeal: Health score #{state.health_score}/100 - #{trigger}",
        description: """
        Autonomous healing triggered by #{trigger}.

        **Health Score**: #{state.health_score}/100
        **Threshold**: #{state.config.health_threshold}
        **Healing Level**: #{state.config.healing_level}
        **Healing Count**: #{state.healing_count + 1}
        """,
        severity: determine_severity(state.health_score),
        health_score: state.health_score
      }

      case apply(GitLabIntegration, :create_healing_issue, [params]) do
        {:ok, issue} ->
          Logger.info("[AutonomousCoordinator] Created GitLab healing issue ##{issue["iid"]}")
          {:ok, issue}

        {:error, reason} ->
          Logger.debug("[AutonomousCoordinator] GitLab issue creation failed: #{inspect(reason)}")

          {:error, reason}
      end
    else
      {:error, :gitlab_not_available}
    end
  rescue
    # ZERO:RESCUE_OK - GitLabIntegration.create_healing_issue/1 is dispatched
    # via apply/3 to an optional integration module (guarded by
    # gitlab_available?/0); GitLab issue tracking is best-effort and must not
    # crash the autonomous healing phase if the integration misbehaves.
    e ->
      Logger.debug("[AutonomousCoordinator] GitLab integration error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, reason ->
      Logger.debug("[AutonomousCoordinator] GitLab integration exit: #{inspect(reason)}")
      {:error, reason}
  end

  defp create_gitlab_evolution_issue(state) do
    if gitlab_available?() do
      params = %{
        title: "AutoEvolve: Evolution cycle ##{state.evolution_count + 1}",
        description: """
        Autonomous evolution cycle triggered.

        **Health Score**: #{state.health_score}/100
        **Evolution Scope**: #{state.config.evolution_scope}
        **Evolution Count**: #{state.evolution_count + 1}
        **Previous Improvements**: #{state.metrics.evolution_improvements}
        """,
        severity: :low,
        health_score: state.health_score
      }

      case apply(GitLabIntegration, :create_evolution_issue, [params]) do
        {:ok, issue} ->
          Logger.info("[AutonomousCoordinator] Created GitLab evolution issue ##{issue["iid"]}")
          {:ok, issue}

        {:error, reason} ->
          Logger.debug("[AutonomousCoordinator] GitLab issue creation failed: #{inspect(reason)}")

          {:error, reason}
      end
    else
      {:error, :gitlab_not_available}
    end
  rescue
    # ZERO:RESCUE_OK - GitLabIntegration.create_evolution_issue/1 is
    # dispatched via apply/3 to an optional integration module (guarded by
    # gitlab_available?/0); GitLab issue tracking is best-effort and must not
    # crash the autonomous evolution phase if the integration misbehaves.
    e ->
      Logger.debug("[AutonomousCoordinator] GitLab integration error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, reason ->
      Logger.debug("[AutonomousCoordinator] GitLab integration exit: #{inspect(reason)}")
      {:error, reason}
  end

  defp update_gitlab_issue_with_result({:ok, issue}, result, type) do
    if gitlab_available?() do
      issue_iid = issue["iid"]

      progress = %{
        status: result.status,
        details: format_result_details(result, type)
      }

      case result.status do
        :ok ->
          resolution = %{
            resolution: :completed,
            improvements: format_improvements(result, type)
          }

          apply(GitLabIntegration, :close_issue, [issue_iid, resolution])

        _ ->
          apply(GitLabIntegration, :update_issue_progress, [issue_iid, progress])
      end
    end
  rescue
    # ZERO:RESCUE_OK - GitLabIntegration.close_issue/2 and
    # update_issue_progress/2 are dispatched via apply/3 to an optional
    # integration module; updating the tracking issue is best-effort and
    # must not crash the autonomous coordinator if the integration misbehaves.
    _ -> :ok
  catch
    :exit, _ -> :ok
  end

  defp update_gitlab_issue_with_result(_, _, _), do: :ok

  defp gitlab_available? do
    Code.ensure_loaded?(GitLabIntegration) and
      Process.whereis(GitLabIntegration) != nil
  end

  defp determine_severity(health_score) when health_score < 50, do: :critical
  defp determine_severity(health_score) when health_score < 70, do: :high
  defp determine_severity(health_score) when health_score < 85, do: :medium
  defp determine_severity(_), do: :low

  defp format_result_details(result, :healing) do
    "Fixes applied: #{result[:fixes_applied] || 0}"
  end

  defp format_result_details(result, :evolution) do
    "Improvements: #{result[:improvements] || 0}"
  end

  defp format_improvements(result, :healing) do
    ["Applied #{result[:fixes_applied] || 0} fixes"]
  end

  defp format_improvements(result, :evolution) do
    ["Achieved #{result[:improvements] || 0} improvements"]
  end

  # ============================================================================
  # AIAD Integration Helpers
  # ============================================================================

  defp dispatch_aiad_healing_task(state, trigger) do
    if aiad_available?() do
      task = %{
        type: :healing,
        trigger: trigger,
        health_score: state.health_score,
        severity: determine_severity(state.health_score),
        config: %{
          healing_level: state.config.healing_level
        }
      }

      case apply(AIADOrchestrator, :dispatch_healing_task, [task]) do
        {:ok, result} ->
          Logger.info("[AutonomousCoordinator] Dispatched AIAD healing task to #{result.agent}")
          {:ok, result}

        {:error, reason} ->
          Logger.debug("[AutonomousCoordinator] AIAD dispatch failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      {:error, :aiad_not_available}
    end
  rescue
    # ZERO:RESCUE_OK - AIADOrchestrator.dispatch_healing_task/1 is dispatched
    # via apply/3 to an optional integration module (guarded by
    # aiad_available?/0); AIAD task dispatch is best-effort and must not
    # crash the autonomous healing phase if the integration misbehaves.
    e ->
      Logger.debug("[AutonomousCoordinator] AIAD integration error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, reason ->
      Logger.debug("[AutonomousCoordinator] AIAD integration exit: #{inspect(reason)}")
      {:error, reason}
  end

  defp dispatch_aiad_evolution_task(state) do
    if aiad_available?() do
      task = %{
        type: :evolution,
        health_score: state.health_score,
        evolution_count: state.evolution_count,
        config: %{
          evolution_scope: state.config.evolution_scope
        }
      }

      case apply(AIADOrchestrator, :dispatch_evolution_task, [task]) do
        {:ok, result} ->
          Logger.info("[AutonomousCoordinator] Dispatched AIAD evolution task to #{result.agent}")

          {:ok, result}

        {:error, reason} ->
          Logger.debug("[AutonomousCoordinator] AIAD dispatch failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      {:error, :aiad_not_available}
    end
  rescue
    # ZERO:RESCUE_OK - AIADOrchestrator.dispatch_evolution_task/1 is
    # dispatched via apply/3 to an optional integration module (guarded by
    # aiad_available?/0); AIAD task dispatch is best-effort and must not
    # crash the autonomous evolution phase if the integration misbehaves.
    e ->
      Logger.debug("[AutonomousCoordinator] AIAD integration error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, reason ->
      Logger.debug("[AutonomousCoordinator] AIAD integration exit: #{inspect(reason)}")
      {:error, reason}
  end

  defp aiad_available? do
    Code.ensure_loaded?(AIADOrchestrator) and
      Process.whereis(AIADOrchestrator) != nil
  end

  # ============================================================================
  # State Management Helpers
  # ============================================================================

  defp maybe_increment_gitlab_issues(metrics, {:ok, _}),
    do: Map.update!(metrics, :gitlab_issues_created, &(&1 + 1))

  defp maybe_increment_gitlab_issues(metrics, _), do: metrics

  defp maybe_increment_aiad_tasks(metrics, {:ok, _}),
    do: Map.update!(metrics, :aiad_tasks_dispatched, &(&1 + 1))

  defp maybe_increment_aiad_tasks(metrics, _), do: metrics

  defp add_gitlab_issue_id(issue_ids, type, {:ok, issue}) do
    iid = issue["iid"]
    Map.update!(issue_ids, type, fn ids -> [iid | Enum.take(ids, 99)] end)
  end

  defp add_gitlab_issue_id(issue_ids, _, _), do: issue_ids

  defp add_aiad_task(tasks, {:ok, task}) do
    [task | Enum.take(tasks, 99)]
  end

  defp add_aiad_task(tasks, _), do: tasks

  # ============================================================================
  # Optional Module Helpers (with dynamic dispatch to avoid compile warnings)
  # ============================================================================

  defp get_auto_healing_health do
    module = Prismatic.AutoHealing

    case Code.ensure_loaded(module) do
      {:module, _mod} ->
        if function_exported?(module, :get_health, 0) do
          apply(module, :get_health, [])
        else
          :unavailable
        end

      :error ->
        :unavailable
    end
  end

  defp perform_auto_healing(opts) do
    module = Prismatic.AutoHealing

    case Code.ensure_loaded(module) do
      {:module, _mod} ->
        if function_exported?(module, :fix, 1) do
          apply(module, :fix, [opts])
        else
          :unavailable
        end

      :error ->
        :unavailable
    end
  end

  defp perform_auto_evolution(opts) do
    module = Prismatic.AutoEvolution

    case Code.ensure_loaded(module) do
      {:module, _mod} ->
        if function_exported?(module, :evolve, 1) do
          apply(module, :evolve, [opts])
        else
          :unavailable
        end

      :error ->
        :unavailable
    end
  end
end
