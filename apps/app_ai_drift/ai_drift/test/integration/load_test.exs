defmodule AppAiDrift.Integration.LoadTest do
  use AppAiDrift.DataCase, async: false

  import ExUnit.CaptureLog

  alias AppAiDrift.{
    Core.EventIngestion,
    Storage.EventStore,
    Dashboard.DashboardState,
    Monitoring.MetricsCollector
  }

  @target_events_per_second 1_000
  @test_duration_seconds 10
  @max_p99_latency_ms 100
  @max_p95_latency_ms 50

  describe "Load Testing" do
    setup do
      # Start required services
      start_supervised!(EventStore)
      start_supervised!(DashboardState)
      start_supervised!(MetricsCollector)

      # Warm up the system
      warmup_events = generate_events(100)
      Enum.each(warmup_events, &EventIngestion.ingest/1)

      :ok
    end

    @tag :load_test
    # 2 minutes timeout
    @tag timeout: 120_000
    test "system handles 1000 events per second" do
      total_events = @target_events_per_second * @test_duration_seconds

      IO.puts(
        "\n📊 Starting load test: #{total_events} events over #{@test_duration_seconds} seconds"
      )

      # Generate all events upfront to minimize generation overhead
      all_events = generate_events(total_events)

      # Metrics tracking
      start_time = System.monotonic_time(:millisecond)
      latencies = :ets.new(:latencies, [:public, :ordered_set])
      errors = :atomics.new(1, [])
      processed = :atomics.new(1, [])

      # Spawn concurrent workers
      worker_count = System.schedulers_online() * 2
      events_per_worker = div(total_events, worker_count)

      IO.puts("🔧 Using #{worker_count} workers, #{events_per_worker} events each")

      # Split events among workers
      event_batches = Enum.chunk_every(all_events, events_per_worker)

      # Launch workers
      tasks =
        Enum.map(event_batches, fn batch ->
          Task.async(fn ->
            process_batch(batch, latencies, errors, processed)
          end)
        end)

      # Monitor progress
      monitor_task =
        Task.async(fn ->
          monitor_progress(processed, errors, total_events, start_time)
        end)

      # Wait for all workers to complete
      results = Task.await_many(tasks, 120_000)

      # Stop monitoring
      Task.shutdown(monitor_task)

      # Calculate metrics
      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time
      duration_seconds = duration_ms / 1000

      total_processed = :atomics.get(processed, 1)
      total_errors = :atomics.get(errors, 1)

      # Latency percentiles
      all_latencies =
        :ets.tab2list(latencies)
        |> Enum.map(fn {_, latency} -> latency end)
        |> Enum.sort()

      latency_stats = calculate_percentiles(all_latencies)

      # Events per second
      actual_eps = total_processed / duration_seconds

      # Print results
      IO.puts("\n" <> String.duplicate("=", 60))
      IO.puts("📈 LOAD TEST RESULTS")
      IO.puts(String.duplicate("=", 60))
      IO.puts("Duration: #{Float.round(duration_seconds, 2)} seconds")
      IO.puts("Total Events: #{total_processed}/#{total_events}")

      IO.puts(
        "Events/Second: #{Float.round(actual_eps, 2)} (target: #{@target_events_per_second})"
      )

      IO.puts(
        "Errors: #{total_errors} (#{Float.round(total_errors / total_processed * 100, 2)}%)"
      )

      IO.puts("")
      IO.puts("Latency Percentiles (ms):")
      IO.puts("  p50: #{latency_stats.p50} ms")
      IO.puts("  p95: #{latency_stats.p95} ms")
      IO.puts("  p99: #{latency_stats.p99} ms")
      IO.puts("  p99.9: #{latency_stats.p999} ms")
      IO.puts("  max: #{latency_stats.max} ms")
      IO.puts(String.duplicate("=", 60))

      # Assertions
      assert total_processed >= total_events * 0.95,
             "Processed only #{total_processed}/#{total_events} events"

      assert actual_eps >= @target_events_per_second * 0.9,
             "Only achieved #{Float.round(actual_eps, 2)} events/second"

      assert latency_stats.p99 <= @max_p99_latency_ms,
             "p99 latency #{latency_stats.p99}ms exceeds target #{@max_p99_latency_ms}ms"

      assert latency_stats.p95 <= @max_p95_latency_ms,
             "p95 latency #{latency_stats.p95}ms exceeds target #{@max_p95_latency_ms}ms"

      assert total_errors / total_processed <= 0.01,
             "Error rate #{Float.round(total_errors / total_processed * 100, 2)}% exceeds 1%"

      # Cleanup
      :ets.delete(latencies)
    end

    @tag :stress_test
    @tag timeout: 60_000
    test "system handles burst traffic" do
      # Test sudden spike in traffic
      burst_size = 5_000
      normal_rate = 100

      IO.puts("\n💥 Testing burst traffic: #{burst_size} events burst")

      # Normal traffic
      normal_events = generate_events(normal_rate)

      Enum.each(normal_events, fn event ->
        {:ok, _} = EventIngestion.ingest(event)
        # 100 events/sec pace
        Process.sleep(10)
      end)

      # Sudden burst
      burst_start = System.monotonic_time(:millisecond)
      burst_events = generate_events(burst_size)

      burst_tasks =
        Enum.chunk_every(burst_events, 500)
        |> Enum.map(fn chunk ->
          Task.async(fn ->
            Enum.map(chunk, fn event ->
              start = System.monotonic_time(:millisecond)
              result = EventIngestion.ingest(event)
              latency = System.monotonic_time(:millisecond) - start
              {result, latency}
            end)
          end)
        end)

      burst_results =
        Task.await_many(burst_tasks, 30_000)
        |> List.flatten()

      burst_duration = System.monotonic_time(:millisecond) - burst_start

      # Analyze burst handling
      successful =
        Enum.count(burst_results, fn {result, _} ->
          match?({:ok, _}, result)
        end)

      latencies = Enum.map(burst_results, fn {_, latency} -> latency end)
      avg_latency = Enum.sum(latencies) / length(latencies)

      IO.puts("Burst completed in #{burst_duration}ms")

      IO.puts(
        "Success rate: #{successful}/#{burst_size} (#{Float.round(successful / burst_size * 100, 2)}%)"
      )

      IO.puts("Average latency during burst: #{Float.round(avg_latency, 2)}ms")

      # System should handle at least 95% of burst
      assert successful >= burst_size * 0.95

      # Back to normal traffic
      post_burst_events = generate_events(normal_rate)

      post_burst_results =
        Enum.map(post_burst_events, fn event ->
          EventIngestion.ingest(event)
        end)

      # System should recover quickly
      assert Enum.all?(post_burst_results, &match?({:ok, _}, &1))
    end

    @tag :database_load
    test "database handles sustained load" do
      # Test database performance under load
      models = ["model_a", "model_b", "model_c", "model_d", "model_e"]
      events_per_model = 2_000

      IO.puts("\n💾 Testing database with #{length(models) * events_per_model} events")

      start_time = System.monotonic_time(:millisecond)

      # Generate events for multiple models
      tasks =
        Enum.map(models, fn model_name ->
          Task.async(fn ->
            events = generate_events(events_per_model, model_name)

            Enum.map(events, fn event ->
              start = System.monotonic_time(:millisecond)
              result = EventIngestion.ingest(event)
              write_time = System.monotonic_time(:millisecond) - start
              {result, write_time}
            end)
          end)
        end)

      results =
        Task.await_many(tasks, 60_000)
        |> List.flatten()

      total_time = System.monotonic_time(:millisecond) - start_time

      # Calculate write performance
      successful_writes =
        Enum.count(results, fn {result, _} ->
          match?({:ok, _}, result)
        end)

      write_times = Enum.map(results, fn {_, time} -> time end)
      avg_write_time = Enum.sum(write_times) / length(write_times)

      # Test read performance
      read_start = System.monotonic_time(:millisecond)

      read_tasks =
        Enum.map(models, fn model_name ->
          Task.async(fn ->
            # Read recent events
            events = EventStore.get_recent_events(model_name, 100)
            count = EventStore.count_events(model_name)
            {length(events), count}
          end)
        end)

      read_results = Task.await_many(read_tasks, 30_000)
      read_time = System.monotonic_time(:millisecond) - read_start

      total_read = Enum.sum(Enum.map(read_results, fn {read, _} -> read end))
      total_count = Enum.sum(Enum.map(read_results, fn {_, count} -> count end))

      IO.puts("Database Write Performance:")
      IO.puts("  Successful writes: #{successful_writes}/#{length(results)}")
      IO.puts("  Average write time: #{Float.round(avg_write_time, 2)}ms")
      IO.puts("  Total write time: #{total_time}ms")
      IO.puts("Database Read Performance:")
      IO.puts("  Events read: #{total_read}")
      IO.puts("  Total count: #{total_count}")
      IO.puts("  Read time: #{read_time}ms")

      # Assertions
      assert successful_writes == length(results)
      # Database writes should be fast
      assert avg_write_time < 50
      assert total_count == length(models) * events_per_model
    end

    @tag :rate_limiting
    test "rate limiting protects system" do
      # Test that rate limiting prevents system overload
      api_key = "test_key_#{System.unique_integer()}"

      # Configure aggressive rate limit for testing
      # Assuming 100 requests per minute limit
      rate_limit = 100

      # Try to send 2x the limit
      events = generate_events(rate_limit * 2)

      results =
        Enum.map(events, fn event ->
          # Add API key to event
          event_with_auth = Map.put(event, "api_key", api_key)

          case EventIngestion.ingest(event_with_auth) do
            {:ok, _} = success -> success
            {:error, :rate_limited} = limited -> limited
            other -> other
          end
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))
      rate_limited = Enum.count(results, &match?({:error, :rate_limited}, &1))

      IO.puts("\nRate Limiting Test:")
      IO.puts("  Attempted: #{length(events)}")
      IO.puts("  Successful: #{successful}")
      IO.puts("  Rate limited: #{rate_limited}")

      # Should allow up to the rate limit
      assert successful <= rate_limit
      # Some requests should be rate limited
      assert rate_limited > 0
    end
  end

  # Helper functions
  defp process_batch(events, latencies_ets, errors_ref, processed_ref) do
    Enum.each(events, fn event ->
      start_time = System.monotonic_time(:microsecond)

      case EventIngestion.ingest(event) do
        {:ok, _} ->
          # Convert to ms
          latency = (System.monotonic_time(:microsecond) - start_time) / 1000
          :ets.insert(latencies_ets, {System.unique_integer(), latency})
          :atomics.add(processed_ref, 1, 1)

        {:error, _reason} ->
          :atomics.add(errors_ref, 1, 1)
          :atomics.add(processed_ref, 1, 1)
      end
    end)
  end

  defp monitor_progress(processed_ref, errors_ref, total, start_time) do
    Enum.each(1..60, fn _ ->
      Process.sleep(1_000)
      current = :atomics.get(processed_ref, 1)
      current_errors = :atomics.get(errors_ref, 1)
      elapsed = (System.monotonic_time(:millisecond) - start_time) / 1000
      rate = if elapsed > 0, do: current / elapsed, else: 0

      progress = Float.round(current / total * 100, 1)

      IO.write(
        "\r⏳ Progress: #{current}/#{total} (#{progress}%) | Rate: #{Float.round(rate, 0)} eps | Errors: #{current_errors}    "
      )
    end)
  end

  defp calculate_percentiles(sorted_latencies) when sorted_latencies == [],
    do: %{
      p50: 0,
      p95: 0,
      p99: 0,
      p999: 0,
      max: 0
    }

  defp calculate_percentiles(sorted_latencies) do
    count = length(sorted_latencies)

    %{
      p50: Enum.at(sorted_latencies, div(count * 50, 100)) |> round(),
      p95: Enum.at(sorted_latencies, div(count * 95, 100)) |> round(),
      p99: Enum.at(sorted_latencies, div(count * 99, 100)) |> round(),
      p999: Enum.at(sorted_latencies, div(count * 999, 1000)) |> round(),
      max: List.last(sorted_latencies) |> round()
    }
  end

  defp generate_events(count, model_name \\ "load_test_model") do
    timestamp_base = DateTime.utc_now()

    Enum.map(1..count, fn i ->
      %{
        "id" => "load-#{model_name}-#{System.unique_integer()}",
        "timestamp" => DateTime.add(timestamp_base, i, :millisecond) |> DateTime.to_iso8601(),
        "model_name" => model_name,
        "features" => %{
          "feature_1" => :rand.normal() * 10,
          "feature_2" => :rand.normal() * 5,
          "feature_3" => :rand.uniform() * 100,
          "feature_4" => :rand.uniform(1000),
          "feature_5" => Enum.random(["A", "B", "C", "D"])
        },
        "prediction" => :rand.uniform(),
        "confidence" => 0.5 + :rand.uniform() * 0.5,
        "metadata" => %{
          "source" => "load_test",
          "batch_id" => div(i, 100),
          "test_run" => true
        }
      }
    end)
  end
end
