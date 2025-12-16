defmodule PrismaticVisitorIntelligence.Integration.PerformanceBenchmarkTest do
  @moduledoc """
  Performance benchmark tests for the visitor intelligence system.

  Measures throughput, latency, resource usage, and scalability under various load conditions.
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.{Context, Cache}
  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  alias PrismaticVisitorIntelligence.Enrichment.Orchestrator
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine

  import PrismaticVisitorIntelligence.TestHelpers

  @moduletag :benchmark
  @moduletag timeout: 300_000  # 5 minutes for benchmark tests

  setup do
    # Cache is started globally in test_helper.exs - no need to start_supervised!
    # BroadwayPipeline is started by application supervision tree
    setup_test_tables()

    on_exit(fn ->
      cleanup_test_tables()
    end)

    :ok
  end

  describe "Throughput Benchmarks" do
    @tag :slow
    test "measures event ingestion throughput" do
      event_counts = [100, 500, 1000, 5000]

      results = Enum.map(event_counts, fn count ->
        events = generate_events(count)

        {time_micros, _} = :timer.tc(fn ->
          Enum.each(events, &BroadwayPipeline.push_event/1)
        end)

        throughput = count / (time_micros / 1_000_000)

        %{
          event_count: count,
          time_seconds: time_micros / 1_000_000,
          throughput_per_second: throughput
        }
      end)

      IO.puts("\n=== Event Ingestion Throughput ===")
      Enum.each(results, fn r ->
        IO.puts("#{r.event_count} events: #{Float.round(r.throughput_per_second, 2)} events/sec")
      end)

      # Assert minimum throughput (adjust based on hardware)
      assert hd(results).throughput_per_second > 100
    end

    @tag :slow
    test "measures enrichment processing throughput" do
      session_count = 100

      sessions = for i <- 1..session_count do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "bench_enrich_#{i}",
          ip_address: random_ip()
        })
        session
      end

      {time_micros, _} = :timer.tc(fn ->
        Enum.each(sessions, fn session ->
          # Simulate enrichment
          Task.async(fn ->
            Orchestrator.enrich_visitor(session)
          end)
        end)
        |> Enum.map(&Task.await(&1, 10_000))
      end)

      throughput = session_count / (time_micros / 1_000_000)

      IO.puts("\n=== Enrichment Throughput ===")
      IO.puts("#{session_count} sessions: #{Float.round(throughput, 2)} enrichments/sec")

      assert throughput > 10  # At least 10 enrichments per second
    end

    @tag :slow
    test "measures role inference throughput" do
      session_count = 100

      sessions = for i <- 1..session_count do
        session_id = "bench_role_#{i}"

        # Add behavior data
        {:ok, session} = Context.get_or_create_session(%{
          session_id: session_id,
          ip_address: random_ip()
        })

        Context.update_session(session, %{
          pages_visited: random_pages(),
          time_on_site_seconds: :rand.uniform(1200)
        })

        session_id
      end

      {time_micros, _} = :timer.tc(fn ->
        Enum.each(sessions, fn session_id ->
          # Get session and extract behavioral data for role inference
          case Context.get_session(session_id) do
            {:ok, session} ->
              visitor_data = %{
                pages_visited: session.pages_visited || [],
                intent_features: %{
                  intent_score: session.intent_score || 0.0,
                  intent_category: "informational",
                  intent_phase: "research"
                },
                timing_features: %{
                  business_hours_classification: "working_hours",
                  session_timing: %{duration_category: "medium"}
                },
                company: %{}
              }
              RoleHypothesisEngine.infer_role(visitor_data)
            _ ->
              :skip
          end
        end)
      end)

      throughput = session_count / (time_micros / 1_000_000)

      IO.puts("\n=== Role Inference Throughput ===")
      IO.puts("#{session_count} inferences: #{Float.round(throughput, 2)} inferences/sec")

      assert throughput > 20  # At least 20 inferences per second
    end
  end

  describe "Latency Benchmarks" do
    test "measures end-to-end latency percentiles" do
      event_count = 1000

      latencies = for i <- 1..event_count do
        event = %{
          "session_id" => "latency_#{i}",
          "ip_address" => random_ip(),
          "page_url" => "/test",
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        }

        {time_micros, _} = :timer.tc(fn ->
          BroadwayPipeline.push_event(event)
          Process.sleep(10)  # Allow processing
          Context.get_session(event["session_id"])
        end)

        time_micros / 1000  # Convert to milliseconds
      end

      sorted = Enum.sort(latencies)
      p50 = Enum.at(sorted, round(event_count * 0.50))
      p95 = Enum.at(sorted, round(event_count * 0.95))
      p99 = Enum.at(sorted, round(event_count * 0.99))
      avg = Enum.sum(latencies) / event_count

      IO.puts("\n=== End-to-End Latency ===")
      IO.puts("Average: #{Float.round(avg, 2)}ms")
      IO.puts("P50: #{Float.round(p50, 2)}ms")
      IO.puts("P95: #{Float.round(p95, 2)}ms")
      IO.puts("P99: #{Float.round(p99, 2)}ms")

      # Assert latency SLAs
      assert p50 < 100  # P50 under 100ms
      assert p95 < 500  # P95 under 500ms
      assert p99 < 1000  # P99 under 1 second
    end

    test "measures cache access latency" do
      # Warm up cache
      for i <- 1..100 do
        key = "cache_bench_#{i}"
        value = %{id: i, data: random_string(100)}
        Cache.put(:test, key, value)
      end

      # Measure read latencies
      read_times = for i <- 1..1000 do
        key = "cache_bench_#{:rand.uniform(100)}"

        {time_micros, _} = :timer.tc(fn ->
          Cache.get(:test, key)
        end)

        time_micros
      end

      avg_read = Enum.sum(read_times) / length(read_times) / 1000

      # Measure write latencies
      write_times = for i <- 1..1000 do
        key = "cache_write_#{i}"
        value = %{id: i, data: random_string(100)}

        {time_micros, _} = :timer.tc(fn ->
          Cache.put(:test, key, value)
        end)

        time_micros
      end

      avg_write = Enum.sum(write_times) / length(write_times) / 1000

      IO.puts("\n=== Cache Latency ===")
      IO.puts("Avg Read: #{Float.round(avg_read, 3)}ms")
      IO.puts("Avg Write: #{Float.round(avg_write, 3)}ms")

      # Cache should be very fast
      assert avg_read < 1  # Sub-millisecond reads
      assert avg_write < 1  # Sub-millisecond writes
    end

    test "measures database query latency" do
      # Create test data
      for i <- 1..100 do
        Context.get_or_create_session(%{
          session_id: "db_bench_#{i}",
          ip_address: random_ip()
        })
      end

      # Measure single query latency
      single_query_times = for i <- 1..100 do
        {time_micros, _} = :timer.tc(fn ->
          Context.get_session("db_bench_#{i}")
        end)
        time_micros / 1000
      end

      # Measure batch query latency
      {batch_time, _} = :timer.tc(fn ->
        Context.list_active_sessions(limit: 100)
      end)
      batch_latency = batch_time / 1000

      avg_single = Enum.sum(single_query_times) / length(single_query_times)

      IO.puts("\n=== Database Latency ===")
      IO.puts("Avg Single Query: #{Float.round(avg_single, 2)}ms")
      IO.puts("Batch Query (100): #{Float.round(batch_latency, 2)}ms")

      # Database queries should be reasonable
      assert avg_single < 50  # Single queries under 50ms
      assert batch_latency < 200  # Batch queries under 200ms
    end
  end

  describe "Scalability Benchmarks" do
    @tag :slow
    test "measures linear scalability with concurrent users" do
      user_counts = [10, 50, 100, 200]

      results = Enum.map(user_counts, fn user_count ->
        start_time = System.monotonic_time(:millisecond)

        # Simulate concurrent users
        tasks = for user_id <- 1..user_count do
          Task.async(fn ->
            simulate_user_session(user_id)
          end)
        end

        # Wait for all to complete
        Task.await_many(tasks, 30_000)

        elapsed = System.monotonic_time(:millisecond) - start_time
        throughput = user_count / (elapsed / 1000)

        %{
          users: user_count,
          time_ms: elapsed,
          throughput: throughput
        }
      end)

      IO.puts("\n=== Concurrent User Scalability ===")
      Enum.each(results, fn r ->
        IO.puts("#{r.users} users: #{Float.round(r.throughput, 2)} users/sec")
      end)

      # Check for reasonable scalability
      [r1, r2 | _] = results
      scalability_factor = r2.throughput / r1.throughput
      assert scalability_factor > 0.5  # At least 50% efficiency when scaling
    end

    @tag :slow
    test "measures memory usage under load" do
      initial_memory = :erlang.memory(:total)

      # Generate load
      for i <- 1..1000 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "memory_test_#{i}",
          ip_address: random_ip()
        })

        Context.update_session(session, %{
          pages_visited: random_pages(20),
          page_views: :rand.uniform(100),
          time_on_site_seconds: :rand.uniform(3600)
        })
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_increase_mb = (final_memory - initial_memory) / 1_024 / 1_024

      IO.puts("\n=== Memory Usage ===")
      IO.puts("Initial: #{Float.round(initial_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("Final: #{Float.round(final_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("Increase: #{Float.round(memory_increase_mb, 2)} MB")

      # Memory increase should be reasonable
      assert memory_increase_mb < 100  # Less than 100MB for 1000 sessions
    end

    @tag :slow
    test "measures CPU usage patterns" do
      # Get initial CPU stats
      initial_reductions = Process.info(self(), :reductions) |> elem(1)

      # CPU-intensive operations
      for _ <- 1..100 do
        # Simulate complex processing
        session_id = "cpu_test_" <> random_string(12)

        {:ok, session} = Context.get_or_create_session(%{
          session_id: session_id,
          ip_address: random_ip()
        })

        # Multiple updates
        for _ <- 1..10 do
          Context.update_session(session, %{
            intent_score: :rand.uniform(),
            engagement_score: :rand.uniform()
          })
        end

        # Intelligence calculation
        Context.get_visitor_intelligence(session_id)

        # Role inference
        case Context.get_session(session_id) do
          {:ok, session} ->
            visitor_data = %{
              pages_visited: session.pages_visited || [],
              intent_features: %{
                intent_score: session.intent_score || 0.0,
                intent_category: "informational",
                intent_phase: "research"
              },
              timing_features: %{
                business_hours_classification: "working_hours"
              },
              company: %{}
            }
            RoleHypothesisEngine.infer_role(visitor_data)
          _ ->
            :skip
        end
      end

      final_reductions = Process.info(self(), :reductions) |> elem(1)
      total_reductions = final_reductions - initial_reductions

      IO.puts("\n=== CPU Usage ===")
      IO.puts("Total Reductions: #{total_reductions}")
      IO.puts("Avg per Operation: #{div(total_reductions, 100)}")

      # CPU usage should be reasonable
      assert total_reductions < 10_000_000  # Reasonable reduction count
    end
  end

  describe "Resource Efficiency" do
    test "measures cache hit ratio" do
      # Pre-populate cache
      for i <- 1..100 do
        key = "hit_ratio_#{i}"
        Cache.put(:test, key, %{value: i})
      end

      # Perform mixed reads
      {hits, misses} = Enum.reduce(1..1000, {0, 0}, fn _, {hits, misses} ->
        key = if :rand.uniform() > 0.2 do
          # 80% chance of existing key
          "hit_ratio_#{:rand.uniform(100)}"
        else
          # 20% chance of non-existent key
          "miss_#{:rand.uniform(1000)}"
        end

        case Cache.get(:test, key) do
          nil -> {hits, misses + 1}
          _ -> {hits + 1, misses}
        end
      end)

      hit_ratio = hits / (hits + misses)

      IO.puts("\n=== Cache Efficiency ===")
      IO.puts("Hits: #{hits}")
      IO.puts("Misses: #{misses}")
      IO.puts("Hit Ratio: #{Float.round(hit_ratio * 100, 2)}%")

      assert hit_ratio > 0.7  # At least 70% hit ratio
    end

    test "measures connection pool efficiency" do
      # Simulate concurrent database operations
      tasks = for i <- 1..100 do
        Task.async(fn ->
          {time, result} = :timer.tc(fn ->
            Context.get_or_create_session(%{
              session_id: "pool_test_#{i}",
              ip_address: random_ip()
            })
          end)
          {time, result}
        end)
      end

      results = Task.await_many(tasks, 10_000)

      successful = Enum.count(results, fn {_, {:ok, _}} -> true; _ -> false end)
      avg_time = Enum.sum(Enum.map(results, &elem(&1, 0))) / length(results) / 1000

      IO.puts("\n=== Connection Pool ===")
      IO.puts("Successful: #{successful}/#{length(results)}")
      IO.puts("Avg Time: #{Float.round(avg_time, 2)}ms")

      assert successful == length(results)  # All should succeed
      assert avg_time < 100  # Should be fast with pooling
    end
  end

  describe "Stress Testing" do
    @tag :slow
    @tag :stress
    test "handles sustained high load" do
      duration_seconds = 10
      start_time = System.monotonic_time(:second)
      event_count = 0

      # Generate continuous load for duration
      event_count = generate_load_until(start_time + duration_seconds, 0)

      elapsed = System.monotonic_time(:second) - start_time
      rate = event_count / elapsed

      IO.puts("\n=== Stress Test Results ===")
      IO.puts("Duration: #{elapsed} seconds")
      IO.puts("Events Processed: #{event_count}")
      IO.puts("Rate: #{Float.round(rate, 2)} events/sec")

      assert event_count > 1000  # Should process many events
      assert rate > 100  # Should maintain good rate
    end

    @tag :slow
    @tag :stress
    test "recovers from overload conditions" do
      # Create overload
      overload_events = for i <- 1..5000 do
        %{
          "session_id" => "overload_#{i}",
          "ip_address" => random_ip(),
          "page_url" => "/stress",
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        }
      end

      # Flood the system
      start_time = System.monotonic_time(:millisecond)

      Enum.each(overload_events, fn event ->
        BroadwayPipeline.push_event(event)
      end)

      # Wait for recovery
      Process.sleep(5000)

      # System should still be responsive
      test_event = %{
        "session_id" => "recovery_test",
        "ip_address" => "203.0.113.1",
        "page_url" => "/test",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      {response_time, result} = :timer.tc(fn ->
        BroadwayPipeline.push_event(test_event)
        Process.sleep(100)
        Context.get_session("recovery_test")
      end)

      response_time_ms = response_time / 1000

      IO.puts("\n=== Recovery Test ===")
      IO.puts("Recovery Response Time: #{Float.round(response_time_ms, 2)}ms")

      assert match?({:ok, _}, result)
      assert response_time_ms < 1000  # Should respond within 1 second
    end
  end

  # Helper Functions

  defp generate_events(count) do
    for i <- 1..count do
      %{
        "session_id" => "event_#{i}",
        "ip_address" => random_ip(),
        "page_url" => Enum.random(["/", "/features", "/pricing", "/demo"]),
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    end
  end

  defp simulate_user_session(user_id) do
    session_id = "user_#{user_id}_session"

    # Create session
    {:ok, session} = Context.get_or_create_session(%{
      session_id: session_id,
      ip_address: random_ip()
    })

    # Simulate browsing
    pages = random_pages(:rand.uniform(10))

    Enum.each(pages, fn page ->
      Context.update_session(session, %{
        page_url: page,
        pages_visited: pages,
        page_views: length(pages),
        time_on_site_seconds: length(pages) * 30
      })
      Process.sleep(:rand.uniform(100))
    end)

    # Get intelligence
    Context.get_visitor_intelligence(session_id)
  end

  defp generate_load_until(end_time, count) do
    if System.monotonic_time(:second) >= end_time do
      count
    else
      event = %{
        "session_id" => "load_#{count}",
        "ip_address" => random_ip(),
        "page_url" => "/load",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      BroadwayPipeline.push_event(event)
      generate_load_until(end_time, count + 1)
    end
  end

  # Note: random_ip/0, random_string/1, and random_pages/1 are provided by TestHelpers
end