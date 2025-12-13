#!/usr/bin/env elixir
# scripts/benchmark_hopax_v6.exs
#
# Performance benchmark for HOPAX ARCHER SUPREME v6 fix
# Measures ICO resolution, court extraction, and vetting performance
#
# Usage: mix run scripts/benchmark_hopax_v6.exs

defmodule HopaxBenchmark do
  @moduledoc """
  Performance benchmarking for HOPAX vetting operations.

  Measures:
  - ICO resolution latency
  - Court ruling extraction time
  - End-to-end vetting duration
  - Cache performance
  - Concurrent request handling
  """

  require Logger

  @hopax_ico "60779713"
  @iterations 10
  @concurrent_requests 5

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("HOPAX ARCHER SUPREME v6 - Performance Benchmark")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Warmup
    warmup()

    # Run benchmarks
    results = %{
      ico_resolution: benchmark_ico_resolution(),
      details_fetch: benchmark_details_fetch(),
      court_extraction: benchmark_court_extraction(),
      vetting_fresh: benchmark_vetting_fresh(),
      vetting_cached: benchmark_vetting_cached(),
      concurrent_vetting: benchmark_concurrent_vetting()
    }

    # Print results
    print_results(results)

    # Performance analysis
    analyze_performance(results)
  end

  defp warmup do
    IO.write("Warming up... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister
    alias PrismaticCer.Vetting

    # Initialize modules
    CommercialRegister.init()
    PrismaticCer.Cache.init()

    # Warm up with a few calls
    CommercialRegister.search(@hopax_ico, search_type: :ico)
    CommercialRegister.get_details(@hopax_ico)
    Vetting.vet_supplier(@hopax_ico)

    IO.puts("✓")
    IO.puts("")
  end

  defp benchmark_ico_resolution do
    IO.write("Benchmarking ICO resolution (#{@iterations} iterations)... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    times = for _ <- 1..@iterations do
      start = System.monotonic_time(:microsecond)
      CommercialRegister.search(@hopax_ico, search_type: :ico)
      System.monotonic_time(:microsecond) - start
    end

    stats = calculate_stats(times)
    IO.puts("✓")
    stats
  end

  defp benchmark_details_fetch do
    IO.write("Benchmarking details fetch (#{@iterations} iterations)... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    # Clear cache for accurate measurement
    :ets.delete_all_objects(:or_cache)

    times = for _ <- 1..@iterations do
      # Clear cache between iterations
      :ets.delete_all_objects(:or_cache)

      start = System.monotonic_time(:microsecond)
      CommercialRegister.get_details(@hopax_ico)
      System.monotonic_time(:microsecond) - start
    end

    stats = calculate_stats(times)
    IO.puts("✓")
    stats
  end

  defp benchmark_court_extraction do
    IO.write("Benchmarking court ruling extraction... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    # Get details once
    {:ok, details} = CommercialRegister.get_details(@hopax_ico)

    # Measure extraction time
    times = for _ <- 1..@iterations do
      start = System.monotonic_time(:microsecond)

      # Simulate extraction process
      other_facts = Map.get(details, :other_facts, "")
      court_patterns = ["rozsudku", "zákaz", "dotac", "soud"]
      _found = Enum.filter(court_patterns, fn pattern ->
        String.contains?(String.downcase(other_facts), pattern)
      end)

      System.monotonic_time(:microsecond) - start
    end

    stats = calculate_stats(times)
    IO.puts("✓")
    stats
  end

  defp benchmark_vetting_fresh do
    IO.write("Benchmarking fresh vetting (#{div(@iterations, 2)} iterations)... ")

    alias PrismaticCer.Vetting

    times = for _ <- 1..div(@iterations, 2) do
      # Force fresh fetch
      start = System.monotonic_time(:microsecond)
      Vetting.vet_supplier(@hopax_ico, force_refresh: true)
      System.monotonic_time(:microsecond) - start
    end

    stats = calculate_stats(times)
    IO.puts("✓")
    stats
  end

  defp benchmark_vetting_cached do
    IO.write("Benchmarking cached vetting (#{@iterations} iterations)... ")

    alias PrismaticCer.Vetting

    # Ensure it's cached
    Vetting.vet_supplier(@hopax_ico)

    times = for _ <- 1..@iterations do
      start = System.monotonic_time(:microsecond)
      Vetting.vet_supplier(@hopax_ico)
      System.monotonic_time(:microsecond) - start
    end

    stats = calculate_stats(times)
    IO.puts("✓")
    stats
  end

  defp benchmark_concurrent_vetting do
    IO.write("Benchmarking concurrent vetting (#{@concurrent_requests} concurrent)... ")

    alias PrismaticCer.Vetting

    # Clear cache for fair test
    PrismaticCer.Cache.delete(:cer_vetting, "vetting:#{@hopax_ico}:comprehensive")

    start = System.monotonic_time(:microsecond)

    # Launch concurrent requests
    tasks = for _ <- 1..@concurrent_requests do
      Task.async(fn ->
        Vetting.vet_supplier(@hopax_ico)
      end)
    end

    # Wait for all to complete
    results = Task.await_many(tasks, 60_000)

    total_time = System.monotonic_time(:microsecond) - start

    # Verify all succeeded
    successful = Enum.count(results, fn
      {:ok, _} -> true
      _ -> false
    end)

    IO.puts("✓")

    %{
      total_time_us: total_time,
      concurrent_requests: @concurrent_requests,
      successful: successful,
      avg_time_us: div(total_time, @concurrent_requests)
    }
  end

  defp calculate_stats(times_us) do
    times_ms = Enum.map(times_us, &(&1 / 1000.0))
    sorted = Enum.sort(times_ms)
    count = length(sorted)

    %{
      min_ms: List.first(sorted),
      max_ms: List.last(sorted),
      avg_ms: Enum.sum(sorted) / count,
      median_ms: Enum.at(sorted, div(count, 2)),
      p95_ms: Enum.at(sorted, round(count * 0.95)),
      p99_ms: Enum.at(sorted, round(count * 0.99))
    }
  end

  defp print_results(results) do
    IO.puts("\n" <> String.duplicate("-", 80))
    IO.puts("BENCHMARK RESULTS")
    IO.puts(String.duplicate("-", 80))

    IO.puts("\n1. ICO Resolution Performance:")
    print_stats(results.ico_resolution)

    IO.puts("\n2. Details Fetch Performance:")
    print_stats(results.details_fetch)

    IO.puts("\n3. Court Extraction Performance:")
    print_stats(results.court_extraction)

    IO.puts("\n4. Fresh Vetting Performance:")
    print_stats(results.vetting_fresh)

    IO.puts("\n5. Cached Vetting Performance:")
    print_stats(results.vetting_cached)

    IO.puts("\n6. Concurrent Vetting Performance:")
    IO.puts("   Total Time:        #{format_time_ms(results.concurrent_vetting.total_time_us / 1000.0)}")
    IO.puts("   Concurrent:        #{results.concurrent_vetting.concurrent_requests}")
    IO.puts("   Successful:        #{results.concurrent_vetting.successful}/#{results.concurrent_vetting.concurrent_requests}")
    IO.puts("   Avg Per Request:   #{format_time_ms(results.concurrent_vetting.avg_time_us / 1000.0)}")
  end

  defp print_stats(stats) do
    IO.puts("   Min:     #{format_time_ms(stats.min_ms)}")
    IO.puts("   Max:     #{format_time_ms(stats.max_ms)}")
    IO.puts("   Average: #{format_time_ms(stats.avg_ms)}")
    IO.puts("   Median:  #{format_time_ms(stats.median_ms)}")
    IO.puts("   P95:     #{format_time_ms(stats.p95_ms)}")
    IO.puts("   P99:     #{format_time_ms(stats.p99_ms)}")
  end

  defp format_time_ms(ms) when ms < 1 do
    "#{Float.round(ms * 1000, 1)} μs"
  end

  defp format_time_ms(ms) when ms < 1000 do
    "#{Float.round(ms, 2)} ms"
  end

  defp format_time_ms(ms) do
    "#{Float.round(ms / 1000, 2)} s"
  end

  defp analyze_performance(results) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("PERFORMANCE ANALYSIS")
    IO.puts(String.duplicate("=", 80))

    # Cache effectiveness
    cache_speedup = results.vetting_fresh.avg_ms / results.vetting_cached.avg_ms
    IO.puts("\nCache Effectiveness:")
    IO.puts("  Fresh vetting:  #{format_time_ms(results.vetting_fresh.avg_ms)}")
    IO.puts("  Cached vetting: #{format_time_ms(results.vetting_cached.avg_ms)}")
    IO.puts("  Speedup:        #{Float.round(cache_speedup, 1)}x")

    # Performance classification
    IO.puts("\nPerformance Classification:")

    classify_performance("ICO Resolution", results.ico_resolution.avg_ms, 5000)
    classify_performance("Details Fetch", results.details_fetch.avg_ms, 10000)
    classify_performance("Fresh Vetting", results.vetting_fresh.avg_ms, 30000)
    classify_performance("Cached Vetting", results.vetting_cached.avg_ms, 1000)

    # Bottleneck analysis
    IO.puts("\nBottleneck Analysis:")

    operations = [
      {"ICO Resolution", results.ico_resolution.avg_ms},
      {"Details Fetch", results.details_fetch.avg_ms},
      {"Court Extraction", results.court_extraction.avg_ms}
    ]

    total_time = Enum.sum(Enum.map(operations, fn {_, time} -> time end))

    Enum.each(operations, fn {name, time} ->
      percentage = Float.round(time / total_time * 100, 1)
      IO.puts("  #{String.pad_trailing(name, 20)} #{String.pad_leading("#{percentage}%", 6)} of total")
    end)

    # Recommendations
    IO.puts("\nRecommendations:")

    if cache_speedup < 5 do
      IO.puts("  ⚠ Cache speedup is low (#{Float.round(cache_speedup, 1)}x) - consider cache optimization")
    else
      IO.puts("  ✓ Cache is highly effective (#{Float.round(cache_speedup, 1)}x speedup)")
    end

    if results.vetting_fresh.p95_ms > 30000 do
      IO.puts("  ⚠ P95 fresh vetting exceeds 30s - consider timeout adjustments")
    else
      IO.puts("  ✓ P95 fresh vetting within acceptable limits")
    end

    if results.concurrent_vetting.successful < results.concurrent_vetting.concurrent_requests do
      IO.puts("  ⚠ Some concurrent requests failed - investigate concurrency issues")
    else
      IO.puts("  ✓ All concurrent requests succeeded")
    end

    IO.puts("")
  end

  defp classify_performance(operation, avg_ms, threshold_ms) do
    status = if avg_ms <= threshold_ms, do: "✓ GOOD", else: "⚠ SLOW"
    color = if avg_ms <= threshold_ms, do: :green, else: :yellow

    IO.puts("  #{String.pad_trailing(operation <> ":", 20)} #{status} (#{format_time_ms(avg_ms)})")
  end
end

# Run the benchmark
HopaxBenchmark.run()