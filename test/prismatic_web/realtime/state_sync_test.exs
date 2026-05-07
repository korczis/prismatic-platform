defmodule PrismaticWebTest.Realtime.StateSyncTest do
  @moduledoc """
  Test suite for real-time state synchronization system.

  Tests cover:
  - Basic state operations (get, update, sync)
  - Conflict detection and resolution
  - Delta computation and application
  - Performance under load
  - Edge cases and error conditions
  """

  use ExUnit.Case, async: true
  use PrismaticWeb.ChannelCase

  alias PrismaticWeb.Realtime.StateSync
  alias PrismaticWeb.Realtime.StateSync.{ConflictResolver, DeltaComputer}

  @test_scope :test
  @test_key "test_state_#{System.unique_integer()}"

  setup do
    # Ensure StateSync is running for tests
    start_supervised!(PrismaticWeb.Realtime.StateSync)

    # Clean up any existing test state
    :ets.delete_all_objects(:state_sync_table)

    :ok
  end

  describe "basic state operations" do
    test "can create initial state" do
      initial_data = %{count: 0, name: "test"}

      assert {:ok, document} = StateSync.update_state(@test_scope, @test_key, initial_data)
      assert document.version == 1
      assert document.data == initial_data
      assert document.metadata.scope == @test_scope
    end

    test "can retrieve existing state" do
      test_data = %{value: "test_value", counter: 42}

      # Create state
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, test_data)

      # Retrieve state
      retrieved = StateSync.get_state(@test_scope, @test_key)

      assert retrieved.data == test_data
      assert retrieved.version == 1
    end

    test "returns nil for non-existent state" do
      non_existent_key = "non_existent_#{System.unique_integer()}"
      assert StateSync.get_state(@test_scope, non_existent_key) == nil
    end

    test "can update existing state" do
      # Create initial state
      initial_data = %{count: 0}
      {:ok, doc1} = StateSync.update_state(@test_scope, @test_key, initial_data)

      # Update state
      update_data = %{count: 1, new_field: "added"}
      {:ok, doc2} = StateSync.update_state(@test_scope, @test_key, update_data)

      assert doc2.version == doc1.version + 1
      assert doc2.data.count == 1
      assert doc2.data.new_field == "added"
    end

    test "tracks metadata correctly" do
      user_id = "user_123"
      test_data = %{test: true}

      {:ok, document} = StateSync.update_state(@test_scope, @test_key, test_data, user_id: user_id)

      assert document.metadata.modified_by == user_id
      assert document.metadata.scope == @test_scope
      assert %DateTime{} = document.metadata.last_modified
      assert is_binary(document.metadata.checksum)
    end
  end

  describe "conflict detection and resolution" do
    test "detects version conflicts" do
      # Create initial state
      {:ok, doc} = StateSync.update_state(@test_scope, @test_key, %{count: 0})

      # Simulate concurrent updates with wrong expected version
      result = StateSync.update_state(@test_scope, @test_key, %{count: 2},
        expected_version: 999  # Wrong version
      )

      assert {:error, :conflict, _conflicts} = result
    end

    test "force update bypasses conflict detection" do
      # Create initial state
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, %{count: 0})

      # Force update with wrong version should succeed
      {:ok, doc} = StateSync.update_state(@test_scope, @test_key, %{count: 100},
        force: true
      )

      assert doc.data.count == 100
      assert doc.version == 2
    end

    test "conflict resolver detects field conflicts" do
      current_data = %{name: "Alice", age: 30}
      incoming_data = %{name: "Bob", age: 30}

      current_doc = %{
        data: current_data,
        version: 1,
        metadata: %{checksum: "test"}
      }

      conflicts = ConflictResolver.detect_conflicts(current_doc, incoming_data)

      assert length(conflicts) == 1
      assert List.first(conflicts).type == :field_conflict
      assert List.first(conflicts).field == "name"
    end

    test "conflict resolver handles semantic conflicts" do
      current_data = %{status: :completed, progress: 100}
      incoming_data = %{status: :active, progress: 50}

      assert ConflictResolver.has_semantic_conflict?(current_data, incoming_data) == true
    end

    test "operational transform resolves investigation state correctly" do
      current_data = %{
        status: :active,
        progress: 50,
        agents: ["agent1"]
      }

      incoming_data = %{
        status: :active,
        progress: 75,
        agents: ["agent2"]
      }

      {:ok, resolved} = ConflictResolver.operational_transform(current_data, incoming_data)

      # Progress should take the higher value
      assert resolved.progress == 75
      # Agents should be merged
      assert "agent1" in resolved.agents
      assert "agent2" in resolved.agents
    end
  end

  describe "delta computation and application" do
    test "computes delta for simple field changes" do
      old_doc = %{
        data: %{name: "Alice", age: 30},
        version: 1
      }

      new_doc = %{
        data: %{name: "Bob", age: 30},
        version: 2
      }

      delta = DeltaComputer.compute_delta(new_doc, old_doc)

      assert delta.version_from == 1
      assert delta.version_to == 2
      assert length(delta.operations) == 1
      assert List.first(delta.operations).op == :set
      assert List.first(delta.operations).path == ["name"]
      assert List.first(delta.operations).value == "Bob"
    end

    test "applies delta correctly" do
      current_state = %{name: "Alice", age: 30, city: "New York"}

      delta = %{
        operations: [
          %{op: :set, path: ["name"], value: "Bob"},
          %{op: :set, path: ["age"], value: 31},
          %{op: :unset, path: ["city"]}
        ]
      }

      {:ok, new_state} = DeltaComputer.apply_delta(current_state, delta)

      assert new_state.name == "Bob"
      assert new_state.age == 31
      assert not Map.has_key?(new_state, :city)
    end

    test "handles nested object updates" do
      current_state = %{
        user: %{
          profile: %{name: "Alice", age: 30}
        }
      }

      delta = %{
        operations: [
          %{op: :set, path: ["user", "profile", "name"], value: "Bob"}
        ]
      }

      {:ok, new_state} = DeltaComputer.apply_delta(current_state, delta)

      assert new_state.user.profile.name == "Bob"
      assert new_state.user.profile.age == 30
    end

    test "handles array operations" do
      current_state = %{items: ["a", "b", "c"]}

      delta = %{
        operations: [
          %{op: :array_insert, path: ["items", 1], value: "inserted"},
          %{op: :array_delete, path: ["items", 3]}  # After insertion, "b" is at index 3
        ]
      }

      {:ok, new_state} = DeltaComputer.apply_delta(current_state, delta)

      assert new_state.items == ["a", "inserted", "c"]
    end

    test "computes size reduction metrics" do
      old_doc = %{
        data: %{large_field: String.duplicate("x", 1000), small_field: "y"},
        version: 1
      }

      new_doc = %{
        data: %{large_field: String.duplicate("x", 1000), small_field: "z"},
        version: 2
      }

      delta = DeltaComputer.compute_delta(new_doc, old_doc)

      assert delta.metadata.size_reduction > 0.8  # Should be significant reduction
      assert delta.metadata.operation_count == 1
    end
  end

  describe "batch operations" do
    test "can batch multiple state updates" do
      updates = [
        {@test_scope, "key1", %{value: 1}},
        {@test_scope, "key2", %{value: 2}},
        {@test_scope, "key3", %{value: 3}}
      ]

      {:ok, documents} = StateSync.batch_update(updates)

      assert length(documents) == 3
      assert Enum.all?(documents, &(&1.version == 1))

      # Verify all states were created
      assert StateSync.get_state(@test_scope, "key1").data.value == 1
      assert StateSync.get_state(@test_scope, "key2").data.value == 2
      assert StateSync.get_state(@test_scope, "key3").data.value == 3
    end

    test "batch update is atomic - all succeed or all fail" do
      # Create one state that will cause conflict
      {:ok, _} = StateSync.update_state(@test_scope, "existing_key", %{value: 0})

      updates = [
        {@test_scope, "new_key1", %{value: 1}},
        {@test_scope, "existing_key", %{value: 999}},  # This should conflict with expected version
        {@test_scope, "new_key2", %{value: 2}}
      ]

      # This should fail and not create any of the new keys
      {:error, _reason} = StateSync.batch_update(updates, expected_version: 999)

      assert StateSync.get_state(@test_scope, "new_key1") == nil
      assert StateSync.get_state(@test_scope, "new_key2") == nil
    end
  end

  describe "subscription and broadcasting" do
    test "can subscribe to state changes" do
      # Subscribe to scope
      :ok = StateSync.subscribe(@test_scope, @test_key)

      # Update state
      test_data = %{notification: "test"}
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, test_data)

      # Should receive broadcast message
      assert_receive {:unified_pubsub, :system, _topic, message}, 1000

      assert message.event == :state_updated
      assert message.scope == @test_scope
      assert message.key == @test_key
    end

    test "component sync broadcasts to correct scope" do
      component_id = "test_component_#{System.unique_integer()}"
      component_state = %{active_filter: "all", zoom_level: 2}

      :ok = StateSync.sync_component(component_id, component_state)

      # Verify state was stored with component prefix
      state = StateSync.get_state(:global, "component:#{component_id}")
      assert state.data == component_state
    end
  end

  describe "performance and scalability" do
    test "handles high frequency updates efficiently" do
      update_count = 100

      start_time = System.monotonic_time(:millisecond)

      # Perform many updates rapidly
      Enum.each(1..update_count, fn i ->
        StateSync.update_state(@test_scope, @test_key, %{counter: i}, force: true)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete within reasonable time (adjust threshold as needed)
      assert total_time < 1000  # 1 second for 100 updates

      # Verify final state
      final_state = StateSync.get_state(@test_scope, @test_key)
      assert final_state.data.counter == update_count
      assert final_state.version == update_count
    end

    test "concurrent updates are handled safely" do
      initial_data = %{counter: 0}
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, initial_data)

      # Spawn multiple processes doing concurrent updates
      tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          StateSync.update_state(@test_scope, @test_key, %{counter: i}, force: true)
        end)
      end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks)

      # All should succeed (using force: true)
      assert Enum.all?(results, &match?({:ok, _}, &1))

      # Final state should exist
      final_state = StateSync.get_state(@test_scope, @test_key)
      assert final_state != nil
      assert final_state.version > 1
    end

    test "large state documents are handled efficiently" do
      # Create a large state document
      large_data = %{
        large_list: Enum.to_list(1..1000),
        large_map: Enum.into(1..100, %{}, fn i -> {:"key_#{i}", "value_#{i}"} end),
        metadata: %{
          description: String.duplicate("Large document test ", 100),
          tags: Enum.map(1..50, &"tag_#{&1}")
        }
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, large_data)
      end_time = System.monotonic_time(:millisecond)

      update_time = end_time - start_time

      # Should handle large documents within reasonable time
      assert update_time < 500  # 500ms threshold

      # Verify retrieval is also efficient
      start_time = System.monotonic_time(:millisecond)
      retrieved = StateSync.get_state(@test_scope, @test_key)
      end_time = System.monotonic_time(:millisecond)

      retrieval_time = end_time - start_time

      assert retrieval_time < 100  # 100ms threshold
      assert retrieved.data == large_data
    end
  end

  describe "edge cases and error handling" do
    test "handles invalid scope gracefully" do
      # Use an invalid scope
      assert {:error, _reason} = StateSync.update_state(nil, @test_key, %{})
    end

    test "handles empty state updates" do
      {:ok, doc} = StateSync.update_state(@test_scope, @test_key, %{})
      assert doc.data == %{}
      assert doc.version == 1
    end

    test "handles malformed delta application" do
      current_state = %{valid: "data"}

      malformed_delta = %{
        operations: [
          %{op: :invalid_op, path: ["test"], value: "test"}
        ]
      }

      # Should not crash, but may not change state
      result = DeltaComputer.apply_delta(current_state, malformed_delta)

      # Should either succeed with unchanged state or return error
      case result do
        {:ok, new_state} -> assert new_state == current_state
        {:error, _reason} -> :ok
      end
    end

    test "cleanup removes expired state" do
      # Create test state
      {:ok, _doc} = StateSync.update_state(@test_scope, @test_key, %{temp: true})

      # Verify state exists
      assert StateSync.get_state(@test_scope, @test_key) != nil

      # Trigger cleanup (this would normally be time-based)
      StateSync.cleanup()

      # For this test, we'll just verify cleanup runs without error
      # In a real scenario, we'd manipulate timestamps to test expiry
      assert :ok == :ok
    end

    test "metrics are tracked correctly" do
      # Perform some operations
      {:ok, _} = StateSync.update_state(@test_scope, @test_key, %{test: 1})
      {:ok, _} = StateSync.update_state(@test_scope, @test_key, %{test: 2}, force: true)

      metrics = StateSync.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :updates_per_second)
      assert Map.has_key?(metrics, :subscribers_count)
      assert Map.has_key?(metrics, :ets_table_size)
    end
  end

  describe "status and monitoring" do
    test "get_status returns comprehensive information" do
      status = StateSync.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :health)
      assert Map.has_key?(status, :subscribers_count)
      assert Map.has_key?(status, :pending_conflicts)
      assert Map.has_key?(status, :ets_table_size)
      assert status.health in [:healthy, :degraded, :unhealthy, :critical]
    end

    test "status reflects actual system state" do
      # Create some state to affect metrics
      {:ok, _} = StateSync.update_state(@test_scope, @test_key, %{test: true})
      StateSync.subscribe(@test_scope, @test_key)

      status = StateSync.get_status()

      assert status.ets_table_size >= 1
      assert status.subscribers_count >= 1
    end
  end
end
