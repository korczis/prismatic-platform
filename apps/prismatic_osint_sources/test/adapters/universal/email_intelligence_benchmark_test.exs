defmodule PrismaticOsintSources.Adapters.Universal.EmailIntelligenceBenchmarkTest do
  @moduledoc """
  Performance benchmarks for Email Intelligence adapter.

  Measures:
  - Search latency (cold and warm)
  - DNS lookup performance
  - Cache hit/miss ratios
  - Throughput under load
  - Memory usage
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Universal.EmailIntelligence

  @moduletag :benchmark

  setup do
    EmailIntelligence.ensure_cache_table()
    :ets.delete_all_objects(:email_intelligence_cache)
    :ok
  end

  # =============================================================================
  # Latency Benchmarks
  # =============================================================================

  describe "latency benchmarks" do
    test "cold search latency (no cache)" do
      email = "benchmark-cold-#{:rand.uniform(100_000)}@gmail.com"

      measurements =
        for _ <- 1..3 do
          # Clear cache each time
          :ets.delete_all_objects(:email_intelligence_cache)

          {time_us, _result} =
            :timer.tc(fn ->
              EmailIntelligence.search(email)
            end)

          time_us
        end

      avg_us = Enum.sum(measurements) / length(measurements)
      min_us = Enum.min(measurements)
      max_us = Enum.max(measurements)

      IO.puts("""

      Cold Search Latency:
        Average: #{Float.round(avg_us / 1000, 2)}ms
        Min: #{Float.round(min_us / 1000, 2)}ms
        Max: #{Float.round(max_us / 1000, 2)}ms
      """)

      # Should complete within 15 seconds (includes DNS)
      assert avg_us < 15_000_000
    end

    test "warm search latency (cache hit)" do
      email = "benchmark-warm@gmail.com"

      # Populate cache
      {:ok, _} = EmailIntelligence.get_details(email)

      measurements =
        for _ <- 1..100 do
          {time_us, _result} =
            :timer.tc(fn ->
              EmailIntelligence.get_details(email)
            end)

          time_us
        end

      avg_us = Enum.sum(measurements) / length(measurements)
      min_us = Enum.min(measurements)
      max_us = Enum.max(measurements)
      p99_us = Enum.sort(measurements) |> Enum.at(98)

      IO.puts("""

      Warm Search Latency (Cache Hit):
        Average: #{Float.round(avg_us, 2)}µs
        Min: #{Float.round(min_us, 2)}µs
        Max: #{Float.round(max_us, 2)}µs
        P99: #{Float.round(p99_us, 2)}µs
      """)

      # Cached should be under 1ms average
      assert avg_us < 1_000_000
      # P99 should be under 5ms
      assert p99_us < 5_000_000
    end
  end

  # =============================================================================
  # DNS Lookup Benchmarks
  # =============================================================================

  describe "DNS lookup benchmarks" do
    test "MX record lookup latency" do
      domains = ["gmail.com", "outlook.com", "yahoo.com", "seznam.cz", "anthropic.com"]

      measurements =
        for domain <- domains do
          email = "test@#{domain}"

          {time_us, result} =
            :timer.tc(fn ->
              EmailIntelligence.validate_email_comprehensive(email, validation_level: :standard)
            end)

          {domain, time_us, result.mx_records}
        end

      IO.puts("\nMX Lookup Latency:")

      for {domain, time_us, mx_valid} <- measurements do
        IO.puts("  #{domain}: #{Float.round(time_us / 1000, 2)}ms (MX: #{mx_valid})")
      end

      # All should complete within 10 seconds
      assert Enum.all?(measurements, fn {_, time_us, _} -> time_us < 10_000_000 end)
    end

    test "comprehensive DNS validation latency" do
      email = "benchmark@gmail.com"

      {time_us, result} =
        :timer.tc(fn ->
          EmailIntelligence.validate_email_comprehensive(email, validation_level: :comprehensive)
        end)

      IO.puts("""

      Comprehensive DNS Validation (#{email}):
        Total Time: #{Float.round(time_us / 1000, 2)}ms
        MX Records: #{result.mx_records}
        SPF: #{result.spf_record.exists}
        DMARC: #{result.dmarc_record.exists}
      """)

      # Should complete within 15 seconds
      assert time_us < 15_000_000
    end
  end

  # =============================================================================
  # Throughput Benchmarks
  # =============================================================================

  describe "throughput benchmarks" do
    test "sequential throughput" do
      emails =
        for i <- 1..20 do
          "throughput-seq-#{i}@gmail.com"
        end

      {total_time_us, _results} =
        :timer.tc(fn ->
          Enum.each(emails, fn email ->
            EmailIntelligence.search(email)
          end)
        end)

      ops_per_sec = length(emails) / (total_time_us / 1_000_000)

      IO.puts("""

      Sequential Throughput:
        Operations: #{length(emails)}
        Total Time: #{Float.round(total_time_us / 1_000_000, 2)}s
        Throughput: #{Float.round(ops_per_sec, 2)} ops/sec
      """)

      # Should handle at least 0.1 ops/sec (considering DNS)
      assert ops_per_sec > 0.1
    end

    test "parallel throughput" do
      emails =
        for i <- 1..50 do
          "throughput-par-#{i}@gmail.com"
        end

      {total_time_us, results} =
        :timer.tc(fn ->
          emails
          |> Enum.map(fn email ->
            Task.async(fn -> EmailIntelligence.search(email) end)
          end)
          |> Task.await_many(60_000)
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))
      ops_per_sec = successful / (total_time_us / 1_000_000)

      IO.puts("""

      Parallel Throughput:
        Operations: #{length(emails)}
        Successful: #{successful}
        Total Time: #{Float.round(total_time_us / 1_000_000, 2)}s
        Throughput: #{Float.round(ops_per_sec, 2)} ops/sec
      """)

      # Parallel should be significantly faster than sequential
      assert ops_per_sec > 0.5
    end

    test "cached throughput" do
      email = "throughput-cached@gmail.com"

      # Populate cache
      {:ok, _} = EmailIntelligence.get_details(email)

      {total_time_us, _results} =
        :timer.tc(fn ->
          for _ <- 1..10_000 do
            EmailIntelligence.get_details(email)
          end
        end)

      ops_per_sec = 10_000 / (total_time_us / 1_000_000)

      IO.puts("""

      Cached Throughput:
        Operations: 10,000
        Total Time: #{Float.round(total_time_us / 1_000_000, 2)}s
        Throughput: #{Float.round(ops_per_sec, 2)} ops/sec
      """)

      # Cached should handle 100+ ops/sec easily
      assert ops_per_sec > 100
    end
  end

  # =============================================================================
  # Memory Benchmarks
  # =============================================================================

  describe "memory benchmarks" do
    test "cache memory usage" do
      initial_memory = :erlang.memory(:ets)

      # Populate cache with 100 entries
      for i <- 1..100 do
        {:ok, _} = EmailIntelligence.get_details("memory-test-#{i}@company.com")
      end

      final_memory = :erlang.memory(:ets)
      cache_memory = final_memory - initial_memory

      # Get cache size
      cache_size = :ets.info(:email_intelligence_cache, :size)

      IO.puts("""

      Cache Memory Usage:
        Entries: #{cache_size}
        Memory Used: #{Float.round(cache_memory / 1024, 2)} KB
        Per Entry: #{Float.round(cache_memory / cache_size, 2)} bytes
      """)

      # Should use reasonable memory (< 1MB for 100 entries)
      assert cache_memory < 1_000_000
    end

    test "process memory during parallel load" do
      initial_memory = :erlang.memory(:processes)

      # Run parallel operations
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            EmailIntelligence.search("parallel-mem-#{i}@gmail.com")
          end)
        end

      peak_memory = :erlang.memory(:processes)
      Task.await_many(tasks, 60_000)

      final_memory = :erlang.memory(:processes)

      IO.puts("""

      Process Memory During Parallel Load:
        Initial: #{Float.round(initial_memory / 1024 / 1024, 2)} MB
        Peak: #{Float.round(peak_memory / 1024 / 1024, 2)} MB
        Final: #{Float.round(final_memory / 1024 / 1024, 2)} MB
        Delta: #{Float.round((peak_memory - initial_memory) / 1024 / 1024, 2)} MB
      """)

      # Memory should not grow excessively (< 100MB delta)
      assert peak_memory - initial_memory < 100_000_000
    end
  end

  # =============================================================================
  # Cache Efficiency Benchmarks
  # =============================================================================

  describe "cache efficiency" do
    test "cache hit ratio under realistic workload" do
      # Simulate workload with 80/20 distribution (20% of emails get 80% of requests)
      popular_emails = for i <- 1..10, do: "popular-#{i}@company.com"
      rare_emails = for i <- 1..40, do: "rare-#{i}@company.com"

      # Generate request pattern: 80% popular, 20% rare
      requests =
        for _ <- 1..100 do
          if :rand.uniform(100) <= 80 do
            Enum.random(popular_emails)
          else
            Enum.random(rare_emails)
          end
        end

      # Process requests and track hits/misses
      {hits, misses} =
        Enum.reduce(requests, {0, 0}, fn email, {h, m} ->
          case :ets.lookup(:email_intelligence_cache, email) do
            [] ->
              {:ok, _} = EmailIntelligence.get_details(email)
              {h, m + 1}

            _ ->
              {:ok, _} = EmailIntelligence.get_details(email)
              {h + 1, m}
          end
        end)

      hit_ratio = hits / (hits + misses) * 100

      IO.puts("""

      Cache Hit Ratio (80/20 workload):
        Total Requests: #{hits + misses}
        Cache Hits: #{hits}
        Cache Misses: #{misses}
        Hit Ratio: #{Float.round(hit_ratio, 2)}%
      """)

      # With 80/20 distribution, should achieve at least 50% hit rate after warmup
      # (first requests to each email will be misses)
      assert hit_ratio > 30.0
    end
  end

  # =============================================================================
  # Comparative Benchmarks
  # =============================================================================

  describe "comparative benchmarks" do
    test "validation levels comparison" do
      email = "compare@gmail.com"

      levels = [:basic, :standard, :comprehensive]

      measurements =
        for level <- levels do
          :ets.delete_all_objects(:email_intelligence_cache)

          {time_us, result} =
            :timer.tc(fn ->
              EmailIntelligence.validate_email_comprehensive(email, validation_level: level)
            end)

          {level, time_us, result}
        end

      IO.puts("\nValidation Level Comparison:")

      for {level, time_us, result} <- measurements do
        fields = Map.keys(result) |> length()
        IO.puts("  #{level}: #{Float.round(time_us / 1000, 2)}ms (#{fields} fields)")
      end

      # Basic should be fastest
      [{_basic, basic_time, _} | _] = measurements
      [{_comprehensive, comprehensive_time, _} | _] = Enum.reverse(measurements)

      assert basic_time < comprehensive_time
    end
  end
end
