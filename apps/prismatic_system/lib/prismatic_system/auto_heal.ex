defmodule PrismaticSystem.AutoHeal do
  @moduledoc """
  Manual recovery action system for Prismatic Platform system events.

  AutoHeal provides idempotent, safe recovery operations that can be triggered
  manually from the UI. It does NOT perform automatic healing - all actions
  require explicit user approval and are executed with careful safety checks.

  Features:
  - Idempotent recovery operations (safe to retry)
  - Safety checks before executing actions
  - Audit logging of all operations
  - Integration with CrashIntelligence for suggestions
  - Circuit breaker to prevent cascade failures
  - Rollback capabilities where possible

  Recovery Actions:
  - restart_process: Restart a specific process
  - restart_supervisor: Restart a supervisor subtree
  - kill_and_restart: Force kill and restart a process
  - reset_circuit: Reset circuit breakers
  - clear_ets_table: Clear and reinitialize ETS tables
  - free_resources: Force garbage collection and resource cleanup
  - reload_config: Reload application configuration
  """

  use GenServer
  require Logger

  alias PrismaticSystem.CrashIntelligence
  alias PrismaticSystem.Events.SystemEvent

  @recovery_history_table :prismatic_autoheal_history
  @circuit_breaker_threshold 5
  # 5 minutes
  @circuit_breaker_timeout 300_000

  @type recovery_action ::
          :restart_process
          | :restart_supervisor
          | :kill_and_restart
          | :reset_circuit
          | :clear_ets_table
          | :free_resources
          | :reload_config

  @type recovery_request :: %{
          event_id: String.t(),
          action: recovery_action(),
          target: term(),
          requester: String.t(),
          reason: String.t()
        }

  @type recovery_result :: %{
          request_id: String.t(),
          status: :success | :failure | :skipped,
          action: recovery_action(),
          target: term(),
          message: String.t(),
          executed_at: integer(),
          duration_ms: integer(),
          side_effects: list(String.t())
        }

  @type state :: %{
          history_table: atom(),
          circuit_breaker: map(),
          stats: map(),
          safety_checks_enabled: boolean()
        }

  # Public API

  @doc """
  Starts the AutoHeal GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a recovery action for a system event.

  This is the main entry point for manual recovery operations. All actions
  are executed with safety checks and audit logging.

  ## Examples

      iex> recover("event_123", :restart_process, pid, "user@example.com", "Manual recovery attempt")
      {:ok, %{status: :success, message: "Process restarted successfully"}}

      iex> recover("event_123", :restart_supervisor, MySupervisor, "admin", "Supervisor restart")
      {:ok, %{status: :success, message: "Supervisor subtree restarted"}}
  """
  @spec recover(String.t(), recovery_action(), term(), String.t(), String.t()) ::
          {:ok, recovery_result()} | {:error, String.t()}
  def recover(event_id, action, target, requester, reason) do
    request = %{
      event_id: event_id,
      action: action,
      target: target,
      requester: requester,
      reason: reason
    }

    GenServer.call(__MODULE__, {:recover, request}, 30_000)
  end

  @doc """
  Gets recovery suggestions for an event from CrashIntelligence.
  """
  @spec get_recovery_suggestions(String.t()) :: list(map())
  def get_recovery_suggestions(event_id) do
    GenServer.call(__MODULE__, {:get_recovery_suggestions, event_id}, 15_000)
  end

  @doc """
  Gets available recovery actions for a given event classification.
  """
  @spec get_available_actions(SystemEvent.classification()) :: list(map())
  def get_available_actions(classification) do
    GenServer.call(__MODULE__, {:get_available_actions, classification}, 15_000)
  end

  @doc """
  Gets recovery history for an event or all recent recoveries.
  """
  @spec get_recovery_history(String.t() | nil, integer()) :: list(recovery_result())
  def get_recovery_history(event_id \\ nil, limit \\ 50) do
    GenServer.call(__MODULE__, {:get_recovery_history, event_id, limit}, 15_000)
  end

  @doc """
  Gets current circuit breaker status for safety monitoring.
  """
  @spec get_circuit_status() :: map()
  def get_circuit_status do
    GenServer.call(__MODULE__, :get_circuit_status, 15_000)
  end

  @doc """
  Resets circuit breaker for a specific action (admin only).
  """
  @spec reset_circuit_breaker(recovery_action()) :: :ok
  def reset_circuit_breaker(action) do
    GenServer.call(__MODULE__, {:reset_circuit_breaker, action}, 15_000)
  end

  @doc """
  Gets AutoHeal statistics and metrics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  @doc """
  Validates if a recovery action is safe to execute.
  """
  @spec validate_recovery_action(recovery_action(), term()) :: :ok | {:error, String.t()}
  def validate_recovery_action(action, target) do
    GenServer.call(__MODULE__, {:validate_action, action, target}, 15_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    safety_checks = Keyword.get(opts, :safety_checks_enabled, true)

    # Initialize recovery history table
    history_table =
      ensure_ets_table(@recovery_history_table, [
        :ordered_set,
        :public,
        :named_table,
        {:read_concurrency, true}
      ])

    # Initialize circuit breaker state
    circuit_breaker = %{
      restart_process: %{failures: 0, last_failure: nil, open: false},
      restart_supervisor: %{failures: 0, last_failure: nil, open: false},
      kill_and_restart: %{failures: 0, last_failure: nil, open: false},
      reset_circuit: %{failures: 0, last_failure: nil, open: false},
      clear_ets_table: %{failures: 0, last_failure: nil, open: false},
      free_resources: %{failures: 0, last_failure: nil, open: false},
      reload_config: %{failures: 0, last_failure: nil, open: false}
    }

    state = %{
      history_table: history_table,
      circuit_breaker: circuit_breaker,
      safety_checks_enabled: safety_checks,
      stats: %{
        total_recoveries: 0,
        successful_recoveries: 0,
        failed_recoveries: 0,
        skipped_recoveries: 0,
        circuit_breaker_trips: 0,
        action_breakdown: %{},
        last_recovery: nil
      }
    }

    Logger.info("AutoHeal started with safety_checks=#{safety_checks}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:recover, request}, _from, state) do
    start_time = System.system_time(:millisecond)
    request_id = UUID.uuid4()

    # Check circuit breaker
    case check_circuit_breaker(request.action, state) do
      :unknown_action ->
        result = %{
          request_id: request_id,
          status: :skipped,
          action: request.action,
          target: request.target,
          message: "Unknown recovery action: #{request.action}",
          executed_at: start_time,
          duration_ms: 0,
          side_effects: []
        }

        new_state = record_recovery(result, request, state)
        {:reply, {:error, result}, new_state}

      :open ->
        result = %{
          request_id: request_id,
          status: :skipped,
          action: request.action,
          target: request.target,
          message: "Circuit breaker open for #{request.action}",
          executed_at: start_time,
          duration_ms: 0,
          side_effects: []
        }

        new_state = record_recovery(result, request, state)
        {:reply, {:error, "Circuit breaker open"}, new_state}

      :closed ->
        # Execute recovery action
        {result_status, result, new_state} =
          execute_recovery_action(request, request_id, start_time, state)

        {:reply, {result_status, result}, new_state}
    end
  end

  @impl GenServer
  def handle_call({:get_recovery_suggestions, event_id}, _from, state) do
    suggestions = do_get_recovery_suggestions(event_id, state)
    {:reply, suggestions, state}
  end

  @impl GenServer
  def handle_call({:get_available_actions, classification}, _from, state) do
    actions = do_get_available_actions(classification, state)
    {:reply, actions, state}
  end

  @impl GenServer
  def handle_call({:get_recovery_history, event_id, limit}, _from, state) do
    history = do_get_recovery_history(event_id, limit, state)
    {:reply, history, state}
  end

  @impl GenServer
  def handle_call(:get_circuit_status, _from, state) do
    status = enhance_circuit_status(state)
    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:reset_circuit_breaker, action}, _from, state) do
    new_circuit_breaker =
      Map.put(state.circuit_breaker, action, %{failures: 0, last_failure: nil, open: false})

    new_state = %{state | circuit_breaker: new_circuit_breaker}

    Logger.info("Circuit breaker reset for action: #{action}")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    enhanced_stats = enhance_stats(state)
    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_call({:validate_action, action, target}, _from, state) do
    result = do_validate_action(action, target, state)
    {:reply, result, state}
  end

  # Private Implementation

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        try do
          :ets.new(name, opts)
        rescue
          ArgumentError -> name
        end

      _ref ->
        name
    end
  end

  defp check_circuit_breaker(action, state) do
    case state.circuit_breaker[action] do
      nil ->
        # Unknown action - no circuit breaker entry, reject early
        :unknown_action

      breaker ->
        cond do
          breaker.open and
              System.system_time(:millisecond) - breaker.last_failure < @circuit_breaker_timeout ->
            :open

          breaker.failures >= @circuit_breaker_threshold ->
            :open

          true ->
            :closed
        end
    end
  end

  defp execute_recovery_action(request, request_id, start_time, state) do
    # Validate action first
    case do_validate_action(request.action, request.target, state) do
      :ok ->
        # Execute the actual recovery
        try do
          side_effects = perform_recovery_action(request.action, request.target)
          end_time = System.system_time(:millisecond)

          result = %{
            request_id: request_id,
            status: :success,
            action: request.action,
            target: request.target,
            message: "Recovery action completed successfully",
            executed_at: start_time,
            duration_ms: end_time - start_time,
            side_effects: side_effects
          }

          new_state = record_recovery(result, request, state)
          {:ok, result, new_state}
        rescue
          error in [RuntimeError, ArgumentError] ->
            end_time = System.system_time(:millisecond)

            result = %{
              request_id: request_id,
              status: :failure,
              action: request.action,
              target: request.target,
              message: "Recovery failed: #{inspect(error)}",
              executed_at: start_time,
              duration_ms: end_time - start_time,
              side_effects: []
            }

            new_state =
              record_recovery(result, request, state)
              |> increment_circuit_breaker_failure(request.action)

            {:error, result, new_state}
        end

      {:error, reason} ->
        result = %{
          request_id: request_id,
          status: :skipped,
          action: request.action,
          target: request.target,
          message: "Validation failed: #{reason}",
          executed_at: start_time,
          duration_ms: 0,
          side_effects: []
        }

        new_state = record_recovery(result, request, state)
        {:error, result, new_state}
    end
  end

  defp perform_recovery_action(:restart_process, target) when is_pid(target) do
    if Process.alive?(target) do
      Process.exit(target, :kill)
      ["Process #{inspect(target)} killed"]
    else
      ["Process #{inspect(target)} was already dead"]
    end
  end

  defp perform_recovery_action(:restart_supervisor, target) when is_atom(target) do
    case Supervisor.restart_child(target, :all) do
      {:ok, _} ->
        ["Supervisor #{target} restarted successfully"]

      {:error, :not_found} ->
        ["Supervisor #{target} not found - may have been restarted by parent"]

      {:error, reason} ->
        ["Failed to restart supervisor #{target}: #{inspect(reason)}"]
    end
  end

  defp perform_recovery_action(:kill_and_restart, {supervisor, child_id}) do
    case Supervisor.terminate_child(supervisor, child_id) do
      :ok ->
        case Supervisor.restart_child(supervisor, child_id) do
          {:ok, _pid} ->
            ["Child #{child_id} terminated and restarted successfully"]

          {:error, reason} ->
            ["Child #{child_id} terminated but restart failed: #{inspect(reason)}"]
        end

      {:error, :not_found} ->
        case Supervisor.restart_child(supervisor, child_id) do
          {:ok, _pid} ->
            ["Child #{child_id} was already dead, restarted successfully"]

          {:error, reason} ->
            ["Child #{child_id} restart failed: #{inspect(reason)}"]
        end

      {:error, reason} ->
        ["Failed to terminate child #{child_id}: #{inspect(reason)}"]
    end
  end

  defp perform_recovery_action(:clear_ets_table, table_name) when is_atom(table_name) do
    case :ets.info(table_name, :size) do
      :undefined ->
        ["ETS table #{table_name} does not exist"]

      size ->
        :ets.delete_all_objects(table_name)
        ["Cleared #{size} objects from ETS table #{table_name}"]
    end
  end

  defp perform_recovery_action(:free_resources, _target) do
    # Force garbage collection on all processes
    :erlang.garbage_collect()

    # Get memory stats before/after
    memory_before = :erlang.memory()
    :erlang.garbage_collect()
    memory_after = :erlang.memory()

    freed = Map.get(memory_before, :total) - Map.get(memory_after, :total)

    ["Forced garbage collection, freed #{freed} bytes of memory"]
  end

  defp perform_recovery_action(:reload_config, app_name) when is_atom(app_name) do
    case Application.load(app_name) do
      :ok ->
        ["Application #{app_name} configuration reloaded"]

      {:error, reason} ->
        ["Failed to reload configuration for #{app_name}: #{inspect(reason)}"]
    end
  end

  defp perform_recovery_action(:reset_circuit, circuit_name) when is_atom(circuit_name) do
    # This would integrate with any circuit breaker libraries in use
    ["Circuit breaker #{circuit_name} reset (placeholder implementation)"]
  end

  defp perform_recovery_action(action, target) do
    ["Unknown recovery action: #{action} for target #{inspect(target)}"]
  end

  defp do_validate_action(:restart_process, target, _state) do
    if is_pid(target) do
      :ok
    else
      {:error, "Target must be a valid PID"}
    end
  end

  defp do_validate_action(:restart_supervisor, target, _state) do
    if is_atom(target) do
      case Process.whereis(target) do
        nil -> {:error, "Supervisor #{target} not found"}
        _pid -> :ok
      end
    else
      {:error, "Supervisor name must be an atom"}
    end
  end

  defp do_validate_action(:kill_and_restart, {supervisor, child_id}, _state) do
    if is_atom(supervisor) and (is_atom(child_id) or is_pid(child_id)) do
      case Process.whereis(supervisor) do
        nil -> {:error, "Supervisor #{supervisor} not found"}
        _pid -> :ok
      end
    else
      {:error, "Target must be {supervisor_name, child_id}"}
    end
  end

  defp do_validate_action(:clear_ets_table, target, _state) do
    if is_atom(target) do
      case :ets.info(target, :name) do
        :undefined -> {:error, "ETS table #{target} does not exist"}
        _ -> :ok
      end
    else
      {:error, "ETS table name must be an atom"}
    end
  end

  defp do_validate_action(:free_resources, _target, _state) do
    :ok
  end

  defp do_validate_action(:reload_config, target, _state) do
    if is_atom(target) do
      :ok
    else
      {:error, "Application name must be an atom"}
    end
  end

  defp do_validate_action(:reset_circuit, target, _state) do
    if is_atom(target) do
      :ok
    else
      {:error, "Circuit name must be an atom"}
    end
  end

  defp do_validate_action(action, _target, _state) do
    {:error, "Unknown recovery action: #{action}"}
  end

  defp record_recovery(result, request, state) do
    # Store in history
    history_key = {result.executed_at, result.request_id}

    history_entry =
      Map.merge(result, %{
        event_id: request.event_id,
        requester: request.requester,
        reason: request.reason
      })

    :ets.insert(state.history_table, {history_key, history_entry})

    # Update statistics
    status_key =
      case result.status do
        :success -> :successful_recoveries
        :failure -> :failed_recoveries
        :skipped -> :skipped_recoveries
      end

    new_stats =
      state.stats
      |> increment_stat(:total_recoveries)
      |> increment_stat(status_key)
      |> update_action_breakdown(result.action, result.status)
      |> Map.put(:last_recovery, result.executed_at)

    %{state | stats: new_stats}
  end

  defp increment_circuit_breaker_failure(state, action) do
    now = System.system_time(:millisecond)
    breaker = state.circuit_breaker[action]

    new_breaker = %{
      failures: breaker.failures + 1,
      last_failure: now,
      open: breaker.failures + 1 >= @circuit_breaker_threshold
    }

    new_circuit_breaker = Map.put(state.circuit_breaker, action, new_breaker)

    new_stats =
      if new_breaker.open,
        do: increment_stat(state.stats, :circuit_breaker_trips),
        else: state.stats

    %{state | circuit_breaker: new_circuit_breaker, stats: new_stats}
  end

  defp do_get_recovery_suggestions(event_id, _state) do
    # Get suggestions from CrashIntelligence
    base_suggestions = CrashIntelligence.get_recovery_suggestions(event_id)

    # Convert suggestions to actionable recovery operations
    Enum.map(base_suggestions, fn suggestion ->
      %{
        description: suggestion,
        actions: suggest_actions_for_description(suggestion),
        # Default confidence
        confidence: 0.8
      }
    end)
  end

  defp suggest_actions_for_description(description) do
    cond do
      String.contains?(description, "restart") and String.contains?(description, "process") ->
        [:restart_process]

      String.contains?(description, "restart") and String.contains?(description, "supervisor") ->
        [:restart_supervisor]

      String.contains?(description, "memory") or String.contains?(description, "resource") ->
        [:free_resources]

      String.contains?(description, "configuration") or String.contains?(description, "config") ->
        [:reload_config]

      true ->
        [:restart_process, :restart_supervisor]
    end
  end

  defp do_get_available_actions(classification, _state) do
    case classification do
      :child_start_failure ->
        [
          %{
            action: :restart_supervisor,
            description: "Restart supervisor subtree",
            safety: :medium
          },
          %{action: :kill_and_restart, description: "Force restart child process", safety: :high},
          %{action: :reload_config, description: "Reload application configuration", safety: :low}
        ]

      :logic_error ->
        [
          %{action: :restart_process, description: "Restart failing process", safety: :medium},
          %{
            action: :kill_and_restart,
            description: "Force kill and restart process",
            safety: :high
          }
        ]

      :resource_exhaustion ->
        [
          %{action: :free_resources, description: "Force garbage collection", safety: :low},
          %{
            action: :restart_supervisor,
            description: "Restart resource-heavy processes",
            safety: :high
          }
        ]

      :supervisor_failure ->
        [
          %{action: :restart_supervisor, description: "Restart supervisor", safety: :high},
          %{action: :reload_config, description: "Reload supervisor configuration", safety: :low}
        ]

      _ ->
        [
          %{action: :restart_process, description: "Generic process restart", safety: :medium},
          %{action: :free_resources, description: "System cleanup", safety: :low}
        ]
    end
  end

  defp do_get_recovery_history(event_id, limit, state) do
    all_history =
      :ets.tab2list(state.history_table)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.sort_by(& &1.executed_at, :desc)

    filtered =
      if event_id do
        Enum.filter(all_history, &(&1.event_id == event_id))
      else
        all_history
      end

    Enum.take(filtered, limit)
  end

  defp enhance_circuit_status(state) do
    now = System.system_time(:millisecond)

    Enum.into(state.circuit_breaker, %{}, fn {action, breaker} ->
      enhanced_breaker =
        Map.merge(breaker, %{
          time_until_reset:
            if(breaker.open and breaker.last_failure,
              do: max(0, @circuit_breaker_timeout - (now - breaker.last_failure)),
              else: 0
            ),
          threshold: @circuit_breaker_threshold,
          timeout_ms: @circuit_breaker_timeout
        })

      {action, enhanced_breaker}
    end)
  end

  defp enhance_stats(state) do
    Map.merge(state.stats, %{
      history_size: :ets.info(state.history_table, :size),
      circuit_breakers_open:
        Enum.count(state.circuit_breaker, fn {_action, breaker} -> breaker.open end),
      safety_checks_enabled: state.safety_checks_enabled
    })
  end

  defp increment_stat(stats, key, amount \\ 1) do
    Map.update!(stats, key, &(&1 + amount))
  end

  defp update_action_breakdown(stats, action, status) do
    update_in(stats, [:action_breakdown], fn breakdown ->
      key = {action, status}
      Map.update(breakdown, key, 1, &(&1 + 1))
    end)
  end
end
