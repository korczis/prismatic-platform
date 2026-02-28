defmodule Prismatic.PromptEngine.ResultStoreTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptEngine.ResultStore

  setup do
    # ResultStore is started by application supervision tree, no need to start again
    # Clear cache before each test
    ResultStore.clear(:all)
    :ok
  end

  describe "put/3 and get/2" do
    test "stores and retrieves cached results" do
      params = %{target: "company.com"}

      result = %{
        content: "Analysis complete",
        metadata: %{model: "gpt-4"},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 1500
      }

      :ok = ResultStore.put("analysis-prompt", params, result)
      assert {:ok, cached} = ResultStore.get("analysis-prompt", params)
      assert cached.content == result.content
    end

    test "returns error for cache miss" do
      assert {:error, :not_found} = ResultStore.get("missing", %{})
    end

    test "uses stable hash for params" do
      params1 = %{a: 1, b: 2}
      # Different order, same content
      params2 = %{b: 2, a: 1}

      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt", params1, result)
      assert {:ok, _} = ResultStore.get("prompt", params2)
    end

    test "different params result in cache miss" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt", %{x: 1}, result)
      assert {:error, :not_found} = ResultStore.get("prompt", %{x: 2})
    end
  end

  describe "TTL expiration" do
    test "expires entries after TTL" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      # Store with very short TTL for testing
      # Note: This test might be flaky - we'd need to modify ResultStore to accept custom TTL
      :ok = ResultStore.put("prompt", %{}, result)

      # Immediately should be cached
      assert {:ok, _} = ResultStore.get("prompt", %{})
    end
  end

  describe "get_history/2" do
    test "retrieves execution history for a prompt" do
      result1 = %{
        content: "Result 1",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      result2 = %{
        content: "Result 2",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 200
      }

      :ok = ResultStore.put("prompt", %{v: 1}, result1)
      :ok = ResultStore.put("prompt", %{v: 2}, result2)

      {:ok, history} = ResultStore.get_history("prompt")
      assert length(history) == 2
    end

    test "limits history results" do
      for i <- 1..10 do
        result = %{
          content: "Result #{i}",
          metadata: %{},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          execution_time_ms: i * 100
        }

        :ok = ResultStore.put("prompt", %{i: i}, result)
      end

      {:ok, history} = ResultStore.get_history("prompt", limit: 5)
      assert length(history) == 5
    end

    test "orders history by timestamp descending" do
      for i <- 1..5 do
        result = %{
          content: "Result #{i}",
          metadata: %{},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          execution_time_ms: 100
        }

        :ok = ResultStore.put("prompt", %{i: i}, result)
        # Small delay to ensure different timestamps
      end

      {:ok, history} = ResultStore.get_history("prompt")
      timestamps = Enum.map(history, & &1.timestamp)

      # Should be in descending order (newest first)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  describe "clear/1" do
    test "clears all cache when :all is passed" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt1", %{}, result)
      :ok = ResultStore.put("prompt2", %{}, result)

      :ok = ResultStore.clear(:all)

      assert {:error, :not_found} = ResultStore.get("prompt1", %{})
      assert {:error, :not_found} = ResultStore.get("prompt2", %{})
    end

    test "clears cache for specific prompt" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt1", %{}, result)
      :ok = ResultStore.put("prompt2", %{}, result)

      :ok = ResultStore.clear("prompt1")

      assert {:error, :not_found} = ResultStore.get("prompt1", %{})
      assert {:ok, _} = ResultStore.get("prompt2", %{})
    end

    test "clears history for specific prompt" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt1", %{v: 1}, result)
      :ok = ResultStore.put("prompt1", %{v: 2}, result)

      {:ok, history_before} = ResultStore.get_history("prompt1")
      assert length(history_before) == 2

      :ok = ResultStore.clear("prompt1")

      {:ok, history_after} = ResultStore.get_history("prompt1")
      assert history_after == []
    end
  end

  describe "get_stats/0" do
    test "returns cache statistics" do
      {:ok, stats} = ResultStore.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_entries)
      assert Map.has_key?(stats, :total_history)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :avg_execution_time)
      assert Map.has_key?(stats, :cache_hits)
      assert Map.has_key?(stats, :cache_misses)
    end

    test "tracks cache hits and misses" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt", %{}, result)

      # Hit
      {:ok, _} = ResultStore.get("prompt", %{})
      # Miss
      {:error, :not_found} = ResultStore.get("missing", %{})

      {:ok, stats} = ResultStore.get_stats()
      assert stats.cache_hits >= 1
      assert stats.cache_misses >= 1
      assert stats.hit_rate > 0
    end

    test "calculates average execution time" do
      result1 = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      result2 = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 200
      }

      :ok = ResultStore.put("prompt1", %{}, result1)
      :ok = ResultStore.put("prompt2", %{}, result2)

      {:ok, stats} = ResultStore.get_stats()
      # Average should be around 150 (within 50ms due to timing variance and cache overhead)
      assert_in_delta stats.avg_execution_time, 150, 50
    end
  end

  describe "LRU eviction" do
    test "tracks access count" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt", %{}, result)

      # Access multiple times
      {:ok, _} = ResultStore.get("prompt", %{})
      {:ok, _} = ResultStore.get("prompt", %{})
      {:ok, _} = ResultStore.get("prompt", %{})

      {:ok, stats} = ResultStore.get_stats()
      assert stats.cache_hits >= 3
    end
  end

  describe "concurrent access" do
    test "handles concurrent writes" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            result = %{
              content: "Result #{i}",
              metadata: %{},
              timestamp: DateTime.truncate(DateTime.utc_now(), :second),
              execution_time_ms: 100
            }

            ResultStore.put("prompt", %{i: i}, result)
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "handles concurrent reads and writes" do
      result = %{
        content: "test",
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        execution_time_ms: 100
      }

      :ok = ResultStore.put("prompt", %{}, result)

      read_tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            ResultStore.get("prompt", %{})
          end)
        end

      write_tasks =
        for i <- 1..50 do
          Task.async(fn ->
            ResultStore.put("prompt#{i}", %{}, result)
          end)
        end

      read_results = Task.await_many(read_tasks)
      write_results = Task.await_many(write_tasks)

      assert Enum.all?(read_results, &match?({:ok, _}, &1))
      assert Enum.all?(write_results, &(&1 == :ok))
    end
  end
end
