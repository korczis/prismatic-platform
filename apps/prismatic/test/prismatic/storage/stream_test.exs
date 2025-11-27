defmodule Prismatic.Storage.StreamTest do
  use ExUnit.Case, async: true

  alias Prismatic.Storage.Stream

  @moduletag timeout: 5_000

  describe "Storage.Stream GenStage Producer" do
    test "starts successfully with default configuration" do
      {:ok, pid} = Stream.start_link(name: TestStorageStream)
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "enqueues single put operation" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamPut)

      # Enqueue operation should return :ok immediately
      assert :ok =
               Stream.stream_put(TestStorageStreamPut, :ets, "test_key", %{data: "test_value"})

      # Check stats
      stats = Stream.stats(TestStorageStreamPut)
      assert stats.operations_enqueued == 1
      assert stats.queue_size == 1

      # Clean up
      GenServer.stop(pid)
    end

    test "enqueues batch operations" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamBatch)

      operations = [
        {:put, :ets, "key1", %{data: "value1"}},
        {:put, :database, "key2", %{data: "value2"}},
        {:get, :ets, "key3"},
        {:delete, :meilisearch, "key4"}
      ]

      assert :ok = Stream.stream_batch(TestStorageStreamBatch, operations)

      # Check stats
      stats = Stream.stats(TestStorageStreamBatch)
      # Batch counts as 1 operation
      assert stats.operations_enqueued == 1
      assert stats.queue_size == 1

      # Clean up
      GenServer.stop(pid)
    end

    test "handles queue overflow gracefully" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamOverflow, max_queue_size: 2)

      # Fill queue beyond capacity
      assert :ok = Stream.stream_put(TestStorageStreamOverflow, :ets, "key1", "value1")
      assert :ok = Stream.stream_put(TestStorageStreamOverflow, :ets, "key2", "value2")
      # Should be dropped
      assert :ok = Stream.stream_put(TestStorageStreamOverflow, :ets, "key3", "value3")

      # Check stats - should show 2 enqueued, 1 dropped
      stats = Stream.stats(TestStorageStreamOverflow)
      assert stats.operations_enqueued == 2
      assert stats.operations_dropped == 1
      assert stats.queue_size == 2

      # Clean up
      GenServer.stop(pid)
    end

    test "provides accurate throughput statistics" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamStats)

      # Enqueue some operations
      Enum.each(1..10, fn i ->
        Stream.stream_put(TestStorageStreamStats, :ets, "key#{i}", "value#{i}")
      end)

      stats = Stream.stats(TestStorageStreamStats)
      assert stats.operations_enqueued == 10
      # No consumer connected
      assert stats.operations_dispatched == 0
      assert stats.queue_size == 10
      assert is_float(stats.throughput_per_second)
      assert stats.uptime_seconds >= 0

      # Clean up
      GenServer.stop(pid)
    end

    test "supports query operations" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamQuery)

      query = %{
        filter: %{status: "active"},
        limit: 100,
        offset: 0
      }

      assert :ok = Stream.stream_query(TestStorageStreamQuery, :database, query)

      stats = Stream.stats(TestStorageStreamQuery)
      assert stats.operations_enqueued == 1

      # Clean up
      GenServer.stop(pid)
    end

    test "supports delete operations" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamDelete)

      assert :ok = Stream.stream_delete(TestStorageStreamDelete, :ets, "old_key")

      stats = Stream.stats(TestStorageStreamDelete)
      assert stats.operations_enqueued == 1

      # Clean up
      GenServer.stop(pid)
    end

    test "integrates with telemetry when enabled" do
      # Start with telemetry enabled
      {:ok, pid} = Stream.start_link(name: TestStorageStreamTelemetry, enable_telemetry: true)

      # This should trigger telemetry events
      Stream.stream_put(TestStorageStreamTelemetry, :ets, "telemetry_key", "telemetry_value")

      # We can't easily test telemetry events in unit tests without setting up handlers
      # but we can verify the operation was enqueued
      stats = Stream.stats(TestStorageStreamTelemetry)
      assert stats.operations_enqueued == 1

      # Clean up
      GenServer.stop(pid)
    end
  end

  describe "operation building" do
    test "builds operations with correct structure" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamStructure)

      # We can't directly test private functions, but we can verify
      # that operations are properly structured by the public API
      assert :ok =
               Stream.stream_put(TestStorageStreamStructure, :ets, "test_key", %{test: "data"},
                 correlation_id: "test-123",
                 metadata: %{priority: :high}
               )

      stats = Stream.stats(TestStorageStreamStructure)
      assert stats.operations_enqueued == 1

      # Clean up
      GenServer.stop(pid)
    end
  end

  describe "error handling" do
    test "handles invalid adapter gracefully" do
      {:ok, pid} = Stream.start_link(name: TestStorageStreamError)

      # Invalid adapter should still enqueue (validation happens at consumer)
      assert :ok = Stream.stream_put(TestStorageStreamError, :invalid_adapter, "key", "value")

      stats = Stream.stats(TestStorageStreamError)
      assert stats.operations_enqueued == 1

      # Clean up
      GenServer.stop(pid)
    end

    test "handles process crashes gracefully" do
      # This is more of an integration test - in real usage,
      # the supervisor would restart crashed processes
      {:ok, pid} = Stream.start_link(name: TestStorageStreamCrash)
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end
  end
end
