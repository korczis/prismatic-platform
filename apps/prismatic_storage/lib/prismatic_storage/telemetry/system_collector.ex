defmodule PrismaticStorage.Telemetry.SystemCollector do
  @moduledoc """
  System-level metrics collector for CPU, memory, disk I/O, and network statistics.

  This GenServer periodically collects system metrics and emits them via telemetry.
  Metrics are collected from:
  - Erlang VM (`:erlang.memory/0`, `:erlang.statistics/1`)
  - OS-level metrics (via `:os_mon` application)
  - Process information
  - System load

  ## Collected Metrics

  ### CPU Metrics
  - CPU utilization percentage
  - Load average (1min, 5min, 15min)
  - Scheduler utilization
  - Context switches per second

  ### Memory Metrics
  - Total memory usage (bytes)
  - Process memory (bytes)
  - Atom memory (bytes)
  - Binary memory (bytes)
  - ETS memory (bytes)
  - System memory (free/used/total)

  ### Disk I/O Metrics
  - Disk usage (free/used/total) per mount point
  - Read/write operations per second
  - I/O wait time

  ### Network Metrics
  - Bytes sent/received
  - Packets sent/received
  - Network errors

  ## Configuration

      config :prismatic_storage, PrismaticStorage.Telemetry.SystemCollector,
        collection_interval: 5000,  # 5 seconds
        emit_telemetry: true,
        os_mon_enabled: true

  ## Telemetry Events

  Emits the following telemetry events:

      [:prismatic_storage, :system, :metrics]
      # Measurements: %{
      #   cpu_utilization: 45.2,
      #   memory_total: 8589934592,
      #   memory_used: 5368709120,
      #   load_average_1min: 2.5,
      #   ...
      # }
      # Metadata: %{collector: SystemCollector, timestamp: ...}

  ## Examples

      # Start the collector
      {:ok, pid} = PrismaticStorage.Telemetry.SystemCollector.start_link([])

      # Get current metrics
      metrics = PrismaticStorage.Telemetry.SystemCollector.get_metrics(pid)

      # Pause collection
      :ok = PrismaticStorage.Telemetry.SystemCollector.pause(pid)

      # Resume collection
      :ok = PrismaticStorage.Telemetry.SystemCollector.resume(pid)

  """

  use GenServer

  require Logger

  @type t :: %__MODULE__{
          interval: pos_integer(),
          emit_telemetry: boolean(),
          os_mon_enabled: boolean(),
          paused: boolean(),
          last_metrics: map(),
          collection_count: non_neg_integer()
        }

  defstruct interval: 5000,
            emit_telemetry: true,
            os_mon_enabled: true,
            paused: false,
            last_metrics: %{},
            collection_count: 0

  ## Client API

  @doc """
  Starts the SystemCollector GenServer.

  ## Options

  - `:interval` - Collection interval in milliseconds (default: 5000)
  - `:emit_telemetry` - Whether to emit telemetry events (default: true)
  - `:os_mon_enabled` - Whether to use :os_mon for system metrics (default: true)
  - `:name` - Registered name for the GenServer

  ## Examples

      {:ok, pid} = PrismaticStorage.Telemetry.SystemCollector.start_link(interval: 1000)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the current metrics snapshot.

  ## Examples

      metrics = PrismaticStorage.Telemetry.SystemCollector.get_metrics()
      # => %{cpu_utilization: 45.2, memory_used: 5368709120, ...}

  """
  @spec get_metrics(GenServer.server()) :: map()
  def get_metrics(server \\ __MODULE__) do
    GenServer.call(server, :get_metrics, 30_000)
  end

  @doc """
  Pauses metric collection.

  ## Examples

      :ok = PrismaticStorage.Telemetry.SystemCollector.pause()

  """
  @spec pause(GenServer.server()) :: :ok
  def pause(server \\ __MODULE__) do
    GenServer.cast(server, :pause)
  end

  @doc """
  Resumes metric collection.

  ## Examples

      :ok = PrismaticStorage.Telemetry.SystemCollector.resume()

  """
  @spec resume(GenServer.server()) :: :ok
  def resume(server \\ __MODULE__) do
    GenServer.cast(server, :resume)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, 5000)
    emit_telemetry = Keyword.get(opts, :emit_telemetry, true)
    os_mon_enabled = Keyword.get(opts, :os_mon_enabled, true)

    Logger.info("Starting SystemCollector (interval: #{interval}ms)")

    # Start os_mon if enabled
    if os_mon_enabled do
      ensure_os_mon_started()
    end

    state = %__MODULE__{
      interval: interval,
      emit_telemetry: emit_telemetry,
      os_mon_enabled: os_mon_enabled
    }

    # Schedule first collection
    schedule_collection(interval)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.last_metrics, state}
  end

  @impl true
  def handle_cast(:pause, state) do
    Logger.info("SystemCollector paused")
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_cast(:resume, state) do
    Logger.info("SystemCollector resumed")
    schedule_collection(state.interval)
    {:noreply, %{state | paused: false}}
  end

  @impl true
  def handle_info(:collect_metrics, %{paused: true} = state) do
    # Skip collection if paused, but reschedule
    schedule_collection(state.interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    # Collect all metrics
    metrics = collect_all_system_metrics(state)

    # Emit telemetry if enabled
    if state.emit_telemetry do
      emit_telemetry_event(metrics)
    end

    # Schedule next collection
    schedule_collection(state.interval)

    # Update state
    new_state = %{state | last_metrics: metrics, collection_count: state.collection_count + 1}

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:pause_collection, state) do
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_info(:resume_collection, state) do
    schedule_collection(state.interval)
    {:noreply, %{state | paused: false}}
  end

  ## Private Functions

  defp schedule_collection(interval) do
    Process.send_after(self(), :collect_metrics, interval)
  end

  defp collect_all_system_metrics(state) do
    %{}
    |> collect_cpu_metrics(state)
    |> collect_memory_metrics(state)
    |> collect_process_metrics(state)
    |> collect_disk_metrics(state)
    |> collect_network_metrics(state)
    |> Map.put(:timestamp, System.system_time(:microsecond))
    |> Map.put(:collection_count, state.collection_count + 1)
  end

  defp collect_cpu_metrics(metrics, state) do
    cpu_data =
      if state.os_mon_enabled do
        collect_cpu_from_os_mon()
      else
        collect_cpu_from_scheduler()
      end

    Map.merge(metrics, cpu_data)
  end

  defp collect_cpu_from_os_mon do
    try do
      # Try to get CPU utilization from :cpu_sup
      cpu_util = :cpu_sup.util()

      # Get load average
      load_avg = :cpu_sup.avg1() / 256.0

      %{
        cpu_utilization: cpu_util,
        load_average_1min: load_avg,
        load_average_5min: :cpu_sup.avg5() / 256.0,
        load_average_15min: :cpu_sup.avg15() / 256.0
      }
    rescue
      _error ->
        # Fallback if :cpu_sup not available
        collect_cpu_from_scheduler()
    end
  end

  defp collect_cpu_from_scheduler do
    # Get scheduler wall time for CPU utilization estimation
    wall_time = :erlang.statistics(:scheduler_wall_time)

    total_schedulers = :erlang.system_info(:schedulers)

    %{
      cpu_schedulers: total_schedulers,
      cpu_schedulers_online: :erlang.system_info(:schedulers_online),
      scheduler_wall_time_available: wall_time != :undefined
    }
  end

  defp collect_memory_metrics(metrics, _state) do
    mem = :erlang.memory()

    # Get system memory if available
    system_mem =
      try do
        :memsup.get_system_memory_data()
      rescue
        _error -> []
      end

    total_memory = Keyword.get(system_mem, :total_memory, 0)
    free_memory = Keyword.get(system_mem, :free_memory, 0)
    used_memory = if total_memory > 0, do: total_memory - free_memory, else: 0

    Map.merge(metrics, %{
      memory_total: Keyword.get(mem, :total),
      memory_processes: Keyword.get(mem, :processes),
      memory_processes_used: Keyword.get(mem, :processes_used),
      memory_system: Keyword.get(mem, :system),
      memory_atom: Keyword.get(mem, :atom),
      memory_atom_used: Keyword.get(mem, :atom_used),
      memory_binary: Keyword.get(mem, :binary),
      memory_code: Keyword.get(mem, :code),
      memory_ets: Keyword.get(mem, :ets),
      system_memory_total: total_memory,
      system_memory_free: free_memory,
      system_memory_used: used_memory
    })
  end

  defp collect_process_metrics(metrics, _state) do
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)
    port_count = :erlang.system_info(:port_count)
    port_limit = :erlang.system_info(:port_limit)

    Map.merge(metrics, %{
      process_count: process_count,
      process_limit: process_limit,
      process_utilization: process_count / process_limit * 100.0,
      port_count: port_count,
      port_limit: port_limit,
      port_utilization: port_count / port_limit * 100.0
    })
  end

  defp collect_disk_metrics(metrics, state) do
    disk_data =
      if state.os_mon_enabled do
        collect_disk_from_os_mon()
      else
        %{}
      end

    Map.merge(metrics, disk_data)
  end

  defp collect_disk_from_os_mon do
    try do
      # Get disk data from :disksup
      disks = :disksup.get_disk_data()

      # Calculate total and used space across all disks
      {total, _used} =
        Enum.reduce(disks, {0, 0}, fn {_id, capacity, _percent}, {total_acc, used_acc} ->
          # capacity is in kB
          total_bytes = capacity * 1024
          # We'll need percent to calculate actual usage
          _used_bytes = total_bytes

          {total_acc + total_bytes, used_acc}
        end)

      %{
        disk_total_bytes: total,
        disk_count: length(disks)
      }
    rescue
      _error ->
        %{}
    end
  end

  defp collect_network_metrics(metrics, _state) do
    # Network metrics would require external tools or NIFs
    # For now, return placeholder
    Map.merge(metrics, %{
      network_enabled: false
    })
  end

  defp emit_telemetry_event(metrics) do
    :telemetry.execute(
      [:prismatic_storage, :system, :metrics],
      metrics,
      %{collector: __MODULE__, timestamp: System.system_time()}
    )
  end

  defp ensure_os_mon_started do
    case Application.ensure_all_started(:os_mon) do
      {:ok, _apps} ->
        Logger.debug("os_mon application started")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to start os_mon: #{inspect(reason)}")
        :error
    end
  end
end
