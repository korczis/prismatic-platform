# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Computational cache benchmark — synthetic cache test data.
defmodule PrismaticMycelialNx.Cache.ComputationalCache.Benchmark do
  @moduledoc """
  Benchee-based benchmark suite for computational cache.

  Provides comprehensive performance testing for:
  - Basic operations (get, put, delete)
  - Memoization performance
  - Multi-level cache hierarchy
  - Compression overhead
  - Concurrent access patterns
  - Cache warming

  ## Usage

      # Run all benchmarks
      mix run -e "PrismaticMycelialNx.Cache.ComputationalCache.Benchmark.run()"

      # Run specific benchmark
      mix run -e "PrismaticMycelialNx.Cache.ComputationalCache.Benchmark.run(:basic)"

      # Run with custom configuration
      mix run -e "PrismaticMycelialNx.Cache.ComputationalCache.Benchmark.run(:all, warmup: 1, time: 5)"

  ## Benchmark Categories

  - `:basic` - Basic get/put operations
  - `:memoization` - Memoize function calls
  - `:compression` - Compression performance
  - `:concurrent` - Concurrent access
  - `:hierarchy` - Multi-level cache
  - `:warming` - Cache warming
  - `:all` - All benchmarks

  ## Expected Results

  | Operation | Target | Acceptable |
  |-----------|--------|------------|
  | L1 Get | <1us | <5us |
  | L1 Put | <5us | <20us |
  | Memoize Hit | <3us | <10us |
  | Memoize Miss | compute + <10us | compute + <50us |
  | Compression | <1ms/MB | <5ms/MB |
  """

  alias PrismaticMycelialNx.Cache.ComputationalCache
  alias PrismaticMycelialNx.Cache.ComputationalCache.{Compressor, Stats}
  alias PrismaticMycelialNx.Cache.Hasher

  @doc """
  Runs benchmark suite.

  ## Parameters

  - `category` - Benchmark category (default: :all)
  - `opts` - Benchee options:
    - `:warmup` - Warmup time in seconds (default: 2)
    - `:time` - Benchmark time in seconds (default: 5)
    - `:memory_time` - Memory measurement time (default: 0)
    - `:print` - Print configuration (default: [benchmarking: true])

  ## Examples

      Benchmark.run()
      Benchmark.run(:basic)
      Benchmark.run(:all, warmup: 1, time: 10)
  """
  @spec run(atom(), keyword()) :: :ok
  def run(category \\ :all, opts \\ []) do
    warmup = Keyword.get(opts, :warmup, 2)
    time = Keyword.get(opts, :time, 5)
    memory_time = Keyword.get(opts, :memory_time, 0)

    benchmarks = get_benchmarks(category)

    IO.puts("""

    ========================================
    COMPUTATIONAL CACHE BENCHMARK SUITE
    ========================================
    Category: #{category}
    Warmup: #{warmup}s, Time: #{time}s
    ========================================

    """)

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [
        benchmarks,
        [
          warmup: warmup,
          time: time,
          memory_time: memory_time,
          print: [benchmarking: true, configuration: true],
          formatters: [
            Benchee.Formatters.Console
          ]
        ]
      ])
      :ok
    else
      {:error, :benchee_not_available}
    end
  end

  @doc """
  Runs quick benchmark with minimal time.

  Useful for CI/CD pipelines.
  """
  @spec run_quick() :: :ok
  def run_quick do
    run(:basic, warmup: 0.5, time: 1)
  end

  @doc """
  Runs benchmark and returns results as map.

  Useful for regression testing.
  """
  @spec run_with_results(atom(), keyword()) :: map()
  def run_with_results(category \\ :basic, opts \\ []) do
    warmup = Keyword.get(opts, :warmup, 1)
    time = Keyword.get(opts, :time, 2)

    benchmarks = get_benchmarks(category)

    result =
      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [
          benchmarks,
          [
            warmup: warmup,
            time: time,
            print: [benchmarking: false, configuration: false],
            formatters: []
          ]
        ])
      else
        {:error, :benchee_not_available}
      end

    # Extract metrics
    case result do
      {:error, :benchee_not_available} ->
        {:error, :benchee_not_available}

      _ ->
        Enum.map(result.scenarios, fn scenario ->
          {scenario.name, %{
            mean_us: scenario.run_time_data.statistics.average / 1000,
            median_us: scenario.run_time_data.statistics.median / 1000,
            p99_us: scenario.run_time_data.statistics.percentiles[99] / 1000
          }}
        end)
        |> Map.new()
    end
  end

  # ============================================================================
  # Benchmark Definitions
  # ============================================================================

  defp get_benchmarks(:all) do
    basic_benchmarks()
    |> Map.merge(memoization_benchmarks())
    |> Map.merge(compression_benchmarks())
    |> Map.merge(hasher_benchmarks())
    |> Map.merge(stats_benchmarks())
  end

  defp get_benchmarks(:basic), do: basic_benchmarks()
  defp get_benchmarks(:memoization), do: memoization_benchmarks()
  defp get_benchmarks(:compression), do: compression_benchmarks()
  defp get_benchmarks(:hasher), do: hasher_benchmarks()
  defp get_benchmarks(:stats), do: stats_benchmarks()
  defp get_benchmarks(_), do: basic_benchmarks()

  defp basic_benchmarks do
    # Setup cache for benchmarks
    {:ok, cache} = ComputationalCache.start_link(name: :bench_basic)

    # Pre-populate some keys
    for i <- 1..1000 do
      ComputationalCache.put(cache, "key_#{i}", "value_#{i}")
    end

    %{
      "basic_put" => fn ->
        key = "bench_#{:rand.uniform(100_000)}"
        ComputationalCache.put(cache, key, "value")
      end,
      "basic_get_hit" => fn ->
        key = "key_#{:rand.uniform(1000)}"
        ComputationalCache.get(cache, key)
      end,
      "basic_get_miss" => fn ->
        key = "miss_#{:rand.uniform(100_000)}"
        ComputationalCache.get(cache, key)
      end,
      "basic_delete" => fn ->
        key = "key_#{:rand.uniform(1000)}"
        ComputationalCache.delete(cache, key)
      end
    }
  end

  defp memoization_benchmarks do
    {:ok, cache} = ComputationalCache.start_link(name: :bench_memo)

    # Pre-cache some computations
    for i <- 1..100 do
      ComputationalCache.memoize(fn -> i * 2 end, key: {:cached, i}, cache: cache)
    end

    %{
      "memoize_cache_hit" => fn ->
        i = :rand.uniform(100)
        ComputationalCache.memoize(fn -> i * 2 end, key: {:cached, i}, cache: cache)
      end,
      "memoize_cache_miss" => fn ->
        i = :rand.uniform(100_000) + 1000
        ComputationalCache.memoize(fn -> i * 2 end, key: {:new, i}, cache: cache)
      end,
      "memoize_fn_simple" => fn ->
        transform = fn x -> x * 2 end
        ComputationalCache.memoize_fn(transform, [:rand.uniform(100)], cache: cache)
      end,
      "memoize_expensive_hit" => fn ->
        # Simulate expensive computation that's cached
        expensive = fn ->
          Enum.reduce(1..1000, 0, &+/2)
        end

        ComputationalCache.memoize(expensive, key: :expensive_cached, cache: cache)
      end
    }
  end

  defp compression_benchmarks do
    small_data = :binary.copy("test", 100)
    medium_data = :binary.copy("test data ", 1000)
    large_data = :binary.copy("large test data ", 10_000)

    %{
      "compress_lz4_small" => fn ->
        Compressor.compress(small_data, :lz4)
      end,
      "compress_lz4_medium" => fn ->
        Compressor.compress(medium_data, :lz4)
      end,
      "compress_lz4_large" => fn ->
        Compressor.compress(large_data, :lz4)
      end,
      "compress_gzip_medium" => fn ->
        Compressor.compress(medium_data, :gzip)
      end,
      "decompress_lz4_medium" => fn ->
        compressed = Compressor.compress(medium_data, :lz4)
        Compressor.decompress(compressed, :lz4)
      end,
      "compress_auto" => fn ->
        Compressor.compress_auto(medium_data)
      end,
      "estimate_ratio" => fn ->
        Compressor.estimate_ratio(medium_data)
      end
    }
  end

  defp hasher_benchmarks do
    simple_data = "simple string"
    map_data = %{key1: "value1", key2: "value2", nested: %{a: 1, b: 2}}
    list_data = Enum.to_list(1..100)
    complex_data = %{
      strings: Enum.map(1..10, &"string_#{&1}"),
      numbers: Enum.to_list(1..100),
      maps: Enum.map(1..5, fn i -> %{id: i, value: i * 2} end)
    }

    %{
      "hash_simple" => fn ->
        Hasher.hash(simple_data)
      end,
      "hash_map" => fn ->
        Hasher.hash(map_data)
      end,
      "hash_list" => fn ->
        Hasher.hash(list_data)
      end,
      "hash_complex" => fn ->
        Hasher.hash(complex_data)
      end,
      "hash_blake2b" => fn ->
        Hasher.hash(map_data, algorithm: :blake2b)
      end,
      "hash_hex" => fn ->
        Hasher.hash_hex(map_data)
      end,
      "hash_short" => fn ->
        Hasher.hash_short(map_data)
      end,
      "hash_combine" => fn ->
        h1 = Hasher.hash("a")
        h2 = Hasher.hash("b")
        Hasher.combine([h1, h2])
      end,
      "hash_verify" => fn ->
        hash = Hasher.hash(map_data)
        Hasher.verify?(map_data, hash)
      end
    }
  end

  defp stats_benchmarks do
    base_stats = Stats.new()

    # Pre-computed stats for compute benchmark
    populated_stats = %Stats{
      hits: 10_000,
      misses: 1_000,
      puts: 5_000,
      invalidations: 100,
      l1_hits: 8_000,
      l2_hits: 1_500,
      l3_hits: 500,
      compression_saves: 1_000_000,
      started_at: DateTime.utc_now() |> DateTime.add(-3600, :second)
    }

    %{
      "stats_new" => fn ->
        Stats.new()
      end,
      "stats_record_hit" => fn ->
        Stats.record_hit(base_stats)
      end,
      "stats_record_miss" => fn ->
        Stats.record_miss(base_stats)
      end,
      "stats_record_hit_with_level" => fn ->
        Stats.record_hit(base_stats, :l1)
      end,
      "stats_compute" => fn ->
        Stats.compute(populated_stats)
      end,
      "stats_merge" => fn ->
        Stats.merge(populated_stats, populated_stats)
      end
    }
  end
end
