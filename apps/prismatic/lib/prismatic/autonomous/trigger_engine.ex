defmodule Prismatic.Autonomous.TriggerEngine do
  @moduledoc """
  Real-Time Trigger Engine for Autonomous Evolution and Healing.

  Event-driven architecture that monitors system state and fires automatic
  triggers when conditions are met. Integrates with 3NL for intelligent
  decision making.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    TRIGGER ENGINE                                │
  ├─────────────────────────────────────────────────────────────────┤
  │                                                                  │
  │   ┌────────────────┐                                            │
  │   │  EVENT SOURCES │                                            │
  │   ├────────────────┤                                            │
  │   │ • Compilation  │──┐                                         │
  │   │ • Tests        │  │                                         │
  │   │ • Quality      │  │   ┌─────────────────┐                   │
  │   │ • Network      │  ├──▶│ EVENT PROCESSOR │                   │
  │   │ • Schedule     │  │   └────────┬────────┘                   │
  │   │ • Git Hooks    │──┘            │                            │
  │   └────────────────┘               ▼                            │
  │                         ┌─────────────────────┐                 │
  │                         │  TRIGGER EVALUATOR  │                 │
  │                         │                     │                 │
  │                         │ • Condition Check   │                 │
  │                         │ • Cooldown Check    │                 │
  │                         │ • 3NL Analysis      │                 │
  │                         └──────────┬──────────┘                 │
  │                                    │                            │
  │                                    ▼                            │
  │                         ┌─────────────────────┐                 │
  │                         │  ACTION DISPATCHER  │                 │
  │                         │                     │                 │
  │                         │ • MEGA-EVOLVE       │                 │
  │                         │ • Autoheal L1-L5    │                 │
  │                         │ • Mycelialize       │                 │
  │                         │ • Quality Enforce   │                 │
  │                         └─────────────────────┘                 │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Trigger Types

  1. **Condition Triggers**: Fire when specific conditions are met
  2. **Scheduled Triggers**: Fire at specified intervals (cron-style)
  3. **Event Triggers**: Fire in response to specific events
  4. **Threshold Triggers**: Fire when metrics cross thresholds

  ## Usage

  ```elixir
  # Start the trigger engine
  {:ok, _pid} = TriggerEngine.start_link([])

  # Register a custom trigger
  TriggerEngine.register_trigger(%{
    id: "custom_trigger",
    type: :condition,
    condition: fn state -> state.quality_score < 95 end,
    action: :mega_evolve,
    cooldown_ms: 300_000
  })

  # Fire a trigger manually
  TriggerEngine.fire_trigger("quality_degradation")

  # Check trigger status
  TriggerEngine.get_trigger_status("quality_degradation")
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.Autonomous.ThreeNLFusionEngine
  alias Prismatic.Autonomous.AIADOrchestrator

  @vsn "1.0.0"

  # Trigger check interval (5 seconds)
  @check_interval 5_000

  # Default cooldowns
  @default_cooldowns %{
    compilation_error: 60_000,
    test_failure: 300_000,
    quality_degradation: 300_000,
    network_drop: 600_000,
    scheduled_daily: 86_400_000,
    pre_commit: 0
  }

  @type trigger_id :: String.t()
  @type trigger_type :: :condition | :scheduled | :event | :threshold
  @type action :: :mega_evolve | :autoheal | :mycelialize | :quality_enforce | :custom

  @type trigger :: %{
          id: trigger_id(),
          type: trigger_type(),
          condition: (map() -> boolean()) | String.t(),
          action: action() | (map() -> any()),
          cooldown_ms: non_neg_integer(),
          enabled: boolean(),
          last_fired: DateTime.t() | nil,
          fire_count: non_neg_integer(),
          metadata: map()
        }

  @type state :: %{
          triggers: %{trigger_id() => trigger()},
          system_state: map(),
          metrics: map(),
          started_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Trigger Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all registered triggers.
  """
  @spec list_triggers() :: {:ok, [trigger()]} | {:error, term()}
  def list_triggers do
    GenServer.call(__MODULE__, :list_triggers, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Get status of a specific trigger.
  """
  @spec get_trigger_status(trigger_id()) :: {:ok, trigger()} | {:error, :not_found}
  def get_trigger_status(trigger_id) do
    GenServer.call(__MODULE__, {:get_trigger, trigger_id}, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Register a new trigger.
  """
  @spec register_trigger(map()) :: {:ok, trigger_id()} | {:error, term()}
  def register_trigger(trigger_spec) do
    GenServer.call(__MODULE__, {:register_trigger, trigger_spec}, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Unregister a trigger.
  """
  @spec unregister_trigger(trigger_id()) :: :ok | {:error, :not_found}
  def unregister_trigger(trigger_id) do
    GenServer.call(__MODULE__, {:unregister_trigger, trigger_id}, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Enable or disable a trigger.
  """
  @spec set_trigger_enabled(trigger_id(), boolean()) :: :ok | {:error, :not_found}
  def set_trigger_enabled(trigger_id, enabled) do
    GenServer.call(__MODULE__, {:set_enabled, trigger_id, enabled}, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Manually fire a trigger, bypassing conditions.
  """
  @spec fire_trigger(trigger_id(), keyword()) :: {:ok, map()} | {:error, term()}
  def fire_trigger(trigger_id, opts \\ []) do
    GenServer.call(__MODULE__, {:fire_trigger, trigger_id, opts}, 60_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  @doc """
  Update system state (called by monitors).
  """
  @spec update_system_state(map()) :: :ok
  def update_system_state(state_update) do
    GenServer.cast(__MODULE__, {:update_state, state_update})
  end

  @doc """
  Process an event from event sources.
  """
  @spec process_event(atom(), map()) :: :ok
  def process_event(event_type, event_data) do
    GenServer.cast(__MODULE__, {:process_event, event_type, event_data})
  end

  @doc """
  Get engine metrics.
  """
  @spec get_metrics() :: {:ok, map()} | {:error, term()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  catch
    :exit, _ -> {:error, :engine_not_available}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[TriggerEngine] Initializing autonomous trigger engine")

    state = %{
      triggers: build_default_triggers(),
      system_state: %{
        quality_score: 100,
        mycelial_coverage: 97.8,
        compilation_errors: 0,
        compilation_warnings: 0,
        test_failures: 0,
        test_total: 0,
        quality_violations: 0
      },
      metrics: %{
        triggers_fired: 0,
        events_processed: 0,
        conditions_evaluated: 0,
        actions_executed: 0,
        errors: 0
      },
      started_at: DateTime.utc_now(),
      check_interval: Keyword.get(opts, :check_interval, @check_interval)
    }

    # Schedule periodic trigger checks
    schedule_check(state.check_interval)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:list_triggers, _from, state) do
    triggers = Map.values(state.triggers)
    {:reply, {:ok, triggers}, state}
  end

  @impl GenServer
  def handle_call({:get_trigger, trigger_id}, _from, state) do
    case Map.get(state.triggers, trigger_id) do
      nil -> {:reply, {:error, :not_found}, state}
      trigger -> {:reply, {:ok, trigger}, state}
    end
  end

  @impl GenServer
  def handle_call({:register_trigger, spec}, _from, state) do
    trigger = build_trigger_from_spec(spec)
    new_triggers = Map.put(state.triggers, trigger.id, trigger)

    Logger.info("[TriggerEngine] Registered trigger: #{trigger.id}")
    {:reply, {:ok, trigger.id}, %{state | triggers: new_triggers}}
  end

  @impl GenServer
  def handle_call({:unregister_trigger, trigger_id}, _from, state) do
    if Map.has_key?(state.triggers, trigger_id) do
      new_triggers = Map.delete(state.triggers, trigger_id)
      Logger.info("[TriggerEngine] Unregistered trigger: #{trigger_id}")
      {:reply, :ok, %{state | triggers: new_triggers}}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:set_enabled, trigger_id, enabled}, _from, state) do
    case Map.get(state.triggers, trigger_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      trigger ->
        updated_trigger = %{trigger | enabled: enabled}
        new_triggers = Map.put(state.triggers, trigger_id, updated_trigger)
        Logger.info("[TriggerEngine] Trigger #{trigger_id} enabled=#{enabled}")
        {:reply, :ok, %{state | triggers: new_triggers}}
    end
  end

  @impl GenServer
  def handle_call({:fire_trigger, trigger_id, opts}, _from, state) do
    force = Keyword.get(opts, :force, false)

    case Map.get(state.triggers, trigger_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      trigger ->
        if force or can_fire?(trigger) do
          {result, new_state} = execute_trigger(trigger, state, force)
          {:reply, {:ok, result}, new_state}
        else
          {:reply, {:error, :cooldown_active}, state}
        end
    end
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics =
      Map.merge(state.metrics, %{
        active_triggers: Enum.count(state.triggers, fn {_, t} -> t.enabled end),
        total_triggers: map_size(state.triggers),
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      })

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_cast({:update_state, state_update}, state) do
    new_system_state = Map.merge(state.system_state, state_update)
    {:noreply, %{state | system_state: new_system_state}}
  end

  @impl GenServer
  def handle_cast({:process_event, event_type, event_data}, state) do
    Logger.debug("[TriggerEngine] Processing event: #{event_type}")

    new_metrics = Map.update!(state.metrics, :events_processed, &(&1 + 1))
    state = %{state | metrics: new_metrics}

    # Check event-based triggers
    new_state =
      state.triggers
      |> Enum.filter(fn {_, t} -> t.type == :event and t.enabled end)
      |> Enum.reduce(state, fn {_id, trigger}, acc ->
        if matches_event?(trigger, event_type, event_data) do
          {_result, new_acc} = execute_trigger(trigger, acc, false)
          new_acc
        else
          acc
        end
      end)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:check_triggers, state) do
    # Evaluate all condition-based triggers
    new_state =
      state.triggers
      |> Enum.filter(fn {_, t} -> t.type == :condition and t.enabled end)
      |> Enum.reduce(state, fn {_id, trigger}, acc ->
        new_metrics = Map.update!(acc.metrics, :conditions_evaluated, &(&1 + 1))
        acc = %{acc | metrics: new_metrics}

        if should_fire?(trigger, acc.system_state) and can_fire?(trigger) do
          {_result, new_acc} = execute_trigger(trigger, acc, false)
          new_acc
        else
          acc
        end
      end)

    # Schedule next check
    schedule_check(state.check_interval)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[TriggerEngine] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_default_triggers do
    %{
      # Quality degradation trigger
      "quality_degradation" => %{
        id: "quality_degradation",
        type: :condition,
        condition: fn state -> state.quality_score < 95 end,
        action: :mega_evolve,
        cooldown_ms: @default_cooldowns.quality_degradation,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers MEGA-EVOLVE when quality drops below 95",
          severity: :high
        }
      },

      # Network coverage drop trigger
      "network_drop" => %{
        id: "network_drop",
        type: :condition,
        condition: fn state -> state.mycelial_coverage < 90.0 end,
        action: :mycelialize,
        cooldown_ms: @default_cooldowns.network_drop,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers mycelialize when network coverage drops below 90%",
          severity: :medium
        }
      },

      # Compilation error trigger
      "compilation_error" => %{
        id: "compilation_error",
        type: :condition,
        condition: fn state -> state.compilation_errors > 0 end,
        action: :autoheal_l5,
        cooldown_ms: @default_cooldowns.compilation_error,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers L5 autonomous healing on compilation errors",
          severity: :critical
        }
      },

      # Compilation warning trigger
      "compilation_warning" => %{
        id: "compilation_warning",
        type: :condition,
        condition: fn state -> state.compilation_warnings > 0 end,
        action: :autoheal_l3,
        cooldown_ms: 120_000,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers L3 preventive healing on compilation warnings",
          severity: :medium
        }
      },

      # Test failure trigger
      "test_failure" => %{
        id: "test_failure",
        type: :condition,
        condition: fn state -> state.test_failures > 0 end,
        action: :autoheal_l2,
        cooldown_ms: @default_cooldowns.test_failure,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers L2 predictive healing on test failures",
          severity: :high
        }
      },

      # Quality violations trigger
      "quality_violation" => %{
        id: "quality_violation",
        type: :condition,
        condition: fn state -> state.quality_violations > 0 end,
        action: :autoheal_l5,
        cooldown_ms: 120_000,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers L5 autonomous healing on quality violations",
          severity: :high
        }
      },

      # Pre-commit healing (event-based)
      "pre_commit" => %{
        id: "pre_commit",
        type: :event,
        condition: "git:pre_commit",
        action: :quick_scan,
        cooldown_ms: @default_cooldowns.pre_commit,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers quick scan on pre-commit hook",
          severity: :low
        }
      },

      # CI failure trigger (event-based)
      "ci_failure" => %{
        id: "ci_failure",
        type: :event,
        condition: "ci:failure",
        action: :autoheal_continuous,
        cooldown_ms: 300_000,
        enabled: true,
        last_fired: nil,
        fire_count: 0,
        metadata: %{
          description: "Triggers continuous healing on CI failure",
          severity: :critical
        }
      }
    }
  end

  defp build_trigger_from_spec(spec) do
    %{
      id: Map.get(spec, :id, generate_trigger_id()),
      type: Map.get(spec, :type, :condition),
      condition: Map.fetch!(spec, :condition),
      action: Map.fetch!(spec, :action),
      cooldown_ms: Map.get(spec, :cooldown_ms, 60_000),
      enabled: Map.get(spec, :enabled, true),
      last_fired: nil,
      fire_count: 0,
      metadata: Map.get(spec, :metadata, %{})
    }
  end

  defp generate_trigger_id do
    "trigger_#{:erlang.unique_integer([:positive])}"
  end

  defp should_fire?(trigger, system_state) when is_function(trigger.condition, 1) do
    try do
      trigger.condition.(system_state)
    rescue
      _ -> false
    end
  end

  defp should_fire?(_trigger, _system_state), do: false

  defp can_fire?(%{last_fired: nil}), do: true

  defp can_fire?(trigger) do
    elapsed = DateTime.diff(DateTime.utc_now(), trigger.last_fired, :millisecond)
    elapsed >= trigger.cooldown_ms
  end

  defp matches_event?(trigger, event_type, _event_data) when is_binary(trigger.condition) do
    # Parse condition like "git:pre_commit" or "ci:failure"
    case String.split(trigger.condition, ":") do
      [source, event] ->
        "#{source}:#{event}" == "#{event_type}"

      _ ->
        false
    end
  end

  defp matches_event?(_trigger, _event_type, _event_data), do: false

  defp execute_trigger(trigger, state, force) do
    Logger.info("[TriggerEngine] Firing trigger: #{trigger.id} (force=#{force})")

    # Use 3NL for intelligent decision if available
    decision =
      case ThreeNLFusionEngine.analyze_for_healing(%{
             trigger_id: trigger.id,
             action: trigger.action,
             system_state: state.system_state
           }) do
        {:ok, analysis} -> analysis
        {:error, _} -> nil
      end

    # Execute the action
    result = execute_action(trigger.action, state, decision)

    # Update trigger state
    updated_trigger = %{
      trigger
      | last_fired: DateTime.utc_now(),
        fire_count: trigger.fire_count + 1
    }

    new_triggers = Map.put(state.triggers, trigger.id, updated_trigger)

    new_metrics =
      state.metrics
      |> Map.update!(:triggers_fired, &(&1 + 1))
      |> Map.update!(:actions_executed, &(&1 + 1))

    new_state = %{state | triggers: new_triggers, metrics: new_metrics}

    {
      %{
        trigger_id: trigger.id,
        action: trigger.action,
        result: result,
        fired_at: DateTime.utc_now(),
        three_nl_decision: decision
      },
      new_state
    }
  end

  defp execute_action(:mega_evolve, _state, _decision) do
    Logger.info("[TriggerEngine] Executing MEGA-EVOLVE action")

    case AIADOrchestrator.run_pipeline(:evolution_cycle, %{force: true}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:mycelialize, _state, _decision) do
    Logger.info("[TriggerEngine] Executing mycelialize action")

    case AIADOrchestrator.dispatch_evolution_task(%{type: :mycelialize, cycles: 3}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:autoheal_l5, _state, _decision) do
    Logger.info("[TriggerEngine] Executing autoheal L5 (autonomous) action")

    case AIADOrchestrator.dispatch_healing_task(%{
           type: :healing,
           level: :autonomous,
           force: true
         }) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:autoheal_l3, _state, _decision) do
    Logger.info("[TriggerEngine] Executing autoheal L3 (preventive) action")

    case AIADOrchestrator.dispatch_healing_task(%{type: :healing, level: :preventive}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:autoheal_l2, _state, _decision) do
    Logger.info("[TriggerEngine] Executing autoheal L2 (predictive) action")

    case AIADOrchestrator.dispatch_healing_task(%{type: :healing, level: :predictive}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:autoheal_continuous, _state, _decision) do
    Logger.info("[TriggerEngine] Executing continuous autoheal action")

    case AIADOrchestrator.dispatch_healing_task(%{
           type: :healing,
           level: :autonomous,
           continuous: true,
           cycles: 5
         }) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:quick_scan, _state, _decision) do
    Logger.info("[TriggerEngine] Executing quick scan action")

    case AIADOrchestrator.dispatch_healing_task(%{type: :scan, quick: true}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(:quality_enforce, _state, _decision) do
    Logger.info("[TriggerEngine] Executing quality enforcement action")

    case AIADOrchestrator.dispatch_quality_task(%{type: :enforce, threshold: 95}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_action(action, _state, _decision) when is_function(action, 1) do
    Logger.info("[TriggerEngine] Executing custom action function")

    try do
      {:ok, action.(%{})}
    rescue
      e -> {:error, e}
    end
  end

  defp execute_action(action, _state, _decision) do
    Logger.warning("[TriggerEngine] Unknown action: #{inspect(action)}")
    {:error, :unknown_action}
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :check_triggers, interval)
  end
end
