defmodule PrismaticClaude.SessionLifecycle do
  @moduledoc """
  Session Lifecycle Hook System for Universal Autonomous Evolution Protocol.

  Implements the mandatory session lifecycle management as specified in CLAUDE.md:

  - **Session Start**: `mix autoheal.baseline && mix autoevolve status`
  - **Pre-Command**: `mix quality.gates.check --fast`
  - **Post-Command**: `mix autoevolve.scan --quick`
  - **Session End**: `mix autoheal.cycle && mix autoevolve.mega`

  ## Architecture

  The system uses a GenServer to manage lifecycle state with:
  - ETS-based state persistence for crash recovery
  - Priority-based hook registration
  - Telemetry integration for monitoring
  - Graceful failure handling with circuit breaker pattern

  ## Usage

      # Start the lifecycle manager
      {:ok, _pid} = PrismaticClaude.SessionLifecycle.start_link([])

      # Register a custom hook
      :ok = PrismaticClaude.SessionLifecycle.register_hook(:pre_command, &my_hook/1, priority: 50)

      # Trigger lifecycle events
      :ok = PrismaticClaude.SessionLifecycle.trigger(:session_start)

      # Get lifecycle status
      status = PrismaticClaude.SessionLifecycle.status()

  ## Configuration

      config :prismatic_claude, :session_lifecycle,
        enabled: true,
        auto_detect_session: true,
        hooks_timeout_ms: 30_000,
        circuit_breaker_threshold: 3,
        ets_table: :session_lifecycle_state

  ## Telemetry Events

  The following telemetry events are emitted:

  - `[:prismatic_claude, :session_lifecycle, :hook, :start]`
  - `[:prismatic_claude, :session_lifecycle, :hook, :stop]`
  - `[:prismatic_claude, :session_lifecycle, :hook, :exception]`
  - `[:prismatic_claude, :session_lifecycle, :event, :triggered]`
  - `[:prismatic_claude, :session_lifecycle, :circuit_breaker, :opened]`
  - `[:prismatic_claude, :session_lifecycle, :circuit_breaker, :closed]`
  """

  use GenServer

  alias PrismaticClaude.SessionHooks

  require Logger

  # ETS table name for state persistence
  @ets_table :session_lifecycle_state

  # Default configuration
  @default_hooks_timeout_ms 30_000
  @default_circuit_breaker_threshold 3
  @default_circuit_breaker_reset_ms 60_000

  # Event types
  @event_types [:session_start, :pre_command, :post_command, :session_end]

  @type event_type :: :session_start | :pre_command | :post_command | :session_end
  @type hook_fn :: (map() -> :ok | {:ok, term()} | {:error, term()})
  @type hook_entry :: %{
          id: String.t(),
          event: event_type(),
          callback: hook_fn(),
          priority: non_neg_integer(),
          enabled: boolean(),
          description: String.t() | nil,
          registered_at: DateTime.t()
        }

  @type circuit_breaker_state :: %{
          status: :closed | :open | :half_open,
          failures: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          reset_at: DateTime.t() | nil
        }

  @type state :: %{
          session_id: String.t(),
          started_at: DateTime.t(),
          hooks: %{event_type() => [hook_entry()]},
          circuit_breakers: %{String.t() => circuit_breaker_state()},
          execution_history: [map()],
          config: map(),
          ets_table: atom()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the SessionLifecycle GenServer.

  ## Options

  - `:enabled` - Enable/disable the lifecycle system (default: true)
  - `:auto_detect_session` - Automatically detect session boundaries (default: true)
  - `:hooks_timeout_ms` - Timeout for hook execution (default: 30000)
  - `:circuit_breaker_threshold` - Failures before circuit opens (default: 3)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a hook for a lifecycle event.

  ## Parameters

  - `event` - Event type (:session_start, :pre_command, :post_command, :session_end)
  - `callback` - Function to execute (receives context map, returns :ok or {:error, reason})
  - `opts` - Options including :priority (0-100, lower runs first), :description

  ## Examples

      # Register with default priority
      :ok = SessionLifecycle.register_hook(:pre_command, &my_hook/1)

      # Register with high priority (runs first)
      :ok = SessionLifecycle.register_hook(:session_start, &critical_hook/1, priority: 10)

  """
  @spec register_hook(event_type(), hook_fn(), keyword()) :: :ok | {:error, term()}
  def register_hook(event, callback, opts \\ []) when event in @event_types do
    GenServer.call(__MODULE__, {:register_hook, event, callback, opts}, 15_000)
  end

  @doc """
  Unregisters a hook by its ID.
  """
  @spec unregister_hook(String.t()) :: :ok | {:error, :not_found}
  def unregister_hook(hook_id) when is_binary(hook_id) do
    GenServer.call(__MODULE__, {:unregister_hook, hook_id}, 15_000)
  end

  @doc """
  Triggers a lifecycle event, executing all registered hooks.

  ## Parameters

  - `event` - Event type to trigger
  - `context` - Optional context map passed to hooks

  ## Returns

  - `{:ok, results}` - All hooks executed successfully
  - `{:error, reason}` - One or more hooks failed

  """
  @spec trigger(event_type(), map()) :: {:ok, [term()]} | {:error, term()}
  def trigger(event, context \\ %{}) when event in @event_types do
    GenServer.call(__MODULE__, {:trigger, event, context}, 60_000)
  end

  @doc """
  Returns the current lifecycle status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Lists all registered hooks, optionally filtered by event type.
  """
  @spec list_hooks(event_type() | nil) :: [hook_entry()]
  def list_hooks(event \\ nil) do
    GenServer.call(__MODULE__, {:list_hooks, event}, 15_000)
  end

  @doc """
  Enables or disables a specific hook.
  """
  @spec set_hook_enabled(String.t(), boolean()) :: :ok | {:error, :not_found}
  def set_hook_enabled(hook_id, enabled) when is_binary(hook_id) and is_boolean(enabled) do
    GenServer.call(__MODULE__, {:set_hook_enabled, hook_id, enabled}, 15_000)
  end

  @doc """
  Resets the circuit breaker for a specific hook.
  """
  @spec reset_circuit_breaker(String.t()) :: :ok | {:error, :not_found}
  def reset_circuit_breaker(hook_id) when is_binary(hook_id) do
    GenServer.call(__MODULE__, {:reset_circuit_breaker, hook_id}, 15_000)
  end

  @doc """
  Gets the execution history for the current session.
  """
  @spec execution_history(keyword()) :: [map()]
  def execution_history(opts \\ []) do
    GenServer.call(__MODULE__, {:execution_history, opts}, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    # Initialize ETS table for state persistence
    ets_table = init_ets_table()

    # Generate session ID
    session_id = generate_session_id()

    # Load configuration
    config = load_config(opts)

    # Initialize state
    state = %{
      session_id: session_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      hooks: %{
        session_start: [],
        pre_command: [],
        post_command: [],
        session_end: []
      },
      circuit_breakers: %{},
      execution_history: [],
      config: config,
      ets_table: ets_table
    }

    # Register default hooks
    state = register_default_hooks(state)

    # Persist initial state
    persist_state(state)

    # Emit telemetry
    emit_telemetry([:session_lifecycle, :started], %{session_id: session_id}, %{
      config: config
    })

    Logger.info("[SessionLifecycle] Started session #{session_id}")

    # Schedule automatic session detection if enabled
    if config.auto_detect_session do
      schedule_session_detection()
    end

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_hook, event, callback, opts}, _from, state) do
    hook_id = generate_hook_id()
    priority = Keyword.get(opts, :priority, 50)
    description = Keyword.get(opts, :description)

    hook_entry = %{
      id: hook_id,
      event: event,
      callback: callback,
      priority: priority,
      enabled: true,
      description: description,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Add hook and sort by priority
    hooks_for_event = [hook_entry | Map.get(state.hooks, event, [])]
    sorted_hooks = Enum.sort_by(hooks_for_event, & &1.priority)
    new_hooks = Map.put(state.hooks, event, sorted_hooks)

    # Initialize circuit breaker for this hook
    new_circuit_breakers =
      Map.put(state.circuit_breakers, hook_id, %{
        status: :closed,
        failures: 0,
        last_failure: nil,
        reset_at: nil
      })

    new_state = %{state | hooks: new_hooks, circuit_breakers: new_circuit_breakers}
    persist_state(new_state)

    Logger.debug("[SessionLifecycle] Registered hook #{hook_id} for #{event}")

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:unregister_hook, hook_id}, _from, state) do
    # Find and remove the hook
    {found, new_hooks} =
      Enum.reduce(state.hooks, {false, %{}}, fn {event, hooks}, {found_acc, hooks_acc} ->
        {remaining, was_found} =
          Enum.reduce(hooks, {[], found_acc}, fn hook, {list_acc, found} ->
            if hook.id == hook_id do
              {list_acc, true}
            else
              {[hook | list_acc], found}
            end
          end)

        {was_found, Map.put(hooks_acc, event, Enum.reverse(remaining))}
      end)

    if found do
      new_circuit_breakers = Map.delete(state.circuit_breakers, hook_id)
      new_state = %{state | hooks: new_hooks, circuit_breakers: new_circuit_breakers}
      persist_state(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:trigger, event, context}, _from, state) do
    if state.config.enabled do
      hooks = Map.get(state.hooks, event, [])
      enabled_hooks = Enum.filter(hooks, & &1.enabled)

      start_time = System.monotonic_time(:millisecond)

      # Emit trigger event
      emit_telemetry([:session_lifecycle, :event, :triggered], %{count: length(enabled_hooks)}, %{
        event: event,
        session_id: state.session_id
      })

      # Execute hooks with circuit breaker protection
      {results, new_state} = execute_hooks(enabled_hooks, event, context, state)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Record execution in history
      execution_record = %{
        event: event,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        duration_ms: duration_ms,
        hooks_executed: length(enabled_hooks),
        results: summarize_results(results),
        success: Enum.all?(results, fn {status, _} -> status == :ok end)
      }

      new_history = [execution_record | new_state.execution_history] |> Enum.take(100)
      final_state = %{new_state | execution_history: new_history}
      persist_state(final_state)

      # Determine overall result
      reply =
        if Enum.all?(results, fn {status, _} -> status == :ok end) do
          {:ok, Enum.map(results, fn {_, result} -> result end)}
        else
          {:error, {:partial_failure, results}}
        end

      {:reply, reply, final_state}
    else
      {:reply, {:ok, [:disabled]}, state}
    end
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    uptime_seconds = DateTime.diff(now, state.started_at, :second)

    total_hooks =
      Enum.reduce(state.hooks, 0, fn {_, hooks}, acc -> acc + length(hooks) end)

    enabled_hooks =
      Enum.reduce(state.hooks, 0, fn {_, hooks}, acc ->
        acc + Enum.count(hooks, & &1.enabled)
      end)

    open_circuits =
      Enum.count(state.circuit_breakers, fn {_, cb} -> cb.status == :open end)

    recent_executions = Enum.take(state.execution_history, 10)

    success_rate =
      if state.execution_history == [] do
        100.0
      else
        successes = Enum.count(state.execution_history, & &1.success)
        Float.round(successes / length(state.execution_history) * 100, 1)
      end

    status = %{
      session_id: state.session_id,
      started_at: state.started_at,
      uptime_seconds: uptime_seconds,
      enabled: state.config.enabled,
      total_hooks: total_hooks,
      enabled_hooks: enabled_hooks,
      open_circuits: open_circuits,
      executions_count: length(state.execution_history),
      success_rate: success_rate,
      recent_executions: recent_executions,
      config: state.config
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:list_hooks, nil}, _from, state) do
    all_hooks = Enum.flat_map(state.hooks, fn {_, hooks} -> hooks end)
    {:reply, all_hooks, state}
  end

  @impl GenServer
  def handle_call({:list_hooks, event}, _from, state) do
    hooks = Map.get(state.hooks, event, [])
    {:reply, hooks, state}
  end

  @impl GenServer
  def handle_call({:set_hook_enabled, hook_id, enabled}, _from, state) do
    {found, new_hooks} =
      Enum.reduce(state.hooks, {false, %{}}, fn {event, hooks}, {found_acc, hooks_acc} ->
        {updated, was_found} =
          Enum.reduce(hooks, {[], found_acc}, fn hook, {list_acc, found} ->
            if hook.id == hook_id do
              {[%{hook | enabled: enabled} | list_acc], true}
            else
              {[hook | list_acc], found}
            end
          end)

        {was_found, Map.put(hooks_acc, event, Enum.reverse(updated))}
      end)

    if found do
      new_state = %{state | hooks: new_hooks}
      persist_state(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:reset_circuit_breaker, hook_id}, _from, state) do
    if Map.has_key?(state.circuit_breakers, hook_id) do
      new_cb = %{
        status: :closed,
        failures: 0,
        last_failure: nil,
        reset_at: nil
      }

      new_circuit_breakers = Map.put(state.circuit_breakers, hook_id, new_cb)
      new_state = %{state | circuit_breakers: new_circuit_breakers}
      persist_state(new_state)

      emit_telemetry([:session_lifecycle, :circuit_breaker, :closed], %{}, %{
        hook_id: hook_id,
        reason: :manual_reset
      })

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:execution_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    event_filter = Keyword.get(opts, :event)

    history =
      state.execution_history
      |> maybe_filter_by_event(event_filter)
      |> Enum.take(limit)

    {:reply, history, state}
  end

  @impl GenServer
  def handle_info(:check_session_boundaries, state) do
    # Check for session boundary indicators
    new_state = check_session_boundaries(state)

    # Reschedule
    if state.config.auto_detect_session do
      schedule_session_detection()
    end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:check_circuit_breakers, state) do
    # Check if any circuit breakers should be reset
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_circuit_breakers =
      Enum.reduce(state.circuit_breakers, %{}, fn {hook_id, cb}, acc ->
        new_cb =
          if cb.status == :open and cb.reset_at do
            if DateTime.compare(now, cb.reset_at) in [:gt, :eq] do
              emit_telemetry([:session_lifecycle, :circuit_breaker, :half_open], %{}, %{
                hook_id: hook_id
              })

              %{cb | status: :half_open}
            else
              cb
            end
          else
            cb
          end

        Map.put(acc, hook_id, new_cb)
      end)

    new_state = %{state | circuit_breakers: new_circuit_breakers}
    persist_state(new_state)

    # Reschedule
    Process.send_after(self(), :check_circuit_breakers, 10_000)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("[SessionLifecycle] Terminating session #{state.session_id}: #{inspect(reason)}")

    # Trigger session_end hooks if terminating normally
    if reason == :normal do
      _ = execute_hooks_sync(Map.get(state.hooks, :session_end, []), :session_end, %{}, state)
    end

    # Cleanup ETS
    try do
      :ets.delete(state.ets_table)
    rescue
      _ -> :ok
    end

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp init_ets_table do
    table_name =
      Application.get_env(:prismatic_claude, :session_lifecycle, [])
      |> Keyword.get(:ets_table, @ets_table)

    # Check if table already exists (for recovery)
    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table, {:read_concurrency, true}])
        table_name

      _ref ->
        table_name
    end
  end

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic_claude, :session_lifecycle, [])

    %{
      enabled: Keyword.get(opts, :enabled, Keyword.get(app_config, :enabled, true)),
      auto_detect_session:
        Keyword.get(
          opts,
          :auto_detect_session,
          Keyword.get(app_config, :auto_detect_session, true)
        ),
      hooks_timeout_ms:
        Keyword.get(
          opts,
          :hooks_timeout_ms,
          Keyword.get(app_config, :hooks_timeout_ms, @default_hooks_timeout_ms)
        ),
      circuit_breaker_threshold:
        Keyword.get(
          opts,
          :circuit_breaker_threshold,
          Keyword.get(app_config, :circuit_breaker_threshold, @default_circuit_breaker_threshold)
        ),
      circuit_breaker_reset_ms:
        Keyword.get(
          opts,
          :circuit_breaker_reset_ms,
          Keyword.get(app_config, :circuit_breaker_reset_ms, @default_circuit_breaker_reset_ms)
        )
    }
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp generate_hook_id do
    :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
  end

  defp register_default_hooks(state) do
    # Register default hooks from SessionHooks module
    default_hooks = SessionHooks.default_hooks()

    Enum.reduce(default_hooks, state, fn {event, callback, opts}, acc_state ->
      hook_id = generate_hook_id()
      priority = Keyword.get(opts, :priority, 50)
      description = Keyword.get(opts, :description)

      hook_entry = %{
        id: hook_id,
        event: event,
        callback: callback,
        priority: priority,
        enabled: true,
        description: description,
        registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      hooks_for_event = [hook_entry | Map.get(acc_state.hooks, event, [])]
      sorted_hooks = Enum.sort_by(hooks_for_event, & &1.priority)
      new_hooks = Map.put(acc_state.hooks, event, sorted_hooks)

      new_circuit_breakers =
        Map.put(acc_state.circuit_breakers, hook_id, %{
          status: :closed,
          failures: 0,
          last_failure: nil,
          reset_at: nil
        })

      %{acc_state | hooks: new_hooks, circuit_breakers: new_circuit_breakers}
    end)
  end

  defp execute_hooks(hooks, event, context, state) do
    Enum.reduce(hooks, {[], state}, fn hook, {results_acc, state_acc} ->
      cb = Map.get(state_acc.circuit_breakers, hook.id)

      if cb && cb.status == :open do
        Logger.debug("[SessionLifecycle] Hook #{hook.id} skipped - circuit open")
        {[{:ok, :circuit_open} | results_acc], state_acc}
      else
        {result, new_state} = execute_single_hook(hook, event, context, state_acc)
        {[result | results_acc], new_state}
      end
    end)
    |> then(fn {results, final_state} -> {Enum.reverse(results), final_state} end)
  end

  defp execute_single_hook(hook, event, context, state) do
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry([:session_lifecycle, :hook, :start], %{}, %{
      hook_id: hook.id,
      event: event
    })

    enriched_context =
      Map.merge(context, %{
        session_id: state.session_id,
        event: event,
        hook_id: hook.id
      })

    result =
      try do
        # Run hook in isolated process to prevent exceptions from crashing GenServer
        run_hook_isolated(hook.callback, enriched_context, state.config.hooks_timeout_ms)
      rescue
        e ->
          {:error, {:exception, Exception.message(e)}}
      catch
        kind, value ->
          {:error, {kind, value}}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Update circuit breaker based on result
    new_state = update_circuit_breaker(hook.id, result, state)

    # Emit telemetry
    case result do
      :ok ->
        emit_telemetry([:session_lifecycle, :hook, :stop], %{duration_ms: duration_ms}, %{
          hook_id: hook.id,
          event: event,
          success: true
        })

        {{:ok, :success}, new_state}

      {:ok, value} ->
        emit_telemetry([:session_lifecycle, :hook, :stop], %{duration_ms: duration_ms}, %{
          hook_id: hook.id,
          event: event,
          success: true
        })

        {{:ok, value}, new_state}

      {:error, reason} ->
        emit_telemetry([:session_lifecycle, :hook, :exception], %{duration_ms: duration_ms}, %{
          hook_id: hook.id,
          event: event,
          error: inspect(reason)
        })

        Logger.warning("[SessionLifecycle] Hook #{hook.id} failed: #{inspect(reason)}")
        {{:error, reason}, new_state}
    end
  end

  defp execute_hooks_sync(hooks, event, context, state) do
    Enum.reduce(hooks, [], fn hook, acc ->
      cb = Map.get(state.circuit_breakers, hook.id)

      if cb && cb.status == :open do
        [{:ok, :circuit_open} | acc]
      else
        enriched_context =
          Map.merge(context, %{
            session_id: state.session_id,
            event: event,
            hook_id: hook.id
          })

        result =
          try do
            hook.callback.(enriched_context)
          rescue
            e -> {:error, Exception.message(e)}
          end

        [{:ok, result} | acc]
      end
    end)
    |> Enum.reverse()
  end

  defp update_circuit_breaker(hook_id, result, state) do
    cb = Map.get(state.circuit_breakers, hook_id, %{status: :closed, failures: 0})

    new_cb =
      case result do
        :ok ->
          if cb.status == :half_open do
            emit_telemetry([:session_lifecycle, :circuit_breaker, :closed], %{}, %{
              hook_id: hook_id,
              reason: :success
            })
          end

          %{cb | status: :closed, failures: 0}

        {:ok, _} ->
          if cb.status == :half_open do
            emit_telemetry([:session_lifecycle, :circuit_breaker, :closed], %{}, %{
              hook_id: hook_id,
              reason: :success
            })
          end

          %{cb | status: :closed, failures: 0}

        {:error, _} ->
          new_failures = cb.failures + 1
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          if new_failures >= state.config.circuit_breaker_threshold do
            reset_at = DateTime.add(now, state.config.circuit_breaker_reset_ms, :millisecond)

            emit_telemetry([:session_lifecycle, :circuit_breaker, :opened], %{}, %{
              hook_id: hook_id,
              failures: new_failures,
              reset_at: reset_at
            })

            Logger.warning("[SessionLifecycle] Circuit breaker opened for hook #{hook_id}")

            %{cb | status: :open, failures: new_failures, last_failure: now, reset_at: reset_at}
          else
            %{cb | failures: new_failures, last_failure: now}
          end
      end

    new_circuit_breakers = Map.put(state.circuit_breakers, hook_id, new_cb)
    %{state | circuit_breakers: new_circuit_breakers}
  end

  defp persist_state(state) do
    serializable_state = %{
      session_id: state.session_id,
      started_at: state.started_at,
      execution_history: state.execution_history,
      config: state.config
    }

    :ets.insert(state.ets_table, {:state, serializable_state})
  rescue
    _ -> :ok
  end

  defp schedule_session_detection do
    Process.send_after(self(), :check_session_boundaries, 60_000)
  end

  # Run hook in an isolated process to prevent exceptions from crashing the GenServer
  defp run_hook_isolated(callback, context, timeout_ms) do
    caller = self()
    ref = make_ref()

    # Spawn an unlinked process to run the hook
    pid =
      spawn(fn ->
        result =
          try do
            callback.(context)
          rescue
            e -> {:error, {:exception, Exception.message(e)}}
          catch
            kind, value -> {:error, {kind, value}}
          end

        send(caller, {:hook_result, ref, result})
      end)

    # Wait for result with timeout
    receive do
      {:hook_result, ^ref, :ok} ->
        :ok

      {:hook_result, ^ref, {:ok, value}} ->
        {:ok, value}

      {:hook_result, ^ref, {:error, reason}} ->
        {:error, reason}

      {:hook_result, ^ref, other} ->
        {:ok, other}
    after
      timeout_ms ->
        Process.exit(pid, :kill)
        {:error, :timeout}
    end
  end

  defp check_session_boundaries(state) do
    # Placeholder for session boundary detection logic
    # This could check for:
    # - Time since last activity
    # - Git repository state changes
    # - User interaction patterns
    state
  end

  defp maybe_filter_by_event(history, nil), do: history

  defp maybe_filter_by_event(history, event) do
    Enum.filter(history, fn record -> record.event == event end)
  end

  defp summarize_results(results) do
    %{
      total: length(results),
      success: Enum.count(results, fn {status, _} -> status == :ok end),
      failed: Enum.count(results, fn {status, _} -> status != :ok end)
    }
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_claude | event],
      Map.put(measurements, :timestamp, System.system_time(:millisecond)),
      metadata
    )
  end
end
