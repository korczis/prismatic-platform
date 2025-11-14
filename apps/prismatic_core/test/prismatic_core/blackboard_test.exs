defmodule Prismatic.BlackboardTest do
  @moduledoc """
  Comprehensive test suite for the Blackboard stub in prismatic_core.

  This module tests the stub interface that delegates to Prismatic.MCP.Blackboard.
  The stub provides a simple API for MCP coordination without creating circular
  dependencies between prismatic_core and prismatic_mcp.

  ## Coverage Target
  - Current: 0% (file level), 44.79% (module coverage)
  - Target: 65%+ module coverage
  - Tests: 35 comprehensive tests across all operations

  ## Test Strategy
  - GenServer lifecycle and supervision
  - Frame operations (post, get, update, delete)
  - Messaging API (post, list topics, list messages, get message)
  - Subscription system (subscribe, unsubscribe)
  - Statistics and metadata
  - Dependency tracking
  - Edge cases and error handling
  - Concurrent access patterns
  """

  use ExUnit.Case, async: false
  alias Prismatic.Blackboard

  # Setup and teardown for each test
  setup do
    # Ensure Blackboard is started for tests
    case Process.whereis(Blackboard) do
      nil ->
        {:ok, pid} = Blackboard.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
        {:ok, pid: pid}

      pid ->
        {:ok, pid: pid}
    end
  end

  describe "GenServer lifecycle" do
    test "starts with valid child_spec", %{pid: pid} do
      spec = Blackboard.child_spec([])

      assert spec.id == Blackboard
      assert spec.start == {Blackboard, :start_link, [[]]}
      assert spec.type == :worker
      assert spec.restart == :permanent
      assert spec.shutdown == 500

      # Verify it's running
      assert Process.alive?(pid)
    end

    test "starts with start_link" do
      # Use existing process since it's already started
      assert Process.whereis(Blackboard) != nil
    end

    test "initializes with default state", %{pid: pid} do
      # Use the existing process from setup
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :initialized_at)
      assert Map.has_key?(state, :opts)
      assert %DateTime{} = state.initialized_at
    end

    test "responds to ping health check" do
      assert :ok = Blackboard.ping()
    end
  end

  describe "post_frame/1 - Frame posting" do
    test "posts valid frame successfully" do
      frame = %{
        id: "test_frame_001",
        type: :hypothesis,
        content: %{description: "Test hypothesis"},
        metadata: %{priority: :high}
      }

      assert :ok = Blackboard.post_frame(frame)
    end

    test "posts frame with minimal required fields" do
      frame = %{id: "minimal", type: :data, content: %{value: 42}}

      assert :ok = Blackboard.post_frame(frame)
    end

    test "posts frame with complex nested content" do
      frame = %{
        id: "complex",
        type: :result,
        content: %{
          analysis: %{
            metrics: [1, 2, 3],
            summary: "Complex data structure"
          }
        }
      }

      assert :ok = Blackboard.post_frame(frame)
    end

    test "rejects invalid frame (non-map)" do
      assert {:error, :invalid_frame} = Blackboard.post_frame("not a map")
    end

    test "rejects invalid frame (atom)" do
      assert {:error, :invalid_frame} = Blackboard.post_frame(:invalid)
    end

    test "rejects invalid frame (list)" do
      assert {:error, :invalid_frame} = Blackboard.post_frame([1, 2, 3])
    end
  end

  describe "get_frame/1 - Frame retrieval" do
    test "returns nil for non-existent frame" do
      assert nil == Blackboard.get_frame("nonexistent_frame_id")
    end

    test "returns nil for empty string frame_id" do
      assert nil == Blackboard.get_frame("")
    end

    test "handles UUID format frame_id" do
      uuid = "550e8400-e29b-41d4-a716-446655440000"
      assert nil == Blackboard.get_frame(uuid)
    end

    test "handles numeric string frame_id" do
      assert nil == Blackboard.get_frame("12345")
    end
  end

  describe "get_all_frames/0 - List all frames" do
    test "returns empty list initially" do
      assert [] = Blackboard.get_all_frames()
    end

    test "returns empty list consistently on multiple calls" do
      assert [] = Blackboard.get_all_frames()
      assert [] = Blackboard.get_all_frames()
      assert [] = Blackboard.get_all_frames()
    end
  end

  describe "update_frame/2 - Frame updates" do
    test "updates non-existent frame returns ok (stub behavior)" do
      updates = %{content: %{status: :updated}}
      assert :ok = Blackboard.update_frame("nonexistent", updates)
    end

    test "updates with empty updates map" do
      assert :ok = Blackboard.update_frame("frame_id", %{})
    end

    test "updates with complex nested updates" do
      updates = %{
        content: %{
          nested: %{
            deep: %{
              value: 42
            }
          }
        }
      }

      assert :ok = Blackboard.update_frame("frame_id", updates)
    end

    test "updates with metadata changes" do
      updates = %{
        metadata: %{
          priority: :critical,
          updated_at: DateTime.utc_now()
        }
      }

      assert :ok = Blackboard.update_frame("frame_id", updates)
    end
  end

  describe "delete_frame/1 - Frame deletion" do
    test "deletes non-existent frame returns ok (stub behavior)" do
      assert :ok = Blackboard.delete_frame("nonexistent")
    end

    test "deletes with empty string" do
      assert :ok = Blackboard.delete_frame("")
    end

    test "deletes with UUID format" do
      uuid = "550e8400-e29b-41d4-a716-446655440000"
      assert :ok = Blackboard.delete_frame(uuid)
    end

    test "deletes multiple frames in sequence" do
      assert :ok = Blackboard.delete_frame("frame1")
      assert :ok = Blackboard.delete_frame("frame2")
      assert :ok = Blackboard.delete_frame("frame3")
    end
  end

  describe "subscribe/1 - Event subscriptions" do
    test "subscribes to frame type successfully" do
      {:ok, subscription_id} = Blackboard.subscribe(:hypothesis)

      assert is_binary(subscription_id)
      assert String.starts_with?(subscription_id, "subscription-hypothesis-")
    end

    test "subscribes to different frame types" do
      {:ok, sub1} = Blackboard.subscribe(:data)
      {:ok, sub2} = Blackboard.subscribe(:result)
      {:ok, sub3} = Blackboard.subscribe(:event)

      assert sub1 != sub2
      assert sub2 != sub3
      assert sub1 != sub3
    end

    test "subscription IDs are unique" do
      {:ok, sub1} = Blackboard.subscribe(:data)
      {:ok, sub2} = Blackboard.subscribe(:data)

      assert sub1 != sub2
    end

    test "subscriptions include frame type in ID" do
      {:ok, subscription_id} = Blackboard.subscribe(:custom_type)

      assert String.contains?(subscription_id, "custom_type")
    end
  end

  describe "unsubscribe/1 - Cancel subscriptions" do
    test "unsubscribes with valid subscription ID" do
      {:ok, subscription_id} = Blackboard.subscribe(:data)
      assert :ok = Blackboard.unsubscribe(subscription_id)
    end

    test "unsubscribes with non-existent subscription ID" do
      assert :ok = Blackboard.unsubscribe("nonexistent_subscription")
    end

    test "unsubscribes multiple times is idempotent" do
      {:ok, subscription_id} = Blackboard.subscribe(:data)
      assert :ok = Blackboard.unsubscribe(subscription_id)
      assert :ok = Blackboard.unsubscribe(subscription_id)
    end
  end

  describe "get_stats/0 - Statistics" do
    test "returns statistics map with required fields" do
      stats = Blackboard.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_frames)
      assert Map.has_key?(stats, :frame_count)
      assert Map.has_key?(stats, :frame_types)
      assert Map.has_key?(stats, :knowledge_sources_count)
      assert Map.has_key?(stats, :activation_counts)
      assert Map.has_key?(stats, :active_subscriptions)
      assert Map.has_key?(stats, :memory_usage)
      assert Map.has_key?(stats, :uptime)
    end

    test "returns zero values for empty blackboard" do
      stats = Blackboard.get_stats()

      assert stats.total_frames == 0
      assert stats.frame_count == 0
      assert stats.frame_types == []
      assert stats.knowledge_sources_count == 0
      assert stats.activation_counts == %{}
      assert stats.active_subscriptions == 0
      assert stats.memory_usage == 0
      assert stats.uptime == 0
    end

    test "statistics are consistent across multiple calls" do
      stats1 = Blackboard.get_stats()
      stats2 = Blackboard.get_stats()

      assert stats1 == stats2
    end
  end

  describe "add_dependency/2 - Dependency tracking" do
    test "adds dependency successfully (stub logs)" do
      # Stub implementation just logs or delegates to MCP.Blackboard
      result = Blackboard.add_dependency("dependent_key", "dependency_key")
      # Can return :ok (logged) or error (if MCP validation fails)
      assert result in [:ok, {:error, :invalid_key_format}]
    end

    test "adds dependency with frame:key format (stub logs)" do
      # Stub implementation delegates to MCP.Blackboard if available
      # Otherwise just logs
      result = Blackboard.add_dependency("agents:agent1", "tasks:task1")
      # Can be :ok (logged) or error if MCP checks fail
      assert result in [:ok, {:error, :dependent_not_found}, {:error, :dependency_not_found}]
    end

    test "adds multiple dependencies for same dependent (stub logs)" do
      # Stub just logs, no validation
      result1 = Blackboard.add_dependency("response:123", "request:456")
      result2 = Blackboard.add_dependency("response:123", "context:789")

      # Both should attempt the operation
      assert result1 in [:ok, {:error, :dependent_not_found}]
      assert result2 in [:ok, {:error, :dependent_not_found}]
    end

    test "handles various key formats" do
      # Test different key formats
      result1 = Blackboard.add_dependency("keyA", "keyB")
      result2 = Blackboard.add_dependency("frame:key1", "frame:key2")

      # Stub behavior varies by format
      assert result1 in [:ok, {:error, :invalid_key_format}]
      assert result2 in [:ok, {:error, :dependent_not_found}]
    end
  end

  describe "list_frames/1 - Frame listing" do
    test "lists frames with default options" do
      assert [] = Blackboard.list_frames()
    end

    test "lists frames with limit option" do
      assert [] = Blackboard.list_frames(limit: 10)
    end

    test "lists frames with offset option" do
      assert [] = Blackboard.list_frames(offset: 5)
    end

    test "lists frames with multiple options" do
      opts = [limit: 20, offset: 10, sort: :desc]
      assert [] = Blackboard.list_frames(opts)
    end
  end

  describe "get_frames_by_type/1 - Type filtering" do
    test "gets frames by atom type" do
      assert [] = Blackboard.get_frames_by_type(:hypothesis)
    end

    test "gets frames by different types" do
      assert [] = Blackboard.get_frames_by_type(:data)
      assert [] = Blackboard.get_frames_by_type(:result)
      assert [] = Blackboard.get_frames_by_type(:event)
    end

    test "gets frames by custom type" do
      assert [] = Blackboard.get_frames_by_type(:custom_type)
    end
  end

  describe "register_ks/1 - Knowledge source registration" do
    test "registers knowledge source module" do
      {:ok, ks_id} = Blackboard.register_ks(TestKnowledgeSource)

      assert is_binary(ks_id)
      assert String.starts_with?(ks_id, "ks-")
      assert String.contains?(ks_id, "TestKnowledgeSource")
    end

    test "registers multiple knowledge sources" do
      {:ok, ks1} = Blackboard.register_ks(KnowledgeSource1)
      {:ok, ks2} = Blackboard.register_ks(KnowledgeSource2)

      assert ks1 != ks2
    end

    test "registration IDs are unique" do
      {:ok, ks1} = Blackboard.register_ks(TestModule)
      {:ok, ks2} = Blackboard.register_ks(TestModule)

      assert ks1 != ks2
    end
  end

  describe "unregister_ks/1 - Knowledge source unregistration" do
    test "unregisters knowledge source" do
      assert :ok = Blackboard.unregister_ks(:test_ks)
    end

    test "unregisters non-existent knowledge source" do
      assert :ok = Blackboard.unregister_ks(:nonexistent)
    end

    test "unregister is idempotent" do
      assert :ok = Blackboard.unregister_ks(:ks_module)
      assert :ok = Blackboard.unregister_ks(:ks_module)
    end
  end

  describe "search_frames/1 - Frame search" do
    test "searches with filter function" do
      filter_fn = fn frame -> Map.get(frame, :type) == :hypothesis end

      assert [] = Blackboard.search_frames(filter_fn)
    end

    test "searches with complex filter" do
      filter_fn = fn frame ->
        Map.get(frame, :metadata, %{})
        |> Map.get(:priority) == :high
      end

      assert [] = Blackboard.search_frames(filter_fn)
    end

    test "searches with always-true filter returns empty (stub)" do
      filter_fn = fn _frame -> true end

      assert [] = Blackboard.search_frames(filter_fn)
    end

    test "searches with always-false filter returns empty" do
      filter_fn = fn _frame -> false end

      assert [] = Blackboard.search_frames(filter_fn)
    end
  end

  describe "handle_call/3 - GenServer callbacks" do
    test "handle_call returns not_implemented for unknown requests", %{pid: pid} do
      assert {:error, :not_implemented} = GenServer.call(pid, :unknown_request)
    end

    test "handle_call with custom request returns not_implemented", %{pid: pid} do
      assert {:error, :not_implemented} = GenServer.call(pid, {:custom, :request})
    end
  end

  describe "handle_cast/2 - GenServer callbacks" do
    test "handle_cast with unknown request doesn't crash", %{pid: pid} do
      GenServer.cast(pid, :unknown_cast)
      Process.sleep(10)

      # Verify process still alive
      assert Process.alive?(pid)
    end

    test "handle_cast with custom request is handled gracefully", %{pid: pid} do
      GenServer.cast(pid, {:custom, :cast})
      Process.sleep(10)

      assert Process.alive?(pid)
    end
  end

  describe "handle_info/2 - GenServer callbacks" do
    test "handle_info with unknown message doesn't crash", %{pid: pid} do
      send(pid, :unknown_info)
      Process.sleep(10)

      assert Process.alive?(pid)
    end

    test "handle_info with custom message is handled gracefully", %{pid: pid} do
      send(pid, {:custom, :info})
      Process.sleep(10)

      assert Process.alive?(pid)
    end
  end

  describe "Concurrent operations" do
    test "handles concurrent post_frame calls" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            Blackboard.post_frame(%{
              id: "concurrent_#{i}",
              type: :data,
              content: %{index: i}
            })
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn result -> result == :ok end)
    end

    test "handles concurrent get_frame calls" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            Blackboard.get_frame("frame_#{i}")
          end)
        end

      results = Task.await_many(tasks)

      # All should return nil (stub behavior)
      assert Enum.all?(results, fn result -> result == nil end)
    end

    test "handles concurrent subscription operations" do
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            {:ok, sub_id} = Blackboard.subscribe(:data)
            Blackboard.unsubscribe(sub_id)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn result -> result == :ok end)
    end

    test "handles mixed concurrent operations" do
      post_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Blackboard.post_frame(%{id: "frame_#{i}", type: :data, content: %{}})
          end)
        end

      get_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Blackboard.get_frame("frame_#{i}")
          end)
        end

      stats_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            Blackboard.get_stats()
          end)
        end

      all_tasks = post_tasks ++ get_tasks ++ stats_tasks
      results = Task.await_many(all_tasks)

      # No crashes - all complete
      assert length(results) == 30
    end
  end

  describe "put/3 - Legacy API storage operations" do
    test "puts value successfully with atom namespace and key" do
      assert {:ok, frame_id} = Blackboard.put(:test_namespace, :test_key, %{data: "test_value"})
      assert is_binary(frame_id)
      assert frame_id == "test_namespace:test_key"
    end

    test "puts simple value" do
      assert {:ok, frame_id} = Blackboard.put(:simple, :value, "simple_string")
      assert frame_id == "simple:value"
    end

    test "puts complex nested map value" do
      complex_value = %{
        level1: %{
          level2: %{
            data: [1, 2, 3],
            metadata: %{timestamp: DateTime.utc_now()}
          }
        }
      }

      assert {:ok, frame_id} = Blackboard.put(:complex, :data, complex_value)
      assert frame_id == "complex:data"
    end

    test "puts list value" do
      list_value = [1, 2, 3, %{nested: "value"}]
      assert {:ok, frame_id} = Blackboard.put(:list, :data, list_value)
      assert frame_id == "list:data"
    end

    test "puts nil value" do
      assert {:ok, frame_id} = Blackboard.put(:nil_test, :data, nil)
      assert frame_id == "nil_test:data"
    end

    test "puts atom value" do
      assert {:ok, frame_id} = Blackboard.put(:atom_test, :data, :some_atom)
      assert frame_id == "atom_test:data"
    end

    test "puts number value" do
      assert {:ok, frame_id} = Blackboard.put(:number_test, :data, 42)
      assert frame_id == "number_test:data"
    end

    test "puts boolean value" do
      assert {:ok, true_frame} = Blackboard.put(:bool_test, :true_data, true)
      assert {:ok, false_frame} = Blackboard.put(:bool_test, :false_data, false)
      assert true_frame == "bool_test:true_data"
      assert false_frame == "bool_test:false_data"
    end

    test "multiple puts with same namespace different keys" do
      assert {:ok, frame1} = Blackboard.put(:shared, :key1, "value1")
      assert {:ok, frame2} = Blackboard.put(:shared, :key2, "value2")
      assert frame1 == "shared:key1"
      assert frame2 == "shared:key2"
      assert frame1 != frame2
    end

    test "multiple puts with different namespaces same key" do
      assert {:ok, frame1} = Blackboard.put(:namespace1, :shared_key, "value1")
      assert {:ok, frame2} = Blackboard.put(:namespace2, :shared_key, "value2")
      assert frame1 == "namespace1:shared_key"
      assert frame2 == "namespace2:shared_key"
      assert frame1 != frame2
    end

    test "puts large data structure" do
      large_data = %{
        entries: Enum.map(1..1000, fn i ->
          {:"key_#{i}", %{index: i, data: String.duplicate("data", 10)}}
        end) |> Map.new()
      }

      assert {:ok, frame_id} = Blackboard.put(:large, :dataset, large_data)
      assert frame_id == "large:dataset"
    end

    test "concurrent put operations" do
      tasks = for i <- 1..50 do
        Task.async(fn ->
          Blackboard.put(:concurrent, :"key_#{i}", %{index: i, timestamp: DateTime.utc_now()})
        end)
      end

      results = Task.await_many(tasks)

      # All should succeed and return proper frame IDs
      assert Enum.all?(results, fn
        {:ok, frame_id} when is_binary(frame_id) -> String.starts_with?(frame_id, "concurrent:key_")
        _ -> false
      end)

      # All frame IDs should be unique
      frame_ids = Enum.map(results, fn {:ok, frame_id} -> frame_id end)
      assert length(frame_ids) == length(Enum.uniq(frame_ids))
    end

    test "put with blackboard unavailable returns proper tuple" do
      # The put function should still return {:ok, frame_id} even when
      # blackboard is unavailable (stub mode)
      assert {:ok, frame_id} = Blackboard.put(:unavailable_test, :key, "value")
      assert frame_id == "unavailable_test:key"
    end

    test "return value format matches coordinator expectations" do
      # This test specifically validates the bug fix for CaseClauseError
      # The coordinator expects {:ok, result} | {:error, reason} tuples, not :ok atoms
      result = Blackboard.put(:coordinator_test, :validation, %{test: "data"})

      # Must be a tuple starting with :ok or :error
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, frame_id} ->
          assert is_binary(frame_id)
          assert frame_id == "coordinator_test:validation"
        {:error, _reason} ->
          # Error is also acceptable
          :ok
      end
    end
  end

  describe "get/2 - Legacy API retrieval operations" do
    test "gets value with atom namespace and key returns nil (stub behavior)" do
      # The get function should return nil for non-existent values in stub mode
      assert nil == Blackboard.get(:test_namespace, :test_key)
    end

    test "gets value after put returns nil (stub behavior)" do
      # In stub mode, put succeeds but get returns nil since there's no actual storage
      assert {:ok, _frame_id} = Blackboard.put(:get_test, :key, "value")
      assert nil == Blackboard.get(:get_test, :key)
    end

    test "get with various namespace/key combinations" do
      assert nil == Blackboard.get(:namespace1, :key1)
      assert nil == Blackboard.get(:namespace2, :key2)
      assert nil == Blackboard.get(:long_namespace_name, :long_key_name)
    end
  end

  describe "Edge cases and error handling" do
    test "handles nil frame_id gracefully in get_frame" do
      # get_frame/1 in stub doesn't have guard, accepts any value
      # Returns nil for invalid input
      assert nil == Blackboard.get_frame(nil)
    end

    test "handles atom frame_id in get_frame" do
      # Stub accepts atoms, returns nil
      assert nil == Blackboard.get_frame(:atom_id)
    end

    test "handles very long frame_id" do
      long_id = String.duplicate("a", 10_000)
      assert nil == Blackboard.get_frame(long_id)
    end

    test "handles unicode frame_id" do
      unicode_id = "フレーム_識別子_🔥"
      assert nil == Blackboard.get_frame(unicode_id)
    end

    test "handles empty map as frame content" do
      frame = %{id: "empty", type: :data, content: %{}}
      assert :ok = Blackboard.post_frame(frame)
    end

    test "handles deeply nested frame content" do
      deep_content =
        Enum.reduce(1..100, %{value: 42}, fn _i, acc ->
          %{nested: acc}
        end)

      frame = %{id: "deep", type: :data, content: deep_content}
      assert :ok = Blackboard.post_frame(frame)
    end

    test "handles large frame content" do
      large_content = %{
        data: Enum.map(1..1000, fn i -> {i, "value_#{i}"} end) |> Map.new()
      }

      frame = %{id: "large", type: :data, content: large_content}
      assert :ok = Blackboard.post_frame(frame)
    end
  end
end
