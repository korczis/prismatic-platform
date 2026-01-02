defmodule PrismaticMonteCarlo.Distributions.Behaviours.Benchmark do
  @moduledoc """
  Behavior defining performance benchmarking capabilities for distributions.

  This behavior provides standardized methods for measuring and comparing
  the performance of distribution implementations. It enables systematic
  performance testing and optimization.

  ## Callbacks

  Required:
  - `benchmark_sample/2` - Benchmark single sample generation
  - `benchmark_sample_n/3` - Benchmark batch sampling

  Optional:
  - `benchmark_pdf/3` - Benchmark PDF evaluation
  - `benchmark_cdf/3` - Benchmark CDF evaluation
  - `memory_profile/1` - Memory usage analysis
  - `throughput_test/3` - Sustained throughput measurement

  ## Metrics Collected

  - **Time**: Wall-clock and CPU time per operation
  - **Memory**: Heap allocation and garbage collection impact
  - **Throughput**: Samples per second at various batch sizes
  - **Scalability**: Performance vs. parameter magnitude

  ## Example

  ```elixir
  defmodule MyDistribution do
    @behaviour PrismaticMonteCarlo.Distributions.Behaviours.Benchmark

    @impl true
    def benchmark_sample(dist, iterations) do
      PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_benchmark(
        __MODULE__,
        dist,
        iterations
      )
    end

    @impl true
    def benchmark_sample_n(dist, n, iterations) do
      PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_n_benchmark(
        __MODULE__,
        dist,
        n,
        iterations
      )
    end
  end
  ```

  ## Benchmark Report Format

  ```elixir
  %{
    operation: :sample,
    iterations: 100_000,
    total_time_us: 45_230,
    avg_time_us: 0.4523,
    min_time_us: 0.21,
    max_time_us: 12.5,
    std_dev_us: 0.18,
    throughput_per_sec: 2_210_920,
    memory_words: 0,
    gc_count: 0
  }
  ```
  """

  @typedoc "Distribution struct"
  @type distribution :: struct()

  @typedoc "Number of iterations for benchmarking"
  @type iterations :: pos_integer()

  @typedoc "Benchmark result map"
  @type benchmark_result :: %{
          operation: atom(),
          iterations: iterations(),
          total_time_us: non_neg_integer(),
          avg_time_us: float(),
          min_time_us: float(),
          max_time_us: float(),
          std_dev_us: float(),
          throughput_per_sec: float(),
          memory_words: non_neg_integer(),
          gc_count: non_neg_integer()
        }

  @typedoc "Memory profile result"
  @type memory_profile :: %{
          struct_size_bytes: non_neg_integer(),
          sample_allocation_bytes: non_neg_integer(),
          batch_overhead_bytes: non_neg_integer(),
          gc_friendly: boolean()
        }

  @typedoc "Throughput test result"
  @type throughput_result :: %{
          duration_seconds: float(),
          total_samples: non_neg_integer(),
          samples_per_second: float(),
          batch_sizes_tested: [pos_integer()],
          optimal_batch_size: pos_integer()
        }

  # ============================================================================
  # Required Callbacks
  # ============================================================================

  @doc """
  Benchmark single sample generation.

  Measures the performance of generating individual samples.

  ## Parameters

  - `distribution` - The distribution struct
  - `iterations` - Number of samples to generate for measurement

  ## Returns

  Benchmark result map with timing and throughput metrics.
  """
  @callback benchmark_sample(distribution(), iterations()) :: benchmark_result()

  @doc """
  Benchmark batch sample generation.

  Measures the performance of generating n samples at once.

  ## Parameters

  - `distribution` - The distribution struct
  - `n` - Batch size (samples per call)
  - `iterations` - Number of batches to generate

  ## Returns

  Benchmark result map with timing and throughput metrics.
  """
  @callback benchmark_sample_n(distribution(), n :: pos_integer(), iterations()) ::
              benchmark_result()

  # ============================================================================
  # Optional Callbacks
  # ============================================================================

  @doc """
  Benchmark PDF evaluation.

  Measures the performance of evaluating the PDF at various points.
  """
  @callback benchmark_pdf(distribution(), points :: [number()], iterations()) ::
              benchmark_result()

  @doc """
  Benchmark CDF evaluation.
  """
  @callback benchmark_cdf(distribution(), points :: [number()], iterations()) ::
              benchmark_result()

  @doc """
  Profile memory usage of the distribution.

  Analyzes struct size, per-sample allocation, and GC behavior.
  """
  @callback memory_profile(distribution()) :: memory_profile()

  @doc """
  Sustained throughput test.

  Runs continuous sampling for a specified duration to measure
  real-world sustained throughput.
  """
  @callback throughput_test(
              distribution(),
              duration_seconds :: float(),
              batch_sizes :: [pos_integer()]
            ) ::
              throughput_result()

  @optional_callbacks [
    benchmark_pdf: 3,
    benchmark_cdf: 3,
    memory_profile: 1,
    throughput_test: 3
  ]

  # ============================================================================
  # Default Implementation Helpers
  # ============================================================================

  @doc """
  Run a sample benchmark using a module that implements Sampler behavior.
  """
  @spec run_sample_benchmark(module(), distribution(), iterations()) :: benchmark_result()
  @doc """
  Runs sample benchmark given module and given distribution and given iterations.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_benchmark(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_benchmark(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_benchmark(arg_3, arg_3, arg_3)
    result
  """
  def run_sample_benchmark(module, distribution, iterations) do
    # Warm-up
    for _ <- 1..min(1000, iterations), do: module.sample(distribution)

    # Collect timing data
    {times, gc_info} = measure_iterations(fn -> module.sample(distribution) end, iterations)

    compute_benchmark_result(:sample, iterations, times, gc_info)
  end

  @doc """
  Run a sample_n benchmark.
  """
  @spec run_sample_n_benchmark(module(), distribution(), pos_integer(), iterations()) ::
          benchmark_result()
  def run_sample_n_benchmark(module, distribution, n, iterations) do
    # Warm-up
    for _ <- 1..min(100, iterations), do: module.sample_n(distribution, n)

    # Collect timing data
    {times, gc_info} = measure_iterations(fn -> module.sample_n(distribution, n) end, iterations)

    result = compute_benchmark_result(:sample_n, iterations, times, gc_info)
    # Adjust throughput for batch size
    %{result | throughput_per_sec: result.throughput_per_sec * n}
  end

  @doc """
  Run a PDF benchmark.
  """
  @spec run_pdf_benchmark(module(), distribution(), [number()], iterations()) ::
          benchmark_result()
  def run_pdf_benchmark(module, distribution, points, iterations) do
    point_count = length(points)

    func = fn ->
      Enum.each(points, fn x -> module.pdf(distribution, x) end)
    end

    # Warm-up
    for _ <- 1..min(100, iterations), do: func.()

    {times, gc_info} = measure_iterations(func, iterations)

    result = compute_benchmark_result(:pdf, iterations, times, gc_info)
    %{result | throughput_per_sec: result.throughput_per_sec * point_count}
  end

  @doc """
  Run a CDF benchmark.
  """
  @spec run_cdf_benchmark(module(), distribution(), [number()], iterations()) ::
          benchmark_result()
  def run_cdf_benchmark(module, distribution, points, iterations) do
    point_count = length(points)

    func = fn ->
      Enum.each(points, fn x -> module.cdf(distribution, x) end)
    end

    for _ <- 1..min(100, iterations), do: func.()

    {times, gc_info} = measure_iterations(func, iterations)

    result = compute_benchmark_result(:cdf, iterations, times, gc_info)
    %{result | throughput_per_sec: result.throughput_per_sec * point_count}
  end

  @doc """
  Default memory profiling.
  """
  @spec default_memory_profile(module(), distribution()) :: memory_profile()
  @doc """
  Executes default memory profile.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.default_memory_profile(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.default_memory_profile(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.default_memory_profile(arg_3, arg_3)
    result
  """
  def default_memory_profile(module, distribution) do
    # Measure struct size
    struct_size = :erts_debug.size(distribution) * :erlang.system_info(:wordsize)

    # Measure sample allocation
    :erlang.garbage_collect()
    {_, before_heap} = :erlang.process_info(self(), :heap_size)

    samples = module.sample_n(distribution, 1000)

    :erlang.garbage_collect()
    {_, after_heap} = :erlang.process_info(self(), :heap_size)

    sample_allocation = max(0, (after_heap - before_heap) * :erlang.system_info(:wordsize))

    # Check GC friendliness (minimal retained data)
    :erlang.garbage_collect()
    {_, final_heap} = :erlang.process_info(self(), :heap_size)

    # Suppress unused variable warning
    _ = samples

    %{
      struct_size_bytes: struct_size,
      sample_allocation_bytes: div(sample_allocation, 1000),
      batch_overhead_bytes: sample_allocation - 1000 * 8,
      gc_friendly: final_heap <= before_heap * 1.1
    }
  end

  @doc """
  Default throughput test.
  """
  @spec default_throughput_test(module(), distribution(), float(), [pos_integer()]) ::
          throughput_result()
  def default_throughput_test(module, distribution, duration_seconds, batch_sizes) do
    results =
      Enum.map(batch_sizes, fn batch_size ->
        {samples, time_us} = run_for_duration(module, distribution, batch_size, duration_seconds)
        throughput = samples / (time_us / 1_000_000)
        {batch_size, throughput}
      end)

    {optimal_batch, _best_throughput} = Enum.max_by(results, fn {_, t} -> t end)

    total_samples = Enum.sum(Enum.map(results, fn {_bs, t} -> round(t * duration_seconds) end))

    %{
      duration_seconds: duration_seconds * length(batch_sizes),
      total_samples: total_samples,
      samples_per_second: total_samples / (duration_seconds * length(batch_sizes)),
      batch_sizes_tested: batch_sizes,
      optimal_batch_size: optimal_batch
    }
  end

  @doc """
  Compare multiple distributions.
  """
  @spec compare_distributions([{atom(), distribution()}], iterations()) :: %{
          atom() => benchmark_result()
        }
  def compare_distributions(distributions, iterations) do
    distributions
    |> Enum.map(fn {name, {module, dist}} ->
      result = run_sample_benchmark(module, dist, iterations)
      {name, result}
    end)
    |> Map.new()
  end

  @doc """
  Generate a benchmark report.
  """
  @spec format_report(benchmark_result()) :: String.t()
  @doc """
  Executes format report.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(arg_3)
    result
  """
  def format_report(result) do
    """
    Benchmark Report: #{result.operation}
    =====================================
    Iterations:      #{result.iterations}
    Total Time:      #{Float.round(result.total_time_us / 1000, 2)} ms
    Avg Time:        #{Float.round(result.avg_time_us, 4)} us
    Min Time:        #{Float.round(result.min_time_us, 4)} us
    Max Time:        #{Float.round(result.max_time_us, 4)} us
    Std Dev:         #{Float.round(result.std_dev_us, 4)} us
    Throughput:      #{format_number(result.throughput_per_sec)} ops/sec
    Memory (words):  #{result.memory_words}
    GC Count:        #{result.gc_count}
    """
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp measure_iterations(func, iterations) do
    {_, gc_before} = :erlang.process_info(self(), :garbage_collection)
    gc_count_before = Keyword.get(gc_before, :minor_gcs, 0)

    times =
      for _ <- 1..iterations do
        start = :erlang.monotonic_time(:microsecond)
        func.()
        finish = :erlang.monotonic_time(:microsecond)
        finish - start
      end

    {_, gc_after} = :erlang.process_info(self(), :garbage_collection)
    gc_count_after = Keyword.get(gc_after, :minor_gcs, 0)

    {times, %{gc_count: gc_count_after - gc_count_before}}
  end

  defp compute_benchmark_result(operation, iterations, times, gc_info) do
    total = Enum.sum(times)
    avg = total / iterations
    min_t = Enum.min(times)
    max_t = Enum.max(times)

    variance =
      Enum.reduce(times, 0.0, fn t, acc -> acc + :math.pow(t - avg, 2) end) /
        max(1, iterations - 1)

    std_dev = :math.sqrt(variance)
    throughput = if avg > 0, do: 1_000_000 / avg, else: 0.0

    %{
      operation: operation,
      iterations: iterations,
      total_time_us: total,
      avg_time_us: avg,
      min_time_us: min_t * 1.0,
      max_time_us: max_t * 1.0,
      std_dev_us: std_dev,
      throughput_per_sec: throughput,
      memory_words: 0,
      gc_count: gc_info.gc_count
    }
  end

  defp run_for_duration(module, distribution, batch_size, duration_seconds) do
    deadline = :erlang.monotonic_time(:microsecond) + round(duration_seconds * 1_000_000)
    run_until_deadline(module, distribution, batch_size, deadline, 0)
  end

  defp run_until_deadline(module, distribution, batch_size, deadline, samples) do
    now = :erlang.monotonic_time(:microsecond)

    if now >= deadline do
      {samples, now - (deadline - round(1_000_000))}
    else
      module.sample_n(distribution, batch_size)
      run_until_deadline(module, distribution, batch_size, deadline, samples + batch_size)
    end
  end

  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 2)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 2)}K"
  defp format_number(n), do: "#{Float.round(n, 2)}"
end
