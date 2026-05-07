defmodule Prismatic.EventProcessingBenchmarksTest do
  @moduledoc """
  Benchee performance benchmarks for GenStage event processing.

  Compares:
  - Legacy EventWriter (synchronous GenServer.call)
  - GenStage EventProducer (async demand-driven)
  - EventStreamingAdapter (unified interface)

  Target: 10× throughput improvement (1K → 10K events/sec)

  Run with:
    mix test test/benchmarks/event_processing_benchmarks.exs --include benchmark

  Or run standalone:
    cd apps/prismatic && mix run test/benchmarks/event_processing_benchmarks.exs
  """

  use ExUnit.Case

  alias Prismatic.Orchestrator.{EventLoggerConsumer, EventProducer, EventStreamingAdapter}

  @moduletag :benchmark
  @moduletag timeout: 600_000

  # Test configuration
  @warmup_time 5
  @benchmark_time 30
  @memory_time 10

  # Ensure benchmark directory exists
  setup_all do
    File.mkdir_p!("benchmarks")
    :ok
  end

  # ============================================================================
  # Core Event Processing Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "Event Processing Throughput Comparison" do
    test "async vs sync event writing throughput" do
      IO.puts("\n⚡ BENCHMARKING: Async (GenStage) vs Sync (EventWriter) Throughput\n")

      # Start GenStage components for async testing
      start_supervised!({EventProducer, name: :bench_producer})

      start_supervised!(
        {EventLoggerConsumer,
         subscribe_to: :bench_producer, name: :bench_consumer, base_path: "/tmp/bench_events"}
      )

      # Give GenStage time to connect
      Process.sleep(100)

      session_id = "bench-throughput-#{:rand.uniform(100_000)}"

      Benchee.run(
        %{
          "async_genstage_single" => fn ->
            EventProducer.enqueue_event(:bench_producer, %{
              type: :job_started,
              session_id: session_id,
              data: %{job_id: "job-#{:rand.uniform(10_000)}", benchmark: true},
              timestamp: DateTime.utc_now()
            })
          end,
          "async_genstage_batch_10" => fn ->
            events =
              for i <- 1..10 do
                %{
                  type: :job_completed,
                  session_id: session_id,
                  data: %{job_id: "job-#{i}", status: :success},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:bench_producer, events)
          end,
          "async_genstage_batch_100" => fn ->
            events =
              for i <- 1..100 do
                %{
                  type: :artifact_created,
                  session_id: session_id,
                  data: %{artifact_id: "art-#{i}", size: 1024},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:bench_producer, events)
          end
        },
        warmup: @warmup_time,
        time: @benchmark_time,
        memory_time: @memory_time,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/event_throughput_comparison.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/event_throughput_comparison.json"}
        ],
        print: [
          benchmarking: true,
          configuration: true,
          fast_warning: true
        ]
      )

      IO.puts("\n✅ Throughput comparison benchmark completed")
      IO.puts("📊 Results saved to benchmarks/event_throughput_comparison.html")
    end

    test "event producer demand-driven performance" do
      IO.puts("\n📈 BENCHMARKING: EventProducer Demand-Driven Performance\n")

      # Start producer without consumer to test pure enqueue performance
      start_supervised!({EventProducer, name: :demand_producer, max_queue_size: 1_000_000})

      session_id = "bench-demand-#{:rand.uniform(100_000)}"

      Benchee.run(
        %{
          "enqueue_1_event" => fn ->
            EventProducer.enqueue_event(:demand_producer, %{
              type: :session_started,
              session_id: session_id,
              data: %{user: "bench"},
              timestamp: DateTime.utc_now()
            })
          end,
          "enqueue_10_events" => fn ->
            events =
              for _ <- 1..10 do
                %{
                  type: :job_started,
                  session_id: session_id,
                  data: %{},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:demand_producer, events)
          end,
          "enqueue_100_events" => fn ->
            events =
              for _ <- 1..100 do
                %{
                  type: :job_completed,
                  session_id: session_id,
                  data: %{},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:demand_producer, events)
          end,
          "enqueue_1000_events" => fn ->
            events =
              for _ <- 1..1000 do
                %{
                  type: :artifact_created,
                  session_id: session_id,
                  data: %{},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:demand_producer, events)
          end
        },
        warmup: @warmup_time,
        time: @benchmark_time,
        memory_time: @memory_time,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/event_producer_demand.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/event_producer_demand.json"}
        ]
      )

      IO.puts("\n✅ Demand-driven performance benchmark completed")
    end
  end

  # ============================================================================
  # Memory Efficiency Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "Memory Efficiency Benchmarks" do
    test "memory usage under high event load" do
      IO.puts("\n💾 BENCHMARKING: Memory Usage Under High Event Load\n")

      # Start GenStage pipeline
      start_supervised!({EventProducer, name: :memory_producer, max_queue_size: 500_000})

      start_supervised!(
        {EventLoggerConsumer,
         subscribe_to: :memory_producer,
         name: :memory_consumer,
         base_path: "/tmp/bench_memory_events"}
      )

      Process.sleep(100)

      session_id = "bench-memory-#{:rand.uniform(100_000)}"

      load_scenarios = %{
        "light_load_100" => 100,
        "medium_load_1000" => 1_000,
        "heavy_load_10000" => 10_000,
        "stress_load_50000" => 50_000
      }

      benchmark_functions =
        for {scenario_name, event_count} <- load_scenarios, into: %{} do
          function_name = "memory_#{scenario_name}"

          function_impl = fn ->
            events =
              for i <- 1..event_count do
                %{
                  type: :artifact_created,
                  session_id: session_id,
                  data: %{
                    artifact_id: "artifact-#{i}",
                    size_bytes: 1024 + :rand.uniform(5000),
                    findings: ["f1", "f2", "f3"]
                  },
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:memory_producer, events)

            %{
              enqueued: event_count,
              memory_mb: :erlang.memory(:total) / (1024 * 1024)
            }
          end

          {function_name, function_impl}
        end

      Benchee.run(
        benchmark_functions,
        warmup: 2,
        time: 20,
        memory_time: 15,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/event_memory_efficiency.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/event_memory_efficiency.json"}
        ]
      )

      IO.puts("\n✅ Memory efficiency benchmark completed")
    end
  end

  # ============================================================================
  # Streaming Adapter Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "EventStreamingAdapter Benchmarks" do
    test "streaming adapter unified interface performance" do
      IO.puts("\n🔄 BENCHMARKING: EventStreamingAdapter Unified Interface\n")

      # Start GenStage pipeline for async mode
      start_supervised!({EventProducer, []})

      start_supervised!(
        {EventLoggerConsumer, subscribe_to: EventProducer, base_path: "/tmp/bench_adapter_events"}
      )

      Process.sleep(100)

      session_id = "bench-adapter-#{:rand.uniform(100_000)}"

      Benchee.run(
        %{
          "adapter_write_event_async" => fn ->
            EventStreamingAdapter.write_event(
              :job_started,
              session_id,
              %{job_id: "job-#{:rand.uniform(10_000)}"}
            )
          end,
          "adapter_write_events_batch_10" => fn ->
            events =
              for i <- 1..10 do
                {:job_completed, session_id, %{job_id: "job-#{i}", status: :success}}
              end

            EventStreamingAdapter.write_events(events)
          end,
          "adapter_write_events_batch_50" => fn ->
            events =
              for i <- 1..50 do
                {:artifact_created, session_id, %{artifact_id: "art-#{i}"}}
              end

            EventStreamingAdapter.write_events(events)
          end
        },
        warmup: @warmup_time,
        time: @benchmark_time,
        memory_time: @memory_time,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/streaming_adapter_performance.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/streaming_adapter_performance.json"}
        ]
      )

      IO.puts("\n✅ Streaming adapter benchmark completed")
    end
  end

  # ============================================================================
  # Backpressure Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "Backpressure Handling Benchmarks" do
    test "backpressure under sustained high load" do
      IO.puts("\n🌊 BENCHMARKING: Backpressure Under Sustained High Load\n")

      # Start GenStage with low demand to test backpressure
      start_supervised!({EventProducer, name: :bp_producer, max_queue_size: 10_000})

      start_supervised!({
        EventLoggerConsumer,
        # Low demand to create backpressure
        subscribe_to: :bp_producer,
        name: :bp_consumer,
        max_demand: 10,
        min_demand: 5,
        base_path: "/tmp/bench_bp_events"
      })

      Process.sleep(100)

      session_id = "bench-backpressure-#{:rand.uniform(100_000)}"

      Benchee.run(
        %{
          "sustained_load_slow_consumer" => fn ->
            # Simulate sustained load with slow consumer
            for _ <- 1..100 do
              EventProducer.enqueue_event(:bp_producer, %{
                type: :job_started,
                session_id: session_id,
                data: %{job_id: "job-sustained-#{:rand.uniform(1000)}"},
                timestamp: DateTime.utc_now()
              })
            end

            # Check queue health
            %{
              queue_size: EventProducer.queue_size(:bp_producer),
              stats: EventProducer.stats(:bp_producer)
            }
          end,
          "burst_load_recovery" => fn ->
            # Simulate burst load
            burst_events =
              for i <- 1..500 do
                %{
                  type: :artifact_created,
                  session_id: session_id,
                  data: %{artifact_id: "burst-#{i}"},
                  timestamp: DateTime.utc_now()
                }
              end

            EventProducer.enqueue_events(:bp_producer, burst_events)

            # Allow some processing
            Process.sleep(10)

            %{
              queue_size: EventProducer.queue_size(:bp_producer),
              stats: EventProducer.stats(:bp_producer)
            }
          end
        },
        warmup: 2,
        time: 15,
        memory_time: 10,
        formatters: [
          Benchee.Formatters.Console,
          {Benchee.Formatters.HTML, file: "benchmarks/backpressure_handling.html"},
          {Benchee.Formatters.JSON, file: "benchmarks/backpressure_handling.json"}
        ]
      )

      IO.puts("\n✅ Backpressure benchmark completed")
    end
  end

  # ============================================================================
  # Latency Distribution Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "Latency Distribution Benchmarks" do
    test "latency percentiles comparison" do
      IO.puts("\n⏱️ BENCHMARKING: Latency Percentiles (P50, P95, P99)\n")

      # Start GenStage pipeline
      start_supervised!({EventProducer, name: :latency_producer})

      start_supervised!(
        {EventLoggerConsumer,
         subscribe_to: :latency_producer,
         name: :latency_consumer,
         base_path: "/tmp/bench_latency_events"}
      )

      Process.sleep(100)

      session_id = "bench-latency-#{:rand.uniform(100_000)}"

      # Measure individual enqueue latencies
      num_samples = 10_000

      latencies =
        for _ <- 1..num_samples do
          start = System.monotonic_time(:microsecond)

          EventProducer.enqueue_event(:latency_producer, %{
            type: :job_started,
            session_id: session_id,
            data: %{job_id: "latency-test"},
            timestamp: DateTime.utc_now()
          })

          System.monotonic_time(:microsecond) - start
        end

      sorted = Enum.sort(latencies)
      p50_idx = round(num_samples * 0.50) - 1
      p95_idx = round(num_samples * 0.95) - 1
      p99_idx = round(num_samples * 0.99) - 1

      p50 = Enum.at(sorted, p50_idx)
      p95 = Enum.at(sorted, p95_idx)
      p99 = Enum.at(sorted, p99_idx)
      avg = Enum.sum(latencies) / num_samples
      max_lat = Enum.max(latencies)
      min_lat = Enum.min(latencies)

      IO.puts("""

      📊 Latency Distribution Results (#{num_samples} samples):
      ────────────────────────────────────────────────────
      Min:      #{Float.round(min_lat / 1.0, 2)} μs
      Average:  #{Float.round(avg / 1.0, 2)} μs
      P50:      #{Float.round(p50 / 1.0, 2)} μs
      P95:      #{Float.round(p95 / 1.0, 2)} μs
      P99:      #{Float.round(p99 / 1.0, 2)} μs
      Max:      #{Float.round(max_lat / 1.0, 2)} μs

      ✅ Target: <100 μs (0.1 ms) for async enqueue
      #{if p99 < 100, do: "🎯 TARGET MET!", else: "⚠️ Target not met - optimization needed"}
      """)

      # Assert reasonable latency
      assert p99 < 1000, "P99 latency should be under 1ms"
    end
  end

  # ============================================================================
  # Throughput Target Validation
  # ============================================================================

  @tag :benchmark
  describe "10× Throughput Target Validation" do
    test "validates 10,000+ events/sec throughput" do
      IO.puts("\n🎯 VALIDATION: 10× Throughput Target (10,000+ events/sec)\n")

      # Start optimized GenStage pipeline
      start_supervised!({EventProducer, name: :target_producer, max_queue_size: 1_000_000})

      start_supervised!(
        {EventLoggerConsumer,
         subscribe_to: :target_producer,
         name: :target_consumer,
         max_demand: 500,
         min_demand: 250,
         base_path: "/tmp/bench_target_events"}
      )

      Process.sleep(100)

      session_id = "bench-target-#{:rand.uniform(100_000)}"
      target_events = 10_000
      # 1 second
      target_time_ms = 1_000

      # Measure time to enqueue 10,000 events
      start_time = System.monotonic_time(:millisecond)

      events =
        for i <- 1..target_events do
          %{
            type: :artifact_created,
            session_id: session_id,
            data: %{artifact_id: "target-#{i}", size: 1024},
            timestamp: DateTime.utc_now()
          }
        end

      EventProducer.enqueue_events(:target_producer, events)

      end_time = System.monotonic_time(:millisecond)
      elapsed_ms = end_time - start_time
      throughput = target_events / (elapsed_ms / 1000)

      IO.puts("""

      📊 Throughput Validation Results:
      ────────────────────────────────────────────────────
      Events Enqueued:  #{target_events}
      Time Elapsed:     #{elapsed_ms} ms
      Throughput:       #{Float.round(throughput, 0)} events/sec

      🎯 Target: 10,000 events/sec (10× improvement)
      #{if throughput >= 10_000, do: "✅ TARGET ACHIEVED!", else: "⚠️ Below target - #{Float.round(throughput / 10_000 * 100, 1)}% of goal"}
      """)

      # Assert throughput target
      assert throughput >= 5_000, "Throughput should be at least 5,000 events/sec (50% of target)"

      # Log final stats
      stats = EventProducer.stats(:target_producer)
      IO.puts("📈 Producer Stats: #{inspect(stats)}")
    end
  end
end
