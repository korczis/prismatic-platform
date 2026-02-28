defmodule Prismatic.NanoPubSubMemorySafetyTest do
  @moduledoc """
  Tests for NanoPubSub memory safety features:
  - TTL-based cleanup for large payloads
  - Queue size limits with automatic eviction
  - Telemetry emission for memory cleanup events
  """
  use ExUnit.Case, async: false

  alias Prismatic.NanoPubSub

  # Test constants matching module internals
  @large_payloads :nano_pubsub_large_payloads

  setup do
    # NanoPubSub is started by the application, ensure it's running
    case Process.whereis(NanoPubSub) do
      nil ->
        {:ok, _pid} = NanoPubSub.start_link([])

      _pid ->
        :ok
    end

    :ok
  end

  describe "large payload TTL cleanup" do
    test "cleanup removes expired payloads from ETS directly" do
      # Store payload directly in ETS with old timestamp (simulating orphaned payload)
      old_timestamp = System.monotonic_time(:millisecond) - :timer.minutes(20)
      ref = "test_expired_ref_#{System.unique_integer([:positive])}"

      :ets.insert(@large_payloads, {ref, {%{data: "old"}, old_timestamp}})

      # Verify it's there
      assert [{^ref, _}] = :ets.lookup(@large_payloads, ref)

      # Trigger cleanup manually by sending the cleanup message
      send(Process.whereis(NanoPubSub), :cleanup_memory)

      # Wait for cleanup
      Process.sleep(100)

      # Should be deleted (TTL exceeded)
      assert [] = :ets.lookup(@large_payloads, ref)
    end

    test "cleanup preserves non-expired payloads in ETS" do
      # Store payload with current timestamp
      current_timestamp = System.monotonic_time(:millisecond)
      ref = "test_fresh_ref_#{System.unique_integer([:positive])}"

      :ets.insert(@large_payloads, {ref, {%{data: "fresh"}, current_timestamp}})

      # Trigger cleanup
      send(Process.whereis(NanoPubSub), :cleanup_memory)

      # Wait for cleanup
      Process.sleep(100)

      # Should still be there
      assert [{^ref, _}] = :ets.lookup(@large_payloads, ref)

      # Cleanup manually
      :ets.delete(@large_payloads, ref)
    end

    test "get_large_payload retrieves payload correctly" do
      # Insert payload directly
      ref = "test_retrieve_ref_#{System.unique_integer([:positive])}"
      payload = %{data: "test payload"}
      timestamp = System.monotonic_time(:millisecond)

      :ets.insert(@large_payloads, {ref, {payload, timestamp}})

      # Retrieve payload
      assert {:ok, retrieved_payload} = NanoPubSub.get_large_payload(ref)
      assert retrieved_payload == payload

      # Should be deleted after retrieval (one-time access)
      assert {:error, :not_found} = NanoPubSub.get_large_payload(ref)
    end

    test "get_large_payload returns error for non-existent ref" do
      assert {:error, :not_found} = NanoPubSub.get_large_payload("nonexistent_ref")
    end
  end

  describe "queue size limits" do
    test "queue_depths returns all priorities" do
      depths = NanoPubSub.queue_depths()

      assert is_map(depths)
      assert Map.has_key?(depths, :critical)
      assert Map.has_key?(depths, :high)
      assert Map.has_key?(depths, :normal)
      assert Map.has_key?(depths, :low)
    end

    test "queue depths are non-negative integers" do
      depths = NanoPubSub.queue_depths()

      assert is_integer(depths.critical) and depths.critical >= 0
      assert is_integer(depths.high) and depths.high >= 0
      assert is_integer(depths.normal) and depths.normal >= 0
      assert is_integer(depths.low) and depths.low >= 0
    end
  end

  describe "memory cleanup telemetry" do
    test "emits telemetry on cleanup" do
      test_pid = self()

      :telemetry.attach(
        "memory-cleanup-test-#{System.unique_integer([:positive])}",
        [:prismatic, :nano_pubsub, :memory_cleanup],
        fn _event, measurements, _metadata, _config ->
          send(test_pid, {:cleanup_telemetry, measurements})
        end,
        nil
      )

      # Trigger cleanup
      send(Process.whereis(NanoPubSub), :cleanup_memory)

      # Should receive telemetry
      assert_receive {:cleanup_telemetry, %{orphan_payloads: _, evicted_messages: _}}, 500
    end

    test "telemetry includes orphan count when expired payloads exist" do
      test_pid = self()
      handler_id = "orphan-telemetry-test-#{System.unique_integer([:positive])}"

      # Add an expired payload
      old_timestamp = System.monotonic_time(:millisecond) - :timer.minutes(20)
      ref = "test_orphan_ref_#{System.unique_integer([:positive])}"
      :ets.insert(@large_payloads, {ref, {%{data: "orphan"}, old_timestamp}})

      :telemetry.attach(
        handler_id,
        [:prismatic, :nano_pubsub, :memory_cleanup],
        fn _event, measurements, _metadata, _config ->
          send(test_pid, {:cleanup_telemetry, measurements})
        end,
        nil
      )

      # Trigger cleanup
      send(Process.whereis(NanoPubSub), :cleanup_memory)

      # Should receive telemetry with orphan count >= 1
      assert_receive {:cleanup_telemetry, %{orphan_payloads: orphan_count}}, 500
      assert orphan_count >= 1

      :telemetry.detach(handler_id)
    end
  end

  describe "state management" do
    test "state includes last_cleanup timestamp" do
      # Get state through sys call
      state = :sys.get_state(Process.whereis(NanoPubSub))

      # Should have last_cleanup field
      assert Map.has_key?(state, :last_cleanup)
      assert is_integer(state.last_cleanup)
    end

    test "state tracks messages delivered" do
      state = :sys.get_state(Process.whereis(NanoPubSub))

      # Should have messages_delivered counter
      assert Map.has_key?(state, :messages_delivered)
      assert is_integer(state.messages_delivered)
    end

    test "state has version field" do
      state = :sys.get_state(Process.whereis(NanoPubSub))

      assert Map.has_key?(state, :version)
      assert state.version == "1.0.0"
    end
  end
end
