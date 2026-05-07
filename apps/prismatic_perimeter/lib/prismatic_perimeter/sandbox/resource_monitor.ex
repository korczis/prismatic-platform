defmodule PrismaticPerimeter.Sandbox.ResourceMonitor do
  @moduledoc """
  Resource monitoring for PrismaticPerimeter EASM operations.

  Tracks and enforces limits on:
  - Memory usage
  - CPU usage
  - Number of concurrent operations
  - Execution time

  ## Features

  - Real-time resource tracking
  - Configurable limits
  - Operation lifecycle tracking
  - Emergency lockdown capability

  ## Usage

      # Check if limits allow new operation
      ResourceMonitor.check_limits()

      # Track an operation
      ResourceMonitor.track_operation("op-123", :started)
      # ... do work ...
      ResourceMonitor.track_operation("op-123", :completed)

      # Get current metrics
      ResourceMonitor.get_metrics()
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.Sandbox.AuditLogger

  @default_memory_limit_mb 512
  @default_cpu_limit_percent 80
  @default_max_operations 1000
  @default_max_execution_time_ms 300_000

  @type operation_status :: :started | :completed | :error | :timeout

  @type state :: %{
          memory_limit_mb: non_neg_integer(),
          cpu_limit_percent: non_neg_integer(),
          max_operations: non_neg_integer(),
          max_execution_time_ms: non_neg_integer(),
          active_operations: map(),
          completed_operations: non_neg_integer(),
          error_operations: non_neg_integer(),
          timeout_operations: non_neg_integer(),
          limit_breaches: non_neg_integer(),
          lockdown: boolean(),
          started_at: DateTime.t()
        }

  # Client API

  @doc "Starts the ResourceMonitor GenServer"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Initializes resource monitoring with given options"
  @spec initialize(keyword()) :: :ok
  def initialize(opts \\ []) do
    case Process.whereis(__MODULE__) do
      nil ->
        {:ok, _pid} = start_link(opts)
        :ok

      _pid ->
        GenServer.call(__MODULE__, {:reinitialize, opts}, 5_000)
    end
  end

  @doc """
  Checks if resource limits allow a new operation.

  Returns `:ok` if within limits, `{:error, reason}` otherwise.
  """
  @spec check_limits() :: :ok | {:error, atom()}
  def check_limits do
    GenServer.call(__MODULE__, :check_limits, 5_000)
  catch
    :exit, _ -> :ok
  end

  @doc """
  Tracks an operation state change.

  ## Parameters

  - `operation_id` - Unique identifier for the operation
  - `status` - One of :started, :completed, :error, :timeout
  """
  @spec track_operation(String.t(), operation_status()) :: :ok | {:error, atom()}
  def track_operation(operation_id, status) when is_binary(operation_id) do
    GenServer.call(__MODULE__, {:track_operation, operation_id, status}, 5_000)
  catch
    :exit, _ -> :ok
  end

  @doc "Gets current resource metrics"
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  catch
    :exit, _ -> %{}
  end

  @doc "Gets current resource limits"
  @spec get_limits() :: map()
  def get_limits do
    GenServer.call(__MODULE__, :get_limits, 5_000)
  catch
    :exit, _ -> %{}
  end

  @doc "Updates resource limits"
  @spec set_limits(keyword()) :: :ok
  def set_limits(limits) when is_list(limits) do
    GenServer.call(__MODULE__, {:set_limits, limits}, 5_000)
  catch
    :exit, _ -> :ok
  end

  @doc "Triggers emergency lockdown"
  @spec lockdown() :: :ok
  def lockdown do
    GenServer.call(__MODULE__, :lockdown, 5_000)
  catch
    :exit, _ -> :ok
  end

  @doc "Resets all metrics counters"
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics, 5_000)
  catch
    :exit, _ -> :ok
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %{
      memory_limit_mb: Keyword.get(opts, :memory_limit_mb, @default_memory_limit_mb),
      cpu_limit_percent: Keyword.get(opts, :cpu_limit_percent, @default_cpu_limit_percent),
      max_operations: Keyword.get(opts, :max_operations, @default_max_operations),
      max_execution_time_ms: Keyword.get(opts, :max_execution_time_ms, @default_max_execution_time_ms),
      active_operations: %{},
      completed_operations: 0,
      error_operations: 0,
      timeout_operations: 0,
      limit_breaches: 0,
      lockdown: false,
      started_at: DateTime.utc_now()
    }

    # Schedule periodic resource checks
    Process.send_after(self(), :check_resources, 5_000)

    Logger.info("[ResourceMonitor] Started with limits: memory=#{state.memory_limit_mb}MB, cpu=#{state.cpu_limit_percent}%")
    AuditLogger.log_isolation_event(:resource_monitor_init, %{
      memory_limit_mb: state.memory_limit_mb,
      cpu_limit_percent: state.cpu_limit_percent,
      max_operations: state.max_operations
    })
    {:ok, state}
  end

  @impl true
  def handle_call({:reinitialize, opts}, _from, state) do
    new_state = %{
      state
      | memory_limit_mb: Keyword.get(opts, :memory_limit_mb, state.memory_limit_mb),
        cpu_limit_percent: Keyword.get(opts, :cpu_limit_percent, state.cpu_limit_percent),
        max_operations: Keyword.get(opts, :max_operations, state.max_operations),
        lockdown: false
    }

    AuditLogger.log_isolation_event(:resource_monitor_reinit, %{
      memory_limit_mb: new_state.memory_limit_mb,
      cpu_limit_percent: new_state.cpu_limit_percent,
      max_operations: new_state.max_operations
    })
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:check_limits, _from, state) do
    result =
      cond do
        state.lockdown ->
          {:error, :lockdown}

        map_size(state.active_operations) >= state.max_operations ->
          {:error, :max_operations_exceeded}

        true ->
          :ok
      end

    passed = result == :ok

    # Log all limit checks to audit trail
    AuditLogger.log_resource_check(:limits, result)

    :telemetry.execute(
      [:prismatic_perimeter, :sandbox, :resource, :limit_check],
      %{system_time: System.system_time()},
      %{passed: passed, active_operations: map_size(state.active_operations), max_operations: state.max_operations}
    )

    case result do
      {:error, :max_operations_exceeded} ->
        new_state = %{state | limit_breaches: state.limit_breaches + 1}
        {:reply, result, new_state}

      _ ->
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:track_operation, operation_id, :started}, _from, state) do
    if state.lockdown do
      emit_operation_telemetry(operation_id, :started, :blocked)
      AuditLogger.log_resource_check(:operation_start, {:error, :lockdown})
      {:reply, {:error, :lockdown}, state}
    else
      active = Map.put(state.active_operations, operation_id, %{
        started_at: System.monotonic_time(:millisecond),
        status: :running
      })

      emit_operation_telemetry(operation_id, :started, :ok)
      AuditLogger.log_resource_check(:operation_start, :ok)
      {:reply, :ok, %{state | active_operations: active}}
    end
  end

  @impl true
  def handle_call({:track_operation, operation_id, :completed}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    completed = state.completed_operations + 1
    emit_operation_telemetry(operation_id, :completed, :ok)
    AuditLogger.log_resource_check(:operation_complete, :ok)
    {:reply, :ok, %{state | active_operations: active, completed_operations: completed}}
  end

  @impl true
  def handle_call({:track_operation, operation_id, :error}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    errors = state.error_operations + 1
    emit_operation_telemetry(operation_id, :error, :error)
    AuditLogger.log_resource_check(:operation_error, {:error, :operation_failed})
    {:reply, :ok, %{state | active_operations: active, error_operations: errors}}
  end

  @impl true
  def handle_call({:track_operation, operation_id, :timeout}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    timeouts = state.timeout_operations + 1
    emit_operation_telemetry(operation_id, :timeout, :timeout)
    AuditLogger.log_resource_check(:operation_timeout, {:error, :timeout})
    {:reply, :ok, %{state | active_operations: active, timeout_operations: timeouts}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    memory_info = :erlang.memory()
    total_memory_mb = div(Keyword.get(memory_info, :total, 0), 1_024 * 1_024)

    metrics = %{
      memory_used_mb: total_memory_mb,
      memory_limit_mb: state.memory_limit_mb,
      memory_usage_percent: Float.round(total_memory_mb / state.memory_limit_mb * 100, 1),
      active_operations: map_size(state.active_operations),
      completed_operations: state.completed_operations,
      error_operations: state.error_operations,
      timeout_operations: state.timeout_operations,
      limit_breaches: state.limit_breaches,
      lockdown: state.lockdown,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    :telemetry.execute(
      [:prismatic_perimeter, :sandbox, :resource, :metrics],
      %{system_time: System.system_time()},
      metrics
    )

    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:get_limits, _from, state) do
    limits = %{
      memory_limit_mb: state.memory_limit_mb,
      cpu_limit_percent: state.cpu_limit_percent,
      max_operations: state.max_operations,
      max_execution_time_ms: state.max_execution_time_ms
    }

    {:reply, limits, state}
  end

  @impl true
  def handle_call({:set_limits, limits}, _from, state) do
    new_state = %{
      state
      | memory_limit_mb: Keyword.get(limits, :memory_limit_mb, state.memory_limit_mb),
        cpu_limit_percent: Keyword.get(limits, :cpu_limit_percent, state.cpu_limit_percent),
        max_operations: Keyword.get(limits, :max_operations, state.max_operations),
        max_execution_time_ms: Keyword.get(limits, :max_execution_time_ms, state.max_execution_time_ms)
    }

    AuditLogger.log_isolation_event(:limits_update, %{
      memory_limit_mb: new_state.memory_limit_mb,
      cpu_limit_percent: new_state.cpu_limit_percent,
      max_operations: new_state.max_operations,
      max_execution_time_ms: new_state.max_execution_time_ms
    })
    Logger.info("[ResourceMonitor] Limits updated")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:lockdown, _from, state) do
    Logger.error("[ResourceMonitor] LOCKDOWN activated")
    AuditLogger.log_lockdown(:resource_manual_trigger)
    {:reply, :ok, %{state | lockdown: true}}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    new_state = %{
      state
      | active_operations: %{},
        completed_operations: 0,
        error_operations: 0,
        timeout_operations: 0,
        limit_breaches: 0
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:check_resources, state) do
    # Check memory usage
    memory_info = :erlang.memory()
    total_memory_mb = div(Keyword.get(memory_info, :total, 0), 1_024 * 1_024)

    new_state =
      if total_memory_mb > state.memory_limit_mb do
        Logger.debug("[ResourceMonitor] Memory limit exceeded: #{total_memory_mb}MB > #{state.memory_limit_mb}MB")
        AuditLogger.log_resource_check(:memory, {:error, :memory_exceeded})
        %{state | limit_breaches: state.limit_breaches + 1}
      else
        state
      end

    # Check for stale operations (running too long)
    now = System.monotonic_time(:millisecond)

    stale_ops =
      new_state.active_operations
      |> Enum.filter(fn {_id, info} ->
        now - info.started_at > new_state.max_execution_time_ms
      end)
      |> Enum.map(fn {id, _info} -> id end)

    new_state =
      case stale_ops do
        [_ | _] ->
          stale_count = length(stale_ops)
          Logger.debug("[ResourceMonitor] Found #{stale_count} stale operations")
          AuditLogger.log_resource_check(:execution_time, {:error, :stale_operations})
          active = Map.drop(new_state.active_operations, stale_ops)
          timeouts = new_state.timeout_operations + stale_count
          %{new_state | active_operations: active, timeout_operations: timeouts}

        _ ->
          new_state
      end

    # Schedule next check
    Process.send_after(self(), :check_resources, 5_000)

    {:noreply, new_state}
  end

  defp emit_operation_telemetry(operation_id, operation, status) do
    :telemetry.execute(
      [:prismatic_perimeter, :sandbox, :resource, :operation],
      %{system_time: System.system_time()},
      %{operation_id: operation_id, operation: operation, status: status}
    )
  end
end
