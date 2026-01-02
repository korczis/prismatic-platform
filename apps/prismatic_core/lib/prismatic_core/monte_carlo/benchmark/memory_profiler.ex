defmodule PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler do
  @moduledoc """
  Memory profiling with :observer integration for Monte Carlo operations.

  Provides comprehensive memory analysis including:
  - Real-time memory monitoring during execution
  - Garbage collection impact analysis
  - Process memory breakdown
  - Binary memory tracking
  - ETS table memory usage
  - Memory leak detection with trend analysis

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler

  # Profile a function execution
  {:ok, profile} = MemoryProfiler.profile(fn ->
    MonteCarlo.simulate(sim_fn, params, iterations: 100_000)
  end)

  IO.inspect(profile.peak_memory_mb)
  IO.inspect(profile.gc_stats)
  IO.inspect(profile.memory_trend)

  # Continuous monitoring
  {:ok, monitor} = MemoryProfiler.start_monitor("simulation_monitor")
  # ... run operations ...
  {:ok, report} = MemoryProfiler.stop_monitor(monitor)

  # Compare memory patterns
  {:ok, comparison} = MemoryProfiler.compare([
    {"sequential", fn -> MonteCarlo.simulate(fn_, %{}, parallel: false) end},
    {"parallel", fn -> MonteCarlo.simulate(fn_, %{}, parallel: true) end}
  ])
  ```

  ## Observer Integration

  Connect to the Observer GUI for real-time visualization:

  ```elixir
  # Start observer
  :observer.start()

  # Profile with observer sync
  MemoryProfiler.profile_with_observer(fn -> heavy_operation() end)
  ```
  """

  use GenServer
  require Logger

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @type memory_snapshot :: %{
          total: non_neg_integer(),
          processes: non_neg_integer(),
          binary: non_neg_integer(),
          ets: non_neg_integer(),
          atom: non_neg_integer(),
          system: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type profile_result :: %{
          initial_memory: memory_snapshot(),
          final_memory: memory_snapshot(),
          peak_memory_bytes: non_neg_integer(),
          peak_memory_mb: float(),
          memory_growth_bytes: integer(),
          gc_stats: map(),
          execution_time_us: non_neg_integer(),
          memory_trend: :stable | :growing | :shrinking,
          samples: [memory_snapshot()]
        }

  @type monitor_state :: %{
          name: String.t(),
          samples: [memory_snapshot()],
          start_time: DateTime.t(),
          sample_interval: non_neg_integer(),
          timer_ref: reference() | nil
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_sample_interval 100
  # GC stats keys for future use in detailed GC analysis
  # @gc_stats_keys [:number_of_gcs, :words_reclaimed, :heap_size]

  # ===========================================================================
  # Public API - One-shot Profiling
  # ===========================================================================

  @doc """
  Profiles memory usage during function execution.

  ## Options

  - `:sample_interval` - Interval between memory samples in ms (default: 100)
  - `:force_gc_before` - Force GC before execution (default: true)
  - `:force_gc_after` - Force GC after execution (default: true)
  - `:collect_gc_stats` - Collect GC statistics (default: true)
  """
  @spec profile((() -> term()), keyword()) :: {:ok, profile_result()}
  @doc """
  Executes profile.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile(fn x -> x end, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile(fn x -> x end, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile(fn x -> x end, arg_3)
    result
  """
  def profile(fun, opts \\ []) when is_function(fun, 0) do
    sample_interval = Keyword.get(opts, :sample_interval, @default_sample_interval)
    force_gc_before = Keyword.get(opts, :force_gc_before, true)
    force_gc_after = Keyword.get(opts, :force_gc_after, true)
    collect_gc_stats = Keyword.get(opts, :collect_gc_stats, true)

    # Force GC before measurement
    if force_gc_before, do: :erlang.garbage_collect()

    # Collect initial stats
    initial_gc_stats = if collect_gc_stats, do: get_gc_stats(), else: nil
    initial_memory = take_snapshot()

    # Start sampling process
    sampler_pid = spawn_link(fn -> sample_loop([], sample_interval) end)

    # Execute function with timing
    {execution_time, result} = :timer.tc(fun)

    # Stop sampling and get samples
    send(sampler_pid, {:stop, self()})

    samples =
      receive do
        {:samples, s} -> s
      after
        1000 -> []
      end

    # Force GC after measurement
    if force_gc_after, do: :erlang.garbage_collect()

    # Collect final stats
    final_memory = take_snapshot()
    final_gc_stats = if collect_gc_stats, do: get_gc_stats(), else: nil

    # Calculate peak memory
    all_samples = [initial_memory | samples] ++ [final_memory]
    peak_memory = all_samples |> Enum.map(& &1.total) |> Enum.max()

    # Calculate memory trend
    trend = calculate_trend(all_samples)

    # Calculate GC stats diff
    gc_stats =
      if initial_gc_stats && final_gc_stats do
        calculate_gc_diff(initial_gc_stats, final_gc_stats)
      else
        nil
      end

    profile = %{
      initial_memory: initial_memory,
      final_memory: final_memory,
      peak_memory_bytes: peak_memory,
      peak_memory_mb: peak_memory / (1024 * 1024),
      memory_growth_bytes: final_memory.total - initial_memory.total,
      gc_stats: gc_stats,
      execution_time_us: execution_time,
      memory_trend: trend,
      samples: samples,
      result: result
    }

    {:ok, profile}
  end

  @doc """
  Profiles with Observer GUI integration.

  Starts Observer if not running and syncs memory display
  during execution.
  """
  @spec profile_with_observer((() -> term()), keyword()) :: {:ok, profile_result()}
  @doc """
  Executes profile with observer.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_with_observer(fn x -> x end, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_with_observer(fn x -> x end, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_with_observer(fn x -> x end, arg_3)
    result
  """
  def profile_with_observer(fun, opts \\ []) do
    # Start observer if not running
    ensure_observer_running()

    # Run profile with shorter sample interval for better visualization
    opts = Keyword.put_new(opts, :sample_interval, 50)

    profile(fun, opts)
  end

  # ===========================================================================
  # Public API - Continuous Monitoring
  # ===========================================================================

  @doc """
  Starts a memory monitor process.

  The monitor collects memory samples at the specified interval
  until stopped.
  """
  @spec start_monitor(String.t(), keyword()) :: {:ok, pid()}
  @doc """
  Starts monitor given name.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.start_monitor("name_1", arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.start_monitor("name_2", arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.start_monitor("name_3", arg_3)
    result
  """
  def start_monitor(name, opts \\ []) do
    sample_interval = Keyword.get(opts, :sample_interval, @default_sample_interval)

    state = %{
      name: name,
      samples: [],
      start_time: DateTime.utc_now(),
      sample_interval: sample_interval,
      timer_ref: nil
    }

    GenServer.start_link(__MODULE__, state, name: via_tuple(name))
  end

  @doc """
  Stops a memory monitor and returns the collected data.
  """
  @spec stop_monitor(String.t() | pid()) :: {:ok, map()}
  @doc """
  Stops monitor given name.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.stop_monitor("name_1")
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.stop_monitor("name_2")
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.stop_monitor("name_3")
    result
  """
  def stop_monitor(name) when is_binary(name) do
    GenServer.call(via_tuple(name), :stop_and_report)
  end

  def stop_monitor(pid) when is_pid(pid) do
    GenServer.call(pid, :stop_and_report)
  end

  @doc """
  Gets current statistics from a running monitor.
  """
  @spec get_monitor_stats(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets monitor stats given name.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.get_monitor_stats("name_1")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.get_monitor_stats("name_2")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.get_monitor_stats("name_3")
    {:ok, result}
  """
  def get_monitor_stats(name) do
    try do
      GenServer.call(via_tuple(name), :get_stats)
    catch
      :exit, _ -> {:error, :not_found}
    end
  end

  # ===========================================================================
  # Public API - Comparison
  # ===========================================================================

  @doc """
  Compares memory patterns across multiple operations.

  Takes a list of {name, function} tuples and profiles each,
  returning a comparative analysis.
  """
  @spec compare([{String.t(), (() -> term())}], keyword()) :: {:ok, map()}
  @doc """
  Executes compare.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.compare(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.compare(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.compare(arg_3, arg_3)
    result
  """
  def compare(operations, opts \\ []) do
    results =
      Enum.map(operations, fn {name, fun} ->
        {:ok, profile} = profile(fun, opts)
        {name, profile}
      end)

    comparison = %{
      operations: Map.new(results),
      summary: generate_comparison_summary(results),
      recommendation: generate_memory_recommendation(results)
    }

    {:ok, comparison}
  end

  # ===========================================================================
  # Public API - Monte Carlo Specific
  # ===========================================================================

  @doc """
  Profiles distribution sampling memory usage.
  """
  @spec profile_distribution(atom(), non_neg_integer(), keyword()) :: {:ok, map()}
  @doc """
  Executes profile distribution.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_distribution(arg_1, 1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_distribution(arg_2, 2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_distribution(arg_3, 3, arg_3)
    result
  """
  def profile_distribution(distribution, sample_count, opts \\ []) do
    dist_opts = Keyword.get(opts, :distribution_opts, [])

    profile_fn = fn ->
      MonteCarlo.sample_n(distribution, sample_count, dist_opts)
    end

    {:ok, profile} = profile(profile_fn, opts)

    {:ok,
     Map.merge(profile, %{
       distribution: distribution,
       sample_count: sample_count,
       memory_per_sample_bytes: profile.peak_memory_bytes / sample_count
     })}
  end

  @doc """
  Profiles simulation memory with different collection modes.
  """
  @spec profile_simulation(function(), map(), keyword()) :: {:ok, map()}
  @doc """
  Executes profile simulation.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_simulation(arg_1, %{}, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_simulation(arg_2, %{}, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.profile_simulation(arg_3, %{}, arg_3)
    result
  """
  def profile_simulation(simulation_fn, params, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 10_000)

    # Profile with sample collection
    {:ok, with_samples} =
      profile(fn ->
        MonteCarlo.simulate(simulation_fn, params,
          iterations: iterations,
          collect_samples: true
        )
      end)

    # Profile without sample collection
    {:ok, without_samples} =
      profile(fn ->
        MonteCarlo.simulate(simulation_fn, params,
          iterations: iterations,
          collect_samples: false
        )
      end)

    {:ok,
     %{
       with_samples: with_samples,
       without_samples: without_samples,
       memory_savings_bytes: with_samples.peak_memory_bytes - without_samples.peak_memory_bytes,
       memory_savings_mb:
         (with_samples.peak_memory_bytes - without_samples.peak_memory_bytes) / (1024 * 1024),
       recommendation:
         if with_samples.peak_memory_bytes > without_samples.peak_memory_bytes * 2 do
           "Consider using collect_samples: false for large simulations"
         else
           "Sample collection overhead is acceptable"
         end
     }}
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  @spec init(map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given state.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.init(%{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.init(%{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.init(%{})
    result
  """
  def init(state) do
    # Schedule first sample
    timer_ref = Process.send_after(self(), :sample, state.sample_interval)
    {:ok, %{state | timer_ref: timer_ref}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_info(:value, %{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_info(:value, %{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_info(:value, %{})
    result
  """
  def handle_info(:sample, state) do
    snapshot = take_snapshot()
    new_samples = [snapshot | state.samples]

    # Schedule next sample
    timer_ref = Process.send_after(self(), :sample, state.sample_interval)

    {:noreply, %{state | samples: new_samples, timer_ref: timer_ref}}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:stop_and_report, _from, state) do
    # Cancel timer
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)

    # Generate report
    samples = Enum.reverse(state.samples)
    report = generate_monitor_report(state.name, samples, state.start_time)

    {:stop, :normal, {:ok, report}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    samples = Enum.reverse(state.samples)
    stats = calculate_current_stats(samples)
    {:reply, {:ok, stats}, state}
  end

  # ===========================================================================
  # Private - Sampling
  # ===========================================================================

  defp sample_loop(samples, interval) do
    receive do
      {:stop, caller} ->
        send(caller, {:samples, Enum.reverse(samples)})
    after
      interval ->
        snapshot = take_snapshot()
        sample_loop([snapshot | samples], interval)
    end
  end

  defp take_snapshot do
    memory = :erlang.memory()

    %{
      total: Map.get(memory, :total),
      processes: Map.get(memory, :processes),
      binary: Map.get(memory, :binary),
      ets: Map.get(memory, :ets),
      atom: Map.get(memory, :atom),
      system: Map.get(memory, :system),
      timestamp: DateTime.utc_now()
    }
  end

  defp get_gc_stats do
    # Get GC stats from all processes
    Process.list()
    |> Enum.reduce(%{number_of_gcs: 0, words_reclaimed: 0, heap_size: 0}, fn pid, acc ->
      case Process.info(pid, [:garbage_collection]) do
        [{:garbage_collection, gc_info}] ->
          %{
            number_of_gcs: acc.number_of_gcs + (Map.get(gc_info, :minor_gcs) || 0),
            words_reclaimed: acc.words_reclaimed + (Map.get(gc_info, :recent_size) || 0),
            heap_size: acc.heap_size + (Map.get(gc_info, :heap_size) || 0)
          }

        _ ->
          acc
      end
    end)
  end

  defp calculate_gc_diff(initial, final) do
    %{
      gc_count: final.number_of_gcs - initial.number_of_gcs,
      words_reclaimed: final.words_reclaimed - initial.words_reclaimed,
      heap_growth: final.heap_size - initial.heap_size
    }
  end

  # ===========================================================================
  # Private - Analysis
  # ===========================================================================

  defp calculate_trend(samples) when length(samples) < 3, do: :stable

  defp calculate_trend(samples) do
    memory_values = Enum.map(samples, & &1.total)
    n = length(memory_values)

    # Calculate linear regression slope
    indexed = Enum.with_index(memory_values)

    {sum_x, sum_y, sum_xy, sum_xx} =
      Enum.reduce(indexed, {0, 0, 0, 0}, fn {y, x}, {sx, sy, sxy, sxx} ->
        {sx + x, sy + y, sxy + x * y, sxx + x * x}
      end)

    denominator = n * sum_xx - sum_x * sum_x

    slope =
      if denominator != 0 do
        (n * sum_xy - sum_x * sum_y) / denominator
      else
        0
      end

    # Normalize slope by average memory
    avg_memory = Enum.sum(memory_values) / n
    normalized_slope = if avg_memory > 0, do: slope / avg_memory, else: 0

    cond do
      normalized_slope > 0.001 -> :growing
      normalized_slope < -0.001 -> :shrinking
      true -> :stable
    end
  end

  defp generate_comparison_summary(results) do
    sorted = Enum.sort_by(results, fn {_, p} -> p.peak_memory_bytes end)
    {min_name, min_profile} = hd(sorted)
    {max_name, max_profile} = List.last(sorted)

    %{
      lowest_memory: %{name: min_name, bytes: min_profile.peak_memory_bytes},
      highest_memory: %{name: max_name, bytes: max_profile.peak_memory_bytes},
      memory_range_bytes: max_profile.peak_memory_bytes - min_profile.peak_memory_bytes,
      fastest: Enum.min_by(results, fn {_, p} -> p.execution_time_us end) |> elem(0),
      slowest: Enum.max_by(results, fn {_, p} -> p.execution_time_us end) |> elem(0)
    }
  end

  defp generate_memory_recommendation(results) do
    {best_name, best_profile} = Enum.min_by(results, fn {_, p} -> p.peak_memory_bytes end)
    {worst_name, worst_profile} = Enum.max_by(results, fn {_, p} -> p.peak_memory_bytes end)

    if worst_profile.peak_memory_bytes > best_profile.peak_memory_bytes * 2 do
      "Use '#{best_name}' for memory-constrained scenarios (#{Float.round(best_profile.peak_memory_mb, 2)} MB vs #{Float.round(worst_profile.peak_memory_mb, 2)} MB for '#{worst_name}')"
    else
      "Memory usage is similar across all operations"
    end
  end

  defp generate_monitor_report(name, samples, start_time) do
    end_time = DateTime.utc_now()
    duration_ms = DateTime.diff(end_time, start_time, :millisecond)

    memory_values = Enum.map(samples, & &1.total)

    %{
      name: name,
      start_time: start_time,
      end_time: end_time,
      duration_ms: duration_ms,
      sample_count: length(samples),
      min_memory_bytes: Enum.min(memory_values, fn -> 0 end),
      max_memory_bytes: Enum.max(memory_values, fn -> 0 end),
      avg_memory_bytes: if(memory_values != [], do: Enum.sum(memory_values) / length(memory_values), else: 0),
      trend: calculate_trend(samples),
      samples: samples
    }
  end

  defp calculate_current_stats(samples) do
    if samples == [] do
      %{sample_count: 0}
    else
      memory_values = Enum.map(samples, & &1.total)

      %{
        sample_count: length(samples),
        current_memory_bytes: hd(memory_values),
        min_memory_bytes: Enum.min(memory_values),
        max_memory_bytes: Enum.max(memory_values),
        trend: calculate_trend(samples)
      }
    end
  end

  # ===========================================================================
  # Private - Observer Integration
  # ===========================================================================

  defp ensure_observer_running do
    case Process.whereis(:observer) do
      nil ->
        if Code.ensure_loaded?(:observer) do
          try do
            apply(:observer, :start, [])
            Logger.info("[MemoryProfiler] Started Observer")
          rescue
            _ -> Logger.warning("[MemoryProfiler] Could not start Observer")
          end
        else
          Logger.debug("[MemoryProfiler] Observer module not available")
          :ok
        end

      _ ->
        :ok
    end
  end

  # ===========================================================================
  # Private - Registry
  # ===========================================================================

  defp via_tuple(name) do
    {:via, Registry, {PrismaticCore.MonteCarlo.Benchmark.Registry, name}}
  end
end
