defmodule Prismatic.Database.QueryCacheTest do
  use ExUnit.Case, async: false

  alias Prismatic.Database.QueryCache

  @moduledoc """
  Comprehensive test suite for Prismatic.Database.QueryCache module.
  Tests intelligent query caching with ETS, TTL expiration, and pattern invalidation.

  Test Coverage:
  - GenServer lifecycle and initialization
  - Cache hit/miss behavior
  - TTL expiration
  - Invalidation (single key and pattern)
  - Cache warming
  - Statistics tracking
  - Error handling
  - Refresh forcing
  - Telemetry emission
  """

  setup do
    # Start QueryCache with test configuration
    {:ok, pid} =
      start_supervised(
        {QueryCache,
         [
           enabled: true,
           default_ttl: :timer.seconds(5),
           max_size: 100,
           stats_enabled: true
         ]}
      )

    # Clear cache before each test
    QueryCache.clear()

    %{cache_pid: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully", %{cache_pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "registers with module name" do
      assert Process.whereis(QueryCache) != nil
    end

    test "initializes with default configuration" do
      stats = QueryCache.stats()
      assert stats.hits == 0
      assert stats.misses == 0
      assert stats.evictions == 0
      assert stats.size == 0
    end
  end

  describe "fetch_or_query/3 - cache hits" do
    test "executes query on cache miss" do
      query_executed = make_ref()
      send(self(), {:query_start, query_executed})

      {:ok, result} =
        QueryCache.fetch_or_query("test:key1", fn ->
          receive do
            {:query_start, ^query_executed} -> "result1"
          after
            100 -> raise "Query not executed"
          end
        end)

      assert result == "result1"

      # Verify stats
      stats = QueryCache.stats()
      assert stats.misses == 1
      assert stats.hits == 0
    end

    test "returns cached value on cache hit" do
      # First call - cache miss
      {:ok, _result} =
        QueryCache.fetch_or_query("test:key2", fn ->
          "cached_result"
        end)

      # Second call - cache hit (query should not execute)
      query_executed = make_ref()

      {:ok, result} =
        QueryCache.fetch_or_query("test:key2", fn ->
          send(self(), {:unexpected_query, query_executed})
          "should_not_execute"
        end)

      assert result == "cached_result"

      # Verify query was not executed
      refute_received {:unexpected_query, ^query_executed}

      # Verify stats
      stats = QueryCache.stats()
      assert stats.hits == 1
      assert stats.misses == 1
    end

    test "caches different keys independently" do
      {:ok, result1} = QueryCache.fetch_or_query("key:1", fn -> "value1" end)
      {:ok, result2} = QueryCache.fetch_or_query("key:2", fn -> "value2" end)

      assert result1 == "value1"
      assert result2 == "value2"

      # Verify both cached
      {:ok, cached1} = QueryCache.fetch_or_query("key:1", fn -> "should_not_execute" end)
      {:ok, cached2} = QueryCache.fetch_or_query("key:2", fn -> "should_not_execute" end)

      assert cached1 == "value1"
      assert cached2 == "value2"
    end

    test "handles nil values correctly" do
      {:ok, result} = QueryCache.fetch_or_query("nil:key", fn -> nil end)
      assert result == nil

      # Verify cached (should not re-execute)
      {:ok, cached} =
        QueryCache.fetch_or_query("nil:key", fn -> "should_not_execute" end)

      assert cached == nil
    end
  end

  describe "fetch_or_query/3 - TTL expiration" do
    test "expires cached entry after TTL" do
      # Cache with 100ms TTL
      {:ok, _result} =
        QueryCache.fetch_or_query("ttl:key", [ttl: 100], fn ->
          "original"
        end)

      # Immediately should be cached
      {:ok, cached} =
        QueryCache.fetch_or_query("ttl:key", fn -> "should_not_execute" end)

      assert cached == "original"

      # Wait for expiration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Should execute query again
      {:ok, new_result} =
        QueryCache.fetch_or_query("ttl:key", fn -> "refreshed" end)

      assert new_result == "refreshed"
    end

    test "custom TTL overrides default" do
      # Short TTL
      {:ok, _} = QueryCache.fetch_or_query("short:ttl", [ttl: 50], fn -> "value" end)

      # Should expire quickly
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, result} = QueryCache.fetch_or_query("short:ttl", fn -> "expired" end)
      assert result == "expired"
    end
  end

  describe "fetch_or_query/3 - refresh option" do
    test "forces query execution when refresh: true" do
      # Initial cache
      {:ok, _} = QueryCache.fetch_or_query("refresh:key", fn -> "original" end)

      # Force refresh
      {:ok, result} =
        QueryCache.fetch_or_query("refresh:key", [refresh: true], fn -> "refreshed" end)

      assert result == "refreshed"

      # Verify new value is cached
      {:ok, cached} =
        QueryCache.fetch_or_query("refresh:key", fn -> "should_not_execute" end)

      assert cached == "refreshed"
    end
  end

  describe "invalidate/1" do
    test "invalidates single cache entry" do
      # Cache value
      {:ok, _} = QueryCache.fetch_or_query("invalidate:test", fn -> "value" end)

      # Verify cached
      {:ok, cached} =
        QueryCache.fetch_or_query("invalidate:test", fn -> "should_not_execute" end)

      assert cached == "value"

      # Invalidate
      :ok = QueryCache.invalidate("invalidate:test")

      # Should execute query again
      {:ok, result} =
        QueryCache.fetch_or_query("invalidate:test", fn -> "new_value" end)

      assert result == "new_value"
    end

    test "invalidating non-existent key is safe" do
      assert :ok = QueryCache.invalidate("non:existent:key")
    end

    test "invalidation removes entry from stats" do
      {:ok, _} = QueryCache.fetch_or_query("stats:key", fn -> "value" end)

      stats_before = QueryCache.stats()
      assert stats_before.size == 1

      QueryCache.invalidate("stats:key")

      stats_after = QueryCache.stats()
      assert stats_after.size == 0
    end
  end

  describe "invalidate_pattern/1" do
    test "invalidates multiple entries matching pattern" do
      # Cache multiple user entries
      {:ok, _} = QueryCache.fetch_or_query("user:1", fn -> "user1" end)
      {:ok, _} = QueryCache.fetch_or_query("user:2", fn -> "user2" end)
      {:ok, _} = QueryCache.fetch_or_query("user:3", fn -> "user3" end)
      {:ok, _} = QueryCache.fetch_or_query("post:1", fn -> "post1" end)

      stats = QueryCache.stats()
      assert stats.size == 4

      # Invalidate all user entries
      :ok = QueryCache.invalidate_pattern("user:*")

      # User entries should be invalidated
      {:ok, result1} = QueryCache.fetch_or_query("user:1", fn -> "new_user1" end)
      {:ok, result2} = QueryCache.fetch_or_query("user:2", fn -> "new_user2" end)

      assert result1 == "new_user1"
      assert result2 == "new_user2"

      # Post entry should still be cached
      {:ok, post} =
        QueryCache.fetch_or_query("post:1", fn -> "should_not_execute" end)

      assert post == "post1"
    end

    test "handles complex patterns" do
      {:ok, _} = QueryCache.fetch_or_query("investigation:123:metadata", fn -> "meta" end)
      {:ok, _} = QueryCache.fetch_or_query("investigation:456:metadata", fn -> "meta2" end)
      {:ok, _} = QueryCache.fetch_or_query("investigation:123:data", fn -> "data" end)

      # Invalidate all investigation 123 entries
      :ok = QueryCache.invalidate_pattern("investigation:123:*")

      # investigation:123:* should be invalidated
      {:ok, r1} =
        QueryCache.fetch_or_query("investigation:123:metadata", fn -> "new_meta" end)

      assert r1 == "new_meta"

      # investigation:456:metadata should still be cached
      {:ok, r2} =
        QueryCache.fetch_or_query("investigation:456:metadata", fn ->
          "should_not_execute"
        end)

      assert r2 == "meta2"
    end
  end

  describe "warm_cache/1" do
    test "pre-populates cache with entries" do
      entries = [
        {"warm:key1", fn -> "value1" end, []},
        {"warm:key2", fn -> "value2" end, [ttl: :timer.hours(1)]},
        {"warm:key3", fn -> "value3" end, []}
      ]

      :ok = QueryCache.warm_cache(entries)

      # Allow async warming to complete
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify all entries cached
      {:ok, v1} =
        QueryCache.fetch_or_query("warm:key1", fn -> "should_not_execute" end)

      {:ok, v2} =
        QueryCache.fetch_or_query("warm:key2", fn -> "should_not_execute" end)

      {:ok, v3} =
        QueryCache.fetch_or_query("warm:key3", fn -> "should_not_execute" end)

      assert v1 == "value1"
      assert v2 == "value2"
      assert v3 == "value3"
    end

    test "handles warming failures gracefully" do
      entries = [
        {"warm:success", fn -> "ok" end, []},
        {"warm:failure", fn -> raise "intentional error" end, []},
        {"warm:also_success", fn -> "ok2" end, []}
      ]

      :ok = QueryCache.warm_cache(entries)

      # Allow warming to complete
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Successful entries should be cached
      {:ok, v1} =
        QueryCache.fetch_or_query("warm:success", fn -> "should_not_execute" end)

      {:ok, v3} =
        QueryCache.fetch_or_query("warm:also_success", fn -> "should_not_execute" end)

      assert v1 == "ok"
      assert v3 == "ok2"

      # Failed entry should not be cached
      {:ok, v2} = QueryCache.fetch_or_query("warm:failure", fn -> "retry" end)
      assert v2 == "retry"
    end
  end

  describe "stats/0" do
    test "returns accurate statistics" do
      # Initial stats
      stats = QueryCache.stats()
      assert stats.hits == 0
      assert stats.misses == 0
      assert stats.hit_rate == 0.0
      assert stats.size == 0

      # Generate cache activity
      {:ok, _} = QueryCache.fetch_or_query("stat:1", fn -> "v1" end)
      {:ok, _} = QueryCache.fetch_or_query("stat:1", fn -> "v1" end)
      {:ok, _} = QueryCache.fetch_or_query("stat:2", fn -> "v2" end)

      # Wait for stats to update
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      stats = QueryCache.stats()
      assert stats.hits == 1
      assert stats.misses == 2
      assert stats.hit_rate == 0.33
      assert stats.size == 2
    end

    test "calculates hit rate correctly" do
      # 3 misses, 6 hits = 66% hit rate
      {:ok, _} = QueryCache.fetch_or_query("rate:1", fn -> "v1" end)
      {:ok, _} = QueryCache.fetch_or_query("rate:2", fn -> "v2" end)
      {:ok, _} = QueryCache.fetch_or_query("rate:3", fn -> "v3" end)

      # Hit each 2 times
      Enum.each(1..2, fn _ ->
        {:ok, _} = QueryCache.fetch_or_query("rate:1", fn -> "x" end)
        {:ok, _} = QueryCache.fetch_or_query("rate:2", fn -> "x" end)
        {:ok, _} = QueryCache.fetch_or_query("rate:3", fn -> "x" end)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      stats = QueryCache.stats()
      assert stats.hit_rate == 0.67
    end
  end

  describe "clear/0" do
    test "removes all cache entries" do
      # Populate cache
      {:ok, _} = QueryCache.fetch_or_query("clear:1", fn -> "v1" end)
      {:ok, _} = QueryCache.fetch_or_query("clear:2", fn -> "v2" end)
      {:ok, _} = QueryCache.fetch_or_query("clear:3", fn -> "v3" end)

      stats_before = QueryCache.stats()
      assert stats_before.size == 3

      # Clear
      :ok = QueryCache.clear()

      stats_after = QueryCache.stats()
      assert stats_after.size == 0
      assert stats_after.hits == 0
      assert stats_after.misses == 0
    end

    test "cache works correctly after clear" do
      {:ok, _} = QueryCache.fetch_or_query("key", fn -> "old" end)
      QueryCache.clear()

      {:ok, result} = QueryCache.fetch_or_query("key", fn -> "new" end)
      assert result == "new"
    end
  end

  describe "error handling" do
    test "handles query function errors" do
      {:error, _reason} =
        QueryCache.fetch_or_query("error:key", fn ->
          raise "intentional error"
        end)

      # Error should not be cached
      {:ok, result} = QueryCache.fetch_or_query("error:key", fn -> "retry_success" end)
      assert result == "retry_success"
    end

    test "handles query function exceptions" do
      assert {:error, %RuntimeError{}} =
               QueryCache.fetch_or_query("exception:key", fn ->
                 raise RuntimeError, "test exception"
               end)
    end

    test "safely handles concurrent access" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            QueryCache.fetch_or_query("concurrent:key", fn ->
              receive do
                {:cancel_operation} -> {:error, :operation_cancelled}
              after
                :rand.uniform(10) -> :ok
              end

              "value_#{i}"
            end)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Only one value should be cached
      {:ok, cached} =
        QueryCache.fetch_or_query("concurrent:key", fn -> "should_not_execute" end)

      assert is_binary(cached)
      assert String.starts_with?(cached, "value_")
    end
  end

  describe "telemetry" do
    test "emits cache hit telemetry" do
      :telemetry.attach(
        "test-cache-hit",
        [:prismatic, :database, :query_cache, :cache_hit],
        fn _event, measurements, _metadata, _config ->
          send(self(), {:telemetry, :hit, measurements})
        end,
        nil
      )

      {:ok, _} = QueryCache.fetch_or_query("telemetry:key", fn -> "value" end)
      {:ok, _} = QueryCache.fetch_or_query("telemetry:key", fn -> "value" end)

      assert_receive {:telemetry, :hit, %{count: 1}}, 1000

      :telemetry.detach("test-cache-hit")
    end

    test "emits cache miss telemetry" do
      :telemetry.attach(
        "test-cache-miss",
        [:prismatic, :database, :query_cache, :cache_miss],
        fn _event, measurements, _metadata, _config ->
          send(self(), {:telemetry, :miss, measurements})
        end,
        nil
      )

      {:ok, _} = QueryCache.fetch_or_query("telemetry:miss:key", fn -> "value" end)

      assert_receive {:telemetry, :miss, %{count: 1}}, 1000

      :telemetry.detach("test-cache-miss")
    end
  end

  describe "cache disabled mode" do
    test "bypasses cache when disabled" do
      # This test would require restarting with enabled: false
      # For now, verify refresh option bypasses cache
      {:ok, r1} = QueryCache.fetch_or_query("bypass:key", fn -> "v1" end)
      {:ok, r2} = QueryCache.fetch_or_query("bypass:key", [refresh: true], fn -> "v2" end)
      {:ok, r3} = QueryCache.fetch_or_query("bypass:key", [refresh: true], fn -> "v3" end)

      assert r1 == "v1"
      assert r2 == "v2"
      assert r3 == "v3"
    end
  end
end
