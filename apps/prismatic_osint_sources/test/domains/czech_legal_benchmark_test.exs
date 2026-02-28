defmodule PrismaticOsintSources.Domains.CzechLegalBenchmarkTest do
  @moduledoc """
  Performance benchmarks for Czech Legal Domain aggregation.

  Measures:
  - Single company profile latency
  - Multi-source parallel query throughput
  - Cross-source correlation performance
  - Risk scoring computation time
  - Graph storage operations
  - Search indexing performance
  - Memory usage under load
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Domains.CzechLegal

  @moduletag :benchmark

  # Real Czech company IČOs for benchmarking
  @benchmark_icos [
    # Škoda Auto
    "00177041",
    # ČEZ
    "45274649",
    # Komerční banka
    "45317054",
    # O2
    "49240480",
    # REDACTED
    "26439395"
  ]

  # =============================================================================
  # Single Profile Latency Benchmarks
  # =============================================================================

  describe "single profile latency" do
    @tag timeout: 120_000
    test "cold profile fetch latency" do
      ico = Enum.random(@benchmark_icos)

      # Ensure no cache
      CzechLegal.clear_cache(ico)

      {time_us, result} =
        :timer.tc(fn ->
          CzechLegal.get_company_profile(ico)
        end)

      IO.puts("""

      Cold Profile Fetch (#{ico}):
        Time: #{Float.round(time_us / 1_000_000, 2)}s
        Status: #{if match?({:ok, _}, result), do: "Success", else: "Failed"}
      """)

      # Should complete within 60 seconds even for comprehensive profile
      assert time_us < 60_000_000
    end

    @tag timeout: 120_000
    test "warm profile fetch latency" do
      ico = Enum.random(@benchmark_icos)

      # Warm up cache
      CzechLegal.get_company_profile(ico)

      measurements =
        for _ <- 1..5 do
          {time_us, _} =
            :timer.tc(fn ->
              CzechLegal.get_company_profile(ico)
            end)

          time_us
        end

      avg_us = Enum.sum(measurements) / length(measurements)
      min_us = Enum.min(measurements)
      max_us = Enum.max(measurements)

      IO.puts("""

      Warm Profile Fetch (#{ico}):
        Average: #{Float.round(avg_us / 1000, 2)}ms
        Min: #{Float.round(min_us / 1000, 2)}ms
        Max: #{Float.round(max_us / 1000, 2)}ms
      """)

      # Cached should be under 5 seconds
      assert avg_us < 5_000_000
    end

    @tag timeout: 180_000
    test "profile fetch latency by company size" do
      results =
        for ico <- @benchmark_icos do
          CzechLegal.clear_cache(ico)

          {time_us, result} =
            :timer.tc(fn ->
              CzechLegal.get_company_profile(ico)
            end)

          sources_count =
            case result do
              {:ok, profile} -> length(profile[:sources_queried] || [])
              _ -> 0
            end

          {ico, time_us, sources_count}
        end

      IO.puts("\nProfile Fetch by Company:")

      for {ico, time_us, sources} <- results do
        IO.puts("  #{ico}: #{Float.round(time_us / 1_000_000, 2)}s (#{sources} sources)")
      end

      # All should complete
      assert Enum.all?(results, fn {_, time_us, _} -> time_us < 60_000_000 end)
    end
  end

  # =============================================================================
  # Multi-Source Query Benchmarks
  # =============================================================================

  describe "multi-source query throughput" do
    @tag timeout: 180_000
    test "parallel vs sequential source querying" do
      ico = hd(@benchmark_icos)

      # Clear cache
      CzechLegal.clear_cache(ico)

      # Parallel execution
      {parallel_time, _} =
        :timer.tc(fn ->
          CzechLegal.get_company_profile(ico, parallel: true)
        end)

      CzechLegal.clear_cache(ico)

      # Sequential execution (if supported)
      {sequential_time, _} =
        :timer.tc(fn ->
          CzechLegal.get_company_profile(ico, parallel: false)
        end)

      speedup = sequential_time / max(parallel_time, 1)

      IO.puts("""

      Source Query Comparison:
        Parallel: #{Float.round(parallel_time / 1_000_000, 2)}s
        Sequential: #{Float.round(sequential_time / 1_000_000, 2)}s
        Speedup: #{Float.round(speedup, 2)}x
      """)

      # Parallel should be faster (or at least not slower)
      assert parallel_time <= sequential_time * 1.1
    end

    @tag timeout: 300_000
    test "concurrent profile fetches throughput" do
      # Fetch 5 companies in parallel
      {total_time, results} =
        :timer.tc(fn ->
          @benchmark_icos
          |> Enum.map(fn ico ->
            Task.async(fn -> CzechLegal.get_company_profile(ico) end)
          end)
          |> Task.await_many(120_000)
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))
      ops_per_sec = successful / (total_time / 1_000_000)

      IO.puts("""

      Concurrent Profile Fetches:
        Companies: #{length(@benchmark_icos)}
        Successful: #{successful}
        Total Time: #{Float.round(total_time / 1_000_000, 2)}s
        Throughput: #{Float.round(ops_per_sec, 2)} profiles/sec
      """)

      # Should complete all
      assert successful >= 3
    end
  end

  # =============================================================================
  # Cross-Source Correlation Benchmarks
  # =============================================================================

  describe "cross-source correlation performance" do
    @tag timeout: 120_000
    test "correlation algorithm latency" do
      ico = hd(@benchmark_icos)

      # First fetch to populate data
      {:ok, profile} = CzechLegal.get_company_profile(ico)

      # Measure correlation separately if available
      if function_exported?(CzechLegal, :correlate_sources, 1) do
        {time_us, _} =
          :timer.tc(fn ->
            CzechLegal.correlate_sources(profile)
          end)

        IO.puts("""

        Cross-Source Correlation:
          Time: #{Float.round(time_us / 1000, 2)}ms
        """)

        assert time_us < 5_000_000
      else
        IO.puts("\nCorrelation benchmark skipped - function not exported")
      end
    end

    @tag timeout: 180_000
    test "correlation with increasing source count" do
      ico = hd(@benchmark_icos)

      source_sets = [
        [:ares],
        [:ares, :justice],
        [:ares, :justice, :isir],
        [:ares, :justice, :isir, :commercial_register]
      ]

      results =
        for sources <- source_sets do
          CzechLegal.clear_cache(ico)

          {time_us, _} =
            :timer.tc(fn ->
              CzechLegal.get_company_profile(ico, sources: sources)
            end)

          {length(sources), time_us}
        end

      IO.puts("\nCorrelation Time by Source Count:")

      for {count, time_us} <- results do
        IO.puts("  #{count} sources: #{Float.round(time_us / 1_000_000, 2)}s")
      end

      # Time should scale reasonably (not exponentially)
      times = Enum.map(results, fn {_, t} -> t end)

      if length(times) >= 2 do
        [t1, t2 | _] = times
        # 4 sources shouldn't take 10x longer than 1 source
        assert List.last(times) < t1 * 10
      end
    end
  end

  # =============================================================================
  # Risk Scoring Benchmarks
  # =============================================================================

  describe "risk scoring performance" do
    @tag timeout: 120_000
    test "risk score calculation latency" do
      measurements =
        for ico <- @benchmark_icos do
          # Warm cache first
          CzechLegal.get_company_profile(ico)

          {time_us, _} =
            :timer.tc(fn ->
              CzechLegal.calculate_risk_score(ico)
            end)

          {ico, time_us}
        end

      avg_us = measurements |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> div(length(measurements))

      IO.puts("""

      Risk Score Calculation:
        Average: #{Float.round(avg_us / 1000, 2)}ms
        Per Company:
      """)

      for {ico, time_us} <- measurements do
        IO.puts("    #{ico}: #{Float.round(time_us / 1000, 2)}ms")
      end

      # Risk calculation should be fast (under 10s with data fetch)
      assert avg_us < 10_000_000
    end

    @tag timeout: 60_000
    test "batch risk scoring throughput" do
      {total_time, results} =
        :timer.tc(fn ->
          Enum.map(@benchmark_icos, fn ico ->
            CzechLegal.calculate_risk_score(ico)
          end)
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))
      ops_per_sec = successful / (total_time / 1_000_000)

      IO.puts("""

      Batch Risk Scoring:
        Companies: #{length(@benchmark_icos)}
        Successful: #{successful}
        Total Time: #{Float.round(total_time / 1_000_000, 2)}s
        Throughput: #{Float.round(ops_per_sec, 2)} scores/sec
      """)

      assert successful >= 3
    end
  end

  # =============================================================================
  # Graph Storage Benchmarks
  # =============================================================================

  describe "KuzuDB graph operations" do
    @tag timeout: 120_000
    test "graph persistence latency" do
      ico = hd(@benchmark_icos)

      {time_us, result} =
        :timer.tc(fn ->
          CzechLegal.get_company_profile(ico, persist: true)
        end)

      status =
        case result do
          {:ok, profile} ->
            if profile[:storage][:kuzudb_persisted], do: "Persisted", else: "Not Persisted"

          {:error, _} ->
            "Failed"
        end

      IO.puts("""

      Graph Persistence:
        Time: #{Float.round(time_us / 1_000_000, 2)}s
        Status: #{status}
      """)

      assert time_us < 60_000_000
    end

    @tag timeout: 120_000
    test "graph query latency" do
      ico = hd(@benchmark_icos)

      # Ensure data is persisted
      CzechLegal.get_company_profile(ico, persist: true)

      {time_us, result} =
        :timer.tc(fn ->
          CzechLegal.get_entity_graph(ico, depth: 2)
        end)

      node_count =
        case result do
          {:ok, graph} -> length(graph[:nodes] || graph[:entities] || [])
          _ -> 0
        end

      IO.puts("""

      Graph Query (depth: 2):
        Time: #{Float.round(time_us / 1000, 2)}ms
        Nodes: #{node_count}
      """)

      # Graph query should be fast
      assert time_us < 10_000_000
    end
  end

  # =============================================================================
  # Search Indexing Benchmarks
  # =============================================================================

  describe "Meilisearch indexing performance" do
    @tag timeout: 120_000
    test "search indexing latency" do
      ico = hd(@benchmark_icos)

      {time_us, _} =
        :timer.tc(fn ->
          CzechLegal.get_company_profile(ico, index: true)
        end)

      IO.puts("""

      Search Indexing:
        Time: #{Float.round(time_us / 1_000_000, 2)}s
      """)

      assert time_us < 60_000_000
    end

    @tag timeout: 60_000
    test "full-text search latency" do
      # Ensure some data is indexed
      CzechLegal.get_company_profile(hd(@benchmark_icos), index: true)

      queries = ["Škoda", "energetika", "banka", "holding"]

      measurements =
        for query <- queries do
          {time_us, _} =
            :timer.tc(fn ->
              CzechLegal.fulltext_search(query)
            end)

          {query, time_us}
        end

      IO.puts("\nFull-Text Search Latency:")

      for {query, time_us} <- measurements do
        IO.puts("  '#{query}': #{Float.round(time_us / 1000, 2)}ms")
      end

      avg_us = measurements |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> div(length(measurements))
      assert avg_us < 5_000_000
    end
  end

  # =============================================================================
  # Memory Benchmarks
  # =============================================================================

  describe "memory usage" do
    @tag timeout: 180_000
    test "memory usage during concurrent operations" do
      initial_memory = :erlang.memory(:total)

      # Run concurrent operations
      tasks =
        for ico <- @benchmark_icos do
          Task.async(fn ->
            CzechLegal.get_company_profile(ico)
          end)
        end

      peak_memory = :erlang.memory(:total)
      Task.await_many(tasks, 120_000)

      final_memory = :erlang.memory(:total)

      IO.puts("""

      Memory Usage:
        Initial: #{Float.round(initial_memory / 1024 / 1024, 2)} MB
        Peak: #{Float.round(peak_memory / 1024 / 1024, 2)} MB
        Final: #{Float.round(final_memory / 1024 / 1024, 2)} MB
        Delta: #{Float.round((peak_memory - initial_memory) / 1024 / 1024, 2)} MB
      """)

      # Memory growth should be reasonable (< 500MB for 5 companies)
      assert peak_memory - initial_memory < 500_000_000
    end

    @tag timeout: 120_000
    test "cache memory efficiency" do
      initial_ets = :erlang.memory(:ets)

      # Populate cache with multiple companies
      for ico <- @benchmark_icos do
        CzechLegal.get_company_profile(ico)
      end

      final_ets = :erlang.memory(:ets)
      cache_memory = final_ets - initial_ets

      IO.puts("""

      Cache Memory:
        Companies Cached: #{length(@benchmark_icos)}
        Memory Used: #{Float.round(cache_memory / 1024, 2)} KB
        Per Company: #{Float.round(cache_memory / length(@benchmark_icos) / 1024, 2)} KB
      """)

      # Cache should be efficient (< 10MB for 5 companies)
      assert cache_memory < 10_000_000
    end
  end

  # =============================================================================
  # Timeline Construction Benchmarks
  # =============================================================================

  describe "timeline construction performance" do
    @tag timeout: 120_000
    test "timeline construction latency" do
      measurements =
        for ico <- Enum.take(@benchmark_icos, 3) do
          {time_us, result} =
            :timer.tc(fn ->
              CzechLegal.get_company_timeline(ico)
            end)

          event_count =
            case result do
              {:ok, timeline} -> length(timeline)
              _ -> 0
            end

          {ico, time_us, event_count}
        end

      IO.puts("\nTimeline Construction:")

      for {ico, time_us, events} <- measurements do
        IO.puts("  #{ico}: #{Float.round(time_us / 1000, 2)}ms (#{events} events)")
      end

      avg_us = measurements |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> div(length(measurements))
      assert avg_us < 30_000_000
    end
  end

  # =============================================================================
  # Comparative Benchmarks
  # =============================================================================

  describe "comparative benchmarks" do
    @tag timeout: 180_000
    test "operation type comparison" do
      ico = hd(@benchmark_icos)

      operations = [
        {"Profile Fetch", fn -> CzechLegal.get_company_profile(ico) end},
        {"Risk Score", fn -> CzechLegal.calculate_risk_score(ico) end},
        {"Timeline", fn -> CzechLegal.get_company_timeline(ico) end},
        {"Person Connections", fn -> CzechLegal.get_person_connections(ico) end}
      ]

      # Warm up
      CzechLegal.get_company_profile(ico)

      results =
        for {name, func} <- operations do
          {time_us, _} = :timer.tc(func)
          {name, time_us}
        end

      IO.puts("\nOperation Comparison (#{ico}):")

      for {name, time_us} <- results do
        IO.puts("  #{name}: #{Float.round(time_us / 1000, 2)}ms")
      end

      # All operations should complete
      assert length(results) == length(operations)
    end

    @tag timeout: 120_000
    test "source latency comparison" do
      ico = hd(@benchmark_icos)

      sources = [:ares, :justice, :isir, :cnb]

      results =
        for source <- sources do
          CzechLegal.clear_cache(ico)

          {time_us, result} =
            :timer.tc(fn ->
              CzechLegal.get_company_profile(ico, sources: [source])
            end)

          status = if match?({:ok, _}, result), do: "OK", else: "ERR"
          {source, time_us, status}
        end

      IO.puts("\nSource Latency Comparison:")

      for {source, time_us, status} <- results do
        IO.puts("  #{source}: #{Float.round(time_us / 1000, 2)}ms [#{status}]")
      end

      # At least some sources should respond
      successful = Enum.count(results, fn {_, _, s} -> s == "OK" end)
      assert successful >= 1
    end
  end
end
