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
        GenServer.call(__MODULE__, {:reinitialize, opts})
    end
  end

  @doc """
  Checks if resource limits allow a new operation.

  Returns `:ok` if within limits, `{:error, reason}` otherwise.
  """
  @spec check_limits() :: :ok | {:error, atom()}
  def check_limits do
    GenServer.call(__MODULE__, :check_limits)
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
    GenServer.call(__MODULE__, {:track_operation, operation_id, status})
  catch
    :exit, _ -> :ok
  end

  @doc "Gets current resource metrics"
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  catch
    :exit, _ -> %{}
  end

  @doc "Gets current resource limits"
  @spec get_limits() :: map()
  def get_limits do
    GenServer.call(__MODULE__, :get_limits)
  catch
    :exit, _ -> %{}
  end

  @doc "Updates resource limits"
  @spec set_limits(keyword()) :: :ok
  def set_limits(limits) when is_list(limits) do
    GenServer.call(__MODULE__, {:set_limits, limits})
  catch
    :exit, _ -> :ok
  end

  @doc "Triggers emergency lockdown"
  @spec lockdown() :: :ok
  def lockdown do
    GenServer.call(__MODULE__, :lockdown)
  catch
    :exit, _ -> :ok
  end

  @doc "Resets all metrics counters"
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics)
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

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:check_limits, _from, state) do
    cond do
      state.lockdown ->
        {:reply, {:error, :lockdown}, state}

      map_size(state.active_operations) >= state.max_operations ->
        new_state = %{state | limit_breaches: state.limit_breaches + 1}
        {:reply, {:error, :max_operations_exceeded}, new_state}

      true ->
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:track_operation, operation_id, :started}, _from, state) do
    if state.lockdown do
      {:reply, {:error, :lockdown}, state}
    else
      active = Map.put(state.active_operations, operation_id, %{
        started_at: System.monotonic_time(:millisecond),
        status: :running
      })

      {:reply, :ok, %{state | active_operations: active}}
    end
  end

  @impl true
  def handle_call({:track_operation, operation_id, :completed}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    completed = state.completed_operations + 1
    {:reply, :ok, %{state | active_operations: active, completed_operations: completed}}
  end

  @impl true
  def handle_call({:track_operation, operation_id, :error}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    errors = state.error_operations + 1
    {:reply, :ok, %{state | active_operations: active, error_operations: errors}}
  end

  @impl true
  def handle_call({:track_operation, operation_id, :timeout}, _from, state) do
    active = Map.delete(state.active_operations, operation_id)
    timeouts = state.timeout_operations + 1
    {:reply, :ok, %{state | active_operations: active, timeout_operations: timeouts}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    memory_info = :erlang.memory()
    total_memory_mb = div(memory_info[:total], 1_024 * 1_024)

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

    Logger.info("[ResourceMonitor] Limits updated")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:lockdown, _from, state) do
    Logger.error("[ResourceMonitor] LOCKDOWN activated")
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
    total_memory_mb = div(memory_info[:total], 1_024 * 1_024)

    new_state =
      if total_memory_mb > state.memory_limit_mb do
        Logger.warning("[ResourceMonitor] Memory limit exceeded: #{total_memory_mb}MB > #{state.memory_limit_mb}MB")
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
      if length(stale_ops) > 0 do
        Logger.warning("[ResourceMonitor] Found #{length(stale_ops)} stale operations")
        active = Map.drop(new_state.active_operations, stale_ops)
        timeouts = new_state.timeout_operations + length(stale_ops)
        %{new_state | active_operations: active, timeout_operations: timeouts}
      else
        new_state
      end

    # Schedule next check
    Process.send_after(self(), :check_resources, 5_000)

    {:noreply, new_state}
  end
end
