defmodule PrismaticWeb.GlossaryHoverNMNDPerformanceTest do
  @moduledoc """
  NMND-compliant performance testing for glossary hover system.

  Performance requirements (ABSOLUTE LIMITS):
  - Individual hover card: < 100ms
  - Bulk request (10 terms): < 200ms
  - Health check: < 50ms
  - Concurrent requests: < 150ms each
  - Memory usage: stable (no leaks)
  - Cache hit ratio: > 80% after warmup

  NMND: Zero tolerance for performance regressions.
  """

  use PrismaticWeb.ConnCase

  @tag :performance
  describe "Individual hover card performance (NMND)" do
    test "single hover card response time < 100ms" do
      # Warmup
      for _i <- 1..5 do
        get(build_conn(), "/api/glossary/hover/warmup")
      end

      # Benchmark various scenarios
      test_cases = [
        {"existing-term", "agent"},
        {"nonexistent-term", "definitely-does-not-exist-12345"},
        {"short-slug", "a"},
        {"medium-slug", "trinity-gate-validation-system"},
        {"with-format", "agent?format=minimal"}
      ]

      for {description, path} <- test_cases do
        response_times =
          for _i <- 1..10 do
            start_time = System.monotonic_time(:millisecond)
            get(build_conn(), "/api/glossary/hover/#{path}")
            System.monotonic_time(:millisecond) - start_time
          end

        avg_time = Enum.sum(response_times) / length(response_times)
        max_time = Enum.max(response_times)
        min_time = Enum.min(response_times)

        # NMND: Absolute performance requirements
        assert avg_time < 80, "#{description}: Average time #{avg_time}ms exceeds 80ms"
        assert max_time < 100, "#{description}: Max time #{max_time}ms exceeds 100ms"

        # Consistency requirement
        variance = max_time - min_time
        assert variance < 50, "#{description}: Time variance #{variance}ms too high"

        IO.puts("#{description}: avg=#{Float.round(avg_time, 1)}ms, max=#{max_time}ms, min=#{min_time}ms")
      end
    end

    test "response time with various slug lengths" do
      slug_lengths = [1, 10, 50, 100, 255]

      for length <- slug_lengths do
        slug = String.duplicate("a", length)

        response_times =
          for _i <- 1..5 do
            start_time = System.monotonic_time(:microsecond)
            get(build_conn(), "/api/glossary/hover/#{slug}")
            System.monotonic_time(:microsecond) - start_time
          end

        avg_time_ms = Enum.sum(response_times) / length(response_times) / 1000

        # NMND: Performance should not degrade significantly with slug length
        assert avg_time_ms < 100, "Length #{length}: Time #{avg_time_ms}ms exceeds limit"

        IO.puts("Slug length #{length}: #{Float.round(avg_time_ms, 1)}ms")
      end
    end
  end

  @tag :performance
  describe "Bulk request performance (NMND)" do
    test "bulk request performance scales linearly" do
      bulk_sizes = [1, 5, 10, 25, 50]

      for size <- bulk_sizes do
        slugs = for i <- 1..size, do: "bulk-perf-test-#{i}"
        request_body = %{"slugs" => slugs}

        response_times =
          for _i <- 1..3 do
            start_time = System.monotonic_time(:millisecond)
            post(build_conn(), "/api/glossary/hover/bulk", request_body)
            System.monotonic_time(:millisecond) - start_time
          end

        avg_time = Enum.sum(response_times) / length(response_times)
        time_per_term = avg_time / size

        # NMND: Time should scale linearly, not exponentially
        expected_max_time =
          case size do
            1 -> 50
            5 -> 100
            10 -> 200
            25 -> 400
            50 -> 500
          end

        assert avg_time < expected_max_time,
               "Bulk size #{size}: Time #{avg_time}ms exceeds limit #{expected_max_time}ms"

        assert time_per_term < 15,
               "Bulk size #{size}: Time per term #{time_per_term}ms exceeds 15ms limit"

        IO.puts("Bulk size #{size}: total=#{Float.round(avg_time, 1)}ms, per_term=#{Float.round(time_per_term, 1)}ms")
      end
    end

    test "bulk request with mixed existing/nonexistent terms" do
      # Mix of existing and non-existing terms
      mixed_slugs = [
        "agent",
        "definitely-does-not-exist-1",
        "trinity-gate",
        "definitely-does-not-exist-2",
        "otp",
        "definitely-does-not-exist-3",
        "genserver",
        "definitely-does-not-exist-4",
        "supervisor",
        "definitely-does-not-exist-5"
      ]

      request_body = %{"slugs" => mixed_slugs}

      response_times =
        for _i <- 1..5 do
          start_time = System.monotonic_time(:millisecond)
          conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)
          end_time = System.monotonic_time(:millisecond)

          # Verify response structure
          assert conn.status == 200
          response = json_response(conn, 200)
          assert Map.has_key?(response, "results")
          assert length(response["results"]) == length(mixed_slugs)

          end_time - start_time
        end

      avg_time = Enum.sum(response_times) / length(response_times)

      # NMND: Mixed requests should not be slower than uniform requests
      assert avg_time < 200, "Mixed bulk request time #{avg_time}ms exceeds 200ms limit"

      IO.puts("Mixed bulk request: #{Float.round(avg_time, 1)}ms")
    end
  end

  @tag :performance
  describe "Health check performance (NMND)" do
    test "health check ultra-fast response < 50ms" do
      response_times =
        for _i <- 1..20 do
          start_time = System.monotonic_time(:microsecond)
          conn = get(build_conn(), "/api/glossary/hover-health")
          end_time = System.monotonic_time(:microsecond)

          # Verify successful response
          assert conn.status == 200
          response = json_response(conn, 200)
          assert response["status"] == "ok"

          # Convert to milliseconds
          (end_time - start_time) / 1000
        end

      avg_time = Enum.sum(response_times) / length(response_times)
      max_time = Enum.max(response_times)

      # NMND: Ultra-strict health check requirements
      assert avg_time < 30, "Health check average time #{avg_time}ms exceeds 30ms"
      assert max_time < 50, "Health check max time #{max_time}ms exceeds 50ms"

      IO.puts("Health check: avg=#{Float.round(avg_time, 1)}ms, max=#{Float.round(max_time, 1)}ms")
    end
  end

  @tag :performance
  describe "Concurrent request performance (NMND)" do
    test "concurrent requests maintain performance" do
      concurrency_levels = [5, 10, 20, 50]

      for concurrency <- concurrency_levels do
        tasks =
          for i <- 1..concurrency do
            Task.async(fn ->
              start_time = System.monotonic_time(:millisecond)
              conn = get(build_conn(), "/api/glossary/hover/concurrent-test-#{i}")
              end_time = System.monotonic_time(:millisecond)
              {conn.status, end_time - start_time}
            end)
          end

        results = Enum.map(tasks, &Task.await(&1, 5000))
        response_times = for {_status, time} <- results, do: time
        statuses = for {status, _time} <- results, do: status

        avg_time = Enum.sum(response_times) / length(response_times)
        max_time = Enum.max(response_times)

        # NMND: Concurrent requests should not degrade significantly
        assert avg_time < 150,
               "Concurrency #{concurrency}: Average time #{avg_time}ms exceeds 150ms"

        assert max_time < 300,
               "Concurrency #{concurrency}: Max time #{max_time}ms exceeds 300ms"

        # All requests should complete successfully
        for status <- statuses do
          assert status in [200, 404], "Concurrent request failed with status: #{status}"
        end

        IO.puts("Concurrency #{concurrency}: avg=#{Float.round(avg_time, 1)}ms, max=#{max_time}ms")
      end
    end

    test "sustained load test" do
      # Run sustained requests for 30 seconds
      duration_ms = 30_000
      start_time = System.monotonic_time(:millisecond)
      request_count = :atomics.new(1, [])

      # Spawn workers
      workers =
        for i <- 1..10 do
          Task.async(fn ->
            worker_times = []

            while System.monotonic_time(:millisecond) - start_time < duration_ms do
              req_start = System.monotonic_time(:millisecond)
              get(build_conn(), "/api/glossary/hover/sustained-test-#{rem(i, 5)}")
              req_end = System.monotonic_time(:millisecond)

              worker_times = [req_end - req_start | worker_times]
              :atomics.add(request_count, 1, 1)

              # Small delay to prevent overwhelming
              Process.sleep(10)
            end

            worker_times
          end)
        end

      all_times =
        workers
        |> Enum.map(&Task.await(&1, 40_000))
        |> List.flatten()

      total_requests = :atomics.get(request_count, 1)
      avg_time = Enum.sum(all_times) / length(all_times)
      requests_per_sec = total_requests / (duration_ms / 1000)
      p95_time = Enum.at(Enum.sort(all_times), round(length(all_times) * 0.95))

      # NMND: Sustained performance requirements
      assert avg_time < 120, "Sustained avg time #{avg_time}ms exceeds 120ms"
      assert p95_time < 200, "Sustained P95 time #{p95_time}ms exceeds 200ms"
      assert requests_per_sec > 50, "Throughput #{requests_per_sec} req/s below 50 req/s"

      IO.puts("Sustained load: #{total_requests} requests, #{Float.round(requests_per_sec, 1)} req/s")
      IO.puts("Performance: avg=#{Float.round(avg_time, 1)}ms, P95=#{p95_time}ms")
    end
  end

  @tag :performance
  describe "Memory usage and stability (NMND)" do
    test "memory usage remains stable under load" do
      # Force garbage collection to get clean baseline
      :erlang.garbage_collect()
      Process.sleep(100)
      initial_memory = :erlang.memory(:total)

      # Perform many operations
      for i <- 1..1000 do
        case rem(i, 10) do
          0 ->
            # Bulk request every 10th operation
            slugs = for j <- 1..5, do: "memory-test-bulk-#{j}"
            post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => slugs})

          _ ->
            # Individual request
            get(build_conn(), "/api/glossary/hover/memory-test-#{rem(i, 20)}")
        end

        # Check memory periodically
        if rem(i, 100) == 0 do
          :erlang.garbage_collect()
          current_memory = :erlang.memory(:total)
          growth = current_memory - initial_memory

          # Memory growth should be bounded
          # 50MB
          max_growth = 50 * 1024 * 1024

          assert growth < max_growth,
                 "Memory growth #{div(growth, 1024)}KB at operation #{i} exceeds limit"
        end
      end

      # Final memory check after full load
      :erlang.garbage_collect()
      Process.sleep(200)
      final_memory = :erlang.memory(:total)
      total_growth = final_memory - initial_memory

      # NMND: Memory usage must remain stable
      # 100MB total growth limit
      max_total_growth = 100 * 1024 * 1024

      assert total_growth < max_total_growth,
             "Total memory growth #{div(total_growth, 1024)}KB exceeds limit"

      growth_mb = Float.round(total_growth / (1024 * 1024), 2)
      IO.puts("Memory stability test: #{growth_mb}MB growth after 1000 operations")
    end

    test "cache hit ratio performance" do
      # Popular terms that should be cached
      popular_terms = ["agent", "trinity-gate", "otp", "genserver", "supervisor"]

      # First, warm up the cache
      for term <- popular_terms do
        for _i <- 1..3 do
          get(build_conn(), "/api/glossary/hover/#{term}")
        end
      end

      # Now measure cache performance
      cache_test_times = []

      for _round <- 1..10 do
        round_times =
          for term <- popular_terms do
            start_time = System.monotonic_time(:microsecond)
            get(build_conn(), "/api/glossary/hover/#{term}")
            System.monotonic_time(:microsecond) - start_time
          end

        cache_test_times = cache_test_times ++ round_times
      end

      avg_cache_time_ms = Enum.sum(cache_test_times) / length(cache_test_times) / 1000

      # NMND: Cached responses should be very fast
      assert avg_cache_time_ms < 30,
             "Average cache hit time #{avg_cache_time_ms}ms exceeds 30ms"

      IO.puts("Cache performance: #{Float.round(avg_cache_time_ms, 1)}ms average")
    end
  end

  @tag :performance
  describe "Error handling performance (NMND)" do
    test "error responses are as fast as success responses" do
      # Test various error conditions
      error_cases = [
        {"/api/glossary/hover/definitely-does-not-exist", "404 error"},
        {"/api/glossary/hover/", "empty slug"},
        {"/api/glossary/hover/" <> String.duplicate("x", 1000), "very long slug"}
      ]

      for {path, description} <- error_cases do
        response_times =
          for _i <- 1..10 do
            start_time = System.monotonic_time(:millisecond)
            get(build_conn(), path)
            System.monotonic_time(:millisecond) - start_time
          end

        avg_time = Enum.sum(response_times) / length(response_times)

        # NMND: Error responses should be as fast as success responses
        assert avg_time < 100, "#{description}: Time #{avg_time}ms exceeds 100ms"

        IO.puts("#{description}: #{Float.round(avg_time, 1)}ms")
      end
    end
  end

  # Helper function for while loop
  defp while(condition, body) do
    if condition.() do
      body.()
      while(condition, body)
    end
  end
end
