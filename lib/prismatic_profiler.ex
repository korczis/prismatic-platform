defmodule Prismatic.Profiler do
  @moduledoc """
  Profiling utilities for development and performance optimization.

  This module provides easy-to-use profiling tools for the Prismatic Platform,
  including memory analysis, execution profiling, and flame graph generation.

  ## Usage Examples

      # Profile a function's execution time and memory usage
      Prismatic.Profiler.profile(fn ->
        MyModule.expensive_operation()
      end)

      # Generate a flame graph for complex operations
      Prismatic.Profiler.flame(fn ->
        MyModule.complex_workflow()
      end, file: "workflow_flame.svg")

      # Measure memory usage changes
      Prismatic.Profiler.memory(fn ->
        MyModule.memory_intensive_task()
      end)

      # Profile with comprehensive metrics
      Prismatic.Profiler.comprehensive(fn ->
        MyModule.full_workflow()
      end)

  ## Available Profiling Tools

  - **eprof**: Function call profiling
  - **fprof**: Comprehensive execution profiling
  - **eflame**: Flame graph generation
  - **memory**: Memory usage tracking
  - **time**: Simple execution timing

  ## Performance Tips

  1. Use `eprof/1` for quick function-level profiling
  2. Use `fprof/1` for detailed call graph analysis
  3. Use `flame/1` for visual performance analysis
  4. Use `memory/1` to track memory leaks
  5. Use `comprehensive/1` for complete performance analysis

  ## Integration with Development Workflow

      # In IEx during development:
      iex> Prismatic.Profiler.profile(&MyModule.slow_function/0)

      # For continuous monitoring:
      Prismatic.Profiler.benchmark([
        {"Current implementation", &CurrentImpl.run/0},
        {"Optimized implementation", &OptimizedImpl.run/0}
      ])
  """

  require Logger

  @doc """
  Profile function execution with :eprof for function-level analysis.

  Returns the result of the function along with profiling information.
  Best for identifying which functions consume the most time.

  ## Examples

      result = Prismatic.Profiler.eprof(fn ->
        Enum.map(1..1000, &(&1 * 2))
      end)
  """
  def eprof(fun) when is_function(fun, 0) do
    :eprof.start()
    :eprof.start_profiling([self()])

    result = fun.()

    :eprof.stop_profiling()
    :eprof.analyze(:total)
    :eprof.stop()

    result
  end

  @doc """
  Profile function execution with :fprof for detailed call analysis.

  Generates a comprehensive profile file showing call graphs and timing.
  Best for understanding complex execution flows.

  ## Options

  - `:file` - Output file name (default: "fprof.analysis")
  - `:callers` - Include caller information (default: true)

  ## Examples

      Prismatic.Profiler.fprof(fn ->
        MyModule.complex_operation()
      end, file: "complex_op.analysis")
  """
  def fprof(fun, opts \\ []) when is_function(fun, 0) do
    file = Keyword.get(opts, :file, "fprof_analysis_#{:os.system_time(:millisecond)}")

    :fprof.start()
    :fprof.trace([:start])

    result = fun.()

    :fprof.trace([:stop])
    :fprof.profile()
    :fprof.analyse(dest: String.to_charlist(file))
    :fprof.stop()

    Logger.info("📊 Profile analysis saved to: #{file}")
    result
  end

  @doc """
  Generate flame graph with eflame for visual performance analysis.

  Creates an SVG flame graph showing the call stack and time distribution.
  Best for visualizing performance bottlenecks.

  ## Options

  - `:file` - Output SVG file name (default: timestamp-based)
  - `:open` - Open the file automatically (default: false)

  ## Examples

      Prismatic.Profiler.flame(fn ->
        MyModule.cpu_intensive_task()
      end, file: "cpu_task_flame.svg", open: true)
  """
  def flame(fun, opts \\ []) when is_function(fun, 0) do
    timestamp = :os.system_time(:millisecond)
    file = Keyword.get(opts, :file, "flame_#{timestamp}.svg")
    open_file = Keyword.get(opts, :open, false)

    :eflame.apply(
      fun,
      [],
      output_file: String.to_charlist(file),
      output_format: :svg
    )

    Logger.info("🔥 Flame graph saved to: #{file}")

    if open_file do
      System.cmd("open", [file])
    end

    file
  end

  @doc """
  Measure memory usage changes during function execution.

  Tracks memory allocation and deallocation to identify memory leaks
  or excessive memory usage patterns.

  ## Examples

      Prismatic.Profiler.memory(fn ->
        large_list = Enum.to_list(1..1_000_000)
        Enum.sum(large_list)
      end)
  """
  def memory(fun) when is_function(fun, 0) do
    # Force garbage collection for accurate baseline
    :erlang.garbage_collect()
    memory_before = :erlang.memory()

    result = fun.()

    # Force garbage collection again
    :erlang.garbage_collect()
    memory_after = :erlang.memory()

    diff = Enum.map(memory_before, fn {key, val_before} ->
      val_after = memory_after[key]
      {key, val_after - val_before}
    end)

    Logger.info("💾 Memory usage analysis:")
    Enum.each(diff, fn {key, change} ->
      Logger.info("   #{key}: #{format_bytes(change)}")
    end)

    total_change = memory_after[:total] - memory_before[:total]
    Logger.info("   📊 Total change: #{format_bytes(total_change)}")

    result
  end

  @doc """
  Simple execution timing with high precision.

  Returns the result and execution time in microseconds.
  Best for quick performance checks.

  ## Examples

      {result, time_us} = Prismatic.Profiler.time(fn ->
        :timer.sleep(100)
        :ok
      end)

      IO.puts("Execution took #{time_us} microseconds")
  """
  def time(fun) when is_function(fun, 0) do
    start_time = :os.system_time(:microsecond)
    result = fun.()
    end_time = :os.system_time(:microsecond)

    execution_time = end_time - start_time
    Logger.info("⏱️  Execution time: #{format_time(execution_time)}")

    {result, execution_time}
  end

  @doc """
  Comprehensive profiling combining multiple analysis methods.

  Runs memory, timing, and call profiling in a single operation.
  Best for thorough performance analysis.

  ## Options

  - `:flame` - Generate flame graph (default: false)
  - `:detailed` - Include detailed call analysis (default: false)

  ## Examples

      Prismatic.Profiler.comprehensive(fn ->
        MyModule.complete_workflow()
      end, flame: true, detailed: true)
  """
  def comprehensive(fun, opts \\ []) when is_function(fun, 0) do
    generate_flame = Keyword.get(opts, :flame, false)
    detailed = Keyword.get(opts, :detailed, false)

    Logger.info("🔍 Starting comprehensive profiling...")

    # Memory profiling
    :erlang.garbage_collect()
    memory_before = :erlang.memory()

    # Time profiling
    start_time = :os.system_time(:microsecond)

    # Function profiling
    if detailed do
      :eprof.start()
      :eprof.start_profiling([self()])
    end

    # Execute function
    result = fun.()

    # Stop function profiling
    if detailed do
      :eprof.stop_profiling()
      :eprof.analyze(:total)
      :eprof.stop()
    end

    # Calculate execution time
    end_time = :os.system_time(:microsecond)
    execution_time = end_time - start_time

    # Calculate memory usage
    :erlang.garbage_collect()
    memory_after = :erlang.memory()
    memory_diff = memory_after[:total] - memory_before[:total]

    # Generate flame graph if requested
    if generate_flame do
      Logger.info("🔥 Generating flame graph...")
      flame(fun, file: "comprehensive_flame_#{:os.system_time(:millisecond)}.svg")
    end

    # Report summary
    Logger.info("📊 Comprehensive profiling results:")
    Logger.info("   ⏱️  Execution time: #{format_time(execution_time)}")
    Logger.info("   💾 Memory change: #{format_bytes(memory_diff)}")

    result
  end

  @doc """
  Benchmark multiple implementations against each other.

  Compares the performance of different approaches using Benchee.
  Best for comparing optimization attempts.

  ## Examples

      Prismatic.Profiler.benchmark([
        {"map", fn -> Enum.map(1..1000, &(&1 * 2)) end},
        {"comprehension", fn -> for x <- 1..1000, do: x * 2 end}
      ])
  """
  def benchmark(implementations, opts \\ []) when is_list(implementations) do
    benchmark_config = %{
      time: Keyword.get(opts, :time, 5),
      memory_time: Keyword.get(opts, :memory_time, 1),
      reduction_time: Keyword.get(opts, :reduction_time, 1),
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML,
         file: "benchmarks/comparison_#{:os.system_time(:millisecond)}.html"}
      ]
    }

    implementations
    |> Enum.into(%{})
    |> Benchee.run(benchmark_config)
  end

  @doc """
  Profile a GenServer's message handling performance.

  Monitors a GenServer process and profiles its message handling.
  Best for identifying bottlenecks in stateful processes.

  ## Examples

      Prismatic.Profiler.profile_genserver(MyGenServer, fn pid ->
        GenServer.call(pid, :expensive_operation, 5_000)
      end)
  """
  def profile_genserver(server_module, test_fun) when is_function(test_fun, 1) do
    {:ok, pid} = GenServer.start_link(server_module, [])

    # Profile the test function
    result = eprof(fn -> test_fun.(pid) end)

    # Stop the server
    GenServer.stop(pid)

    result
  end

  @doc """
  Profile database query performance.

  Wraps database operations with timing and query analysis.
  Best for optimizing database interactions.

  ## Examples

      Prismatic.Profiler.profile_query("User lookup", fn ->
        Repo.get(User, 123)
      end)
  """
  def profile_query(query_name, query_fun) when is_function(query_fun, 0) do
    Logger.info("🗄️  Profiling query: #{query_name}")

    {result, time_us} = time(query_fun)

    case result do
      {:ok, _} -> Logger.info("✅ Query successful in #{format_time(time_us)}")
      {:error, reason} -> Logger.warning("❌ Query failed: #{inspect(reason)}")
      _ -> Logger.info("✅ Query completed in #{format_time(time_us)}")
    end

    result
  end

  # Private helper functions

  defp format_bytes(bytes) when bytes < 0, do: "-#{format_bytes(-bytes)}"
  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end
  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end
  defp format_bytes(bytes) do
    "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
  end

  defp format_time(microseconds) when microseconds < 1000 do
    "#{microseconds} μs"
  end
  defp format_time(microseconds) when microseconds < 1_000_000 do
    "#{Float.round(microseconds / 1000, 2)} ms"
  end
  defp format_time(microseconds) do
    "#{Float.round(microseconds / 1_000_000, 2)} s"
  end
end
