defmodule Prismatic.FormalVerification.Benchmark do
  @moduledoc """
  Benchmarking module for formal verification performance.

  Provides comprehensive benchmarking capabilities for:
  - Lean4 proof verification
  - Prolog rule validation
  - Combined verification pipelines
  - Memory usage analysis
  - Throughput measurement

  ## Usage

      # Run full benchmark suite
      Prismatic.FormalVerification.Benchmark.run_suite()

      # Run specific benchmark
      Prismatic.FormalVerification.Benchmark.benchmark_lean4(iterations: 100)

      # Compare with baseline
      Prismatic.FormalVerification.Benchmark.compare_to_baseline()
  """

  require Logger

  alias Prismatic.FormalVerification.Engine

  @type benchmark_result :: %{
          name: String.t(),
          iterations: pos_integer(),
          total_us: pos_integer(),
          avg_us: float(),
          min_us: pos_integer(),
          max_us: pos_integer(),
          std_dev_us: float(),
          percentile_95_us: float(),
          percentile_99_us: float(),
          memory_kb: float()
        }

  @default_iterations 100
  @warmup_iterations 10

  # ═══════════════════════════════════════════════════════════════════════════
  # Public API
  # ═══════════════════════════════════════════════════════════════════════════

  @doc """
  Runs the complete benchmark suite.
  """
  @spec run_suite(keyword()) :: map()
  def run_suite(opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    verbose = Keyword.get(opts, :verbose, false)

    Logger.info("[Benchmark] Starting formal verification benchmark suite")

    # Warmup
    warmup()

    # Run benchmarks
    lean4_result = benchmark_lean4(iterations: iterations)
    prolog_result = benchmark_prolog(iterations: iterations)
    combined_result = benchmark_combined(iterations: iterations)
    memory_result = benchmark_memory()
    throughput_result = benchmark_throughput(iterations: iterations)

    results = %{
      lean4: lean4_result,
      prolog: prolog_result,
      combined: combined_result,
      memory: memory_result,
      throughput: throughput_result,
      summary: build_summary(lean4_result, prolog_result, combined_result),
      run_at: DateTime.utc_now() |> DateTime.truncate(:second),
      iterations: iterations
    }

    if verbose do
      print_results(results)
    end

    results
  end

  @doc """
  Benchmarks Lean4 verification performance.
  """
  @spec benchmark_lean4(keyword()) :: benchmark_result()
  def benchmark_lean4(opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    times =
      1..iterations
      |> Enum.map(fn _ ->
        {time_us, _result} = :timer.tc(fn -> Engine.verify_lean4() end)
        time_us
      end)

    build_benchmark_result("lean4_verification", times)
  end

  @doc """
  Benchmarks Prolog verification performance.
  """
  @spec benchmark_prolog(keyword()) :: benchmark_result()
  def benchmark_prolog(opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    times =
      1..iterations
      |> Enum.map(fn _ ->
        {time_us, _result} = :timer.tc(fn -> Engine.verify_prolog() end)
        time_us
      end)

    build_benchmark_result("prolog_verification", times)
  end

  @doc """
  Benchmarks combined verification performance.
  """
  @spec benchmark_combined(keyword()) :: benchmark_result()
  def benchmark_combined(opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    times =
      1..iterations
      |> Enum.map(fn _ ->
        {time_us, _result} = :timer.tc(fn -> Engine.verify_all() end)
        time_us
      end)

    build_benchmark_result("combined_verification", times)
  end

  @doc """
  Benchmarks memory usage during verification.
  """
  @spec benchmark_memory() :: map()
  def benchmark_memory do
    # Get initial memory
    :erlang.garbage_collect()
    initial_memory = :erlang.memory(:total)

    # Run verification
    _result = Engine.verify_all()

    # Get final memory
    final_memory = :erlang.memory(:total)

    # Force GC and measure again
    :erlang.garbage_collect()
    post_gc_memory = :erlang.memory(:total)

    %{
      initial_bytes: initial_memory,
      peak_bytes: final_memory,
      post_gc_bytes: post_gc_memory,
      allocated_bytes: final_memory - initial_memory,
      retained_bytes: post_gc_memory - initial_memory,
      allocation_kb: Float.round((final_memory - initial_memory) / 1024, 2),
      retained_kb: Float.round((post_gc_memory - initial_memory) / 1024, 2)
    }
  end

  @doc """
  Benchmarks verification throughput (verifications per second).
  """
  @spec benchmark_throughput(keyword()) :: map()
  def benchmark_throughput(opts \\ []) do
    _iterations = Keyword.get(opts, :iterations, @default_iterations)
    duration_ms = Keyword.get(opts, :duration_ms, 5000)

    # Time-based throughput measurement
    start_time = System.monotonic_time(:millisecond)
    end_time = start_time + duration_ms

    count =
      Stream.repeatedly(fn ->
        Engine.verify_all()
        1
      end)
      |> Stream.take_while(fn _ ->
        System.monotonic_time(:millisecond) < end_time
      end)
      |> Enum.sum()

    actual_duration_ms = System.monotonic_time(:millisecond) - start_time
    throughput = count / (actual_duration_ms / 1000)

    %{
      verifications: count,
      duration_ms: actual_duration_ms,
      throughput_per_second: Float.round(throughput, 2),
      avg_latency_ms: Float.round(actual_duration_ms / max(count, 1), 2)
    }
  end

  @doc """
  Compares current performance to baseline.
  """
  @spec compare_to_baseline(map()) :: map()
  def compare_to_baseline(baseline \\ default_baseline()) do
    current = run_suite(iterations: 50)

    %{
      lean4_delta: calculate_delta(current.lean4.avg_us, baseline.lean4_avg_us),
      prolog_delta: calculate_delta(current.prolog.avg_us, baseline.prolog_avg_us),
      combined_delta: calculate_delta(current.combined.avg_us, baseline.combined_avg_us),
      throughput_delta:
        calculate_delta(
          current.throughput.throughput_per_second,
          baseline.throughput_per_second
        ),
      meets_sla: meets_sla?(current),
      baseline: baseline,
      current: current
    }
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Functions
  # ═══════════════════════════════════════════════════════════════════════════

  defp warmup do
    Logger.debug("[Benchmark] Running warmup iterations")

    1..@warmup_iterations
    |> Enum.each(fn _ ->
      Engine.verify_all()
    end)
  end

  defp build_benchmark_result(name, times) do
    sorted = Enum.sort(times)
    count = length(times)
    total = Enum.sum(times)
    avg = total / count
    min_val = List.first(sorted)
    max_val = List.last(sorted)
    std_dev = calculate_std_dev(times, avg)
    p95 = percentile(sorted, 0.95)
    p99 = percentile(sorted, 0.99)

    %{
      name: name,
      iterations: count,
      total_us: total,
      avg_us: Float.round(avg, 2),
      min_us: min_val,
      max_us: max_val,
      std_dev_us: Float.round(std_dev, 2),
      percentile_95_us: Float.round(p95, 2),
      percentile_99_us: Float.round(p99, 2),
      memory_kb: 0.0
    }
  end

  defp calculate_std_dev(values, mean) do
    count = length(values)

    if count < 2 do
      0.0
    else
      variance =
        values
        |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
        |> Enum.sum()
        |> Kernel./(count - 1)

      :math.sqrt(variance)
    end
  end

  defp percentile(sorted_list, p) do
    count = length(sorted_list)
    index = round(p * (count - 1))
    Enum.at(sorted_list, index)
  end

  defp build_summary(lean4, prolog, combined) do
    %{
      total_avg_us: lean4.avg_us + prolog.avg_us,
      combined_avg_us: combined.avg_us,
      overhead_us: combined.avg_us - (lean4.avg_us + prolog.avg_us),
      fastest: if(lean4.avg_us < prolog.avg_us, do: :lean4, else: :prolog),
      slowest: if(lean4.avg_us > prolog.avg_us, do: :lean4, else: :prolog)
    }
  end

  defp calculate_delta(current, baseline) do
    if baseline == 0 do
      0.0
    else
      Float.round((current - baseline) / baseline * 100, 2)
    end
  end

  defp default_baseline do
    %{
      lean4_avg_us: 1000.0,
      prolog_avg_us: 500.0,
      combined_avg_us: 2000.0,
      throughput_per_second: 500.0
    }
  end

  defp meets_sla?(results) do
    # SLA: < 10ms for combined verification, > 100 verifications/second
    results.combined.avg_us < 10_000 and
      results.throughput.throughput_per_second > 100
  end

  defp print_results(results) do
    IO.puts("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║  FORMAL VERIFICATION BENCHMARK RESULTS                                        ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                               ║
    ║  Lean4 Verification:                                                          ║
    ║    Avg: #{pad(results.lean4.avg_us, 10)} µs    P95: #{pad(results.lean4.percentile_95_us, 10)} µs        ║
    ║    Min: #{pad(results.lean4.min_us, 10)} µs    P99: #{pad(results.lean4.percentile_99_us, 10)} µs        ║
    ║    Max: #{pad(results.lean4.max_us, 10)} µs    StdDev: #{pad(results.lean4.std_dev_us, 7)} µs        ║
    ║                                                                               ║
    ║  Prolog Verification:                                                         ║
    ║    Avg: #{pad(results.prolog.avg_us, 10)} µs    P95: #{pad(results.prolog.percentile_95_us, 10)} µs        ║
    ║    Min: #{pad(results.prolog.min_us, 10)} µs    P99: #{pad(results.prolog.percentile_99_us, 10)} µs        ║
    ║    Max: #{pad(results.prolog.max_us, 10)} µs    StdDev: #{pad(results.prolog.std_dev_us, 7)} µs        ║
    ║                                                                               ║
    ║  Combined Verification:                                                       ║
    ║    Avg: #{pad(results.combined.avg_us, 10)} µs    P95: #{pad(results.combined.percentile_95_us, 10)} µs        ║
    ║    Min: #{pad(results.combined.min_us, 10)} µs    P99: #{pad(results.combined.percentile_99_us, 10)} µs        ║
    ║                                                                               ║
    ║  Memory Usage:                                                                ║
    ║    Allocation: #{pad(results.memory.allocation_kb, 8)} KB                                    ║
    ║    Retained:   #{pad(results.memory.retained_kb, 8)} KB                                    ║
    ║                                                                               ║
    ║  Throughput:                                                                  ║
    ║    Verifications/sec: #{pad(results.throughput.throughput_per_second, 8)}                              ║
    ║    Avg Latency:       #{pad(results.throughput.avg_latency_ms, 8)} ms                              ║
    ║                                                                               ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp pad(value, width) do
    str = to_string(value)
    String.pad_leading(str, width)
  end
end
