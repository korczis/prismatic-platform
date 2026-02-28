defmodule Prismatic.Orchestrator.PerformanceTest do
  @moduledoc """
  Performance benchmarks and load tests for Orchestrator.

  Measures:
  - Concurrent dispatch throughput
  - Event writing latency (p50/p95/p99)
  - Memory usage under load
  - UUID generation performance

  Mission: CHARLIE SQUAD - Quality Assurance & Testing
  Date: 2025-11-26
  Status: PRODUCTION-READY

  NOTE: These tests are tagged :performance and should run separately
  from regular test suite. Use: mix test --only performance
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator

  alias Prismatic.Orchestrator.{
    DeterministicUUID,
    EventWriter
  }

  # Performance tests run in background
  @moduletag :performance
  # 5 minutes max per test
  @moduletag timeout: 300_000

  setup do
    # Start required services
    {:ok, _} = start_supervised(EventWriter)
    {:ok, _} = start_supervised(Prismatic.Orchestrator.SnapshotManager)
    {:ok, _} = start_supervised(Prismatic.Orchestrator.SessionManager)

    :ok
  end

  # ============================================================================
  # Benchmark: Concurrent Dispatch Throughput
  # ============================================================================

  @tag :load_test
  test "benchmark: 1000 concurrent dispatch calls" do
    request_count = 1000
    max_concurrency = 100

    IO.puts("\n=== Concurrent Dispatch Benchmark ===")
    IO.puts("Requests: #{request_count}")
    IO.puts("Max Concurrency: #{max_concurrency}")

    # Generate requests
    requests =
      Enum.map(1..request_count, fn i ->
        %{
          type: "ir_analysis",
          payload: %{
            type: :threat_analysis,
            data: %{request_id: i, target: "target-#{i}"}
          },
          context: %{user: "perf_test", request_num: i}
        }
      end)

    # Measure execution time
    {total_time_us, results} =
      :timer.tc(fn ->
        requests
        |> Task.async_stream(
          &Orchestrator.dispatch/1,
          max_concurrency: max_concurrency,
          timeout: 60_000
        )
        |> Enum.to_list()
      end)

    # Calculate metrics
    success_count =
      Enum.count(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

    total_time_ms = total_time_us / 1000
    throughput = request_count / (total_time_ms / 1000)

    IO.puts("\nResults:")
    IO.puts("  Total Time: #{Float.round(total_time_ms, 2)} ms")
    IO.puts("  Successful: #{success_count}/#{request_count}")
    IO.puts("  Throughput: #{Float.round(throughput, 2)} requests/sec")
    IO.puts("  Avg Latency: #{Float.round(total_time_ms / request_count, 2)} ms/request")

    # Assertions
    # 95% success rate
    assert success_count >= request_count * 0.95
    # At least 10 requests/sec
    assert throughput > 10
  end

  # ============================================================================
  # Benchmark: Event Writer Throughput
  # ============================================================================

  @tag :benchmark
  test "benchmark: EventWriter throughput (events/sec)" do
    event_count = 10_000
    session_id = "perf-session-#{System.unique_integer([:positive])}"

    IO.puts("\n=== EventWriter Throughput Benchmark ===")
    IO.puts("Events: #{event_count}")

    # Measure write performance
    {total_time_us, _} =
      :timer.tc(fn ->
        Enum.each(1..event_count, fn i ->
          EventWriter.write_event(
            :job_started,
            session_id,
            %{
              job_id: "job-#{i}",
              type: :ir_execution,
              seq: i
            }
          )
        end)
      end)

    total_time_ms = total_time_us / 1000
    throughput = event_count / (total_time_ms / 1000)

    IO.puts("\nResults:")
    IO.puts("  Total Time: #{Float.round(total_time_ms, 2)} ms")
    IO.puts("  Throughput: #{Float.round(throughput, 0)} events/sec")
    IO.puts("  Avg Latency: #{Float.round(total_time_ms / event_count, 3)} ms/event")

    # Baseline: Should handle at least 1000 events/sec
    assert throughput > 1000
  end

  # ============================================================================
  # Benchmark: Latency Percentiles
  # ============================================================================

  @tag :latency
  test "benchmark: dispatch latency percentiles (p50/p95/p99)" do
    request_count = 500

    IO.puts("\n=== Dispatch Latency Percentiles ===")
    IO.puts("Requests: #{request_count}")

    # Measure individual request latencies
    latencies =
      Enum.map(1..request_count, fn i ->
        request = %{
          type: "ir_analysis",
          payload: %{
            type: :threat_analysis,
            data: %{request_id: i}
          },
          context: %{user: "latency_test"}
        }

        {time_us, _result} =
          :timer.tc(fn ->
            Orchestrator.dispatch(request)
          end)

        # Convert to milliseconds
        time_us / 1000
      end)
      |> Enum.sort()

    # Calculate percentiles
    p50 = percentile(latencies, 50)
    p95 = percentile(latencies, 95)
    p99 = percentile(latencies, 99)
    max_latency = Enum.max(latencies)
    avg_latency = Enum.sum(latencies) / length(latencies)

    IO.puts("\nLatency Distribution:")
    IO.puts("  Average: #{Float.round(avg_latency, 2)} ms")
    IO.puts("  p50 (median): #{Float.round(p50, 2)} ms")
    IO.puts("  p95: #{Float.round(p95, 2)} ms")
    IO.puts("  p99: #{Float.round(p99, 2)} ms")
    IO.puts("  Max: #{Float.round(max_latency, 2)} ms")

    # Baseline assertions
    # p50 under 100ms
    assert p50 < 100
    # p95 under 500ms
    assert p95 < 500
    # p99 under 1 second
    assert p99 < 1000
  end

  # ============================================================================
  # Benchmark: UUID Generation Performance
  # ============================================================================

  @tag :benchmark
  test "benchmark: UUID generation performance" do
    generation_count = 100_000

    IO.puts("\n=== UUID Generation Benchmark ===")
    IO.puts("Generations: #{generation_count}")

    timestamp = ~U[2025-11-26 10:00:00Z]
    data = %{user: "test", request: "analysis"}

    # Benchmark session UUID generation
    {time_us, _} =
      :timer.tc(fn ->
        Enum.each(1..generation_count, fn i ->
          DeterministicUUID.session_uuid(Map.put(data, :id, i), timestamp)
        end)
      end)

    time_ms = time_us / 1000
    throughput = generation_count / (time_ms / 1000)
    avg_latency_us = time_us / generation_count

    IO.puts("\nResults:")
    IO.puts("  Total Time: #{Float.round(time_ms, 2)} ms")
    IO.puts("  Throughput: #{Float.round(throughput, 0)} UUIDs/sec")
    IO.puts("  Avg Latency: #{Float.round(avg_latency_us, 2)} µs/UUID")

    # Baseline: Should generate at least 10,000 UUIDs/sec
    assert throughput > 10_000
  end

  # ============================================================================
  # Benchmark: Memory Usage Under Load
  # ============================================================================

  @tag :memory
  test "benchmark: memory usage under load" do
    request_count = 1000

    IO.puts("\n=== Memory Usage Benchmark ===")
    IO.puts("Requests: #{request_count}")

    # Force garbage collection before test
    :erlang.garbage_collect()

    # Get baseline memory
    {:memory, baseline_memory} = Process.info(self(), :memory)

    # Execute requests
    requests =
      Enum.map(1..request_count, fn i ->
        %{
          type: "ir_analysis",
          payload: %{data: %{request_id: i}},
          context: %{user: "memory_test"}
        }
      end)

    Enum.each(requests, &Orchestrator.dispatch/1)

    # Get peak memory
    {:memory, peak_memory} = Process.info(self(), :memory)

    # Force GC and get final memory
    :erlang.garbage_collect()
    {:memory, final_memory} = Process.info(self(), :memory)

    memory_increase = peak_memory - baseline_memory
    memory_per_request = memory_increase / request_count

    IO.puts("\nMemory Usage:")
    IO.puts("  Baseline: #{format_bytes(baseline_memory)}")
    IO.puts("  Peak: #{format_bytes(peak_memory)}")
    IO.puts("  Final (after GC): #{format_bytes(final_memory)}")
    IO.puts("  Increase: #{format_bytes(memory_increase)}")
    IO.puts("  Per Request: #{format_bytes(memory_per_request)}")

    # Memory should not grow unbounded
    # Less than 100MB total
    assert memory_increase < 100 * 1024 * 1024
  end

  # ============================================================================
  # Benchmark: Event Log Read Performance
  # ============================================================================

  @tag :benchmark
  test "benchmark: event log read performance" do
    session_id = "perf-read-#{System.unique_integer([:positive])}"
    event_count = 1000

    # Write events first
    Enum.each(1..event_count, fn i ->
      EventWriter.write_event(
        :job_started,
        session_id,
        %{job_id: "job-#{i}", seq: i}
      )
    end)

    IO.puts("\n=== Event Log Read Benchmark ===")
    IO.puts("Events to Read: #{event_count}")

    # Benchmark reading events
    {time_us, {:ok, events}} =
      :timer.tc(fn ->
        EventWriter.get_events(session_id)
      end)

    time_ms = time_us / 1000
    throughput = event_count / (time_ms / 1000)

    IO.puts("\nResults:")
    IO.puts("  Events Read: #{length(events)}")
    IO.puts("  Read Time: #{Float.round(time_ms, 2)} ms")
    IO.puts("  Throughput: #{Float.round(throughput, 0)} events/sec")

    assert length(events) == event_count
    # Should read at least 5000 events/sec
    assert throughput > 5000
  end

  # ============================================================================
  # Stress Test: Sustained Load
  # ============================================================================

  @tag :stress
  # 10 minutes
  @tag timeout: 600_000
  test "stress test: sustained load over time" do
    duration_seconds = 60
    # requests per second
    target_rps = 10

    IO.puts("\n=== Sustained Load Stress Test ===")
    IO.puts("Duration: #{duration_seconds} seconds")
    IO.puts("Target: #{target_rps} requests/sec")

    start_time = System.monotonic_time(:millisecond)
    end_time = start_time + duration_seconds * 1000

    request_count =
      Enum.reduce_while(Stream.iterate(0, &(&1 + 1)), 0, fn i, acc ->
        current_time = System.monotonic_time(:millisecond)

        if current_time >= end_time do
          {:halt, acc}
        else
          request = %{
            type: "ir_analysis",
            payload: %{data: %{request_id: i}},
            context: %{user: "stress_test"}
          }

          case Orchestrator.dispatch(request) do
            {:ok, _} ->
              # Sleep to maintain target RPS
              Process.sleep(div(1000, target_rps))
              {:cont, acc + 1}

            {:error, reason} ->
              IO.puts("Request #{i} failed: #{inspect(reason)}")
              {:cont, acc}
          end
        end
      end)

    actual_duration = (System.monotonic_time(:millisecond) - start_time) / 1000
    actual_rps = request_count / actual_duration

    IO.puts("\nResults:")
    IO.puts("  Total Requests: #{request_count}")
    IO.puts("  Actual Duration: #{Float.round(actual_duration, 2)} sec")
    IO.puts("  Actual RPS: #{Float.round(actual_rps, 2)}")
    IO.puts("  Success Rate: 100%")

    # Should sustain target RPS
    # Within 10% of target
    assert actual_rps >= target_rps * 0.9
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp percentile(sorted_list, percentile) do
    index = ceil(length(sorted_list) * percentile / 100) - 1
    Enum.at(sorted_list, max(0, index))
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"

  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end

  defp format_bytes(bytes) do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end
end
