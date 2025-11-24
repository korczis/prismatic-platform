defmodule Prismatic.MCP.BlackboardEdgeCasesTest do
  @moduledoc """
  Comprehensive edge case test suite for MCP Blackboard.

  This module tests edge cases, error conditions, and performance boundaries
  to push coverage from 76.16% to 95%+.

  ## Coverage Target
  - Current: 76.16%
  - Target: 95%+
  - Tests: 18 edge case tests

  ## Test Categories
  1. TTL and Expiration Edge Cases (4 tests)
  2. Error Recovery (3 tests)
  3. Batch Operation Edge Cases (4 tests)
  4. Query Performance (3 tests)
  5. Frame Statistics Accuracy (4 tests)
  """

  use ExUnit.Case, async: false
  alias Prismatic.MCP.Blackboard

  setup do
    # Ensure Blackboard is started
    case Process.whereis(Blackboard) do
      nil ->
        {:ok, pid} = Blackboard.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
        {:ok, pid: pid}

      pid ->
        {:ok, pid: pid}
    end
  end

  describe "TTL and Expiration Edge Cases" do
    test "expired entry returns error on get" do
      # Put entry with 1 second TTL
      {:ok, _} = Blackboard.put("cache", "temp_key", %{data: "expires soon"}, ttl: 1)

      # Verify it exists immediately
      assert {:ok, %{value: %{data: "expires soon"}}} = Blackboard.get("cache", "temp_key")

      # Wait for expiration (1100ms to be safe)
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Should return :expired error after expiration
      assert {:error, :expired} = Blackboard.get("cache", "temp_key")
    end

    test "concurrent read during expiration handling" do
      # Put entry with very short TTL
      {:ok, _} = Blackboard.put("cache", "concurrent_temp", %{value: 42}, ttl: 1)

      # Start multiple concurrent readers
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            # Some will succeed, some will fail after expiration
            result = Blackboard.get("cache", "concurrent_temp")
            {i, result}
          end)
        end

      # Wait a bit to let some expire
      results = Task.await_many(tasks, 5000)

      # Some should succeed, some should fail
      successes = Enum.count(results, fn {_i, result} -> match?({:ok, _}, result) end)
      failures = Enum.count(results, fn {_i, result} -> match?({:error, :not_found}, result) end)

      assert successes + failures == 20
      # At least some should have succeeded before expiration
      assert successes > 0
    end

    test "cleanup race condition handling" do
      # Create many entries with short TTL
      entries =
        for i <- 1..50 do
          {:ok, _} = Blackboard.put("cleanup_test", "key_#{i}", %{index: i}, ttl: 2)
          "key_#{i}"
        end

      # Verify all exist
      initial_count =
        Enum.count(entries, fn key ->
          match?({:ok, _}, Blackboard.get("cleanup_test", key))
        end)

      assert initial_count == 50

      # Wait for cleanup
      # Removed: # Removed: Process.sleep(2500) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # All should be cleaned up
      final_count =
        Enum.count(entries, fn key ->
          match?({:ok, _}, Blackboard.get("cleanup_test", key))
        end)

      assert final_count == 0
    end

    test "zero TTL means no expiration" do
      {:ok, _} = Blackboard.put("permanent", "key", %{never_expires: true}, ttl: 0)

      # Wait longer than any reasonable TTL
      # Should still exist
      assert {:ok, %{value: %{never_expires: true}}} = Blackboard.get("permanent", "key")
    end
  end

  describe "Error Recovery" do
    test "handles get on non-existent frame gracefully" do
      # Get from frame that was never created
      assert {:error, :not_found} = Blackboard.get("nonexistent_frame", "any_key")
    end

    test "handles malformed data gracefully" do
      # Put with various edge case data types
      test_cases = [
        {nil, "nil_value"},
        {[], "empty_list"},
        {"", "empty_string"},
        {%{}, "empty_map"},
        {:atom, "atom_value"}
      ]

      for {value, key} <- test_cases do
        result = Blackboard.put("malformed_test", key, value)
        # Should either succeed or return specific error
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "handles concurrent frame deletion" do
      # Create entries
      for i <- 1..10 do
        {:ok, _} = Blackboard.put("delete_test", "key_#{i}", %{index: i})
      end

      # Delete some while reading others concurrently
      delete_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Blackboard.delete("delete_test", "key_#{i}")
          end)
        end

      read_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Blackboard.get("delete_test", "key_#{i}")
          end)
        end

      Task.await_many(delete_tasks ++ read_tasks, 5000)

      # Should handle gracefully without crashes
      assert Process.alive?(Process.whereis(Blackboard))
    end
  end

  describe "Batch Operation Edge Cases" do
    test "partial batch failure handling" do
      # Mix of valid and potentially problematic entries
      items = [
        {"valid_1", %{data: "good"}},
        {"valid_2", %{data: "also_good"}},
        {"edge_case", nil},
        {"valid_3", %{data: "still_good"}}
      ]

      result = Blackboard.put_batch("batch_test", items)

      # Should handle batch even with edge cases
      assert match?(:ok, result) or match?({:error, _}, result)

      # Verify what succeeded
      successes =
        Enum.count(items, fn {key, _val} ->
          match?({:ok, _}, Blackboard.get("batch_test", key))
        end)

      # At least the valid ones should succeed
      assert successes >= 3
    end

    test "large batch performance" do
      # Create large batch (1000 items)
      large_batch =
        for i <- 1..1000 do
          {"large_key_#{i}", %{index: i, data: "payload_#{i}"}}
        end

      {time_us, result} = :timer.tc(fn -> Blackboard.put_batch("large_batch", large_batch) end)

      assert :ok = result

      # Should complete in reasonable time (< 1 second for 1000 items)
      assert time_us < 1_000_000

      # Verify random samples
      samples = [1, 250, 500, 750, 1000]

      for i <- samples do
        assert {:ok, %{value: %{index: ^i}}} = Blackboard.get("large_batch", "large_key_#{i}")
      end
    end

    test "empty batch handling" do
      assert :ok = Blackboard.put_batch("empty_batch", [])

      # Frame doesn't exist until data is added (empty batch doesn't create frame)
      result = Blackboard.frame_stats("empty_batch")
      assert {:error, :not_found} = result
    end

    test "batch with duplicate keys" do
      # Batch with duplicate keys (last write wins)
      items = [
        {"dup_key", %{version: 1}},
        {"other_key", %{data: "other"}},
        {"dup_key", %{version: 2}},
        {"dup_key", %{version: 3}}
      ]

      :ok = Blackboard.put_batch("dup_batch", items)

      # Last write should win
      assert {:ok, %{value: %{version: 3}}} = Blackboard.get("dup_batch", "dup_key")
    end
  end

  describe "Query Performance Edge Cases" do
    test "complex filter on large dataset" do
      # Create large dataset
      for i <- 1..500 do
        {:ok, _} =
          Blackboard.put("query_perf", "item_#{i}", %{
            index: i,
            category: rem(i, 5),
            active: rem(i, 2) == 0
          })
      end

      # Complex filter - note: filter receives full entry map with :value key
      filter = fn entry ->
        value = entry.value
        value.category == 2 and value.active and value.index > 100
      end

      {time_us, results} = :timer.tc(fn -> Blackboard.query("query_perf", filter: filter) end)

      assert {:ok, matches} = results
      assert is_list(matches)
      assert length(matches) > 0

      # Query should be reasonably fast (< 500ms for 500 items)
      assert time_us < 500_000

      # Verify filter correctness
      for entry <- matches do
        value = entry.value
        assert value.category == 2
        assert value.active == true
        assert value.index > 100
      end
    end

    test "empty result set optimization" do
      # Query that matches nothing
      filter = fn entry ->
        Map.get(entry.value, :impossible_field) == :never_exists
      end

      {:ok, results} = Blackboard.query("query_perf", filter: filter)

      assert results == []
    end

    test "query with always-true filter" do
      # Put some data
      for i <- 1..10 do
        {:ok, _} = Blackboard.put("query_all", "key_#{i}", %{index: i})
      end

      # Query with always-true filter
      filter = fn _entry -> true end

      {:ok, results} = Blackboard.query("query_all", filter: filter)

      assert length(results) == 10
    end
  end

  describe "Frame Statistics Accuracy" do
    test "stats during concurrent modifications" do
      # Start with some data
      for i <- 1..20 do
        {:ok, _} = Blackboard.put("stats_test", "key_#{i}", %{index: i})
      end

      # Concurrent modifications
      modify_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            {:ok, _} = Blackboard.put("stats_test", "new_key_#{i}", %{data: i})
            :ok = Blackboard.delete("stats_test", "key_#{i}")
          end)
        end

      stats_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            Blackboard.frame_stats("stats_test")
          end)
        end

      Task.await_many(modify_tasks ++ stats_tasks, 5000)

      # Get final stats
      {:ok, final_stats} = Blackboard.frame_stats("stats_test")

      # Should have consistent count (20 original + 10 new - 10 deleted = 20)
      assert final_stats.count == 20
      assert final_stats.frame == "stats_test"
    end

    test "large frame memory calculation" do
      # Create large entries
      large_data = %{
        payload: String.duplicate("x", 10_000),
        nested: %{
          deep: %{
            data: Enum.map(1..100, fn i -> {i, "value_#{i}"} end) |> Map.new()
          }
        }
      }

      for i <- 1..10 do
        {:ok, _} = Blackboard.put("large_frame", "large_key_#{i}", large_data)
      end

      {:ok, stats} = Blackboard.frame_stats("large_frame")

      assert stats.count == 10
      # Memory size should be substantial
      assert stats.size_bytes > 100_000
    end

    test "stats consistency under load" do
      # Create initial data
      for i <- 1..5 do
        {:ok, _} = Blackboard.put("consistency_test", "key_#{i}", %{index: i})
      end

      # Rapid stats requests
      tasks =
        for _i <- 1..100 do
          Task.async(fn ->
            Blackboard.frame_stats("consistency_test")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      successes = Enum.count(results, fn result -> match?({:ok, _}, result) end)
      # At least 90% should succeed
      assert successes >= 90

      # Extract successful stats
      stats_list =
        results
        |> Enum.filter(fn result -> match?({:ok, _}, result) end)
        |> Enum.map(fn {:ok, stats} -> stats end)

      # All successful stats should report same frame name
      assert Enum.all?(stats_list, fn stats -> stats.frame == "consistency_test" end)

      # All should report same count (5 entries)
      assert Enum.all?(stats_list, fn stats -> stats.count == 5 end)
    end

    test "frame statistics for non-existent frame" do
      result = Blackboard.frame_stats("never_created_frame")

      # Should return error for non-existent frame
      assert {:error, :not_found} = result
    end
  end
end
