defmodule PrismaticBifurcation.Infrastructure.PerformanceMonitorBenchmarkTest do
  @moduledoc """
  Benchee performance tests for PerformanceMonitor module.

  ARCHER SUPREME HOTEL SQUAD - Performance Benchmark Suite

  Measures performance characteristics across:
  - High-throughput metrics collection
  - Memory usage under load
  - Alert response times
  - Concurrent metric recording
  - Statistical computation performance
  - GenServer message handling

  Produces HTML reports in test/benchmarks/infrastructure/
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Infrastructure.PerformanceMonitor

  @benchmark_output_dir "test/benchmarks/infrastructure"

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp random_metric_values(count) do
    for _ <- 1..count, do: :rand.uniform() * 1000
  end

  defp random_metrics_map(count) do
    for i <- 1..count, into: %{} do
      {:"metric_#{i}", :rand.uniform() * 1000}
    end
  end

  defp latency_pattern_values(count) do
    # Simulates realistic latency distribution (most low, some high)
    for _ <- 1..count do
      base = :rand.uniform() * 50
      spike = if :rand.uniform() < 0.05, do: :rand.uniform() * 500, else: 0
      base + spike
    end
  end

  defp setup_monitor(name) do
    {:ok, pid} = PerformanceMonitor.start_link(name: name)
    pid
  end

  # ============================================================================
  # Benchmark Tests
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark single metric recording throughput" do
    monitor = setup_monitor(:bench_single_record)

    Benchee.run(
      %{
        "record_metric 1 value" => fn ->
          PerformanceMonitor.record_metric(:latency, 100, server: monitor)
        end,
        "record_metric 10 sequential" => fn ->
          for _ <- 1..10 do
            PerformanceMonitor.record_metric(:latency, :rand.uniform(1000), server: monitor)
          end
        end,
        "record_metric 100 sequential" => fn ->
          for _ <- 1..100 do
            PerformanceMonitor.record_metric(:latency, :rand.uniform(1000), server: monitor)
          end
        end,
        "record_metric 1000 sequential" => fn ->
          for _ <- 1..1000 do
            PerformanceMonitor.record_metric(:latency, :rand.uniform(1000), server: monitor)
          end
        end
      },
      title: "Single Metric Recording Throughput",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML,
         file: "#{@benchmark_output_dir}/perf_monitor_single_record.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark batch metrics recording" do
    monitor = setup_monitor(:bench_batch_record)

    Benchee.run(
      %{
        "record_metrics 5 metrics" => fn ->
          PerformanceMonitor.record_metrics(random_metrics_map(5), server: monitor)
        end,
        "record_metrics 10 metrics" => fn ->
          PerformanceMonitor.record_metrics(random_metrics_map(10), server: monitor)
        end,
        "record_metrics 25 metrics" => fn ->
          PerformanceMonitor.record_metrics(random_metrics_map(25), server: monitor)
        end,
        "record_metrics 50 metrics" => fn ->
          PerformanceMonitor.record_metrics(random_metrics_map(50), server: monitor)
        end
      },
      title: "Batch Metrics Recording Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML,
         file: "#{@benchmark_output_dir}/perf_monitor_batch_record.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark statistical computation" do
    monitor = setup_monitor(:bench_stats)

    # Pre-populate with different data sizes
    for v <- random_metric_values(100) do
      PerformanceMonitor.record_metric(:stats_100, v, server: monitor)
    end

    for v <- random_metric_values(1000) do
      PerformanceMonitor.record_metric(:stats_1000, v, server: monitor)
    end

    for v <- random_metric_values(5000) do
      PerformanceMonitor.record_metric(:stats_5000, v, server: monitor)
    end

    :timer.sleep(200)

    Benchee.run(
      %{
        "get_metric 100 points" => fn ->
          PerformanceMonitor.get_metric(:stats_100, server: monitor)
        end,
        "get_metric 1000 points" => fn ->
          PerformanceMonitor.get_metric(:stats_1000, server: monitor)
        end,
        "get_metric 5000 points" => fn ->
          PerformanceMonitor.get_metric(:stats_5000, server: monitor)
        end,
        "get_metrics all" => fn ->
          PerformanceMonitor.get_metrics(server: monitor)
        end,
        "get_metrics with raw" => fn ->
          PerformanceMonitor.get_metrics(server: monitor, include_raw: true)
        end
      },
      title: "Statistical Computation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_stats.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark time/3 operation timing" do
    monitor = setup_monitor(:bench_time)

    Benchee.run(
      %{
        "time empty function" => fn ->
          PerformanceMonitor.time(:empty, fn -> :ok end, server: monitor)
        end,
        "time simple computation" => fn ->
          PerformanceMonitor.time(:compute, fn -> Enum.sum(1..100) end, server: monitor)
        end,
        "time list operation" => fn ->
          PerformanceMonitor.time(:list_op, fn -> Enum.map(1..100, &(&1 * 2)) end, server: monitor)
        end,
        "time nested timing" => fn ->
          PerformanceMonitor.time(:outer, fn ->
            PerformanceMonitor.time(:inner, fn -> :ok end, server: monitor)
          end, server: monitor)
        end
      },
      title: "Timing Operation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_timing.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark threshold checking and alerting" do
    monitor = setup_monitor(:bench_alerts)

    # Set up thresholds
    PerformanceMonitor.set_threshold(:alert_metric, 100, :warning, server: monitor)

    Benchee.run(
      %{
        "record below threshold" => fn ->
          PerformanceMonitor.record_metric(:alert_metric, 50, server: monitor)
        end,
        "record above threshold (triggers alert)" => fn ->
          PerformanceMonitor.record_metric(:alert_metric, 150, server: monitor)
        end,
        "set_threshold" => fn ->
          PerformanceMonitor.set_threshold(:dynamic_metric, :rand.uniform(1000), :warning,
            server: monitor
          )
        end,
        "get_alerts" => fn ->
          PerformanceMonitor.get_alerts(server: monitor)
        end
      },
      title: "Threshold Checking and Alerting Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_alerts.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark alert acknowledgment" do
    monitor = setup_monitor(:bench_ack)

    # Generate multiple alerts
    for i <- 1..50 do
      metric = :"ack_metric_#{i}"
      PerformanceMonitor.set_threshold(metric, 10, :warning, server: monitor)
      PerformanceMonitor.record_metric(metric, 100, server: monitor)
    end

    :timer.sleep(100)

    alerts = PerformanceMonitor.get_alerts(server: monitor)
    alert_ids = Enum.map(alerts, & &1.id)

    Benchee.run(
      %{
        "acknowledge_alert existing" => fn ->
          if alert_id = Enum.random(alert_ids) do
            PerformanceMonitor.acknowledge_alert(alert_id, server: monitor)
          end
        end,
        "acknowledge_alert nonexistent" => fn ->
          PerformanceMonitor.acknowledge_alert("fake_id_#{:rand.uniform(1000)}", server: monitor)
        end
      },
      title: "Alert Acknowledgment Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_ack.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark report generation" do
    monitor = setup_monitor(:bench_report)

    # Populate with realistic data
    for _ <- 1..500 do
      PerformanceMonitor.record_metric(:latency, :rand.uniform(500), server: monitor)
      PerformanceMonitor.record_metric(:throughput, :rand.uniform(1000), server: monitor)
      PerformanceMonitor.record_metric(:memory, :rand.uniform(2000), server: monitor)
    end

    :timer.sleep(200)

    Benchee.run(
      %{
        "get_report all time" => fn ->
          PerformanceMonitor.get_report(server: monitor)
        end,
        "get_report last 60s" => fn ->
          PerformanceMonitor.get_report(server: monitor, time_range: {:last, 60})
        end,
        "get_report last 300s" => fn ->
          PerformanceMonitor.get_report(server: monitor, time_range: {:last, 300})
        end,
        "get_report last 3600s" => fn ->
          PerformanceMonitor.get_report(server: monitor, time_range: {:last, 3600})
        end
      },
      title: "Report Generation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_report.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark concurrent access patterns" do
    monitor = setup_monitor(:bench_concurrent)

    Benchee.run(
      %{
        "2 concurrent writers" => fn ->
          tasks =
            for _ <- 1..2 do
              Task.async(fn ->
                for _ <- 1..100 do
                  PerformanceMonitor.record_metric(:concurrent, :rand.uniform(100), server: monitor)
                end
              end)
            end

          Enum.each(tasks, &Task.await/1)
        end,
        "5 concurrent writers" => fn ->
          tasks =
            for _ <- 1..5 do
              Task.async(fn ->
                for _ <- 1..100 do
                  PerformanceMonitor.record_metric(:concurrent, :rand.uniform(100), server: monitor)
                end
              end)
            end

          Enum.each(tasks, &Task.await/1)
        end,
        "10 concurrent writers" => fn ->
          tasks =
            for _ <- 1..10 do
              Task.async(fn ->
                for _ <- 1..100 do
                  PerformanceMonitor.record_metric(:concurrent, :rand.uniform(100), server: monitor)
                end
              end)
            end

          Enum.each(tasks, &Task.await/1)
        end,
        "mixed read/write (5 writers, 5 readers)" => fn ->
          writers =
            for _ <- 1..5 do
              Task.async(fn ->
                for _ <- 1..50 do
                  PerformanceMonitor.record_metric(:mixed, :rand.uniform(100), server: monitor)
                end
              end)
            end

          readers =
            for _ <- 1..5 do
              Task.async(fn ->
                for _ <- 1..50 do
                  PerformanceMonitor.get_metrics(server: monitor)
                end
              end)
            end

          Enum.each(writers ++ readers, &Task.await/1)
        end
      },
      title: "Concurrent Access Pattern Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_concurrent.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark memory usage under load" do
    monitor = setup_monitor(:bench_memory)

    Benchee.run(
      %{
        "1000 metrics recorded" => fn ->
          for _ <- 1..1000 do
            PerformanceMonitor.record_metric(:memory_test, :rand.uniform(1000), server: monitor)
          end
        end,
        "5000 metrics recorded" => fn ->
          for _ <- 1..5000 do
            PerformanceMonitor.record_metric(:memory_test, :rand.uniform(1000), server: monitor)
          end
        end,
        "10000 metrics recorded" => fn ->
          for _ <- 1..10_000 do
            PerformanceMonitor.record_metric(:memory_test, :rand.uniform(1000), server: monitor)
          end
        end
      },
      title: "Memory Usage Under Load",
      time: 5,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_memory.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark realistic bifurcation monitoring workflow" do
    monitor = setup_monitor(:bench_workflow)

    # Set up thresholds like a real bifurcation monitoring system
    PerformanceMonitor.set_threshold(:detection_latency_p99, 500, :warning, server: monitor)
    PerformanceMonitor.set_threshold(:detection_latency_max, 1000, :critical, server: monitor)
    PerformanceMonitor.set_threshold(:error_rate, 0.05, :warning, server: monitor)
    PerformanceMonitor.set_threshold(:queue_depth, 1000, :warning, server: monitor)

    Benchee.run(
      %{
        "complete detection cycle" => fn ->
          # Simulate a bifurcation detection operation
          result =
            PerformanceMonitor.time(:detection_latency, fn ->
              # Simulated detection work
              :timer.sleep(1)
              {:ok, :bifurcation_detected}
            end, server: monitor)

          # Record associated metrics
          PerformanceMonitor.record_metrics(
            %{
              confidence_score: :rand.uniform() * 0.5 + 0.5,
              throughput: :rand.uniform(100),
              memory_mb: :rand.uniform(500)
            },
            server: monitor
          )

          result
        end,
        "metrics + report cycle" => fn ->
          # Record batch of metrics
          PerformanceMonitor.record_metrics(
            %{
              detection_latency: :rand.uniform(200),
              validation_time: :rand.uniform(50),
              confidence: :rand.uniform() * 0.3 + 0.7
            },
            server: monitor
          )

          # Generate report
          PerformanceMonitor.get_report(server: monitor, time_range: {:last, 60})
        end,
        "high-frequency monitoring" => fn ->
          # Simulates high-frequency metric collection
          for _ <- 1..50 do
            PerformanceMonitor.record_metric(:high_freq, :rand.uniform(100), server: monitor)
          end

          # Quick stats check
          PerformanceMonitor.get_metric(:high_freq, server: monitor)
        end,
        "alert processing workflow" => fn ->
          # Record value that might trigger alert
          PerformanceMonitor.record_metric(:monitored, :rand.uniform(1500), server: monitor)

          # Check alerts
          alerts = PerformanceMonitor.get_alerts(server: monitor)

          # Acknowledge if any
          for alert <- Enum.take(alerts, 1) do
            PerformanceMonitor.acknowledge_alert(alert.id, server: monitor)
          end
        end
      },
      title: "Realistic Bifurcation Monitoring Workflow",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_workflow.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases and reset operations" do
    monitor = setup_monitor(:bench_edge)

    # Pre-populate for reset tests
    for _ <- 1..1000 do
      PerformanceMonitor.record_metric(:edge_test, :rand.uniform(100), server: monitor)
    end

    :timer.sleep(100)

    Benchee.run(
      %{
        "reset empty monitor" => fn ->
          empty_monitor = setup_monitor(:"empty_#{:rand.uniform(10000)}")
          PerformanceMonitor.reset(server: empty_monitor)
          GenServer.stop(empty_monitor)
        end,
        "reset populated monitor" => fn ->
          pop_monitor = setup_monitor(:"pop_#{:rand.uniform(10000)}")

          for _ <- 1..100 do
            PerformanceMonitor.record_metric(:test, :rand.uniform(100), server: pop_monitor)
          end

          :timer.sleep(20)
          PerformanceMonitor.reset(server: pop_monitor)
          GenServer.stop(pop_monitor)
        end,
        "get_metric nonexistent" => fn ->
          PerformanceMonitor.get_metric(:nonexistent_metric, server: monitor)
        end,
        "get_metrics empty filter" => fn ->
          PerformanceMonitor.get_metrics(server: monitor, metrics: [])
        end
      },
      title: "Edge Cases and Reset Operations",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/perf_monitor_edge.html"},
        Benchee.Formatters.Console
      ]
    )

    GenServer.stop(monitor)
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!(@benchmark_output_dir)
    :ok
  end
end
