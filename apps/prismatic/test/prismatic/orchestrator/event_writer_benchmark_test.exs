defmodule Prismatic.Orchestrator.EventWriterBenchmarkTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.EventWriter

  @test_storage_dir "test/tmp/orchestrator_benchmark"

  setup do
    # Clean up test directory
    File.rm_rf!(@test_storage_dir)
    File.mkdir_p!(@test_storage_dir)

    # Start EventWriter with test storage directory
    {:ok, _pid} = start_supervised({EventWriter, storage_dir: @test_storage_dir})

    on_exit(fn ->
      File.rm_rf!(@test_storage_dir)
    end)

    :ok
  end

  describe "performance benchmarks" do
    @tag timeout: 120_000
    test "writes 1000 events in under 100ms" do
      session_id = "benchmark-session-#{:rand.uniform(100_000)}"

      # Measure write time
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Flush to ensure all written
      :ok = EventWriter.flush()

      # Verify all events written
      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 1000

      # Performance assertion
      IO.puts("\n📊 Benchmark Results:")
      IO.puts("  Wrote 1000 events in #{duration_ms}ms")
      IO.puts("  Average: #{Float.round(duration_ms / 1000, 3)}ms per event")
      IO.puts("  Throughput: #{Float.round(1000 / duration_ms * 1000, 0)} events/sec")

      assert duration_ms < 100,
             "FAILED: Wrote 1000 events in #{duration_ms}ms (requirement: <100ms)"
    end

    test "concurrent writes from 10 sessions maintain performance" do
      sessions =
        for i <- 1..10 do
          "concurrent-session-#{i}-#{:rand.uniform(1000)}"
        end

      start_time = System.monotonic_time(:millisecond)

      # Write 100 events per session concurrently
      tasks =
        for session_id <- sessions do
          Task.async(fn ->
            for j <- 1..100 do
              EventWriter.write_event(:job_started, session_id, %{job_seq: j})
            end
          end)
        end

      Task.await_many(tasks, 30_000)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Flush and verify
      :ok = EventWriter.flush()

      total_events =
        Enum.reduce(sessions, 0, fn session_id, acc ->
          {:ok, events} = EventWriter.load_events(session_id)
          acc + length(events)
        end)

      IO.puts("\n📊 Concurrent Benchmark:")
      IO.puts("  Total events: #{total_events}")
      IO.puts("  Duration: #{duration_ms}ms")
      IO.puts("  Throughput: #{Float.round(total_events / duration_ms * 1000, 0)} events/sec")

      assert total_events == 1000
      assert duration_ms < 200, "Concurrent writes took #{duration_ms}ms (expected <200ms)"
    end

    test "read performance for 1000 events" do
      session_id = "read-perf-session"

      # Write 1000 events
      for i <- 1..1000 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      :ok = EventWriter.flush()

      # Measure read time
      start_time = System.monotonic_time(:millisecond)
      {:ok, events} = EventWriter.load_events(session_id)
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      IO.puts("\n📊 Read Benchmark:")
      IO.puts("  Read 1000 events in #{duration_ms}ms")
      IO.puts("  Average: #{Float.round(duration_ms / 1000, 3)}ms per event")

      assert length(events) == 1000
      assert duration_ms < 50, "Read 1000 events in #{duration_ms}ms (expected <50ms)"
    end

    test "flush performance with multiple sessions" do
      sessions =
        for i <- 1..5 do
          "flush-session-#{i}"
        end

      # Write events to multiple sessions
      for session_id <- sessions do
        for j <- 1..100 do
          EventWriter.write_event(:job_started, session_id, %{job_seq: j})
        end
      end

      # Measure flush time
      start_time = System.monotonic_time(:millisecond)
      :ok = EventWriter.flush()
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      IO.puts("\n📊 Flush Benchmark:")
      IO.puts("  Flushed 500 events across 5 sessions in #{duration_ms}ms")

      assert duration_ms < 50, "Flush took #{duration_ms}ms (expected <50ms)"
    end

    test "write latency distribution" do
      session_id = "latency-test-session"

      # Measure individual write latencies
      latencies =
        for i <- 1..100 do
          start = System.monotonic_time(:microsecond)
          :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
          finish = System.monotonic_time(:microsecond)
          finish - start
        end

      avg_latency = Enum.sum(latencies) / length(latencies)
      min_latency = Enum.min(latencies)
      max_latency = Enum.max(latencies)
      p50 = latencies |> Enum.sort() |> Enum.at(50)
      p95 = latencies |> Enum.sort() |> Enum.at(95)
      p99 = latencies |> Enum.sort() |> Enum.at(99)

      IO.puts("\n📊 Latency Distribution (100 writes):")
      IO.puts("  Min:     #{Float.round(min_latency / 1000, 3)}ms")
      IO.puts("  Avg:     #{Float.round(avg_latency / 1000, 3)}ms")
      IO.puts("  P50:     #{Float.round(p50 / 1000, 3)}ms")
      IO.puts("  P95:     #{Float.round(p95 / 1000, 3)}ms")
      IO.puts("  P99:     #{Float.round(p99 / 1000, 3)}ms")
      IO.puts("  Max:     #{Float.round(max_latency / 1000, 3)}ms")

      # P99 should be under 5ms (buffered writes)
      assert p99 < 5000, "P99 latency #{p99 / 1000}ms exceeds 5ms"
    end

    test "memory usage during 10,000 event writes" do
      session_id = "memory-test-session"

      # Force GC and get initial memory
      :erlang.garbage_collect()
      {initial_memory, _} = :erlang.statistics(:memory)

      # Write 10,000 events
      for i <- 1..10_000 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      :ok = EventWriter.flush()

      # Get final memory
      :erlang.garbage_collect()
      {final_memory, _} = :erlang.statistics(:memory)

      memory_increase = final_memory - initial_memory
      memory_mb = Float.round(memory_increase / 1_024 / 1_024, 2)

      IO.puts("\n📊 Memory Usage:")
      IO.puts("  Initial: #{Float.round(initial_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("  Final:   #{Float.round(final_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("  Increase: #{memory_mb} MB for 10,000 events")

      # Memory increase should be reasonable (<50MB for 10k events)
      assert memory_mb < 50,
             "Memory increase #{memory_mb}MB exceeds 50MB for 10,000 events"
    end

    test "snapshot trigger does not block writes" do
      session_id = "snapshot-perf-session"

      # Update session state to enable snapshots
      EventWriter.update_session_state(session_id, %{
        session: %{id: session_id},
        jobs: %{},
        artifacts: %{}
      })

      # Write 100 events (including snapshot triggers at 25, 50, 75, 100)
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..100 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      IO.puts("\n📊 Snapshot Trigger Performance:")
      IO.puts("  Wrote 100 events (4 snapshots triggered) in #{duration_ms}ms")

      # Snapshot triggers should not significantly slow down writes
      assert duration_ms < 50, "Snapshot triggers slowed writes to #{duration_ms}ms"
    end
  end

  describe "stress tests" do
    @tag timeout: 300_000
    test "handles 100,000 events across 100 sessions" do
      sessions =
        for i <- 1..100 do
          "stress-session-#{i}"
        end

      start_time = System.monotonic_time(:second)

      # Write 1000 events per session
      tasks =
        for session_id <- sessions do
          Task.async(fn ->
            for j <- 1..1000 do
              EventWriter.write_event(:job_started, session_id, %{job_seq: j})
            end
          end)
        end

      Task.await_many(tasks, 300_000)

      end_time = System.monotonic_time(:second)
      duration_sec = end_time - start_time

      :ok = EventWriter.flush()

      IO.puts("\n📊 Stress Test Results:")
      IO.puts("  Total events: 100,000")
      IO.puts("  Sessions: 100")
      IO.puts("  Duration: #{duration_sec}s")
      IO.puts("  Throughput: #{Float.round(100_000 / duration_sec, 0)} events/sec")

      # Verify all events written
      total_events =
        Enum.reduce(sessions, 0, fn session_id, acc ->
          {:ok, events} = EventWriter.load_events(session_id)
          acc + length(events)
        end)

      assert total_events == 100_000
      IO.puts("  ✅ All 100,000 events verified")
    end
  end
end
