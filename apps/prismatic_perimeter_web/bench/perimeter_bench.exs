defmodule PrismaticPerimeter.Bench do
  @moduledoc """
  Comprehensive benchmarks for Prismatic Perimeter M46 implementations.

  Benchmarks:
  - CorrelationEngine performance
  - ContinuousMonitor throughput
  - Memory usage analysis
  - Concurrent load testing
  """

  alias PrismaticPerimeter.Monitoring.ContinuousMonitor
  alias PrismaticPerimeter.ThreatIntelligence.CorrelationEngine

  # =============================================================================
  # Benchmark Data Generators
  # =============================================================================

  def generate_asset(type \\ :ip_address) do
    value = case type do
      :ip_address -> "192.0.2.#{:rand.uniform(255)}"
      :domain -> "#{random_string(8)}.example.com"
      :url -> "https://#{random_string(8)}.example.com/#{random_string(12)}"
      :certificate_hash -> "sha256:#{random_hex(64)}"
    end

    %{
      type: type,
      value: value,
      observed_at: DateTime.utc_now()
    }
  end

  def generate_ioc(type \\ :ip_address, opts \\ []) do
    now = DateTime.utc_now()
    first_seen = DateTime.add(now, -30 * 24 * 60 * 60, :second)
    last_seen = DateTime.add(now, -1 * 60 * 60, :second)

    threat_categories = [:malware, :c2, :botnet, :phishing, :spam]
    severities = [:critical, :high, :medium, :low]
    feeds = ["alienvault_otx", "abuseipdb", "urlhaus", "phishtank", "emerging_threats"]

    value = case type do
      :ip_address -> Keyword.get(opts, :value, "192.0.2.#{:rand.uniform(255)}")
      :domain -> Keyword.get(opts, :value, "#{random_string(8)}.evil.com")
      :url -> Keyword.get(opts, :value, "https://evil.com/#{random_string(12)}")
      :certificate_hash -> Keyword.get(opts, :value, "sha256:#{random_hex(64)}")
    end

    %{
      ioc_id: "ioc-#{random_hex(16)}",
      ioc_type: type,
      ioc_value: value,
      threat_category: Enum.random(threat_categories),
      severity: Enum.random(severities),
      first_seen: first_seen,
      last_seen: last_seen,
      expires_at: DateTime.add(now, 30 * 24 * 60 * 60, :second),
      is_active: true,
      source_feeds: Enum.take_random(feeds, :rand.uniform(3)),
      feed_credibility: 0.7 + :rand.uniform() * 0.3,
      confidence_score: 0.7 + :rand.uniform() * 0.3,
      tags: ["threat", "malicious"],
      description: "Known threat indicator",
      references: ["https://example.com/ioc/#{random_hex(8)}"]
    }
  end

  def generate_ioc_database(size, type \\ :ip_address) do
    Enum.map(1..size, fn _ -> generate_ioc(type) end)
  end

  defp random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode32(case: :lower)
    |> String.slice(0, length)
  end

  defp random_hex(length) do
    :crypto.strong_rand_bytes(div(length, 2))
    |> Base.encode16(case: :lower)
  end

  # =============================================================================
  # Correlation Engine Benchmarks
  # =============================================================================

  def run_correlation_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("CORRELATION ENGINE BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    # Generate test data
    small_db = generate_ioc_database(100)
    medium_db = generate_ioc_database(1_000)
    large_db = generate_ioc_database(10_000)

    # Matching asset
    matching_asset = generate_asset(:ip_address)
    matching_ioc = generate_ioc(:ip_address, value: matching_asset.value)
    matched_small_db = [matching_ioc | small_db]
    matched_medium_db = [matching_ioc | medium_db]
    matched_large_db = [matching_ioc | large_db]

    Benchee.run(
      %{
        "correlate_asset (100 IOCs, no match)" => fn ->
          CorrelationEngine.correlate_asset(generate_asset(), small_db, "workspace-123")
        end,
        "correlate_asset (100 IOCs, 1 match)" => fn ->
          CorrelationEngine.correlate_asset(matching_asset, matched_small_db, "workspace-123")
        end,
        "correlate_asset (1K IOCs, no match)" => fn ->
          CorrelationEngine.correlate_asset(generate_asset(), medium_db, "workspace-123")
        end,
        "correlate_asset (1K IOCs, 1 match)" => fn ->
          CorrelationEngine.correlate_asset(matching_asset, matched_medium_db, "workspace-123")
        end,
        "correlate_asset (10K IOCs, no match)" => fn ->
          CorrelationEngine.correlate_asset(generate_asset(), large_db, "workspace-123")
        end,
        "correlate_asset (10K IOCs, 1 match)" => fn ->
          CorrelationEngine.correlate_asset(matching_asset, matched_large_db, "workspace-123")
        end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  def run_temporal_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TEMPORAL VALIDATION BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    now = DateTime.utc_now()
    past = DateTime.add(now, -30, :day)
    future = DateTime.add(now, 30, :day)

    Benchee.run(
      %{
        "temporal_overlap? (within range)" => fn ->
          CorrelationEngine.temporal_overlap?(now, {past, future})
        end,
        "temporal_overlap? (before range)" => fn ->
          very_past = DateTime.add(now, -60, :day)
          CorrelationEngine.temporal_overlap?(very_past, {past, future})
        end,
        "correlation_freshness (fresh)" => fn ->
          CorrelationEngine.correlation_freshness(now, past)
        end,
        "correlation_freshness (stale)" => fn ->
          very_past = DateTime.add(now, -120, :day)
          CorrelationEngine.correlation_freshness(now, very_past)
        end,
        "is_ioc_valid? (valid)" => fn ->
          ioc = generate_ioc()
          CorrelationEngine.is_ioc_valid?(ioc)
        end,
        "is_ioc_valid? (expired)" => fn ->
          ioc = Map.put(generate_ioc(), :expires_at, past)
          CorrelationEngine.is_ioc_valid?(ioc)
        end
      },
      warmup: 1,
      time: 3,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  def run_graph_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("CORRELATION GRAPH BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    asset = generate_asset()
    small_iocs = generate_ioc_database(10)
    medium_iocs = generate_ioc_database(100)
    large_iocs = generate_ioc_database(500)

    Benchee.run(
      %{
        "build_correlation_graph (10 IOCs)" => fn ->
          CorrelationEngine.build_correlation_graph(asset, small_iocs)
        end,
        "build_correlation_graph (100 IOCs)" => fn ->
          CorrelationEngine.build_correlation_graph(asset, medium_iocs)
        end,
        "build_correlation_graph (500 IOCs)" => fn ->
          CorrelationEngine.build_correlation_graph(asset, large_iocs)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # =============================================================================
  # Continuous Monitor Benchmarks
  # =============================================================================

  def run_monitor_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("CONTINUOUS MONITOR BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    # Start monitor for benchmarking
    {:ok, pid} = ContinuousMonitor.start_link(name: :bench_monitor)

    try do
      # Schedule a workspace
      workspace_id = "bench-workspace-#{:rand.uniform(100_000)}"

      GenServer.call(pid, {:schedule_monitoring, %{
        workspace_id: workspace_id,
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical,
        enabled: true,
        vendor_monitoring: true,
        supply_chain_depth: 2,
        next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
        last_run: nil
      }}, 5_000)

      Benchee.run(
        %{
          "schedule_monitoring" => fn ->
            ws_id = "bench-ws-#{:rand.uniform(100_000)}"
            GenServer.call(pid, {:schedule_monitoring, %{
              workspace_id: ws_id,
              schedule: :daily,
              scan_type: :incremental,
              alert_threshold: :critical,
              enabled: true,
              vendor_monitoring: true,
              supply_chain_depth: 2,
              next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
              last_run: nil
            }}, 5_000)
          end,
          "get_status" => fn ->
            GenServer.call(pid, {:get_status, workspace_id}, 5_000)
          end,
          "get_deltas (empty)" => fn ->
            GenServer.call(pid, {:get_deltas, workspace_id, DateTime.utc_now()}, 5_000)
          end,
          "get_supply_chain_risk" => fn ->
            GenServer.call(pid, {:get_supply_chain_risk, workspace_id}, 5_000)
          end
        },
        warmup: 1,
        time: 3,
        formatters: [
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  def run_scan_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("SCAN OPERATION BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    # Start monitor for benchmarking
    {:ok, pid} = ContinuousMonitor.start_link(name: :scan_bench_monitor)

    try do
      # Schedule workspaces
      incremental_ws = "incremental-#{:rand.uniform(100_000)}"
      full_ws = "full-#{:rand.uniform(100_000)}"

      [incremental_ws, full_ws] |> Enum.each(fn ws_id ->
        GenServer.call(pid, {:schedule_monitoring, %{
          workspace_id: ws_id,
          schedule: :daily,
          scan_type: :incremental,
          alert_threshold: :critical,
          enabled: true,
          vendor_monitoring: true,
          supply_chain_depth: 2,
          next_run: DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second),
          last_run: nil
        }}, 5_000)
      end)

      Benchee.run(
        %{
          "force_scan (incremental)" => fn ->
            GenServer.call(pid, {:force_scan, incremental_ws, :incremental}, 120_000)
          end,
          "force_scan (full)" => fn ->
            GenServer.call(pid, {:force_scan, full_ws, :full}, 120_000)
          end
        },
        warmup: 1,
        time: 5,
        memory_time: 2,
        formatters: [
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # =============================================================================
  # Concurrent Load Benchmarks
  # =============================================================================

  def run_concurrent_benchmarks do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("CONCURRENT LOAD BENCHMARKS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    # Generate shared IOC database
    ioc_db = generate_ioc_database(1_000)

    Benchee.run(
      %{
        "10 concurrent correlations" => fn ->
          1..10
          |> Task.async_stream(fn _ ->
            asset = generate_asset()
            CorrelationEngine.correlate_asset(asset, ioc_db, "workspace-concurrent")
          end, max_concurrency: 10)
          |> Enum.to_list()
        end,
        "50 concurrent correlations" => fn ->
          1..50
          |> Task.async_stream(fn _ ->
            asset = generate_asset()
            CorrelationEngine.correlate_asset(asset, ioc_db, "workspace-concurrent")
          end, max_concurrency: 50)
          |> Enum.to_list()
        end,
        "100 concurrent correlations" => fn ->
          1..100
          |> Task.async_stream(fn _ ->
            asset = generate_asset()
            CorrelationEngine.correlate_asset(asset, ioc_db, "workspace-concurrent")
          end, max_concurrency: 100)
          |> Enum.to_list()
        end
      },
      warmup: 2,
      time: 5,
      formatters: [
        Benchee.Formatters.Console
      ]
    )
  end

  # =============================================================================
  # Main Entry Point
  # =============================================================================

  def run_all do
    IO.puts("\n")
    IO.puts(String.duplicate("*", 60))
    IO.puts("PRISMATIC PERIMETER M46 BENCHMARK SUITE")
    IO.puts(String.duplicate("*", 60))
    IO.puts("\n")

    # Run all benchmark categories
    run_correlation_benchmarks()
    run_temporal_benchmarks()
    run_graph_benchmarks()
    run_monitor_benchmarks()
    run_scan_benchmarks()
    run_concurrent_benchmarks()

    IO.puts("\n")
    IO.puts(String.duplicate("*", 60))
    IO.puts("BENCHMARK SUITE COMPLETE")
    IO.puts(String.duplicate("*", 60))
    IO.puts("\n")
  end
end

# Run benchmarks if executed directly
if System.get_env("RUN_BENCHMARKS") == "true" do
  PrismaticPerimeter.Bench.run_all()
end
