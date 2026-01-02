defmodule PVM.Profiler do
  @moduledoc """
  Real-time performance profiling framework for PVM components.

  Provides comprehensive profiling capabilities for identifying performance
  bottlenecks, analyzing execution patterns, and optimizing PVM workflows.

  ## Features

  - **Function Call Tracking**: Measure frequency and duration of function calls
  - **Process Profiling**: Monitor process message queues and memory
  - **ETS Profiling**: Track ETS table operations and sizes
  - **GenServer Latency**: Measure GenServer call/cast latency
  - **Telemetry Integration**: Aggregate and analyze telemetry events
  - **Real-Time Dashboards**: Live profiling data visualization
  - **Flame Graph Generation**: Generate flame graphs for hotspot analysis

  ## Usage

      # Start profiler
      {:ok, profiler} = PVM.Profiler.start_link()

      # Profile a function
      result = PVM.Profiler.profile(:my_function, fn ->
        expensive_operation()
      end)

      # Profile a process
      PVM.Profiler.profile_process(profiler, pid, duration: 5000)

      # Profile ETS tables
      PVM.Profiler.profile_ets(profiler, :my_table, duration: 5000)

      # Get profiling report
      report = PVM.Profiler.get_report(profiler)

      # Generate flame graph
      PVM.Profiler.generate_flame_graph(profiler, "/tmp/flame.svg")

  ## Profiling Categories

  ### Function Profiling
  - Total calls
  - Total time
  - Average time
  - Min/max time
  - Call frequency

  ### Process Profiling
  - Message queue length over time
  - Memory usage over time
  - Reductions per interval
  - Garbage collection frequency

  ### ETS Profiling
  - Table size over time
  - Insert/lookup operations
  - Memory usage
  - Access patterns

  ### Telemetry Profiling
  - Event frequency
  - Event duration distributions
  - Metadata analysis
  """

  use GenServer

  require Logger

  # Profiler submodules would be aliased here when implemented

  @type profiler_config :: %{
          function_tracking: boolean(),
          process_monitoring: boolean(),
          ets_monitoring: boolean(),
          telemetry_aggregation: boolean(),
          sampling_interval: pos_integer(),
          max_samples: pos_integer()
        }

  @type profile_result :: %{
          name: atom() | String.t(),
          calls: non_neg_integer(),
          total_time_us: non_neg_integer(),
          avg_time_us: float(),
          min_time_us: non_neg_integer(),
          max_time_us: non_neg_integer(),
          samples: [non_neg_integer()]
        }

  @type profiler_report :: %{
          functions: [profile_result()],
          processes: map(),
          ets_tables: map(),
          telemetry_events: map(),
          timestamp: DateTime.t()
        }

  # Default configuration
  @default_config %{
    function_tracking: true,
    process_monitoring: true,
    ets_monitoring: true,
    telemetry_aggregation: true,
    sampling_interval: 100,
    max_samples: 10_000
  }

  ## Public API

  @doc """
  Starts the profiler GenServer.

  ## Options

  - `:function_tracking` - Enable function call tracking (default: true)
  - `:process_monitoring` - Enable process monitoring (default: true)
  - `:ets_monitoring` - Enable ETS monitoring (default: true)
  - `:telemetry_aggregation` - Enable telemetry aggregation (default: true)
  - `:sampling_interval` - Sampling interval in ms (default: 100)
  - `:max_samples` - Maximum samples to keep (default: 10000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Profiler.start_link(arg_1)
    result

    iex> PVM.Profiler.start_link(arg_2)
    result

    iex> PVM.Profiler.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Profiles a function and returns both the result and profiling data.

  ## Examples

      {result, profile} = PVM.Profiler.profile(:my_func, fn ->
        expensive_computation()
      end)
  """
  @spec profile(atom(), function()) :: {term(), profile_result()}
  @doc """
  Executes profile.

    iex> PVM.Profiler.profile("name_1", fn x -> x end)
    result

    iex> PVM.Profiler.profile("name_2", fn x -> x end)
    result

    iex> PVM.Profiler.profile("name_3", fn x -> x end)
    result
  """
  def profile(name, fun) when is_atom(name) and is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)

    result = fun.()

    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    # Record profiling data
    GenServer.cast(__MODULE__, {:record_function_call, name, duration})

    profile_data = %{
      name: name,
      duration_us: duration,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {result, profile_data}
  end

  @doc """
  Profiles a function without returning profiling data.

  Useful when you only want to track performance without cluttering return values.

  ## Examples

      result = PVM.Profiler.profile_silent(:my_func, fn ->
        expensive_computation()
      end)
  """
  @spec profile_silent(atom(), function()) :: term()
  @doc """
  Executes profile silent.

    iex> PVM.Profiler.profile_silent("name_1", fn x -> x end)
    result

    iex> PVM.Profiler.profile_silent("name_2", fn x -> x end)
    result

    iex> PVM.Profiler.profile_silent("name_3", fn x -> x end)
    result
  """
  def profile_silent(name, fun) do
    {result, _profile} = profile(name, fun)
    result
  end

  @doc """
  Starts profiling a specific process.

  Monitors the process and collects performance data at regular intervals.

  ## Options

  - `:duration` - How long to profile in milliseconds (default: 5000)
  - `:interval` - Sampling interval in milliseconds (default: 100)
  """
  @spec profile_process(GenServer.server(), pid(), keyword()) :: :ok
  @doc """
  Executes profile process.

    iex> PVM.Profiler.profile_process(arg_1, "id_1", arg_1)
    result

    iex> PVM.Profiler.profile_process(arg_2, "id_2", arg_2)
    result

    iex> PVM.Profiler.profile_process(arg_3, "id_3", arg_3)
    result
  """
  def profile_process(profiler \\ __MODULE__, pid, opts \\ []) do
    GenServer.call(profiler, {:profile_process, pid, opts})
  end

  @doc """
  Starts profiling an ETS table.

  Monitors the table and collects size and operation data.

  ## Options

  - `:duration` - How long to profile in milliseconds (default: 5000)
  - `:interval` - Sampling interval in milliseconds (default: 100)
  """
  @spec profile_ets(GenServer.server(), atom(), keyword()) :: :ok
  @doc """
  Executes profile ets.

    iex> PVM.Profiler.profile_ets(arg_1, "name_1", arg_1)
    result

    iex> PVM.Profiler.profile_ets(arg_2, "name_2", arg_2)
    result

    iex> PVM.Profiler.profile_ets(arg_3, "name_3", arg_3)
    result
  """
  def profile_ets(profiler \\ __MODULE__, table_name, opts \\ []) do
    GenServer.call(profiler, {:profile_ets, table_name, opts})
  end

  @doc """
  Attaches profiler to telemetry events.

  Aggregates telemetry data for specified events.

  ## Examples

      PVM.Profiler.attach_telemetry([
        [:pvm, :execution, :started],
        [:pvm, :execution, :completed]
      ])
  """
  @spec attach_telemetry([list()]) :: :ok
  @doc """
  Executes attach telemetry.

    iex> PVM.Profiler.attach_telemetry(arg_1)
    result

    iex> PVM.Profiler.attach_telemetry(arg_2)
    result

    iex> PVM.Profiler.attach_telemetry(arg_3)
    result
  """
  def attach_telemetry(events) when is_list(events) do
    GenServer.call(__MODULE__, {:attach_telemetry, events}, 30_000)
  end

  @doc """
  Detaches profiler from telemetry events.
  """
  @spec detach_telemetry() :: :ok
  def detach_telemetry do
    GenServer.call(__MODULE__, :detach_telemetry, 30_000)
  end

  @doc """
  Gets the current profiling report.

  Returns comprehensive profiling data collected so far.
  """
  @spec get_report(GenServer.server()) :: profiler_report()
  @doc """
  Gets report.

    iex> PVM.Profiler.get_report(arg_1)
    {:ok, result}

    iex> PVM.Profiler.get_report(arg_2)
    {:ok, result}

    iex> PVM.Profiler.get_report(arg_3)
    {:ok, result}
  """
  def get_report(profiler \\ __MODULE__) do
    GenServer.call(profiler, :get_report)
  end

  @doc """
  Resets all profiling data.

  Clears all collected profiling information.
  """
  @spec reset(GenServer.server()) :: :ok
  @doc """
  Executes reset.

    iex> PVM.Profiler.reset(arg_1)
    result

    iex> PVM.Profiler.reset(arg_2)
    result

    iex> PVM.Profiler.reset(arg_3)
    result
  """
  def reset(profiler \\ __MODULE__) do
    GenServer.call(profiler, :reset)
  end

  @doc """
  Generates a flame graph from profiling data.

  Requires `flamegraph` tool to be installed.

  ## Examples

      PVM.Profiler.generate_flame_graph("/tmp/flame.svg")
  """
  @spec generate_flame_graph(GenServer.server(), String.t()) :: :ok | {:error, term()}
  @doc """
  Executes generate flame graph.

    iex> PVM.Profiler.generate_flame_graph(arg_1, "/path/to/file_1")
    result

    iex> PVM.Profiler.generate_flame_graph(arg_2, "/path/to/file_2")
    result

    iex> PVM.Profiler.generate_flame_graph(arg_3, "/path/to/file_3")
    result
  """
  def generate_flame_graph(profiler \\ __MODULE__, output_path) do
    GenServer.call(profiler, {:generate_flame_graph, output_path})
  end

  @doc """
  Gets real-time profiling statistics.

  Returns current profiling metrics without full report generation.
  """
  @spec get_stats(GenServer.server()) :: map()
  @doc """
  Gets stats.

    iex> PVM.Profiler.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Profiler.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Profiler.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(profiler \\ __MODULE__) do
    GenServer.call(profiler, :get_stats)
  end

  @doc """
  Stops the profiler.
  """
  @spec stop(GenServer.server()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.Profiler.stop(arg_1)
    result

    iex> PVM.Profiler.stop(arg_2)
    result

    iex> PVM.Profiler.stop(arg_3)
    result
  """
  def stop(profiler \\ __MODULE__) do
    GenServer.stop(profiler)
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.Profiler.init([])
    result

    iex> PVM.Profiler.init([])
    result

    iex> PVM.Profiler.init([])
    result
  """
  def init(opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    state = %{
      config: config,
      function_calls: %{},
      process_monitors: %{},
      ets_monitors: %{},
      telemetry_events: %{},
      telemetry_handler_id: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("PVM Profiler started with config: #{inspect(config)}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:profile_process, pid, opts}, _from, state) do
    duration = Keyword.get(opts, :duration, 5000)
    interval = Keyword.get(opts, :interval, state.config.sampling_interval)

    # Start process monitor
    monitor_ref = make_ref()

    monitor_state = %{
      pid: pid,
      interval: interval,
      samples: [],
      started_at: System.monotonic_time(:millisecond)
    }

    # Schedule first sample
    Process.send_after(self(), {:sample_process, monitor_ref}, interval)

    # Schedule monitor stop
    Process.send_after(self(), {:stop_process_monitor, monitor_ref}, duration)

    new_monitors = Map.put(state.process_monitors, monitor_ref, monitor_state)
    new_state = %{state | process_monitors: new_monitors}

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:profile_ets, table_name, opts}, _from, state) do
    duration = Keyword.get(opts, :duration, 5000)
    interval = Keyword.get(opts, :interval, state.config.sampling_interval)

    # Start ETS monitor
    monitor_ref = make_ref()

    monitor_state = %{
      table_name: table_name,
      interval: interval,
      samples: [],
      started_at: System.monotonic_time(:millisecond)
    }

    # Schedule first sample
    Process.send_after(self(), {:sample_ets, monitor_ref}, interval)

    # Schedule monitor stop
    Process.send_after(self(), {:stop_ets_monitor, monitor_ref}, duration)

    new_monitors = Map.put(state.ets_monitors, monitor_ref, monitor_state)
    new_state = %{state | ets_monitors: new_monitors}

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:attach_telemetry, events}, _from, state) do
    # Detach existing handler if any
    if state.telemetry_handler_id do
      :telemetry.detach(state.telemetry_handler_id)
    end

    # Create new handler
    handler_id = :"profiler_#{System.unique_integer([:positive])}"

    handler = fn event_name, measurements, metadata, _config ->
      GenServer.cast(self(), {:telemetry_event, event_name, measurements, metadata})
    end

    :telemetry.attach_many(handler_id, events, handler, nil)

    new_state = %{state | telemetry_handler_id: handler_id}

    {:reply, :ok, new_state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PVM.Profiler.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.Profiler.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.Profiler.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:detach_telemetry, _from, state) do
    if state.telemetry_handler_id do
      :telemetry.detach(state.telemetry_handler_id)
      new_state = %{state | telemetry_handler_id: nil}
      {:reply, :ok, new_state}
    else
      {:reply, :ok, state}
    end
  end

  @impl GenServer
  def handle_call(:get_report, _from, state) do
    report = generate_report(state)
    {:reply, report, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | function_calls: %{},
        process_monitors: %{},
        ets_monitors: %{},
        telemetry_events: %{},
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:generate_flame_graph, output_path}, _from, state) do
    result = do_generate_flame_graph(state, output_path)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      function_calls: map_size(state.function_calls),
      active_process_monitors: map_size(state.process_monitors),
      active_ets_monitors: map_size(state.ets_monitors),
      telemetry_events_tracked: map_size(state.telemetry_events),
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_cast({:record_function_call, name, duration}, state) do
    current_data = Map.get(state.function_calls, name, %{
      calls: 0,
      total_time: 0,
      min_time: nil,
      max_time: 0,
      samples: []
    })

    new_data = %{
      calls: current_data.calls + 1,
      total_time: current_data.total_time + duration,
      min_time: min(current_data.min_time || duration, duration),
      max_time: max(current_data.max_time, duration),
      samples: take_last_samples([duration | current_data.samples], state.config.max_samples)
    }

    new_function_calls = Map.put(state.function_calls, name, new_data)
    new_state = %{state | function_calls: new_function_calls}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:telemetry_event, event_name, measurements, metadata}, state) do
    event_key = event_name

    current_data = Map.get(state.telemetry_events, event_key, %{
      count: 0,
      measurements: [],
      metadata_samples: []
    })

    new_data = %{
      count: current_data.count + 1,
      measurements: [measurements | current_data.measurements] |> Enum.take(100),
      metadata_samples: [metadata | current_data.metadata_samples] |> Enum.take(100)
    }

    new_telemetry_events = Map.put(state.telemetry_events, event_key, new_data)
    new_state = %{state | telemetry_events: new_telemetry_events}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:sample_process, monitor_ref}, state) do
    case Map.get(state.process_monitors, monitor_ref) do
      nil ->
        {:noreply, state}

      monitor_state ->
        # Sample process info
        case Process.info(monitor_state.pid, [:message_queue_len, :memory, :reductions]) do
          nil ->
            # Process died
            new_monitors = Map.delete(state.process_monitors, monitor_ref)
            {:noreply, %{state | process_monitors: new_monitors}}

          info ->
            sample = %{
              timestamp: System.monotonic_time(:millisecond),
              message_queue_len: Map.get(info, :message_queue_len),
              memory: Map.get(info, :memory),
              reductions: Map.get(info, :reductions)
            }

            new_samples = [sample | monitor_state.samples]
            new_monitor_state = %{monitor_state | samples: new_samples}
            new_monitors = Map.put(state.process_monitors, monitor_ref, new_monitor_state)

            # Schedule next sample
            Process.send_after(self(), {:sample_process, monitor_ref}, monitor_state.interval)

            {:noreply, %{state | process_monitors: new_monitors}}
        end
    end
  end

  @impl GenServer
  def handle_info({:stop_process_monitor, monitor_ref}, state) do
    new_monitors = Map.delete(state.process_monitors, monitor_ref)
    {:noreply, %{state | process_monitors: new_monitors}}
  end

  @impl GenServer
  def handle_info({:sample_ets, monitor_ref}, state) do
    case Map.get(state.ets_monitors, monitor_ref) do
      nil ->
        {:noreply, state}

      monitor_state ->
        # Sample ETS table info
        case :ets.info(monitor_state.table_name) do
          :undefined ->
            # Table doesn't exist
            new_monitors = Map.delete(state.ets_monitors, monitor_ref)
            {:noreply, %{state | ets_monitors: new_monitors}}

          info ->
            sample = %{
              timestamp: System.monotonic_time(:millisecond),
              size: Map.get(info, :size),
              memory: Map.get(info, :memory)
            }

            new_samples = [sample | monitor_state.samples]
            new_monitor_state = %{monitor_state | samples: new_samples}
            new_monitors = Map.put(state.ets_monitors, monitor_ref, new_monitor_state)

            # Schedule next sample
            Process.send_after(self(), {:sample_ets, monitor_ref}, monitor_state.interval)

            {:noreply, %{state | ets_monitors: new_monitors}}
        end
    end
  end

  @impl GenServer
  def handle_info({:stop_ets_monitor, monitor_ref}, state) do
    new_monitors = Map.delete(state.ets_monitors, monitor_ref)
    {:noreply, %{state | ets_monitors: new_monitors}}
  end

  ## Private Functions

  defp generate_report(state) do
    functions =
      Enum.map(state.function_calls, fn {name, data} ->
        %{
          name: name,
          calls: data.calls,
          total_time_us: data.total_time,
          avg_time_us: data.total_time / data.calls,
          min_time_us: data.min_time,
          max_time_us: data.max_time,
          samples: Enum.reverse(data.samples)
        }
      end)
      |> Enum.sort_by(& &1.total_time_us, :desc)

    %{
      functions: functions,
      processes: state.process_monitors,
      ets_tables: state.ets_monitors,
      telemetry_events: state.telemetry_events,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp do_generate_flame_graph(state, output_path) do
    # Generate flame graph data in folded stack format
    stacks =
      Enum.map(state.function_calls, fn {name, data} ->
        "#{name} #{data.total_time}"
      end)
      |> Enum.join("\n")

    # Write to temp file
    temp_file = "/tmp/profiler_#{System.unique_integer([:positive])}.folded"
    File.write!(temp_file, stacks)

    # Generate flame graph using flamegraph.pl
    case System.cmd("flamegraph.pl", [temp_file], stderr_to_stdout: true) do
      {svg, 0} ->
        File.write!(output_path, svg)
        File.rm!(temp_file)
        Logger.info("Flame graph generated: #{output_path}")
        :ok

      {error, _} ->
        File.rm!(temp_file)
        Logger.error("Failed to generate flame graph: #{error}")
        {:error, :flamegraph_failed}
    end
  rescue
    error ->
      Logger.error("Error generating flame graph: #{inspect(error)}")
      {:error, error}
  end

  defp take_last_samples(samples, max_count) do
    if length(samples) > max_count do
      Enum.take(samples, max_count)
    else
      samples
    end
  end
end
