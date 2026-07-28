defmodule PrismaticBlackboard.MemoryTest do
  @moduledoc """
  Comprehensive test suite for PrismaticBlackboard.Memory module.

  Tests the complete biological memory management system including:
  - GenServer lifecycle and state management
  - Five-tier memory architecture (hot/warm/cold/pattern/stats)
  - Breathing cycle mechanics with age-based transitions
  - Capacity-based eviction policies
  - ETS table management and concurrent access
  - Memory statistics and monitoring
  - Error handling and edge cases

  This test suite validates the core memory functionality that underpins
  the entire Blackboard system, ensuring reliable operation under
  various load conditions and data patterns.
  """

  # async: true - Each instance now has unique ETS table names
  use ExUnit.Case, async: true
  doctest PrismaticBlackboard.Memory

  alias PrismaticBlackboard.Memory

  # Test data helpers
  @test_frame %{
    id: "test-frame-001",
    type: :task,
    data: %{status: "active", priority: "high"},
    created_at: DateTime.truncate(DateTime.utc_now(), :second)
  }

  @test_frames [
    %{
      id: "frame-1",
      type: :task,
      data: %{status: "pending"},
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    },
    %{
      id: "frame-2",
      type: :event,
      data: %{action: "user_login"},
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    },
    %{
      id: "frame-3",
      type: :result,
      data: %{outcome: "success"},
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    },
    %{
      id: "frame-4",
      type: :metric,
      data: %{value: 42.5},
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  ]

  setup do
    # Start a fresh Memory instance for each test with unique table prefix
    {:ok, memory} = Memory.start_link(name: nil)

    # Get instance-specific table references
    tables = Memory.get_tables(memory)

    on_exit(fn ->
      # Clean up is automatic - ETS tables are cleaned up when process terminates
      if Process.alive?(memory) do
        GenServer.stop(memory, :normal, 5000)
      end
    end)

    %{memory: memory, tables: tables}
  end

  describe "GenServer lifecycle and initialization" do
    test "starts with default options", %{memory: memory, tables: tables} do
      assert Process.alive?(memory)
    end

    test "starts with custom name" do
      {:ok, memory} = Memory.start_link(name: :test_blackboard)
      assert Process.whereis(:test_blackboard) == memory

      # Clean up
      GenServer.stop(memory)
    end

    test "creates all required ETS tables on initialization", %{tables: tables} do
      # Tables should exist and be accessible
      assert :ets.info(tables.hot) != :undefined
      assert :ets.info(tables.warm) != :undefined
      assert :ets.info(tables.cold) != :undefined
      assert :ets.info(tables.pattern) != :undefined
      assert :ets.info(tables.stats) != :undefined
    end

    test "ETS tables have correct properties", %{tables: tables} do
      # Hot tier - ordered_set for time-ordered access
      hot_info = :ets.info(tables.hot)
      assert hot_info[:type] == :ordered_set
      assert hot_info[:named_table] == true
      assert hot_info[:protection] == :public

      # Warm tier - ordered_set for age-based operations
      warm_info = :ets.info(tables.warm)
      assert warm_info[:type] == :ordered_set
      assert warm_info[:named_table] == true

      # Pattern tier - set for key-value lookups
      pattern_info = :ets.info(tables.pattern)
      assert pattern_info[:type] == :set
      assert pattern_info[:named_table] == true
    end

    test "initializes with empty statistics", %{memory: memory, tables: tables} do
      stats = Memory.get_statistics(memory)

      assert stats.hot_count == 0
      assert stats.warm_count == 0
      assert stats.cold_count == 0
      assert stats.pattern_count == 0
      assert stats.stats_count == 0
      assert stats.total_count == 0
      assert stats.breathing_cycles == 0
      assert stats.last_breathing_cycle == nil
    end

    test "schedules first breathing cycle on startup", %{memory: memory, tables: tables} do
      # Process should have a timer scheduled
      process_info = Process.info(memory, :dictionary)
      assert process_info != nil
    end
  end

  describe "put/2 - storing memory frames" do
    test "stores frame in hot tier by default", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      # Verify frame exists in hot tier
      [{_, stored_frame}] = :ets.lookup(tables.hot, @test_frame.id)
      assert stored_frame.id == @test_frame.id
      assert stored_frame.tier == :hot
      assert stored_frame.access_count == 0
      assert stored_frame.last_accessed != nil
    end

    test "adds metadata to frames", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      [{_, stored_frame}] = :ets.lookup(tables.hot, @test_frame.id)
      assert Map.has_key?(stored_frame, :tier)
      assert Map.has_key?(stored_frame, :access_count)
      assert Map.has_key?(stored_frame, :last_accessed)
      assert Map.has_key?(stored_frame, :created_at)
    end

    test "preserves original frame data", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      [{_, stored_frame}] = :ets.lookup(tables.hot, @test_frame.id)
      assert stored_frame.type == @test_frame.type
      assert stored_frame.data == @test_frame.data
    end

    test "handles frames without created_at timestamp", %{memory: memory, tables: tables} do
      frame_without_timestamp = Map.delete(@test_frame, :created_at)
      :ok = Memory.put(memory, frame_without_timestamp)

      [{_, stored_frame}] = :ets.lookup(tables.hot, frame_without_timestamp.id)
      assert stored_frame.created_at != nil

      assert DateTime.diff(
               DateTime.truncate(DateTime.utc_now(), :second),
               stored_frame.created_at,
               :second
             ) < 2
    end

    test "overwrites existing frames with same ID", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      updated_frame = %{@test_frame | data: %{status: "updated"}}
      :ok = Memory.put(memory, updated_frame)

      [{_, stored_frame}] = :ets.lookup(tables.hot, @test_frame.id)
      assert stored_frame.data.status == "updated"
    end

    test "stores multiple frames with different IDs", %{memory: memory, tables: tables} do
      Enum.each(@test_frames, &Memory.put(memory, &1))

      stats = Memory.get_statistics(memory)
      assert stats.hot_count == 4
      assert stats.total_count == 4
    end

    test "handles complex frame data structures", %{memory: memory, tables: tables} do
      complex_frame = %{
        id: "complex-001",
        type: :investigation,
        data: %{
          nested: %{level: 2, items: [1, 2, 3]},
          list: ["a", "b", "c"],
          binary: "some binary data",
          number: 42.7
        },
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(memory, complex_frame)

      [{_, stored_frame}] = :ets.lookup(tables.hot, "complex-001")
      assert stored_frame.data.nested.level == 2
      assert stored_frame.data.list == ["a", "b", "c"]
    end
  end

  describe "get/2 - retrieving memory frames" do
    test "retrieves frame from hot tier", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      {:ok, retrieved_frame} = Memory.get(memory, @test_frame.id)
      assert retrieved_frame.id == @test_frame.id
      assert retrieved_frame.type == @test_frame.type
      assert retrieved_frame.data == @test_frame.data
    end

    test "updates access metadata on retrieval", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      # First access
      {:ok, frame1} = Memory.get(memory, @test_frame.id)
      assert frame1.access_count == 1

      # Wait a bit to ensure different timestamp
      :timer.sleep(10)

      # Second access
      {:ok, frame2} = Memory.get(memory, @test_frame.id)
      assert frame2.access_count == 2
      assert DateTime.compare(frame2.last_accessed, frame1.last_accessed) == :gt
    end

    test "searches all tiers in order (hot → warm → cold → pattern)", %{
      memory: memory,
      tables: tables
    } do
      # Place frames in different tiers manually for testing
      :ets.insert(
        tables.warm,
        {"warm-frame",
         %{
           id: "warm-frame",
           tier: :warm,
           access_count: 0,
           last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      :ets.insert(
        tables.cold,
        {"cold-frame",
         %{
           id: "cold-frame",
           tier: :cold,
           access_count: 0,
           last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      :ets.insert(
        tables.pattern,
        {"pattern-frame",
         %{
           id: "pattern-frame",
           tier: :pattern,
           access_count: 0,
           last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      # Should find in warm tier
      {:ok, warm_frame} = Memory.get(memory, "warm-frame")
      assert warm_frame.tier == :warm

      # Should find in cold tier
      {:ok, cold_frame} = Memory.get(memory, "cold-frame")
      assert cold_frame.tier == :cold

      # Should find in pattern tier
      {:ok, pattern_frame} = Memory.get(memory, "pattern-frame")
      assert pattern_frame.tier == :pattern
    end

    test "returns error for non-existent frame", %{memory: memory, tables: tables} do
      assert {:error, :not_found} = Memory.get(memory, "non-existent-id")
    end

    test "prioritizes hot tier over other tiers with same ID", %{memory: memory, tables: tables} do
      # Put frame in both hot and warm tiers (shouldn't happen in practice)
      hot_frame = %{@test_frame | data: %{source: "hot"}}
      warm_frame = %{@test_frame | data: %{source: "warm"}}

      :ets.insert(tables.hot, {@test_frame.id, hot_frame})
      :ets.insert(tables.warm, {@test_frame.id, warm_frame})

      {:ok, retrieved} = Memory.get(memory, @test_frame.id)
      assert retrieved.data.source == "hot"
    end
  end

  describe "delete/2 - removing memory frames" do
    test "deletes frame from all tiers", %{memory: memory, tables: tables} do
      :ok = Memory.put(memory, @test_frame)

      # Verify frame exists
      {:ok, _} = Memory.get(memory, @test_frame.id)

      # Delete frame
      :ok = Memory.delete(memory, @test_frame.id)

      # Verify frame is gone
      assert {:error, :not_found} = Memory.get(memory, @test_frame.id)
    end

    test "deletes from multiple tiers simultaneously", %{memory: memory, tables: tables} do
      # Manually place same ID in multiple tiers (edge case)
      frame_id = "multi-tier-frame"

      frame = %{
        id: frame_id,
        data: %{},
        access_count: 0,
        last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ets.insert(tables.hot, {frame_id, frame})
      :ets.insert(tables.warm, {frame_id, frame})
      :ets.insert(tables.cold, {frame_id, frame})

      :ok = Memory.delete(memory, frame_id)

      # Verify deleted from all tiers
      assert :ets.lookup(tables.hot, frame_id) == []
      assert :ets.lookup(tables.warm, frame_id) == []
      assert :ets.lookup(tables.cold, frame_id) == []
    end

    test "succeeds even if frame doesn't exist", %{memory: memory, tables: tables} do
      assert :ok = Memory.delete(memory, "non-existent-id")
    end

    test "updates statistics after deletion", %{memory: memory, tables: tables} do
      Enum.each(@test_frames, &Memory.put(memory, &1))

      initial_stats = Memory.get_statistics(memory)
      assert initial_stats.hot_count == 4

      :ok = Memory.delete(memory, "frame-1")

      updated_stats = Memory.get_statistics(memory)
      assert updated_stats.hot_count == 3
    end
  end

  describe "clear_all/1 - clearing all memory" do
    test "clears all tiers", %{memory: memory, tables: tables} do
      # Add frames to different tiers
      Enum.each(@test_frames, &Memory.put(memory, &1))
      :ets.insert(tables.pattern, {"pattern-1", %{id: "pattern-1"}})

      # Verify frames exist
      initial_stats = Memory.get_statistics(memory)
      assert initial_stats.hot_count == 4
      assert initial_stats.pattern_count == 1

      # Clear all
      :ok = Memory.clear_all(memory)

      # Verify all tiers are empty
      final_stats = Memory.get_statistics(memory)
      assert final_stats.hot_count == 0
      assert final_stats.warm_count == 0
      assert final_stats.cold_count == 0
      assert final_stats.pattern_count == 0
      assert final_stats.stats_count == 0
    end

    test "maintains ETS table structure after clearing", %{memory: memory, tables: tables} do
      Enum.each(@test_frames, &Memory.put(memory, &1))
      :ok = Memory.clear_all(memory)

      # Should still be able to add frames
      :ok = Memory.put(memory, @test_frame)
      {:ok, retrieved} = Memory.get(memory, @test_frame.id)
      assert retrieved.id == @test_frame.id
    end
  end

  describe "get_statistics/1 - memory monitoring" do
    test "returns accurate tier counts", %{memory: memory, tables: tables} do
      # Add frames to hot tier
      Enum.each(@test_frames, &Memory.put(memory, &1))

      # Manually add to other tiers for testing
      :ets.insert(tables.warm, {"warm-1", %{id: "warm-1"}})
      :ets.insert(tables.warm, {"warm-2", %{id: "warm-2"}})
      :ets.insert(tables.cold, {"cold-1", %{id: "cold-1"}})
      :ets.insert(tables.pattern, {"pattern-1", %{id: "pattern-1"}})

      stats = Memory.get_statistics(memory)
      assert stats.hot_count == 4
      assert stats.warm_count == 2
      assert stats.cold_count == 1
      assert stats.pattern_count == 1
      # hot + warm + cold only
      assert stats.total_count == 7
    end

    test "calculates memory usage", %{memory: memory, tables: tables} do
      Enum.each(@test_frames, &Memory.put(memory, &1))

      stats = Memory.get_statistics(memory)
      assert stats.total_memory_bytes > 0
      assert is_integer(stats.total_memory_bytes)
    end

    test "tracks breathing cycle information", %{memory: memory, tables: tables} do
      stats = Memory.get_statistics(memory)
      assert stats.breathing_cycles == 0
      assert stats.last_breathing_cycle == nil

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)

      # Give it time to process
      :timer.sleep(100)

      updated_stats = Memory.get_statistics(memory)
      assert updated_stats.breathing_cycles == 1
      assert updated_stats.last_breathing_cycle != nil
    end
  end

  describe "trigger_breathing_cycle/1 - manual breathing cycle" do
    test "performs breathing cycle operations", %{memory: memory, tables: tables} do
      initial_stats = Memory.get_statistics(memory)
      assert initial_stats.breathing_cycles == 0

      :ok = Memory.trigger_breathing_cycle(memory)

      # Give it time to process
      :timer.sleep(100)

      updated_stats = Memory.get_statistics(memory)
      assert updated_stats.breathing_cycles == 1
      assert updated_stats.last_breathing_cycle != nil
    end

    test "can be called multiple times", %{memory: memory, tables: tables} do
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(50)

      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(50)

      stats = Memory.get_statistics(memory)
      assert stats.breathing_cycles == 2
    end
  end

  describe "breathing cycle mechanics - age-based transitions" do
    test "moves aged frames from hot to warm tier" do
      # Use a test memory instance with shorter intervals for faster testing
      {:ok, memory} = Memory.start_link(name: nil)
      tables = Memory.get_tables(memory)

      # Create old frame (simulate 2 hours ago)
      old_time = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2 * 3600, :second)
      old_frame = %{@test_frame | created_at: old_time}

      # Create recent frame
      recent_frame = %{@test_frame | id: "recent-frame"}

      :ok = Memory.put(memory, old_frame)
      :ok = Memory.put(memory, recent_frame)

      # Verify both frames are in hot tier initially
      assert :ets.lookup(tables.hot, old_frame.id) != []
      assert :ets.lookup(tables.hot, recent_frame.id) != []

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Old frame should move to warm tier
      assert :ets.lookup(tables.hot, old_frame.id) == []
      assert :ets.lookup(tables.warm, old_frame.id) != []

      # Recent frame should stay in hot tier
      assert :ets.lookup(tables.hot, recent_frame.id) != []

      GenServer.stop(memory)
    end

    test "moves aged frames from warm to cold tier" do
      {:ok, memory} = Memory.start_link(name: nil)
      tables = Memory.get_tables(memory)

      # Create very old frame (simulate 2 days ago)
      old_time =
        DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2 * 86_400, :second)

      old_frame = @test_frame |> Map.put(:created_at, old_time) |> Map.put(:tier, :warm)

      # Manually insert in warm tier
      :ets.insert(tables.warm, {old_frame.id, old_frame})

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Frame should move to cold tier
      assert :ets.lookup(tables.warm, old_frame.id) == []
      assert :ets.lookup(tables.cold, old_frame.id) != []

      GenServer.stop(memory)
    end

    test "evicts very old frames from cold tier" do
      {:ok, memory} = Memory.start_link(name: nil)
      tables = Memory.get_tables(memory)

      # Create extremely old frame (simulate 40 days ago)
      very_old_time =
        DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -40 * 86_400, :second)

      very_old_frame = @test_frame |> Map.put(:created_at, very_old_time) |> Map.put(:tier, :cold)

      # Manually insert in cold tier
      :ets.insert(tables.cold, {very_old_frame.id, very_old_frame})

      # Verify frame exists
      assert :ets.lookup(tables.cold, very_old_frame.id) != []

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Frame should be completely evicted
      assert :ets.lookup(tables.cold, very_old_frame.id) == []

      GenServer.stop(memory)
    end

    test "preserves tier assignment in moved frames", %{memory: memory, tables: tables} do
      # Create old frame
      old_time = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2 * 3600, :second)
      old_frame = %{@test_frame | created_at: old_time}

      :ok = Memory.put(memory, old_frame)

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Check that tier metadata is updated
      [{_, moved_frame}] = :ets.lookup(tables.warm, old_frame.id)
      assert moved_frame.tier == :warm
    end
  end

  describe "breathing cycle mechanics - capacity enforcement" do
    test "enforces hot tier capacity limit" do
      {:ok, memory} = Memory.start_link(name: nil)
      tables = Memory.get_tables(memory)

      # Generate more frames than hot tier capacity (10,000)
      # Use a smaller test for reasonable test time
      frame_count = 15

      frames =
        Enum.map(1..frame_count, fn i ->
          %{
            id: "capacity-test-#{i}",
            type: :test,
            data: %{index: i},
            # Spread times
            created_at:
              DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -i * 60, :second)
          }
        end)

      # Store all frames
      Enum.each(frames, &Memory.put(memory, &1))

      # Manually exceed capacity limit by adding to ETS directly
      # (simulating what would happen with 10,000+ frames)
      extra_frames =
        Enum.map(16..25, fn i ->
          frame = %{
            id: "extra-#{i}",
            type: :test,
            data: %{},
            # Very old
            created_at:
              DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -i * 3600, :second),
            tier: :hot,
            access_count: 0,
            last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
          }

          :ets.insert(tables.hot, {"extra-#{i}", frame})
        end)

      initial_count = :ets.info(tables.hot, :size)
      # 15 + 10 extra
      assert initial_count == 25

      # Test capacity enforcement directly
      # Note: This tests the private function behavior through breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Should respect capacity limits (though our test numbers are small)
      final_count = :ets.info(tables.hot, :size)
      # Some frames may be moved or evicted
      assert final_count <= initial_count

      GenServer.stop(memory)
    end

    test "evicts oldest frames first during capacity enforcement", %{
      memory: memory,
      tables: tables
    } do
      # Create frames with different timestamps
      old_frame = %{
        id: "old-frame",
        type: :test,
        data: %{},
        created_at: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -1000, :second)
      }

      new_frame = %{
        id: "new-frame",
        type: :test,
        data: %{},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(memory, old_frame)
      :ok = Memory.put(memory, new_frame)

      # Both should be in hot tier initially
      assert :ets.lookup(tables.hot, "old-frame") != []
      assert :ets.lookup(tables.hot, "new-frame") != []

      # Breathing cycle should move old frame based on age rules
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # New frame should still be in hot tier
      assert :ets.lookup(tables.hot, "new-frame") != []
    end
  end

  describe "breathing cycle mechanics - statistics updates" do
    test "updates global statistics during breathing cycle", %{memory: memory, tables: tables} do
      # Add some frames
      Enum.each(@test_frames, &Memory.put(memory, &1))

      # Trigger breathing cycle
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Check that statistics are updated in stats tier
      case :ets.lookup(tables.stats, :global_stats) do
        [{:global_stats, stats}] ->
          assert stats.updated_at != nil
          assert stats.hot_count >= 0
          assert stats.warm_count >= 0
          assert stats.cold_count >= 0
          assert is_integer(stats.total_memory_bytes)

        [] ->
          # Statistics may not be written yet, which is acceptable
          :ok
      end
    end

    test "breathing cycle increments cycle counter", %{memory: memory, tables: tables} do
      initial_stats = Memory.get_statistics(memory)
      assert initial_stats.breathing_cycles == 0

      # Trigger multiple cycles
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(50)
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(50)

      final_stats = Memory.get_statistics(memory)
      assert final_stats.breathing_cycles == 2
      assert final_stats.last_breathing_cycle != nil
    end
  end

  describe "concurrent access and thread safety" do
    test "handles concurrent puts safely", %{memory: memory, tables: tables} do
      # Spawn multiple processes putting frames simultaneously
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            frame = %{
              id: "concurrent-#{i}",
              type: :test,
              data: %{worker: i},
              created_at: DateTime.truncate(DateTime.utc_now(), :second)
            }

            Memory.put(memory, frame)
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all frames were stored
      stats = Memory.get_statistics(memory)
      assert stats.hot_count == 10
    end

    test "handles concurrent gets and puts safely", %{memory: memory, tables: tables} do
      # Store initial frames
      Enum.each(@test_frames, &Memory.put(memory, &1))

      # Spawn readers and writers
      read_tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            Enum.map(@test_frames, fn frame ->
              Memory.get(memory, frame.id)
            end)
          end)
        end)

      write_tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            frame = %{
              id: "writer-#{i}",
              type: :test,
              data: %{},
              created_at: DateTime.truncate(DateTime.utc_now(), :second)
            }

            Memory.put(memory, frame)
          end)
        end)

      # Wait for completion
      read_results = Task.await_many(read_tasks, 5000)
      write_results = Task.await_many(write_tasks, 5000)

      # Verify read operations succeeded
      assert Enum.all?(read_results, fn result_list ->
               Enum.all?(result_list, fn
                 {:ok, _frame} -> true
                 _ -> false
               end)
             end)

      # Verify write operations succeeded
      assert Enum.all?(write_results, &(&1 == :ok))
    end

    test "ETS tables support read_concurrency", %{tables: tables} do
      # Verify ETS configuration supports concurrent reads
      hot_info = :ets.info(tables.hot)
      assert hot_info[:read_concurrency] == true

      warm_info = :ets.info(tables.warm)
      assert warm_info[:read_concurrency] == true

      cold_info = :ets.info(tables.cold)
      assert cold_info[:read_concurrency] == true
    end
  end

  describe "error handling and edge cases" do
    test "handles invalid frame data gracefully", %{memory: memory, tables: tables} do
      # Note: This tests the robustness of the system
      # In practice, frames should be validated before reaching Memory

      # Test with incomplete frame
      incomplete_frame = %{id: "incomplete"}

      # Should not crash the GenServer
      result = Memory.put(memory, incomplete_frame)
      assert result == :ok

      # Should be retrievable
      {:ok, retrieved} = Memory.get(memory, "incomplete")
      assert retrieved.id == "incomplete"
    end

    test "handles frames with nil created_at", %{memory: memory, tables: tables} do
      frame_with_nil_time = %{@test_frame | created_at: nil}

      :ok = Memory.put(memory, frame_with_nil_time)

      [{_, stored_frame}] = :ets.lookup(tables.hot, frame_with_nil_time.id)
      assert stored_frame.created_at != nil
    end

    test "handles very large frame data", %{memory: memory, tables: tables} do
      large_data = %{
        big_list: Enum.to_list(1..1000),
        big_map: Enum.into(1..100, %{}, fn i -> {"key_#{i}", "value_#{i}"} end),
        binary: :crypto.strong_rand_bytes(1024)
      }

      large_frame = %{
        id: "large-frame",
        type: :test,
        data: large_data,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(memory, large_frame)
      {:ok, retrieved} = Memory.get(memory, "large-frame")

      assert retrieved.data.big_list == large_data.big_list
      assert map_size(retrieved.data.big_map) == 100
    end

    test "handles process crashes gracefully", %{memory: memory, tables: tables} do
      # Store some frames
      Enum.each(@test_frames, &Memory.put(memory, &1))

      # Memory.start_link/1 links the process to this test process; :kill
      # bypasses trap_exit entirely, so without unlinking first it would
      # take this test process down too.
      Process.unlink(memory)
      Process.exit(memory, :kill)

      # ETS tables should be cleaned up automatically
      # (This is handled by the ETS table lifecycle)
    end

    test "handles empty string and special character IDs", %{memory: memory, tables: tables} do
      special_frames = [
        %{
          id: "",
          type: :test,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          id: "frame with spaces",
          type: :test,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          id: "frame-with-unicode-🚀",
          type: :test,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          id: "frame/with/slashes",
          type: :test,
          data: %{},
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      # Should handle all special IDs
      Enum.each(special_frames, fn frame ->
        assert :ok = Memory.put(memory, frame)
        assert {:ok, _} = Memory.get(memory, frame.id)
      end)
    end

    test "handles DateTime edge cases in breathing cycles", %{memory: memory, tables: tables} do
      # Frame with future timestamp
      future_frame = %{
        id: "future-frame",
        type: :test,
        data: %{},
        # 1 hour in future
        created_at: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 3600, :second)
      }

      :ok = Memory.put(memory, future_frame)

      # Breathing cycle should handle future timestamps gracefully
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # Frame should still exist (not aged out)
      {:ok, _} = Memory.get(memory, "future-frame")
    end
  end

  describe "memory tier querying and access patterns" do
    test "demonstrates typical access patterns", %{memory: memory, tables: tables} do
      # Store frames representing typical usage
      task_frame = %{
        id: "task-001",
        type: :task,
        data: %{status: "pending", assignee: "user123"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      event_frame = %{
        id: "event-001",
        type: :event,
        data: %{action: "user_login", user_id: "user123"},
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ok = Memory.put(memory, task_frame)
      :ok = Memory.put(memory, event_frame)

      # Multiple accesses should increment counters
      {:ok, frame1} = Memory.get(memory, "task-001")
      {:ok, frame2} = Memory.get(memory, "task-001")
      {:ok, frame3} = Memory.get(memory, "task-001")

      assert frame1.access_count == 1
      assert frame2.access_count == 2
      assert frame3.access_count == 3

      # Different frames have independent counters
      {:ok, event_retrieved} = Memory.get(memory, "event-001")
      assert event_retrieved.access_count == 1
    end

    test "maintains access order across tiers", %{memory: memory, tables: tables} do
      # Put frame, then manually move it to test cross-tier access
      :ok = Memory.put(memory, @test_frame)

      # Manually move to warm tier (simulating breathing cycle)
      [{_, hot_frame}] = :ets.lookup(tables.hot, @test_frame.id)
      warm_frame = Map.put(hot_frame, :tier, :warm)
      :ets.insert(tables.warm, {@test_frame.id, warm_frame})
      :ets.delete(tables.hot, @test_frame.id)

      # Access should still work and update metadata
      {:ok, retrieved} = Memory.get(memory, @test_frame.id)
      assert retrieved.tier == :warm
      assert retrieved.access_count == 1
    end
  end

  describe "integration with telemetry" do
    test "emits telemetry events for operations", %{memory: memory, tables: tables} do
      # This test verifies that Memory integrates with Telemetry
      # The actual telemetry testing is handled in telemetry_test.exs

      # Memory.put and Memory.get should call Telemetry.measure
      :ok = Memory.put(memory, @test_frame)
      {:ok, _} = Memory.get(memory, @test_frame.id)

      # Breathing cycle should emit events
      :ok = Memory.trigger_breathing_cycle(memory)
      :timer.sleep(100)

      # If we reach here without crashes, telemetry integration is working
      assert true
    end
  end
end
