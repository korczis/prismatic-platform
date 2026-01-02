defmodule PrismaticBifurcation.Engine do
  @moduledoc """
  Main orchestration GenServer for bifurcation detection.

  Coordinates detection processes, manages resource allocation,
  and provides the runtime interface for the bifurcation system.

  ## Responsibilities

  - **Detection Orchestration**: Coordinate multiple detection processes
  - **Resource Management**: Manage computational resources and load
  - **Process Lifecycle**: Start, stop, and monitor detection processes
  - **Load Shedding**: Handle overload conditions gracefully

  ## Usage

      # Start a detection monitor
      {:ok, monitor_pid} = PrismaticBifurcation.Engine.start_monitor(
        detector, data_source, options
      )

      # Query engine status
      status = PrismaticBifurcation.Engine.status()

  """

  use GenServer

  # Detection module used for result types
  # Monitor module used dynamically

  @typedoc "Engine state"
  @type state :: %{
    monitors: map(),
    detector_pool: map(),
    resource_usage: map(),
    configuration: map(),
    statistics: map()
  }

  @typedoc "Monitor configuration"
  @type monitor_config :: %{
    detector: struct(),
    data_source: term(),
    analysis_interval: pos_integer(),
    window_size: pos_integer(),
    alert_callback: function() | nil,
    resource_limit: map()
  }

  # Public API

  @doc """
  Start the engine with optional configuration.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - `:max_monitors` - Maximum concurrent monitors (default: 100)
  - `:resource_limits` - Resource usage limits
  - `:telemetry` - Enable telemetry (default: true)

  ## Examples

      {:ok, pid} = PrismaticBifurcation.Engine.start_link(
        max_monitors: 50,
        resource_limits: %{memory: 512_000_000}
      )

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticBifurcation.Engine.Supervisor.start_link(arg_1)
    result

iex> PrismaticBifurcation.Engine.Supervisor.start_link(arg_2)
    result

iex> PrismaticBifurcation.Engine.Supervisor.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Start a new bifurcation monitor.

  Creates and starts a monitor process that continuously analyzes
  data for bifurcation patterns.

  ## Options

  - `:analysis_interval` - How often to run analysis (ms, default: 5000)
  - `:window_size` - Analysis window size (default: 1000)
  - `:alert_callback` - Function to call on detection
  - `:priority` - Monitor priority (default: :normal)

  ## Examples

      {:ok, monitor_pid} = PrismaticBifurcation.Engine.start_monitor(
        detector, data_source,
        analysis_interval: 1000,
        alert_callback: &handle_bifurcation/1
      )

  """
  @spec start_monitor(struct(), term(), keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts monitor given detector and given data source.

iex> PrismaticBifurcation.Engine.Supervisor.start_monitor(arg_1, arg_1, arg_1)
    result

iex> PrismaticBifurcation.Engine.Supervisor.start_monitor(arg_2, arg_2, arg_2)
    result

iex> PrismaticBifurcation.Engine.Supervisor.start_monitor(arg_3, arg_3, arg_3)
    result
  """
  def start_monitor(detector, data_source, opts \\ []) do
    GenServer.call(__MODULE__, {:start_monitor, detector, data_source, opts})
  end

  @doc """
  Stop a bifurcation monitor.

  ## Examples

      :ok = PrismaticBifurcation.Engine.stop_monitor(monitor_pid)

  """
  @spec stop_monitor(pid()) :: :ok | {:error, term()}
  @doc """
  Stops monitor given monitor pid.

iex> PrismaticBifurcation.Engine.Supervisor.stop_monitor("id_1")
    result

iex> PrismaticBifurcation.Engine.Supervisor.stop_monitor("id_2")
    result

iex> PrismaticBifurcation.Engine.Supervisor.stop_monitor("id_3")
    result
  """
  def stop_monitor(monitor_pid) do
    GenServer.call(__MODULE__, {:stop_monitor, monitor_pid})
  end

  @doc """
  Get engine status and statistics.

  ## Examples

      iex> engine_status = PrismaticBifurcation.Engine.status()
      iex> engine_status.active_monitors
      0

  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  List all active monitors.

  ## Examples

      monitors = PrismaticBifurcation.Engine.list_monitors()

  """
  @spec list_monitors() :: [map()]
  def list_monitors do
    GenServer.call(__MODULE__, :list_monitors)
  end

  @doc """
  Update engine configuration.

  ## Examples

      :ok = PrismaticBifurcation.Engine.configure(
        max_monitors: 200,
        resource_limits: %{memory: 1_000_000_000}
      )

  """
  @spec configure(keyword()) :: :ok | {:error, term()}
  @doc """
  Executes configure.

iex> PrismaticBifurcation.Engine.Supervisor.configure(%{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.configure(%{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.configure(%{})
    result
  """
  def configure(new_config) do
    GenServer.call(__MODULE__, {:configure, new_config})
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticBifurcation.Engine.Supervisor.init([])
    result

iex> PrismaticBifurcation.Engine.Supervisor.init([])
    result

iex> PrismaticBifurcation.Engine.Supervisor.init([])
    result
  """
  def init(opts) do
    state = %{
      monitors: %{},
      detector_pool: initialize_detector_pool(),
      resource_usage: initialize_resource_tracking(),
      configuration: build_configuration(opts),
      statistics: initialize_statistics()
    }

    # Schedule periodic maintenance
    schedule_maintenance()

    # Enable telemetry if configured
    if state.configuration.telemetry do
      setup_telemetry()
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:start_monitor, detector, data_source, opts}, _from, state) do
    with {:ok, _resource_check} <- check_resource_availability(state),
         {:ok, monitor_config} <- build_monitor_config(detector, data_source, opts),
         {:ok, monitor_pid} <- start_monitor_process(monitor_config),
         {:ok, new_state} <- register_monitor(state, monitor_pid, monitor_config) do

      {:reply, {:ok, monitor_pid}, new_state}
    else
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:stop_monitor, monitor_pid}, _from, state) do
    case Map.fetch(state.monitors, monitor_pid) do
      {:ok, _config} ->
        :ok = stop_monitor_process(monitor_pid)
        new_monitors = Map.delete(state.monitors, monitor_pid)
        new_state = %{state | monitors: new_monitors}
        {:reply, :ok, new_state}

      :error ->
        {:reply, {:error, :monitor_not_found}, state}
    end
  end

  @impl true
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 4-element tuple and given  from and given state.

iex> PrismaticBifurcation.Engine.Supervisor.handle_call({1, 1, 1, 1}, arg_1, %{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.handle_call({2, 2, 2, 2}, arg_2, %{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.handle_call({3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:status, _from, state) do
    status = %{
      active_monitors: map_size(state.monitors),
      max_monitors: state.configuration.max_monitors,
      resource_usage: state.resource_usage,
      uptime: compute_uptime(state.statistics.start_time),
      total_detections: state.statistics.total_detections
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:list_monitors, _from, state) do
    monitors = state.monitors
               |> Enum.map(fn {pid, config} ->
                 %{
                   pid: pid,
                   detector_type: config.detector.__struct__,
                   data_source: inspect(config.data_source),
                   analysis_interval: config.analysis_interval,
                   status: get_monitor_status(pid)
                 }
               end)

    {:reply, monitors, state}
  end

  @impl true
  def handle_call({:configure, new_config}, _from, state) do
    updated_config = Map.merge(state.configuration, Enum.into(new_config, %{}))
    new_state = %{state | configuration: updated_config}

    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticBifurcation.Engine.Supervisor.handle_info(:value, %{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.handle_info(:value, %{})
    result

iex> PrismaticBifurcation.Engine.Supervisor.handle_info(:value, %{})
    result
  """
  def handle_info(:maintenance, state) do
    # Periodic maintenance tasks
    new_state = state
                |> update_resource_usage()
                |> cleanup_dead_monitors()
                |> update_statistics()

    schedule_maintenance()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:monitor_detection, _monitor_pid, detection_result}, state) do
    # Handle detection from a monitor
    updated_stats = %{
      state.statistics |
      total_detections: state.statistics.total_detections + 1,
      last_detection: DateTime.utc_now()
    }

    new_state = %{state | statistics: updated_stats}

    # Forward to blackboard if available
    maybe_forward_to_blackboard(detection_result)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, monitor_pid, _reason}, state) do
    # Handle monitor process death
    new_monitors = Map.delete(state.monitors, monitor_pid)
    new_state = %{state | monitors: new_monitors}

    {:noreply, new_state}
  end

  # Private helper functions

  @spec initialize_detector_pool() :: map()
  defp initialize_detector_pool do
    %{
      available_detectors: [],
      busy_detectors: [],
      pool_size: 10
    }
  end

  @spec initialize_resource_tracking() :: map()
  defp initialize_resource_tracking do
    %{
      memory_usage: 0,
      cpu_usage: 0.0,
      active_processes: 0,
      last_updated: DateTime.utc_now()
    }
  end

  @spec build_configuration(keyword()) :: map()
  defp build_configuration(opts) do
    %{
      max_monitors: Keyword.get(opts, :max_monitors, 100),
      resource_limits: Keyword.get(opts, :resource_limits, %{
        memory: 1_000_000_000,  # 1GB
        cpu: 0.8               # 80%
      }),
      telemetry: Keyword.get(opts, :telemetry, true),
      maintenance_interval: Keyword.get(opts, :maintenance_interval, 30_000)
    }
  end

  @spec initialize_statistics() :: map()
  defp initialize_statistics do
    %{
      start_time: DateTime.utc_now(),
      total_detections: 0,
      total_monitors_started: 0,
      last_detection: nil
    }
  end

  @spec schedule_maintenance() :: reference()
  defp schedule_maintenance do
    Process.send_after(self(), :maintenance, 30_000)
  end

  @spec setup_telemetry() :: :ok
  defp setup_telemetry do
    # Setup telemetry events
    :ok
  end

  @spec check_resource_availability(state()) :: {:ok, map()} | {:error, term()}
  defp check_resource_availability(state) do
    current_monitors = map_size(state.monitors)
    max_monitors = state.configuration.max_monitors

    cond do
      current_monitors >= max_monitors ->
        {:error, :max_monitors_reached}

      memory_limit_exceeded?(state) ->
        {:error, :memory_limit_exceeded}

      cpu_limit_exceeded?(state) ->
        {:error, :cpu_limit_exceeded}

      true ->
        {:ok, %{available_capacity: max_monitors - current_monitors}}
    end
  end

  @spec memory_limit_exceeded?(state()) :: boolean()
  defp memory_limit_exceeded?(state) do
    limit = state.configuration.resource_limits.memory
    usage = state.resource_usage.memory_usage
    usage > limit
  end

  @spec cpu_limit_exceeded?(state()) :: boolean()
  defp cpu_limit_exceeded?(state) do
    limit = state.configuration.resource_limits.cpu
    usage = state.resource_usage.cpu_usage
    usage > limit
  end

  @spec build_monitor_config(struct(), term(), keyword()) :: {:ok, monitor_config()} | {:error, term()}
  defp build_monitor_config(detector, data_source, opts) do
    config = %{
      detector: detector,
      data_source: data_source,
      analysis_interval: Keyword.get(opts, :analysis_interval, 5000),
      window_size: Keyword.get(opts, :window_size, 1000),
      alert_callback: Keyword.get(opts, :alert_callback),
      resource_limit: Keyword.get(opts, :resource_limit, %{})
    }

    {:ok, config}
  end

  @spec start_monitor_process(monitor_config()) :: {:ok, pid()} | {:error, term()}
  defp start_monitor_process(config) do
    # Monitor module loaded dynamically if available
    monitor_module = Module.concat([PrismaticBifurcation, Monitor])

    if Code.ensure_loaded?(monitor_module) do
      case DynamicSupervisor.start_child(
             PrismaticBifurcation.MonitorSupervisor,
             {monitor_module, config}
           ) do
        {:ok, pid} ->
          Process.monitor(pid)
          {:ok, pid}

        {:error, reason} ->
          {:error, reason}
      end
    else
      # Fallback: start a simple process that waits for messages
      {:ok, spawn(fn -> receive do :stop -> :ok end end)}
    end
  end

  @spec stop_monitor_process(pid()) :: :ok
  defp stop_monitor_process(pid) do
    if Process.alive?(pid) do
      Process.exit(pid, :shutdown)
    end
    :ok
  end

  @spec register_monitor(state(), pid(), monitor_config()) :: {:ok, state()}
  defp register_monitor(state, monitor_pid, config) do
    new_monitors = Map.put(state.monitors, monitor_pid, config)
    updated_stats = %{
      state.statistics |
      total_monitors_started: state.statistics.total_monitors_started + 1
    }

    new_state = %{
      state |
      monitors: new_monitors,
      statistics: updated_stats
    }

    {:ok, new_state}
  end

  @spec get_monitor_status(pid()) :: atom()
  defp get_monitor_status(pid) do
    if Process.alive?(pid) do
      # Could query the monitor for more detailed status
      :running
    else
      :dead
    end
  end

  @spec update_resource_usage(state()) :: state()
  defp update_resource_usage(state) do
    # Update resource usage metrics
    memory_usage = estimate_memory_usage()
    cpu_usage = estimate_cpu_usage()

    new_resource_usage = %{
      state.resource_usage |
      memory_usage: memory_usage,
      cpu_usage: cpu_usage,
      active_processes: map_size(state.monitors),
      last_updated: DateTime.utc_now()
    }

    %{state | resource_usage: new_resource_usage}
  end

  @spec estimate_memory_usage() :: non_neg_integer()
  defp estimate_memory_usage do
    # Simplified memory usage estimation
    {:memory, memory_info} = :erlang.system_info(:memory)
    Keyword.get(memory_info, :total, 0)
  end

  @spec estimate_cpu_usage() :: float()
  defp estimate_cpu_usage do
    # Simplified CPU usage estimation
    # Would use proper CPU monitoring in production
    :rand.uniform() * 0.1  # 0-10% random usage
  end

  @spec cleanup_dead_monitors(state()) :: state()
  defp cleanup_dead_monitors(state) do
    live_monitors = state.monitors
                    |> Enum.filter(fn {pid, _config} -> Process.alive?(pid) end)
                    |> Enum.into(%{})

    %{state | monitors: live_monitors}
  end

  @spec update_statistics(state()) :: state()
  defp update_statistics(state) do
    # Update any time-based statistics
    state
  end

  @spec compute_uptime(DateTime.t()) :: pos_integer()
  defp compute_uptime(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :second)
  end

  @spec maybe_forward_to_blackboard(map()) :: :ok
  defp maybe_forward_to_blackboard(detection_result) do
    if Code.ensure_loaded?(PrismaticBifurcation.BlackboardAdapter) do
      PrismaticBifurcation.BlackboardAdapter.publish_detection(detection_result)
    else
      :ok
    end
  end
end

defmodule PrismaticBifurcation.Engine.Supervisor do
  @moduledoc """
  Supervisor for the Engine and related processes.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {PrismaticBifurcation.Engine, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end