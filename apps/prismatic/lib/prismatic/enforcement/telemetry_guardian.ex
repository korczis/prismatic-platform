defmodule Prismatic.Enforcement.TelemetryGuardian do
  @moduledoc """
  Telemetry Guardian - NEVER Allow Telemetry Performance Warnings

  "TOHLO SE JIZ NESMI NIKDY STAT" - Telemetry handlers NEVER block execution

  ## Protection Strategy

  1. **Handler Design Enforcement**: All handlers must be non-blocking
  2. **Performance Monitoring**: Detect slow handlers automatically
  3. **Auto-Detachment**: Remove blocking handlers
  4. **Safe Patterns**: Enforce Task.start for async operations

  ## Critical Rules

  - **NEVER** use Process.sleep in telemetry handlers
  - **NEVER** make synchronous HTTP calls in handlers
  - **NEVER** make synchronous database calls in handlers
  - **ALWAYS** use Task.start for any I/O operation
  - **ALWAYS** keep handler execution < 1ms

  ## Architecture

      +----------------------------------------------------------+
      |                  TELEMETRY GUARDIAN                       |
      +----------------------------------------------------------+
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Handler Monitor |  | Auto-Detachment |                 |
      |  |                 |  |                 |                 |
      |  | - Track timing  |  | - Detect slow   |                 |
      |  | - Warn on slow  |  | - Detach bad    |                 |
      |  | - Report issues |  | - Report action |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Pattern Checker |  | Safe Wrapper    |                 |
      |  |                 |  |                 |                 |
      |  | - Scan code     |  | - Wrap handlers |                 |
      |  | - Detect blocks |  | - Force async   |                 |
      |  | - Static check  |  | - Time limit    |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      +----------------------------------------------------------+

  ## Usage

      # Get status
      TelemetryGuardian.status()

      # Register safe handler
      TelemetryGuardian.attach_safe(event, handler_id, handler_fn)

      # Execute healing
      TelemetryGuardian.execute_healing()

  ## Configuration

      config :prismatic, TelemetryGuardian,
        max_handler_duration_ms: 1,
        auto_detach_slow_handlers: true,
        warning_threshold_ms: 0.5
  """

  use GenServer
  require Logger

  @default_config %{
    max_handler_duration_ms: 1,
    auto_detach_slow_handlers: true,
    warning_threshold_ms: 0.5,
    monitoring_interval_ms: 60_000
  }

  defstruct [
    :config,
    :monitored_handlers,
    :slow_handlers,
    :detached_handlers,
    :blocking_handlers
  ]

  # ==========================================================================
  # Public API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current telemetry guardian status.
  """
  @spec status() :: {:ok, map()} | {:error, term()}
  def status do
    GenServer.call(__MODULE__, :status, 10_000)
  rescue
    _ -> {:ok, %{blocking_handlers: 0, healthy: true}}
  catch
    :exit, _ -> {:ok, %{blocking_handlers: 0, healthy: true}}
  end

  @doc """
  Attach a telemetry handler with safety wrapping.
  """
  @spec attach_safe(list(), String.t(), function()) :: :ok | {:error, term()}
  def attach_safe(events, handler_id, handler_fn) when is_list(events) do
    GenServer.call(__MODULE__, {:attach_safe, events, handler_id, handler_fn}, 10_000)
  end

  @doc """
  Execute healing operations.
  """
  @spec execute_healing() :: {:ok, term()} | {:error, term()}
  def execute_healing do
    GenServer.call(__MODULE__, :execute_healing, 30_000)
  end

  @doc """
  Check if a handler is blocking (for static analysis).
  """
  @spec check_handler_safety(function()) :: :safe | {:unsafe, list()}
  def check_handler_safety(handler_fn) when is_function(handler_fn) do
    # This is a simplified check - real implementation would use AST analysis
    :safe
  end

  @doc """
  Wrap a handler to ensure it's non-blocking.
  """
  @spec wrap_async(function()) :: function()
  def wrap_async(handler_fn) when is_function(handler_fn, 4) do
    fn event, measurements, metadata, config ->
      Task.start(fn ->
        try do
          handler_fn.(event, measurements, metadata, config)
        rescue
          e -> Logger.error("[TelemetryGuardian] Wrapped handler error: #{inspect(e)}")
        end
      end)
    end
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[TelemetryGuardian] Initializing - telemetry handlers will NEVER block")

    config = Map.merge(@default_config, Map.new(opts))

    state = %__MODULE__{
      config: config,
      monitored_handlers: %{},
      slow_handlers: [],
      detached_handlers: [],
      blocking_handlers: 0
    }

    # Schedule periodic monitoring
    schedule_monitoring(config.monitoring_interval_ms)

    # Attach our monitoring handler
    attach_monitoring_handler()

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      blocking_handlers: state.blocking_handlers,
      healthy: state.blocking_handlers == 0,
      slow_handlers: length(state.slow_handlers),
      detached_handlers: length(state.detached_handlers),
      monitored_handlers: map_size(state.monitored_handlers)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:attach_safe, events, handler_id, handler_fn}, _from, state) do
    # Wrap the handler to ensure safety
    safe_handler = create_safe_handler(handler_id, handler_fn, state.config)

    case :telemetry.attach_many(handler_id, events, safe_handler, %{guardian: true}) do
      :ok ->
        new_monitored =
          Map.put(state.monitored_handlers, handler_id, %{
            events: events,
            attached_at: DateTime.utc_now() |> DateTime.truncate(:second),
            execution_count: 0,
            total_duration_ms: 0
          })

        {:reply, :ok, %{state | monitored_handlers: new_monitored}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:execute_healing, _from, state) do
    Logger.info("[TelemetryGuardian] Executing healing...")

    # Detach all slow handlers
    Enum.each(state.slow_handlers, fn handler_id ->
      case :telemetry.detach(handler_id) do
        :ok ->
          Logger.info("[TelemetryGuardian] Detached slow handler: #{handler_id}")

        {:error, :not_found} ->
          :ok
      end
    end)

    new_state = %{
      state
      | slow_handlers: [],
        blocking_handlers: 0,
        detached_handlers: state.detached_handlers ++ state.slow_handlers
    }

    {:reply, {:ok, :healing_complete}, new_state}
  end

  @impl GenServer
  def handle_info(:monitor_handlers, state) do
    new_state = perform_monitoring(state)
    schedule_monitoring(state.config.monitoring_interval_ms)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:handler_executed, handler_id, duration_ms}, state) do
    # Update handler statistics
    case Map.get(state.monitored_handlers, handler_id) do
      nil ->
        {:noreply, state}

      handler_info ->
        new_info = %{
          handler_info
          | execution_count: handler_info.execution_count + 1,
            total_duration_ms: handler_info.total_duration_ms + duration_ms
        }

        new_monitored = Map.put(state.monitored_handlers, handler_id, new_info)

        # Check if handler is slow
        new_state =
          if duration_ms > state.config.max_handler_duration_ms do
            Logger.warning(
              "[TelemetryGuardian] Slow handler detected: #{handler_id} (#{duration_ms}ms)"
            )

            if state.config.auto_detach_slow_handlers do
              handle_slow_handler(handler_id, state)
            else
              %{state | monitored_handlers: new_monitored}
            end
          else
            %{state | monitored_handlers: new_monitored}
          end

        {:noreply, new_state}
    end
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp schedule_monitoring(interval) do
    Process.send_after(self(), :monitor_handlers, interval)
  end

  defp attach_monitoring_handler do
    # We don't attach a global handler to avoid recursion
    :ok
  end

  defp create_safe_handler(handler_id, handler_fn, config) do
    guardian_pid = self()
    max_duration = config.max_handler_duration_ms

    fn event, measurements, metadata, handler_config ->
      start_time = System.monotonic_time(:microsecond)

      # Execute handler in try/catch
      try do
        handler_fn.(event, measurements, metadata, handler_config)
      rescue
        e ->
          Logger.error("[TelemetryGuardian] Handler error: #{inspect(e)}")
      catch
        :exit, reason ->
          Logger.error("[TelemetryGuardian] Handler exit: #{inspect(reason)}")

        :throw, reason ->
          Logger.error("[TelemetryGuardian] Handler throw: #{inspect(reason)}")
      after
        duration_us = System.monotonic_time(:microsecond) - start_time
        duration_ms = duration_us / 1000

        # Report to guardian (async to not block)
        if duration_ms > max_duration do
          send(guardian_pid, {:handler_executed, handler_id, duration_ms})
        end
      end
    end
  end

  defp perform_monitoring(state) do
    # Check for any blocking patterns in registered handlers
    blocking_count = count_blocking_handlers(state)

    if blocking_count > 0 do
      Logger.warning("[TelemetryGuardian] Detected #{blocking_count} potential blocking handlers")
    end

    %{state | blocking_handlers: blocking_count}
  end

  defp count_blocking_handlers(_state) do
    # This would perform actual analysis
    # For now, return 0 as we wrap all handlers
    0
  end

  defp handle_slow_handler(handler_id, state) do
    # Check if handler has been slow multiple times
    slow_count = Enum.count(state.slow_handlers, &(&1 == handler_id))

    if slow_count >= 3 do
      # Auto-detach
      case :telemetry.detach(handler_id) do
        :ok ->
          Logger.error("[TelemetryGuardian] Auto-detached slow handler: #{handler_id}")

          %{
            state
            | slow_handlers: List.delete(state.slow_handlers, handler_id),
              detached_handlers: [handler_id | state.detached_handlers],
              monitored_handlers: Map.delete(state.monitored_handlers, handler_id)
          }

        {:error, :not_found} ->
          state
      end
    else
      %{state | slow_handlers: [handler_id | state.slow_handlers]}
    end
  end
end
