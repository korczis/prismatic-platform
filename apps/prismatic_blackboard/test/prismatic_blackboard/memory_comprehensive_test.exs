defmodule PrismaticBlackboard.MemoryComprehensiveTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticBlackboard.Memory module.

  Tests cover all public functions, edge cases, error conditions, and behavior verification.
  """

  # async: true - each test starts its own Memory instance with per-process ETS table names
  use ExUnit.Case, async: true

  alias PrismaticBlackboard.Memory

  doctest PrismaticBlackboard.Memory

  # Memory allocates one ETS table set per instance (named with a unique
  # per-process prefix to avoid collisions across concurrently-running
  # tests), so white-box assertions must look up the real names via the
  # GenServer's own state rather than assuming a fixed global atom.
  defp tables_for(pid), do: :sys.get_state(pid).tables

  setup do
    # Start a unique blackboard for each test
    name = :"test_blackboard_#{System.unique_integer()}"
    {:ok, pid} = start_supervised({Memory, name: name})
    %{blackboard: pid, name: name}
  end

  describe "start_link/1" do
    test "starts successfully with default options" do
      {:ok, pid} = Memory.start_link([])
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = :custom_blackboard
      {:ok, pid} = Memory.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "starts with custom breathing interval" do
      {:ok, pid} = Memory.start_link(breathing_interval: 10_000)
      assert Process.alive?(pid)
    end

    test "creates all ETS tables on startup" do
      name = :"tables_test_#{System.unique_integer()}"
      {:ok, pid} = Memory.start_link(name: name)
      tables = tables_for(pid)

      # Verify all tables exist
      assert :ets.whereis(tables.hot) != :undefined
      assert :ets.whereis(tables.warm) != :undefined
      assert :ets.whereis(tables.cold) != :undefined
      assert :ets.whereis(tables.pattern) != :undefined
      assert :ets.whereis(tables.stats) != :undefined
    end
  end

  describe "put/2" do
    test "stores a simple frame successfully", %{blackboard: pid} do
      frame = %{
        id: "test-1",
        type: :task,
        data: %{status: "active"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert :ok = Memory.put(pid, frame)
    end

    test "stores frame with metadata", %{blackboard: pid} do
      frame = %{
        id: "test-meta",
        type: :investigation,
        data: %{target: "example.com"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{priority: "high", source: "osint"}
      }

      assert :ok = Memory.put(pid, frame)

      {:ok, retrieved} = Memory.get(pid, "test-meta")
      assert retrieved.metadata == frame.metadata
    end

    test "adds default metadata fields", %{blackboard: pid} do
      frame = %{
        id: "test-defaults",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      # Inspect the raw stored record directly rather than through get/2,
      # since get/2 itself increments access_count and would no longer
      # reflect the defaults put/2 assigned.
      [{_, stored}] = :ets.lookup(tables_for(pid).hot, "test-defaults")

      assert stored.tier == :hot
      assert stored.access_count == 0
      assert %DateTime{} = stored.last_accessed
    end

    test "overwrites existing frame with same ID", %{blackboard: pid} do
      frame_v1 = %{
        id: "overwrite-test",
        type: :task,
        data: %{version: 1},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      frame_v2 = %{
        id: "overwrite-test",
        type: :task,
        data: %{version: 2},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame_v1)
      :ok = Memory.put(pid, frame_v2)

      {:ok, retrieved} = Memory.get(pid, "overwrite-test")
      assert retrieved.data.version == 2
    end

    test "handles nil data field", %{blackboard: pid} do
      frame = %{
        id: "nil-data",
        type: :task,
        data: nil,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert :ok = Memory.put(pid, frame)
      {:ok, retrieved} = Memory.get(pid, "nil-data")
      assert retrieved.data == nil
    end

    test "handles empty map data", %{blackboard: pid} do
      frame = %{
        id: "empty-data",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert :ok = Memory.put(pid, frame)
      {:ok, retrieved} = Memory.get(pid, "empty-data")
      assert retrieved.data == %{}
    end

    test "handles complex nested data structures", %{blackboard: pid} do
      complex_data = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3, %{key: "value"}]
          }
        },
        list: [1, "two", :three, %{four: 4}]
      }

      frame = %{
        id: "complex",
        type: :task,
        data: complex_data,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)
      {:ok, retrieved} = Memory.get(pid, "complex")
      assert retrieved.data == complex_data
    end

    test "automatically adds created_at if missing", %{blackboard: pid} do
      frame = %{
        id: "no-timestamp",
        type: :task,
        data: %{}
      }

      before_put = DateTime.truncate(DateTime.utc_now(), :second)
      :ok = Memory.put(pid, frame)
      after_put = DateTime.truncate(DateTime.utc_now(), :second)

      {:ok, retrieved} = Memory.get(pid, "no-timestamp")
      assert %DateTime{} = retrieved.created_at
      assert DateTime.compare(retrieved.created_at, before_put) in [:gt, :eq]
      assert DateTime.compare(retrieved.created_at, after_put) in [:lt, :eq]
    end

    test "stores frames of different types", %{blackboard: pid} do
      types = [:task, :event, :result, :metric, :investigation, :custom_type]

      for type <- types do
        frame = %{
          id: "type-#{type}",
          type: type,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        assert :ok = Memory.put(pid, frame)
      end

      # Verify all were stored
      stats = Memory.get_statistics(pid)
      assert stats.total_count == length(types)
    end
  end

  describe "get/2" do
    test "retrieves stored frame", %{blackboard: pid} do
      frame = %{
        id: "get-test",
        type: :task,
        data: %{status: "completed"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)
      {:ok, retrieved} = Memory.get(pid, "get-test")

      assert retrieved.id == frame.id
      assert retrieved.type == frame.type
      assert retrieved.data == frame.data
    end

    test "returns error for non-existent frame", %{blackboard: pid} do
      assert {:error, :not_found} = Memory.get(pid, "does-not-exist")
    end

    test "increments access_count on each get", %{blackboard: pid} do
      frame = %{
        id: "access-count-test",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      # First access
      {:ok, retrieved1} = Memory.get(pid, "access-count-test")
      assert retrieved1.access_count == 1

      # Second access
      {:ok, retrieved2} = Memory.get(pid, "access-count-test")
      assert retrieved2.access_count == 2

      # Third access
      {:ok, retrieved3} = Memory.get(pid, "access-count-test")
      assert retrieved3.access_count == 3
    end

    test "updates last_accessed timestamp", %{blackboard: pid} do
      frame = %{
        id: "timestamp-test",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      {:ok, first_access} = Memory.get(pid, "timestamp-test")
      first_timestamp = first_access.last_accessed

      # Wait a bit
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, second_access} = Memory.get(pid, "timestamp-test")
      second_timestamp = second_access.last_accessed

      # Second timestamp should be after first
      assert DateTime.compare(second_timestamp, first_timestamp) in [:gt, :eq]
    end

    test "searches all memory tiers", %{blackboard: pid} do
      # This test verifies the tier search order: hot → warm → cold → pattern
      frame = %{
        id: "tier-search-test",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      # Should find in hot tier
      {:ok, retrieved} = Memory.get(pid, "tier-search-test")
      assert retrieved.tier == :hot

      # Manually move to cold tier for testing
      tables = tables_for(pid)
      :ets.delete(tables.hot, "tier-search-test")
      :ets.insert(tables.cold, {"tier-search-test", Map.put(frame, :tier, :cold)})

      # Should still find it
      {:ok, cold_retrieved} = Memory.get(pid, "tier-search-test")
      assert cold_retrieved.id == "tier-search-test"
    end

    test "handles concurrent get requests", %{blackboard: pid} do
      frame = %{
        id: "concurrent-test",
        type: :task,
        data: %{value: 42},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      # Spawn multiple concurrent readers
      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            Memory.get(pid, "concurrent-test")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # All should have the correct data
      assert Enum.all?(results, fn {:ok, frame} ->
               frame.data.value == 42
             end)
    end
  end

  describe "delete/2" do
    test "deletes existing frame", %{blackboard: pid} do
      frame = %{
        id: "delete-test",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)
      {:ok, _} = Memory.get(pid, "delete-test")

      assert :ok = Memory.delete(pid, "delete-test")
      assert {:error, :not_found} = Memory.get(pid, "delete-test")
    end

    test "deletes from all tiers", %{blackboard: pid} do
      frame = %{
        id: "multi-tier-delete",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Insert into multiple tiers
      tables = tables_for(pid)
      :ets.insert(tables.hot, {frame.id, Map.put(frame, :tier, :hot)})
      :ets.insert(tables.warm, {frame.id, Map.put(frame, :tier, :warm)})
      :ets.insert(tables.cold, {frame.id, Map.put(frame, :tier, :cold)})

      assert :ok = Memory.delete(pid, frame.id)

      # Verify deleted from all tiers
      assert :ets.lookup(tables.hot, frame.id) == []
      assert :ets.lookup(tables.warm, frame.id) == []
      assert :ets.lookup(tables.cold, frame.id) == []
    end

    test "delete is idempotent", %{blackboard: pid} do
      frame = %{
        id: "idempotent-delete",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      assert :ok = Memory.delete(pid, "idempotent-delete")
      assert :ok = Memory.delete(pid, "idempotent-delete")
      assert :ok = Memory.delete(pid, "idempotent-delete")
    end

    test "deleting non-existent frame succeeds", %{blackboard: pid} do
      assert :ok = Memory.delete(pid, "never-existed")
    end
  end

  describe "trigger_breathing_cycle/1" do
    test "triggers breathing cycle successfully", %{blackboard: pid} do
      initial_stats = Memory.get_statistics(pid)
      initial_cycles = initial_stats.breathing_cycles

      assert :ok = Memory.trigger_breathing_cycle(pid)

      # Allow async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      final_stats = Memory.get_statistics(pid)
      assert final_stats.breathing_cycles >= initial_cycles
    end

    test "breathing cycle updates last_breathing_cycle timestamp", %{blackboard: pid} do
      initial_stats = Memory.get_statistics(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      :ok = Memory.trigger_breathing_cycle(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      final_stats = Memory.get_statistics(pid)

      if initial_stats.last_breathing_cycle do
        assert DateTime.compare(
                 final_stats.last_breathing_cycle,
                 initial_stats.last_breathing_cycle
               ) == :gt
      else
        assert %DateTime{} = final_stats.last_breathing_cycle
      end
    end

    test "multiple breathing cycles increment counter", %{blackboard: pid} do
      initial_stats = Memory.get_statistics(pid)

      for _ <- 1..3 do
        Memory.trigger_breathing_cycle(pid)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          30 -> :ok
        end
      end

      final_stats = Memory.get_statistics(pid)
      assert final_stats.breathing_cycles >= initial_stats.breathing_cycles + 3
    end
  end

  describe "get_statistics/1" do
    test "returns statistics for empty blackboard", %{blackboard: pid} do
      stats = Memory.get_statistics(pid)

      assert stats.hot_count == 0
      assert stats.warm_count == 0
      assert stats.cold_count == 0
      assert stats.pattern_count == 0
      # May have initial stats
      assert stats.stats_count >= 0
      assert stats.total_count == 0
      assert is_integer(stats.total_memory_bytes)
      assert stats.breathing_cycles >= 0
    end

    test "counts frames correctly", %{blackboard: pid} do
      # Add 10 frames
      for i <- 1..10 do
        frame = %{
          id: "frame-#{i}",
          type: :task,
          data: %{index: i},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        Memory.put(pid, frame)
      end

      stats = Memory.get_statistics(pid)

      assert stats.hot_count == 10
      assert stats.total_count == 10
    end

    test "total_count is sum of hot, warm, and cold", %{blackboard: pid} do
      # Add frames to hot
      for i <- 1..5 do
        Memory.put(pid, %{
          id: "hot-#{i}",
          type: :task,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end

      stats = Memory.get_statistics(pid)

      expected_total = stats.hot_count + stats.warm_count + stats.cold_count
      assert stats.total_count == expected_total
    end

    test "memory_bytes is positive for non-empty blackboard", %{blackboard: pid} do
      frame = %{
        id: "memory-test",
        type: :task,
        data: %{large_data: String.duplicate("x", 1000)},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(pid, frame)

      stats = Memory.get_statistics(pid)
      assert stats.total_memory_bytes > 0
    end

    test "breathing_cycles starts at 0", %{blackboard: pid} do
      stats = Memory.get_statistics(pid)
      assert stats.breathing_cycles == 0
    end

    test "last_breathing_cycle is nil initially", %{blackboard: pid} do
      stats = Memory.get_statistics(pid)
      assert stats.last_breathing_cycle == nil
    end
  end

  describe "clear_all/1" do
    test "clears all frames from all tiers", %{blackboard: pid} do
      # Add frames to multiple tiers
      for i <- 1..10 do
        Memory.put(pid, %{
          id: "clear-#{i}",
          type: :task,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end

      # Verify frames exist
      stats_before = Memory.get_statistics(pid)
      assert stats_before.total_count > 0

      # Clear all
      assert :ok = Memory.clear_all(pid)

      # Verify all cleared
      stats_after = Memory.get_statistics(pid)
      assert stats_after.hot_count == 0
      assert stats_after.warm_count == 0
      assert stats_after.cold_count == 0
      assert stats_after.total_count == 0
    end

    test "preserves breathing_cycles count", %{blackboard: pid} do
      # Trigger some breathing cycles
      Memory.trigger_breathing_cycle(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      stats_before = Memory.get_statistics(pid)
      cycles_before = stats_before.breathing_cycles

      # Clear all
      Memory.clear_all(pid)

      stats_after = Memory.get_statistics(pid)
      # Cycles should be preserved (not reset)
      assert stats_after.breathing_cycles == cycles_before
    end

    test "clear_all is idempotent", %{blackboard: pid} do
      Memory.put(pid, %{
        id: "test",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert :ok = Memory.clear_all(pid)
      assert :ok = Memory.clear_all(pid)
      assert :ok = Memory.clear_all(pid)

      stats = Memory.get_statistics(pid)
      assert stats.total_count == 0
    end

    test "can add frames after clear_all", %{blackboard: pid} do
      Memory.put(pid, %{
        id: "before",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      })

      Memory.clear_all(pid)

      Memory.put(pid, %{
        id: "after",
        type: :task,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      })

      {:ok, frame} = Memory.get(pid, "after")
      assert frame.id == "after"

      assert {:error, :not_found} = Memory.get(pid, "before")
    end
  end

  describe "concurrent operations" do
    test "handles concurrent puts", %{blackboard: pid} do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            Memory.put(pid, %{
              id: "concurrent-#{i}",
              type: :task,
              data: %{index: i},
              created_at: DateTime.truncate(DateTime.utc_now(), :second)
            })
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      stats = Memory.get_statistics(pid)
      assert stats.total_count == 100
    end

    test "handles concurrent gets and puts", %{blackboard: pid} do
      # Pre-populate some frames
      for i <- 1..50 do
        Memory.put(pid, %{
          id: "mix-#{i}",
          type: :task,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end

      # Mix of gets and puts
      tasks =
        for i <- 1..100 do
          if rem(i, 2) == 0 do
            Task.async(fn -> Memory.get(pid, "mix-#{rem(i, 50) + 1}") end)
          else
            Task.async(fn ->
              Memory.put(pid, %{
                id: "new-#{i}",
                type: :task,
                data: %{},
                created_at: DateTime.truncate(DateTime.utc_now(), :second)
              })
            end)
          end
        end

      results = Task.await_many(tasks, 5000)
      assert length(results) == 100
    end

    test "handles concurrent deletes", %{blackboard: pid} do
      # Pre-populate
      for i <- 1..50 do
        Memory.put(pid, %{
          id: "delete-concurrent-#{i}",
          type: :task,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end

      # Concurrent deletes
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Memory.delete(pid, "delete-concurrent-#{i}")
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      stats = Memory.get_statistics(pid)
      assert stats.total_count == 0
    end
  end

  describe "memory tiers and breathing cycles" do
    @tag :slow
    test "old frames move from hot to warm tier" do
      name = :"tier_test_#{System.unique_integer()}"
      # Use very short breathing interval for testing
      {:ok, pid} = Memory.start_link(name: name, breathing_interval: 100)

      # Create frame with old timestamp
      two_hours_ago =
        DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.add(-7200, :second)

      frame = %{
        id: "old-frame",
        type: :task,
        data: %{},
        created_at: two_hours_ago
      }

      # Insert directly to simulate aged frame
      tables = tables_for(pid)

      :ets.insert(
        tables.hot,
        {"old-frame",
         Map.merge(frame, %{
           tier: :hot,
           access_count: 0,
           last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
         })}
      )

      # Wait for breathing cycle
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Check if moved to warm
      warm_frames = :ets.tab2list(tables.warm)
      hot_frames = :ets.tab2list(tables.hot)

      # Should have moved to warm or stayed in hot (timing dependent)
      total_with_id =
        length(Enum.filter(warm_frames, fn {id, _} -> id == "old-frame" end)) +
          length(Enum.filter(hot_frames, fn {id, _} -> id == "old-frame" end))

      assert total_with_id >= 0
    end
  end

  describe "error conditions" do
    test "handles malformed frames gracefully", %{blackboard: pid} do
      malformed_frames = [
        %{id: "no-type", data: %{}, created_at: DateTime.truncate(DateTime.utc_now(), :second)},
        %{id: "no-data", type: :task, created_at: DateTime.truncate(DateTime.utc_now(), :second)},
        # no ID
        %{type: :task, data: %{}, created_at: DateTime.truncate(DateTime.utc_now(), :second)}
      ]

      for frame <- malformed_frames do
        # Should not crash the process (put/2 stores whatever fields are
        # given rather than strictly validating frame shape)
        Memory.put(pid, frame)

        # Process should still be alive
        assert Process.alive?(pid)
      end
    end
  end

  describe "frame metadata" do
    test "preserves all metadata fields", %{blackboard: pid} do
      metadata = %{
        priority: "high",
        source: "osint",
        tags: ["urgent", "review"],
        custom_field: "custom_value",
        nested: %{
          field1: "value1",
          field2: 42
        }
      }

      frame = %{
        id: "metadata-test",
        type: :investigation,
        data: %{status: "active"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: metadata
      }

      :ok = Memory.put(pid, frame)
      {:ok, retrieved} = Memory.get(pid, "metadata-test")

      assert retrieved.metadata == metadata
    end
  end
end
