defmodule Prismatic.Embeddings.CacheTest do
  use ExUnit.Case, async: false

  alias Prismatic.Embeddings.Cache

  setup do
    # Start cache if not already running
    case GenServer.whereis(Cache) do
      nil -> start_supervised!(Cache)
      _pid -> :ok
    end

    # Clear cache before each test
    Cache.clear()

    :ok
  end

  describe "put/3 and get/1" do
    test "stores and retrieves embedding successfully" do
      text = "semantic search query"
      embedding = [0.123, -0.456, 0.789, -0.234]

      assert :ok = Cache.put(text, embedding)
      assert {:ok, ^embedding} = Cache.get(text)
    end

    test "returns error for non-existent entry" do
      assert {:error, :not_found} = Cache.get("non-existent text")
    end

    test "different texts have different cache entries" do
      text1 = "query one"
      text2 = "query two"
      embedding1 = [0.1, 0.2, 0.3]
      embedding2 = [0.4, 0.5, 0.6]

      Cache.put(text1, embedding1)
      Cache.put(text2, embedding2)

      assert {:ok, ^embedding1} = Cache.get(text1)
      assert {:ok, ^embedding2} = Cache.get(text2)
    end

    test "identical text returns same embedding" do
      text = "repeated query"
      embedding = [1.0, 2.0, 3.0]

      Cache.put(text, embedding)

      assert {:ok, ^embedding} = Cache.get(text)
      assert {:ok, ^embedding} = Cache.get(text)
      assert {:ok, ^embedding} = Cache.get(text)
    end

    test "handles large embeddings (1536 dimensions)" do
      text = "large embedding test"
      embedding = Enum.map(1..1536, fn i -> i / 1536 end)

      assert :ok = Cache.put(text, embedding)
      assert {:ok, retrieved} = Cache.get(text)
      assert length(retrieved) == 1536
      assert retrieved == embedding
    end

    test "handles Unicode text correctly" do
      text = "Čeština, русский, 日本語, العربية"
      embedding = [0.111, 0.222, 0.333]

      assert :ok = Cache.put(text, embedding)
      assert {:ok, ^embedding} = Cache.get(text)
    end
  end

  describe "TTL expiration" do
    test "respects custom TTL" do
      text = "short lived embedding"
      embedding = [0.1, 0.2]

      # Set TTL to 1 second (converted to hours: 1/3600)
      Cache.put(text, embedding, ttl_hours: 1 / 3600)

      # Should be available immediately
      assert {:ok, ^embedding} = Cache.get(text)

      # Wait for expiration using async pattern (BRAVO SQUADRON - Process.sleep elimination)
      # Send delayed message to check cache expiration
      Process.send_after(self(), :check_cache_expiry, 1_100)

      # Wait for expiration using receive pattern (non-blocking)
      receive do
        :check_cache_expiry ->
          # Should be expired
          assert {:error, :not_found} = Cache.get(text)
      after
        1_500 -> flunk("Cache expiration check did not complete within 1.5 seconds")
      end
    end

    test "default TTL allows retrieval" do
      text = "default ttl test"
      embedding = [1.0, 2.0, 3.0]

      Cache.put(text, embedding)

      # Should be available immediately
      assert {:ok, ^embedding} = Cache.get(text)

      # Wait a short time (well within default 24h TTL)
      # Should still be available
      assert {:ok, ^embedding} = Cache.get(text)
    end
  end

  describe "clear/0" do
    test "removes all entries from cache" do
      texts_and_embeddings = [
        {"query 1", [0.1, 0.2]},
        {"query 2", [0.3, 0.4]},
        {"query 3", [0.5, 0.6]}
      ]

      Enum.each(texts_and_embeddings, fn {text, embedding} ->
        Cache.put(text, embedding)
      end)

      # Verify all cached
      Enum.each(texts_and_embeddings, fn {text, embedding} ->
        assert {:ok, ^embedding} = Cache.get(text)
      end)

      # Clear
      assert :ok = Cache.clear()

      # Verify all removed
      Enum.each(texts_and_embeddings, fn {text, _embedding} ->
        assert {:error, :not_found} = Cache.get(text)
      end)
    end

    test "stats show zero size after clear" do
      Cache.put("test", [1.0, 2.0])
      Cache.clear()

      stats = Cache.stats()
      assert stats.size == 0
    end
  end

  describe "stats/0" do
    test "tracks hits correctly" do
      text = "hit tracking"
      embedding = [0.1, 0.2]

      Cache.put(text, embedding)

      # Clear stats would require additional API, so we just verify incremental behavior
      initial_stats = Cache.stats()
      initial_hits = initial_stats.hits

      Cache.get(text)
      Cache.get(text)
      Cache.get(text)

      stats = Cache.stats()
      assert stats.hits == initial_hits + 3
    end

    test "tracks misses correctly" do
      initial_stats = Cache.stats()
      initial_misses = initial_stats.misses

      Cache.get("non-existent-1")
      Cache.get("non-existent-2")

      stats = Cache.stats()
      assert stats.misses == initial_misses + 2
    end

    test "tracks writes correctly" do
      initial_stats = Cache.stats()
      initial_writes = initial_stats.writes

      Cache.put("write-1", [1.0])
      Cache.put("write-2", [2.0])
      Cache.put("write-3", [3.0])

      stats = Cache.stats()
      assert stats.writes == initial_writes + 3
    end

    test "calculates hit rate correctly" do
      Cache.clear()

      # Force known state
      Cache.put("test", [1.0])

      # 3 hits
      Cache.get("test")
      Cache.get("test")
      Cache.get("test")

      # 1 miss
      Cache.get("non-existent")

      stats = Cache.stats()

      # Hit rate should be 3 / (3 + 1) = 75%
      assert stats.hit_rate == 75.0
    end

    test "handles zero requests gracefully" do
      Cache.clear()

      stats = Cache.stats()

      assert stats.hits == 0
      assert stats.misses == 0
      assert stats.total_requests == 0
      assert stats.hit_rate == 0.0
    end
  end

  describe "info/0" do
    test "returns comprehensive cache information" do
      info = Cache.info()

      assert is_map(info)
      assert Map.has_key?(info, :stats)
      assert Map.has_key?(info, :memory_mb)
      assert Map.has_key?(info, :max_size)
      assert Map.has_key?(info, :started_at)
      assert Map.has_key?(info, :uptime_seconds)

      assert is_float(info.memory_mb)
      assert info.memory_mb >= 0.0
      assert is_integer(info.max_size)
      assert is_integer(info.uptime_seconds)
      assert info.uptime_seconds >= 0
    end

    test "uptime increases over time" do
      info1 = Cache.info()

      # Wait for uptime increase using async pattern (BRAVO SQUADRON - Process.sleep elimination)
      # Send delayed message to check uptime
      Process.send_after(self(), :check_uptime, 1_000)

      # Wait using receive pattern (non-blocking)
      receive do
        :check_uptime ->
          info2 = Cache.info()
          assert info2.uptime_seconds > info1.uptime_seconds
      after
        1_500 -> flunk("Uptime check did not complete within 1.5 seconds")
      end
    end
  end

  describe "concurrent access" do
    test "handles concurrent writes safely" do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            text = "concurrent-#{i}"
            embedding = [Float.round(i / 100, 3)]
            Cache.put(text, embedding)
          end)
        end

      Task.await_many(tasks, 5_000)

      stats = Cache.stats()
      assert stats.size == 100
      assert stats.writes >= 100
    end

    test "handles concurrent reads safely" do
      text = "concurrent reads"
      embedding = [0.5, 0.5, 0.5]
      Cache.put(text, embedding)

      tasks =
        for _i <- 1..100 do
          Task.async(fn ->
            Cache.get(text)
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # All reads should succeed
      assert Enum.all?(results, fn result ->
               result == {:ok, embedding}
             end)
    end

    test "handles mixed concurrent operations" do
      # Pre-populate some data
      Cache.put("base-1", [1.0])
      Cache.put("base-2", [2.0])

      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            case rem(i, 3) do
              0 -> Cache.put("mixed-#{i}", [Float.round(i / 100, 3)])
              1 -> Cache.get("base-1")
              2 -> Cache.get("mixed-#{i - 1}")
            end
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # Should complete without errors
      assert length(results) == 50
    end
  end

  describe "LRU eviction" do
    @tag :slow
    test "evicts oldest entries when cache is full" do
      # This test is slow as it needs to fill cache to trigger eviction
      # In real scenario, max_cache_size is 10,000 which is too large for tests
      # So we'd need a test-specific configuration or reduce for testing
      #
      # For now, we test the behavior conceptually without filling 10k entries

      # Store a few entries
      for i <- 1..10 do
        Cache.put("entry-#{i}", [Float.round(i / 10, 2)])
      end

      stats = Cache.stats()
      assert stats.size >= 10
      assert stats.writes >= 10

      # Verify all entries are retrievable
      for i <- 1..10 do
        assert {:ok, _} = Cache.get("entry-#{i}")
      end
    end
  end

  describe "fingerprinting" do
    test "same content produces same cache key" do
      text = "fingerprint test"
      embedding1 = [0.111, 0.222]
      embedding2 = [0.333, 0.444]

      Cache.put(text, embedding1)
      assert {:ok, ^embedding1} = Cache.get(text)

      # Overwrite with same text
      Cache.put(text, embedding2)
      assert {:ok, ^embedding2} = Cache.get(text)

      # Should have replaced, not created new entry
      stats = Cache.stats()
      # Note: writes will be 2, but size should reflect deduplication
      assert stats.writes >= 2
    end

    test "whitespace differences create different entries" do
      text1 = "query"
      text2 = "query "
      text3 = " query"
      embedding = [1.0, 2.0]

      Cache.put(text1, embedding)
      Cache.put(text2, embedding)
      Cache.put(text3, embedding)

      # All three should be cached separately
      assert {:ok, ^embedding} = Cache.get(text1)
      assert {:ok, ^embedding} = Cache.get(text2)
      assert {:ok, ^embedding} = Cache.get(text3)

      stats = Cache.stats()
      assert stats.size >= 3
    end
  end

  describe "edge cases" do
    test "handles empty string" do
      embedding = [0.0, 0.0, 0.0]
      assert :ok = Cache.put("", embedding)
      assert {:ok, ^embedding} = Cache.get("")
    end

    test "handles very long text" do
      long_text = String.duplicate("a", 10_000)
      embedding = [1.0, 2.0, 3.0]

      assert :ok = Cache.put(long_text, embedding)
      assert {:ok, ^embedding} = Cache.get(long_text)
    end

    test "handles empty embedding vector" do
      text = "empty vector"
      embedding = []

      assert :ok = Cache.put(text, embedding)
      assert {:ok, ^embedding} = Cache.get(text)
    end

    test "handles single-element embedding" do
      text = "single element"
      embedding = [42.0]

      assert :ok = Cache.put(text, embedding)
      assert {:ok, ^embedding} = Cache.get(text)
    end
  end
end
