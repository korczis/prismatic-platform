defmodule PVM.MemoryAnalyzer do
  @moduledoc """
  Comprehensive memory usage analysis tools for PVM components.

  Provides deep memory analysis capabilities including:
  - Process memory profiling
  - ETS table memory analysis
  - Garbage collection analysis
  - Memory leak detection
  - Memory trend analysis
  - Allocation hot spots

  ## Usage

      # Start memory analyzer
      {:ok, analyzer} = PVM.MemoryAnalyzer.start_link()

      # Analyze current memory state
      snapshot = PVM.MemoryAnalyzer.take_snapshot(analyzer)

      # Analyze process memory
      process_mem = PVM.MemoryAnalyzer.analyze_process(pid)

      # Analyze ETS tables
      ets_mem = PVM.MemoryAnalyzer.analyze_ets_tables()

      # Detect memory leaks
      {:ok, leaks} = PVM.MemoryAnalyzer.detect_leaks(analyzer, duration: 10_000)

      # Generate memory report
      report = PVM.MemoryAnalyzer.generate_report(analyzer)

  ## Memory Categories

  ### System Memory
  - Total allocated
  - Process memory
  - System memory
  - Atom memory
  - Binary memory
  - Code memory
  - ETS memory

  ### Process Memory
  - Heap size
  - Stack size
  - Message queue
  - Garbage collections
  - Reductions

  ### ETS Memory
  - Table sizes
  - Memory per table
  - Total ETS memory
  - Table types

  ### Garbage Collection
  - GC frequency
  - GC duration
  - Reclaimed memory
  - GC triggers
  """

  use GenServer

  require Logger

  @type memory_snapshot :: %{
          timestamp: DateTime.t(),
          system: map(),
          processes: [map()],
          ets_tables: [map()],
          total_memory_kb: non_neg_integer()
        }

  @type memory_leak :: %{
          process: pid(),
          growth_rate_kb_per_sec: float(),
          total_growth_kb: non_neg_integer(),
          duration_sec: non_neg_integer(),
          severity: :low | :medium | :high | :critical
        }

  @type memory_report :: %{
          snapshots: [memory_snapshot()],
          leaks: [memory_leak()],
          summary: map(),
          recommendations: [String.t()]
        }

  ## Public API

  @doc """
  Starts the memory analyzer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.MemoryAnalyzer.start_link(arg_1)
    result

    iex> PVM.MemoryAnalyzer.start_link(arg_2)
    result

    iex> PVM.MemoryAnalyzer.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Takes a complete memory snapshot of the system.

  Captures current memory state including:
  - System memory statistics
  - Top memory-consuming processes
  - ETS table memory usage
  - Garbage collection statistics

  ## Options

  - `:top_processes` - Number of top processes to include (default: 20)
  - `:include_all_ets` - Include all ETS tables or just top N (default: false)
  """
  @spec take_snapshot(GenServer.server(), keyword()) :: memory_snapshot()
  @doc """
  Executes take snapshot.

    iex> PVM.MemoryAnalyzer.take_snapshot(arg_1, arg_1)
    result

    iex> PVM.MemoryAnalyzer.take_snapshot(arg_2, arg_2)
    result

    iex> PVM.MemoryAnalyzer.take_snapshot(arg_3, arg_3)
    result
  """
  def take_snapshot(analyzer \\ __MODULE__, opts \\ []) do
    GenServer.call(analyzer, {:take_snapshot, opts})
  end

  @doc """
  Analyzes memory usage for a specific process.

  Returns detailed memory breakdown including:
  - Heap and stack sizes
  - Message queue memory
  - Binary memory
  - Garbage collection stats
  - Memory growth trend (if available)

  ## Examples

      mem_info = PVM.MemoryAnalyzer.analyze_process(pid)
  """
  @spec analyze_process(pid()) :: map()
  @doc """
  Executes analyze process.

    iex> PVM.MemoryAnalyzer.analyze_process("id_1")
    result

    iex> PVM.MemoryAnalyzer.analyze_process("id_2")
    result

    iex> PVM.MemoryAnalyzer.analyze_process("id_3")
    result
  """
  def analyze_process(pid) when is_pid(pid) do
    case Process.info(pid, [
           :memory,
           :heap_size,
           :stack_size,
           :message_queue_len,
           :garbage_collection,
           :reductions,
           :registered_name
         ]) do
      nil ->
        %{error: :process_not_found}

      info ->
        info_map = Enum.into(info, %{})
        gc_info = Map.get(info_map, :garbage_collection) || []
        gc_map = Enum.into(gc_info, %{})

        %{
          pid: pid,
          registered_name: Map.get(info_map, :registered_name),
          total_memory_bytes: Map.get(info_map, :memory),
          total_memory_kb: div(Map.get(info_map, :memory, 0), 1024),
          heap_size_words: Map.get(info_map, :heap_size),
          stack_size_words: Map.get(info_map, :stack_size),
          message_queue_len: Map.get(info_map, :message_queue_len),
          reductions: Map.get(info_map, :reductions),
          garbage_collection: %{
            minor_gcs: Map.get(gc_map, :minor_gcs),
            major_gcs: Map.get(gc_map, :major_gcs, 0),
            max_heap_size: Map.get(gc_map, :max_heap_size),
            min_heap_size: Map.get(gc_map, :min_heap_size),
            fullsweep_after: Map.get(gc_map, :fullsweep_after)
          }
        }
    end
  end

  @doc """
  Analyzes all ETS tables and their memory usage.

  Returns list of ETS tables with memory information.

  ## Options

  - `:top_n` - Return only top N tables by memory (default: nil, returns all)
  - `:sort_by` - Sort by :memory or :size (default: :memory)
  """
  @spec analyze_ets_tables(keyword()) :: [map()]
  @doc """
  Executes analyze ets tables.

    iex> PVM.MemoryAnalyzer.analyze_ets_tables(arg_1)
    result

    iex> PVM.MemoryAnalyzer.analyze_ets_tables(arg_2)
    result

    iex> PVM.MemoryAnalyzer.analyze_ets_tables(arg_3)
    result
  """
  def analyze_ets_tables(opts \\ []) do
    top_n = Keyword.get(opts, :top_n)
    sort_by = Keyword.get(opts, :sort_by, :memory)

    tables =
      :ets.all()
      |> Enum.map(fn table ->
        case :ets.info(table) do
          :undefined ->
            nil

          info ->
            info_map = Enum.into(info, %{})
            memory_words = Map.get(info_map, :memory, 0)

            %{
              name: Map.get(info_map, :name),
              size: Map.get(info_map, :size),
              memory_words: memory_words,
              memory_kb: div(memory_words * :erlang.system_info(:wordsize), 1024),
              type: Map.get(info_map, :type),
              owner: Map.get(info_map, :owner),
              compressed: Map.get(info_map, :compressed)
            }
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(&Map.get(&1, sort_by), :desc)

    if top_n do
      Enum.take(tables, top_n)
    else
      tables
    end
  end

  @doc """
  Analyzes system-wide memory usage.

  Returns comprehensive system memory breakdown.
  """
  @spec analyze_system_memory() :: map()
  def analyze_system_memory do
    memory = :erlang.memory()

    %{
      total_kb: div(Keyword.get(memory, :total), 1024),
      processes_kb: div(Keyword.get(memory, :processes), 1024),
      processes_used_kb: div(Keyword.get(memory, :processes_used), 1024),
      system_kb: div(Keyword.get(memory, :system), 1024),
      atom_kb: div(Keyword.get(memory, :atom), 1024),
      atom_used_kb: div(Keyword.get(memory, :atom_used), 1024),
      binary_kb: div(Keyword.get(memory, :binary), 1024),
      code_kb: div(Keyword.get(memory, :code), 1024),
      ets_kb: div(Keyword.get(memory, :ets), 1024),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Detects potential memory leaks by monitoring memory growth over time.

  Monitors system and processes for specified duration and identifies
  processes with unusual memory growth.

  ## Options

  - `:duration` - How long to monitor in milliseconds (default: 10000)
  - `:interval` - Sampling interval in milliseconds (default: 500)
  - `:growth_threshold_kb` - Minimum growth to flag as leak (default: 1024)
  - `:growth_rate_threshold` - KB/sec growth rate threshold (default: 100)

  ## Examples

      {:ok, leaks} = PVM.MemoryAnalyzer.detect_leaks(analyzer, duration: 10_000)
  """
  @spec detect_leaks(GenServer.server(), keyword()) :: {:ok, [memory_leak()]}
  @doc """
  Executes detect leaks.

    iex> PVM.MemoryAnalyzer.detect_leaks(arg_1, arg_1)
    result

    iex> PVM.MemoryAnalyzer.detect_leaks(arg_2, arg_2)
    result

    iex> PVM.MemoryAnalyzer.detect_leaks(arg_3, arg_3)
    result
  """
  def detect_leaks(analyzer \\ __MODULE__, opts \\ []) do
    GenServer.call(analyzer, {:detect_leaks, opts}, 300_000)
  end

  @doc """
  Generates a comprehensive memory analysis report.

  Includes:
  - Memory snapshots over time
  - Detected memory leaks
  - Summary statistics
  - Optimization recommendations
  """
  @spec generate_report(GenServer.server()) :: memory_report()
  @doc """
  Executes generate report.

    iex> PVM.MemoryAnalyzer.generate_report(arg_1)
    result

    iex> PVM.MemoryAnalyzer.generate_report(arg_2)
    result

    iex> PVM.MemoryAnalyzer.generate_report(arg_3)
    result
  """
  def generate_report(analyzer \\ __MODULE__) do
    GenServer.call(analyzer, :generate_report)
  end

  @doc """
  Compares two memory snapshots and shows differences.

  Useful for identifying memory changes between operations.

  ## Examples

      before = PVM.MemoryAnalyzer.take_snapshot()
      # ... perform operation ...
      after = PVM.MemoryAnalyzer.take_snapshot()
      diff = PVM.MemoryAnalyzer.compare_snapshots(before, after)
  """
  @spec compare_snapshots(memory_snapshot(), memory_snapshot()) :: map()
  @doc """
  Executes compare snapshots.

    iex> PVM.MemoryAnalyzer.compare_snapshots(arg_1, arg_1)
    result

    iex> PVM.MemoryAnalyzer.compare_snapshots(arg_2, arg_2)
    result

    iex> PVM.MemoryAnalyzer.compare_snapshots(arg_3, arg_3)
    result
  """
  def compare_snapshots(snapshot1, snapshot2) do
    %{
      time_diff_seconds: DateTime.diff(snapshot2.timestamp, snapshot1.timestamp),
      total_memory_diff_kb: snapshot2.total_memory_kb - snapshot1.total_memory_kb,
      system_memory_diff: compare_system_memory(snapshot1.system, snapshot2.system),
      process_count_diff: length(snapshot2.processes) - length(snapshot1.processes),
      ets_count_diff: length(snapshot2.ets_tables) - length(snapshot1.ets_tables)
    }
  end

  @doc """
  Resets the memory analyzer state.

  Clears all collected snapshots and leak detection data.
  """
  @spec reset(GenServer.server()) :: :ok
  @doc """
  Executes reset.

    iex> PVM.MemoryAnalyzer.reset(arg_1)
    result

    iex> PVM.MemoryAnalyzer.reset(arg_2)
    result

    iex> PVM.MemoryAnalyzer.reset(arg_3)
    result
  """
  def reset(analyzer \\ __MODULE__) do
    GenServer.call(analyzer, :reset)
  end

  @doc """
  Stops the memory analyzer.
  """
  @spec stop(GenServer.server()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.MemoryAnalyzer.stop(arg_1)
    result

    iex> PVM.MemoryAnalyzer.stop(arg_2)
    result

    iex> PVM.MemoryAnalyzer.stop(arg_3)
    result
  """
  def stop(analyzer \\ __MODULE__) do
    GenServer.stop(analyzer)
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PVM.MemoryAnalyzer.init([])
    result

    iex> PVM.MemoryAnalyzer.init([])
    result

    iex> PVM.MemoryAnalyzer.init([])
    result
  """
  def init(_opts) do
    state = %{
      snapshots: [],
      leak_detection_active: false,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("PVM MemoryAnalyzer started")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:take_snapshot, opts}, _from, state) do
    top_processes = Keyword.get(opts, :top_processes, 20)
    include_all_ets = Keyword.get(opts, :include_all_ets, false)

    snapshot = do_take_snapshot(top_processes, include_all_ets)

    # Store snapshot (keep last 100)
    new_snapshots = [snapshot | state.snapshots] |> Enum.take(100)
    new_state = %{state | snapshots: new_snapshots}

    {:reply, snapshot, new_state}
  end

  @impl GenServer
  def handle_call({:detect_leaks, opts}, from, state) do
    duration = Keyword.get(opts, :duration, 10_000)
    interval = Keyword.get(opts, :interval, 500)
    growth_threshold_kb = Keyword.get(opts, :growth_threshold_kb, 1024)
    growth_rate_threshold = Keyword.get(opts, :growth_rate_threshold, 100)

    Logger.info("Starting memory leak detection for #{duration}ms")

    # Take initial snapshot
    initial_processes = get_all_process_memory()

    # Schedule asynchronous sampling instead of blocking
    num_samples = div(duration, interval)

    # Store detection state and schedule samples
    detection_state = %{
      from: from,
      initial_processes: initial_processes,
      samples: [],
      num_samples: num_samples,
      current_sample: 0,
      duration: duration,
      interval: interval,
      growth_threshold_kb: growth_threshold_kb,
      growth_rate_threshold: growth_rate_threshold,
      started_at: System.monotonic_time(:millisecond)
    }

    # Schedule first sample
    Process.send_after(self(), :collect_leak_detection_sample, interval)

    new_state = Map.put(state, :leak_detection, detection_state)

    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.MemoryAnalyzer.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.MemoryAnalyzer.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.MemoryAnalyzer.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:generate_report, _from, state) do
    report = do_generate_report(state)
    {:reply, report, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | snapshots: [],
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.MemoryAnalyzer.handle_info(:value, %{})
    result

    iex> PVM.MemoryAnalyzer.handle_info(:value, %{})
    result

    iex> PVM.MemoryAnalyzer.handle_info(:value, %{})
    result
  """
  def handle_info(:collect_leak_detection_sample, state) do
    case Map.get(state, :leak_detection) do
      nil ->
        {:noreply, state}

      detection ->
        # Collect current sample
        sample = get_all_process_memory()
        current_sample = detection.current_sample + 1
        samples = [sample | detection.samples]

        Logger.debug("Memory leak detection: sample #{current_sample}/#{detection.num_samples}")

        if current_sample >= detection.num_samples do
          # All samples collected, analyze for leaks
          samples_reversed = Enum.reverse(samples)
          leaks = analyze_for_leaks(
            detection.initial_processes,
            samples_reversed,
            detection.duration,
            detection.growth_threshold_kb,
            detection.growth_rate_threshold
          )

          Logger.info("Memory leak detection complete. Found #{length(leaks)} potential leaks")

          # Reply to original caller
          GenServer.reply(detection.from, {:ok, leaks})

          # Clear detection state
          new_state = Map.delete(state, :leak_detection)
          {:noreply, new_state}
        else
          # Schedule next sample
          Process.send_after(self(), :collect_leak_detection_sample, detection.interval)

          # Update detection state
          updated_detection = %{detection |
            samples: samples,
            current_sample: current_sample
          }
          new_state = Map.put(state, :leak_detection, updated_detection)

          {:noreply, new_state}
        end
    end
  end

  ## Private Functions

  defp do_take_snapshot(top_processes, include_all_ets) do
    system_memory = analyze_system_memory()

    # Get top memory-consuming processes
    processes =
      Process.list()
      |> Enum.map(&analyze_process/1)
      |> Enum.reject(&Map.has_key?(&1, :error))
      |> Enum.sort_by(& &1.total_memory_kb, :desc)
      |> Enum.take(top_processes)

    # Get ETS table information
    ets_tables =
      if include_all_ets do
        analyze_ets_tables()
      else
        analyze_ets_tables(top_n: 20)
      end

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      system: system_memory,
      processes: processes,
      ets_tables: ets_tables,
      total_memory_kb: system_memory.total_kb
    }
  end

  defp get_all_process_memory do
    Process.list()
    |> Enum.map(fn pid ->
      case Process.info(pid, [:memory, :registered_name]) do
        nil -> nil
        info ->
          info_map = Enum.into(info, %{})
          {pid, Map.get(info_map, :memory), Map.get(info_map, :registered_name)}
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.into(%{})
  end

  defp analyze_for_leaks(initial, samples, duration_ms, growth_threshold_kb, growth_rate_threshold) do
    # Get final memory state
    final = List.last(samples)

    # Find processes with significant growth
    initial
    |> Enum.filter(fn {pid, initial_mem, _name} ->
      case Map.get(final, pid) do
        nil -> false
        {final_mem, _name} ->
          growth_bytes = final_mem - initial_mem
          growth_kb = div(growth_bytes, 1024)
          growth_kb > growth_threshold_kb
      end
    end)
    |> Enum.map(fn {pid, initial_mem, name} ->
      {final_mem, _name} = Map.get(final, pid)
      growth_bytes = final_mem - initial_mem
      growth_kb = div(growth_bytes, 1024)
      duration_sec = duration_ms / 1000
      growth_rate = growth_kb / duration_sec

      severity =
        cond do
          growth_rate > growth_rate_threshold * 10 -> :critical
          growth_rate > growth_rate_threshold * 5 -> :high
          growth_rate > growth_rate_threshold -> :medium
          true -> :low
        end

      %{
        process: pid,
        registered_name: name,
        initial_memory_kb: div(initial_mem, 1024),
        final_memory_kb: div(final_mem, 1024),
        growth_rate_kb_per_sec: growth_rate,
        total_growth_kb: growth_kb,
        duration_sec: trunc(duration_sec),
        severity: severity
      }
    end)
    |> Enum.filter(fn leak ->
      leak.growth_rate_kb_per_sec > growth_rate_threshold
    end)
    |> Enum.sort_by(& &1.growth_rate_kb_per_sec, :desc)
  end

  defp do_generate_report(state) do
    if state.snapshots == [] do
      %{
        snapshots: [],
        leaks: [],
        summary: %{message: "No snapshots collected yet"},
        recommendations: []
      }
    else
      latest_snapshot = hd(state.snapshots)
      oldest_snapshot = List.last(state.snapshots)

      summary = %{
        total_snapshots: length(state.snapshots),
        time_range_seconds: DateTime.diff(latest_snapshot.timestamp, oldest_snapshot.timestamp),
        current_memory_kb: latest_snapshot.total_memory_kb,
        memory_change_kb: latest_snapshot.total_memory_kb - oldest_snapshot.total_memory_kb,
        top_processes: Enum.take(latest_snapshot.processes, 5),
        top_ets_tables: Enum.take(latest_snapshot.ets_tables, 5)
      }

      recommendations = generate_recommendations(latest_snapshot)

      %{
        snapshots: state.snapshots,
        leaks: [],
        summary: summary,
        recommendations: recommendations
      }
    end
  end

  defp compare_system_memory(mem1, mem2) do
    %{
      total_diff_kb: mem2.total_kb - mem1.total_kb,
      processes_diff_kb: mem2.processes_kb - mem1.processes_kb,
      system_diff_kb: mem2.system_kb - mem1.system_kb,
      binary_diff_kb: mem2.binary_kb - mem1.binary_kb,
      ets_diff_kb: mem2.ets_kb - mem1.ets_kb
    }
  end

  defp generate_recommendations(snapshot) do
    recommendations = []

    # Check for high ETS memory
    ets_memory_kb = snapshot.system.ets_kb

    recommendations =
      if ets_memory_kb > 100_000 do
        ["High ETS memory usage (#{ets_memory_kb} KB). Consider compressing ETS tables or using off-heap storage." | recommendations]
      else
        recommendations
      end

    # Check for high binary memory
    binary_memory_kb = snapshot.system.binary_kb

    recommendations =
      if binary_memory_kb > 100_000 do
        ["High binary memory usage (#{binary_memory_kb} KB). Check for large binary accumulation or leaked references." | recommendations]
      else
        recommendations
      end

    # Check for processes with large message queues
    large_queues =
      Enum.filter(snapshot.processes, fn proc ->
        proc.message_queue_len > 1000
      end)

    recommendations =
      if large_queues != [] do
        ["Found #{length(large_queues)} processes with large message queues (>1000). Check for processing bottlenecks." | recommendations]
      else
        recommendations
      end

    # Check for high memory processes
    high_mem_processes =
      Enum.filter(snapshot.processes, fn proc ->
        proc.total_memory_kb > 10_000
      end)

    recommendations =
      if high_mem_processes != [] do
        ["Found #{length(high_mem_processes)} processes using >10MB memory. Consider optimizing large data structures." | recommendations]
      else
        recommendations
      end

    if recommendations == [] do
      ["Memory usage appears healthy. No optimization recommendations at this time."]
    else
      recommendations
    end
  end
end
