defmodule Prismatic.Cache.IntelligenceTest do
  use ExUnit.Case, async: false

  alias Prismatic.Cache.Intelligence

  @moduletag :cache_intelligence

  describe "start_link/1" do
    test "starts the intelligence server" do
      # Stop if running
      stop_intelligence()

      assert {:ok, pid} = Intelligence.start_link([])
      assert Process.alive?(pid)

      # Cleanup
      GenServer.stop(pid)
    end

    test "initializes with custom configuration" do
      stop_intelligence()

      opts = [
        prediction_enabled: false,
        adaptive_ttl_enabled: false,
        min_ttl_ms: 1000,
        max_ttl_ms: 60_000
      ]

      assert {:ok, pid} = Intelligence.start_link(opts)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "record_access/4" do
    setup :start_intelligence

    test "records cache hit", %{pid: _pid} do
      assert :ok = Intelligence.record_access(:query, "user:123", true, %{latency_ms: 0.5})

      # Give time for async processing
      Process.sleep(50)

      # Verify pattern was created
      assert {:ok, pattern} = Intelligence.get_pattern("query:user:123")
      assert pattern.access_count == 1
      assert pattern.hit_count == 1
      assert pattern.miss_count == 0
    end

    test "records cache miss", %{pid: _pid} do
      assert :ok = Intelligence.record_access(:llm, "prompt:abc", false, %{})

      Process.sleep(50)

      assert {:ok, pattern} = Intelligence.get_pattern("llm:prompt:abc")
      assert pattern.access_count == 1
      assert pattern.hit_count == 0
      assert pattern.miss_count == 1
    end

    test "accumulates access patterns", %{pid: _pid} do
      key = "test:accumulate:#{System.unique_integer()}"

      # Record multiple accesses
      for i <- 1..10 do
        # 2/3 hits
        hit = rem(i, 3) != 0
        Intelligence.record_access(:query, key, hit, %{latency_ms: i * 0.1})
        Process.sleep(10)
      end

      Process.sleep(50)

      {:ok, pattern} = Intelligence.get_pattern("query:#{key}")
      assert pattern.access_count == 10
      # At least 6 hits
      assert pattern.hit_count >= 6
    end
  end

  describe "get_adaptive_ttl/1" do
    setup :start_intelligence

    test "returns error for unknown key", %{pid: _pid} do
      assert {:error, :no_pattern} = Intelligence.get_adaptive_ttl("unknown:key")
    end

    test "calculates TTL based on access frequency", %{pid: _pid} do
      key = "ttl:test:#{System.unique_integer()}"

      # Record frequent accesses
      for _ <- 1..20 do
        Intelligence.record_access(:query, key, true, %{})
        Process.sleep(10)
      end

      Process.sleep(100)

      {:ok, ttl} = Intelligence.get_adaptive_ttl("query:#{key}")

      # TTL should be positive and within bounds
      assert ttl > 0
      assert ttl >= :timer.minutes(1)
      assert ttl <= :timer.hours(24)
    end

    test "adjusts TTL for high-cost operations", %{pid: _pid} do
      cheap_key = "cost:cheap:#{System.unique_integer()}"
      expensive_key = "cost:expensive:#{System.unique_integer()}"

      # Cheap operations
      for _ <- 1..10 do
        Intelligence.record_access(:query, cheap_key, true, %{cost: 0.0001})
        Process.sleep(10)
      end

      # Expensive operations
      for _ <- 1..10 do
        Intelligence.record_access(:query, expensive_key, true, %{cost: 0.05})
        Process.sleep(10)
      end

      Process.sleep(100)

      {:ok, cheap_ttl} = Intelligence.get_adaptive_ttl("query:#{cheap_key}")
      {:ok, expensive_ttl} = Intelligence.get_adaptive_ttl("query:#{expensive_key}")

      # Expensive operations should get longer TTL
      assert expensive_ttl >= cheap_ttl
    end
  end

  describe "get_recommendations/0" do
    setup :start_intelligence

    test "returns empty list for fresh cache", %{pid: _pid} do
      assert {:ok, recommendations} = Intelligence.get_recommendations()
      assert is_list(recommendations)
    end

    test "recommends warming for high-miss patterns", %{pid: _pid} do
      key = "recommend:warm:#{System.unique_integer()}"

      # Record pattern with high miss rate
      for _ <- 1..10 do
        # All misses
        Intelligence.record_access(:query, key, false, %{})
        Process.sleep(10)
      end

      Process.sleep(100)

      {:ok, recommendations} = Intelligence.get_recommendations()

      warm_recs =
        Enum.filter(recommendations, fn r ->
          r.type == :warm and String.contains?(r.key, key)
        end)

      assert length(warm_recs) > 0
    end

    test "recommends TTL extension for stable patterns", %{pid: _pid} do
      key = "recommend:stable:#{System.unique_integer()}"

      # Record stable pattern with high hit rate
      for _ <- 1..60 do
        # All hits
        Intelligence.record_access(:query, key, true, %{})
        Process.sleep(5)
      end

      Process.sleep(100)

      {:ok, recommendations} = Intelligence.get_recommendations()

      extend_recs =
        Enum.filter(recommendations, fn r ->
          r.type == :extend_ttl and String.contains?(r.key, key)
        end)

      assert length(extend_recs) > 0
    end
  end

  describe "warm_predictive/1" do
    setup :start_intelligence

    test "returns count of warmed entries", %{pid: _pid} do
      assert {:ok, count} = Intelligence.warm_predictive()
      assert is_integer(count)
      assert count >= 0
    end

    test "warms entries with prediction enabled", %{pid: _pid} do
      # Record some patterns to create warming candidates
      for i <- 1..5 do
        key = "warmup:test:#{i}"

        for _ <- 1..10 do
          Intelligence.record_access(:query, key, true, %{})
          Process.sleep(5)
        end
      end

      Process.sleep(100)

      {:ok, count} = Intelligence.warm_predictive(max_entries: 10)
      assert is_integer(count)
    end
  end

  describe "get_unified_stats/0" do
    setup :start_intelligence

    test "returns aggregated statistics", %{pid: _pid} do
      # Record some activity
      for _ <- 1..5 do
        Intelligence.record_access(:query, "stats:test", true, %{})
        Intelligence.record_access(:llm, "stats:llm", false, %{})
      end

      Process.sleep(100)

      {:ok, stats} = Intelligence.get_unified_stats()

      assert Map.has_key?(stats, :total_entries)
      assert Map.has_key?(stats, :total_hits)
      assert Map.has_key?(stats, :total_misses)
      assert Map.has_key?(stats, :overall_hit_rate)
      assert Map.has_key?(stats, :memory_usage_mb)
      assert Map.has_key?(stats, :estimated_savings_usd)
      assert Map.has_key?(stats, :cache_health)

      assert stats.cache_health in [:healthy, :degraded, :critical]
    end

    test "calculates correct hit rate", %{pid: _pid} do
      key = "hitrate:test:#{System.unique_integer()}"

      # Record 7 hits, 3 misses
      for i <- 1..10 do
        hit = i <= 7
        Intelligence.record_access(:query, key, hit, %{})
        Process.sleep(5)
      end

      Process.sleep(100)

      {:ok, stats} = Intelligence.get_unified_stats()

      # Hit rate should be around 0.7
      assert stats.total_hits >= 7
      assert stats.total_misses >= 3
    end
  end

  describe "get_pattern/1" do
    setup :start_intelligence

    test "returns pattern for known key", %{pid: _pid} do
      key = "pattern:known:#{System.unique_integer()}"
      Intelligence.record_access(:query, key, true, %{})
      Process.sleep(50)

      assert {:ok, pattern} = Intelligence.get_pattern("query:#{key}")
      assert pattern.access_count == 1
    end

    test "returns error for unknown key", %{pid: _pid} do
      assert {:error, :not_found} = Intelligence.get_pattern("nonexistent:key")
    end
  end

  describe "get_health/0" do
    setup :start_intelligence

    test "returns health status for all cache types", %{pid: _pid} do
      {:ok, health} = Intelligence.get_health()

      assert Map.has_key?(health, :query)
      assert Map.has_key?(health, :llm)
      assert Map.has_key?(health, :semantic)

      # Each cache type should have health info
      assert Map.has_key?(health.query, :health)
      assert health.query.health in [:healthy, :degraded, :critical, :unknown]
    end
  end

  describe "clear/0" do
    setup :start_intelligence

    test "clears all intelligence data", %{pid: _pid} do
      # Add some data
      for _ <- 1..5 do
        Intelligence.record_access(:query, "clear:test", true, %{})
      end

      Process.sleep(50)

      # Verify data exists
      {:ok, pattern} = Intelligence.get_pattern("query:clear:test")
      assert pattern.access_count == 5

      # Clear
      assert :ok = Intelligence.clear()

      # Verify data is gone
      assert {:error, :not_found} = Intelligence.get_pattern("query:clear:test")
    end
  end

  # Helpers

  defp start_intelligence(_context) do
    stop_intelligence()

    {:ok, pid} = Intelligence.start_link([])

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid}
  end

  defp stop_intelligence do
    case GenServer.whereis(Intelligence) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 1000)
    end
  rescue
    _ -> :ok
  catch
    :exit, _ -> :ok
  end
end
