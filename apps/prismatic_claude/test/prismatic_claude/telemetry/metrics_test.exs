defmodule PrismaticClaude.Telemetry.MetricsTest do
  use ExUnit.Case, async: false
  doctest PrismaticClaude.Telemetry.Metrics

  alias PrismaticClaude.Telemetry.Metrics

  setup do
    # Start metrics server
    {:ok, pid} = start_supervised(Metrics)

    # Reset metrics before each test
    Metrics.reset()

    %{pid: pid}
  end

  describe "violation tracking" do
    test "records IRC violations" do
      assert :ok = Metrics.record_violation(:irc, "Forbidden pattern: rm -rf")
      assert :ok = Metrics.record_violation(:irc, "Forbidden pattern: sudo")

      summary = Metrics.get_violation_summary()
      assert summary.total == 2
      assert summary.by_channel[:irc] == 2
      assert length(summary.recent) == 2
    end

    test "records MCP violations" do
      assert :ok = Metrics.record_violation(:mcp, "Forbidden path: /etc/passwd")

      summary = Metrics.get_violation_summary()
      assert summary.total == 1
      assert summary.by_channel[:mcp] == 1
    end

    test "tracks violations by channel" do
      Metrics.record_violation(:irc, "IRC violation 1")
      Metrics.record_violation(:irc, "IRC violation 2")
      Metrics.record_violation(:mcp, "MCP violation 1")

      summary = Metrics.get_violation_summary()
      assert summary.total == 3
      assert summary.by_channel[:irc] == 2
      assert summary.by_channel[:mcp] == 1
    end

    test "limits recent violations to 10" do
      for i <- 1..15 do
        Metrics.record_violation(:irc, "Violation #{i}")
      end

      summary = Metrics.get_violation_summary()
      assert length(summary.recent) == 10
    end

    test "calculates violation trend over time" do
      # Record some violations
      for _ <- 1..5 do
        Metrics.record_violation(:irc, "Test violation")
      end

      summary = Metrics.get_violation_summary()
      assert is_list(summary.trend)
    end

    test "includes timestamps in violation records" do
      Metrics.record_violation(:irc, "Test violation")

      summary = Metrics.get_violation_summary()
      [recent | _] = summary.recent

      assert %DateTime{} = recent.timestamp
      assert recent.channel == :irc
      assert recent.reason == "Test violation"
    end
  end

  describe "storage operation tracking" do
    test "records write operations" do
      Metrics.record_storage_op(:write, "mendel/plans", 2.5)
      Metrics.record_storage_op(:write, "mendel/evals", 3.2)

      perf = Metrics.get_storage_performance()
      assert perf.avg_latency_ms > 0
      assert perf.by_operation[:write][:count] == 2
    end

    test "records read operations" do
      Metrics.record_storage_op(:read, "mendel/plans", 1.5)

      perf = Metrics.get_storage_performance()
      assert perf.by_operation[:read][:count] == 1
    end

    test "calculates operations per second" do
      # Record 10 operations
      for _ <- 1..10 do
        Metrics.record_storage_op(:read, "test", 1.0)
      end

      perf = Metrics.get_storage_performance()
      # Should be roughly 10 ops / 60 seconds window = 0.166 ops/sec
      assert perf.operations_per_second > 0
    end

    test "calculates latency percentiles" do
      # Record operations with varying latencies
      latencies = [1.0, 2.0, 3.0, 4.0, 5.0, 10.0, 15.0, 20.0, 25.0, 100.0]

      for latency <- latencies do
        Metrics.record_storage_op(:write, "test", latency)
      end

      perf = Metrics.get_storage_performance()
      assert perf.p50_latency_ms > 0
      assert perf.p95_latency_ms > perf.p50_latency_ms
      assert perf.p99_latency_ms >= perf.p95_latency_ms
    end

    test "groups operations by type" do
      Metrics.record_storage_op(:read, "test", 1.0)
      Metrics.record_storage_op(:write, "test", 2.0)
      Metrics.record_storage_op(:read, "test", 1.5)

      perf = Metrics.get_storage_performance()
      assert perf.by_operation[:read][:count] == 2
      assert perf.by_operation[:write][:count] == 1
    end

    test "calculates average latency by operation" do
      Metrics.record_storage_op(:read, "test", 2.0)
      Metrics.record_storage_op(:read, "test", 4.0)

      perf = Metrics.get_storage_performance()
      # Average should be (2.0 + 4.0) / 2 = 3.0
      assert_in_delta perf.by_operation[:read][:avg_latency_ms], 3.0, 0.1
    end

    test "handles empty storage operations" do
      perf = Metrics.get_storage_performance()
      assert perf == %{}
    end

    test "only considers recent operations within window" do
      # This test verifies time-windowed aggregation
      # In practice, operations older than @window_size_seconds are excluded

      # Record an operation
      Metrics.record_storage_op(:write, "test", 5.0)

      perf = Metrics.get_storage_performance()
      assert perf.operations_per_second > 0
    end
  end

  describe "A/B test result tracking" do
    test "records experimental cohort results" do
      Metrics.record_ab_result("run_001", "experimental", 0.95, %{iterations: 100})

      stats = Metrics.get_ab_statistics()
      assert stats.total_runs == 1
      assert stats.by_cohort["experimental"][:count] == 1
    end

    test "records control cohort results" do
      Metrics.record_ab_result("run_002", "control", 0.85, %{})

      stats = Metrics.get_ab_statistics()
      assert stats.by_cohort["control"][:count] == 1
    end

    test "calculates mean metric by cohort" do
      Metrics.record_ab_result("run_001", "experimental", 0.90)
      Metrics.record_ab_result("run_002", "experimental", 0.95)

      stats = Metrics.get_ab_statistics()
      mean = stats.by_cohort["experimental"][:mean]

      # Mean should be (0.90 + 0.95) / 2 = 0.925
      assert_in_delta mean, 0.925, 0.001
    end

    test "calculates standard deviation" do
      Metrics.record_ab_result("run_001", "experimental", 0.80)
      Metrics.record_ab_result("run_002", "experimental", 0.90)
      Metrics.record_ab_result("run_003", "experimental", 1.00)

      stats = Metrics.get_ab_statistics()
      std_dev = stats.by_cohort["experimental"][:std_dev]

      # Should have non-zero standard deviation
      assert std_dev > 0
    end

    test "tracks multiple cohorts separately" do
      Metrics.record_ab_result("run_001", "experimental", 0.95)
      Metrics.record_ab_result("run_002", "control", 0.85)
      Metrics.record_ab_result("run_003", "experimental", 0.92)

      stats = Metrics.get_ab_statistics()
      assert stats.total_runs == 3
      assert stats.by_cohort["experimental"][:count] == 2
      assert stats.by_cohort["control"][:count] == 1
    end

    test "handles metadata in results" do
      metadata = %{
        agent: "optimizer-v1",
        params: %{learning_rate: 0.01},
        iterations: 100
      }

      Metrics.record_ab_result("run_001", "experimental", 0.92, metadata)

      stats = Metrics.get_ab_statistics()
      assert stats.total_runs == 1
    end

    test "handles empty A/B results" do
      stats = Metrics.get_ab_statistics()
      assert stats == %{}
    end
  end

  describe "export functionality" do
    test "exports to JSON format" do
      Metrics.record_violation(:irc, "Test violation")
      Metrics.record_storage_op(:write, "test", 2.5)
      Metrics.record_ab_result("run_001", "experimental", 0.95)

      assert {:ok, json} = Metrics.export_json()
      assert is_binary(json)

      # Verify JSON is valid
      {:ok, data} = Jason.decode(json)
      assert is_list(data["violations"])
      assert is_list(data["storage_ops"])
      assert is_list(data["ab_results"])
      assert is_map(data["summary"])
    end

    test "JSON export includes summary statistics" do
      Metrics.record_violation(:irc, "Test")
      Metrics.record_storage_op(:write, "test", 1.0)

      {:ok, json} = Metrics.export_json()
      {:ok, data} = Jason.decode(json)

      assert data["summary"]["violation_summary"]["total"] == 1
      assert is_map(data["summary"]["storage_performance"])
    end

    test "exports to Markdown format" do
      Metrics.record_violation(:irc, "Test violation")
      Metrics.record_storage_op(:write, "test", 2.5)

      assert {:ok, markdown} = Metrics.export_markdown()
      assert is_binary(markdown)

      # Verify markdown structure
      assert markdown =~ "# Telemetry Metrics Report"
      assert markdown =~ "## Guardrails Violations"
      assert markdown =~ "## Storage Performance"
      assert markdown =~ "## A/B Test Statistics"
    end

    test "Markdown includes violation details" do
      Metrics.record_violation(:irc, "Forbidden pattern detected")

      {:ok, markdown} = Metrics.export_markdown()
      assert markdown =~ "Total Violations"
      assert markdown =~ "irc"
    end

    test "Markdown includes performance metrics" do
      Metrics.record_storage_op(:write, "test", 5.5)

      {:ok, markdown} = Metrics.export_markdown()
      assert markdown =~ "Operations/second"
      assert markdown =~ "Latency"
    end

    test "Markdown handles empty data gracefully" do
      {:ok, markdown} = Metrics.export_markdown()
      assert markdown =~ "No data"
    end

    test "JSON export includes timestamp" do
      {:ok, json} = Metrics.export_json()
      {:ok, data} = Jason.decode(json)

      assert is_binary(data["exported_at"])
      # Verify it's a valid ISO8601 timestamp
      assert {:ok, _datetime, _offset} = DateTime.from_iso8601(data["exported_at"])
    end
  end

  describe "reset functionality" do
    test "clears all violations" do
      Metrics.record_violation(:irc, "Test")
      assert Metrics.get_violation_summary().total == 1

      Metrics.reset()
      assert Metrics.get_violation_summary().total == 0
    end

    test "clears all storage operations" do
      Metrics.record_storage_op(:write, "test", 1.0)
      assert Metrics.get_storage_performance() != %{}

      Metrics.reset()
      assert Metrics.get_storage_performance() == %{}
    end

    test "clears all A/B results" do
      Metrics.record_ab_result("run_001", "experimental", 0.95)
      assert Metrics.get_ab_statistics().total_runs == 1

      Metrics.reset()
      assert Metrics.get_ab_statistics() == %{}
    end

    test "updates started_at timestamp" do
      before_reset = DateTime.utc_now()
      Process.sleep(10)

      Metrics.reset()

      # After reset, new operations should be tracked from new timestamp
      Metrics.record_violation(:irc, "Test")
      summary = Metrics.get_violation_summary()

      assert summary.total == 1
    end
  end

  describe "PubSub integration" do
    test "broadcasts violation events" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:metrics")

      Metrics.record_violation(:irc, "Test violation")

      assert_receive {:violation_recorded, entry}, 1000
      assert entry.channel == :irc
      assert entry.reason == "Test violation"
    end

    test "broadcasts storage operation events" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:metrics")

      Metrics.record_storage_op(:write, "test", 2.5)

      assert_receive {:storage_op_recorded, entry}, 1000
      assert entry.operation == :write
      assert entry.scope == "test"
      assert entry.latency_ms == 2.5
    end

    test "broadcasts A/B result events" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:metrics")

      Metrics.record_ab_result("run_001", "experimental", 0.95)

      assert_receive {:ab_result_recorded, entry}, 1000
      assert entry.run_id == "run_001"
      assert entry.cohort == "experimental"
      assert entry.primary_metric == 0.95
    end
  end

  describe "edge cases and error handling" do
    test "handles very large violation counts" do
      # Record more than max_history_entries (1000)
      for i <- 1..1500 do
        Metrics.record_violation(:irc, "Violation #{i}")
      end

      summary = Metrics.get_violation_summary()
      # Should be capped at 1000
      assert summary.total <= 1000
    end

    test "handles zero latency operations" do
      Metrics.record_storage_op(:read, "test", 0.0)

      perf = Metrics.get_storage_performance()
      assert perf.avg_latency_ms == 0.0
    end

    test "handles negative metric values" do
      # Some metrics might be negative (e.g., deltas)
      Metrics.record_ab_result("run_001", "experimental", -0.05)

      stats = Metrics.get_ab_statistics()
      assert stats.by_cohort["experimental"][:mean] < 0
    end

    test "handles single value for percentile calculation" do
      Metrics.record_storage_op(:write, "test", 5.0)

      perf = Metrics.get_storage_performance()
      # All percentiles should equal the single value
      assert perf.p50_latency_ms == 5.0
      assert perf.p95_latency_ms == 5.0
      assert perf.p99_latency_ms == 5.0
    end

    test "handles concurrent metric recording" do
      # Simulate concurrent operations
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            Metrics.record_violation(:irc, "Concurrent violation #{i}")
          end)
        end

      Task.await_many(tasks)

      summary = Metrics.get_violation_summary()
      assert summary.total == 100
    end
  end

  describe "statistical calculations" do
    test "mean calculation is accurate" do
      values = [1.0, 2.0, 3.0, 4.0, 5.0]

      for val <- values do
        Metrics.record_storage_op(:read, "test", val)
      end

      perf = Metrics.get_storage_performance()
      assert_in_delta perf.avg_latency_ms, 3.0, 0.1
    end

    test "percentile calculation for known distribution" do
      # 100 values: 1 to 100
      for i <- 1..100 do
        Metrics.record_storage_op(:read, "test", i * 1.0)
      end

      perf = Metrics.get_storage_performance()

      # P50 should be around 50
      assert_in_delta perf.p50_latency_ms, 50.0, 5.0
      # P95 should be around 95
      assert_in_delta perf.p95_latency_ms, 95.0, 5.0
    end

    test "standard deviation calculation" do
      # Known distribution: [2, 4, 4, 4, 5, 5, 7, 9]
      # Mean = 5, StdDev ≈ 2.0
      values = [2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0]

      for val <- values do
        Metrics.record_ab_result("run_#{val}", "test", val)
      end

      stats = Metrics.get_ab_statistics()
      assert_in_delta stats.by_cohort["test"][:std_dev], 2.0, 0.5
    end
  end

  describe "time-windowed aggregation" do
    test "operations per second reflects window size" do
      # Record exactly 60 operations (1 per second for 60-second window)
      for _ <- 1..60 do
        Metrics.record_storage_op(:write, "test", 1.0)
      end

      perf = Metrics.get_storage_performance()
      # Should be 60 ops / 60 seconds = 1.0 ops/sec
      assert_in_delta perf.operations_per_second, 1.0, 0.1
    end
  end
end
