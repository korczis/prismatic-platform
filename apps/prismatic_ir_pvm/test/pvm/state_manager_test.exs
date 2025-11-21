defmodule PVM.StateManagerTest do
  @moduledoc """
  Comprehensive test suite for StateManager performance optimization.

  Tests both functionality and the 1.5-2× performance improvement target
  over traditional state management approaches.
  """

  use ExUnit.Case, async: true

  alias PVM.StateManager
  alias PVM.StateManager.{Cache, Metrics, Snapshot}

  require Logger

  describe "StateManager functionality" do
    test "starts and stops successfully" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      assert Process.alive?(manager)

      :ok = StateManager.stop(manager)

      # Give it a moment to shut down
      Process.sleep(10)
      refute Process.alive?(manager)
    end

    test "handles register operations correctly" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Test basic put/get
      :ok = StateManager.put_register(manager, :reg_1, "test_value")
      {:ok, value} = StateManager.get_register(manager, :reg_1)

      assert value == "test_value"

      # Test not found
      {:error, :not_found} = StateManager.get_register(manager, :nonexistent)

      StateManager.stop(manager)
    end

    test "supports batch operations" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Test batch updates
      operations = [
        {:put, :reg_1, "value_1"},
        {:put, :reg_2, "value_2"},
        {:put, :reg_3, "value_3"}
      ]

      :ok = StateManager.batch_update(manager, operations)

      # Verify all values were set
      {:ok, "value_1"} = StateManager.get_register(manager, :reg_1)
      {:ok, "value_2"} = StateManager.get_register(manager, :reg_2)
      {:ok, "value_3"} = StateManager.get_register(manager, :reg_3)

      StateManager.stop(manager)
    end

    test "creates and restores snapshots" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Set up initial state
      :ok = StateManager.put_register(manager, :reg_1, "initial_value")
      :ok = StateManager.put_register(manager, :reg_2, 42)

      # Create snapshot
      {:ok, snapshot} = StateManager.create_snapshot(manager)

      assert %Snapshot{} = snapshot
      assert snapshot.execution_id == execution_id

      # Modify state
      :ok = StateManager.put_register(manager, :reg_1, "modified_value")
      :ok = StateManager.put_register(manager, :reg_3, "new_value")

      # Restore snapshot
      :ok = StateManager.restore_snapshot(manager, snapshot)

      # Verify state was restored
      {:ok, "initial_value"} = StateManager.get_register(manager, :reg_1)
      {:ok, 42} = StateManager.get_register(manager, :reg_2)
      {:error, :not_found} = StateManager.get_register(manager, :reg_3)

      StateManager.stop(manager)
    end

    test "provides performance metrics" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Perform some operations
      :ok = StateManager.put_register(manager, :reg_1, "value_1")
      {:ok, _} = StateManager.get_register(manager, :reg_1)

      # Get metrics
      metrics = StateManager.get_metrics(manager)

      assert is_map(metrics)
      assert metrics.registers_count >= 0
      assert is_map(metrics.cache_stats)
      assert is_map(metrics.memory_usage)

      StateManager.stop(manager)
    end

    test "handles concurrent operations" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Spawn multiple concurrent operations
      tasks = Enum.map(1..20, fn i ->
        Task.async(fn ->
          :ok = StateManager.put_register(manager, :"reg_#{i}", "value_#{i}")
          {:ok, value} = StateManager.get_register(manager, :"reg_#{i}")

          assert value == "value_#{i}"
        end)
      end)

      # Wait for all tasks to complete
      Task.await_many(tasks, 5000)

      StateManager.stop(manager)
    end
  end

  describe "Performance optimizations" do
    @tag :performance
    test "read operations are faster than traditional approaches" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Set up test data
      Enum.each(1..100, fn i ->
        StateManager.put_register(manager, :"reg_#{i}", "value_#{i}")
      end)

      # Benchmark StateManager reads (optimized path)
      state_manager_time = benchmark_reads(fn ->
        StateManager.get_register(execution_id, :reg_50)  # Direct ETS access
      end, 1000)

      # Benchmark GenServer reads (traditional path)
      genserver_time = benchmark_reads(fn ->
        StateManager.get_register(manager, :reg_50)  # Through GenServer
      end, 1000)

      Logger.info("StateManager direct read: #{state_manager_time}μs avg")
      Logger.info("GenServer read: #{genserver_time}μs avg")

      # StateManager direct reads should be significantly faster
      improvement_ratio = genserver_time / state_manager_time

      assert improvement_ratio >= 1.5,
             "Expected at least 1.5× improvement, got #{Float.round(improvement_ratio, 2)}×"

      StateManager.stop(manager)
    end

    @tag :performance
    test "batch operations provide throughput improvements" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Test individual operations
      individual_time = benchmark_execution(fn ->
        Enum.each(1..100, fn i ->
          StateManager.put_register(manager, :"reg_#{i}", "value_#{i}")
        end)
      end)

      # Clean state
      StateManager.stop(manager)
      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Test batch operations
      batch_operations = Enum.map(1..100, fn i ->
        {:put, :"reg_#{i}", "value_#{i}"}
      end)

      batch_time = benchmark_execution(fn ->
        StateManager.batch_update(manager, batch_operations)
      end)

      Logger.info("Individual operations: #{individual_time}ms")
      Logger.info("Batch operations: #{batch_time}ms")

      # Batch should be faster
      improvement_ratio = individual_time / batch_time

      assert improvement_ratio >= 1.3,
             "Expected at least 1.3× batch improvement, got #{Float.round(improvement_ratio, 2)}×"

      StateManager.stop(manager)
    end

    @tag :performance
    test "hot cache improves frequently accessed register performance" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(
        execution_id: execution_id,
        hot_cache_size: 100
      )

      # Set up registers
      Enum.each(1..200, fn i ->
        StateManager.put_register(manager, :"reg_#{i}", "value_#{i}")
      end)

      # First access (cold cache)
      cold_time = benchmark_reads(fn ->
        StateManager.get_register(execution_id, :reg_100)
      end, 100)

      # Second access (warm cache) - same register
      warm_time = benchmark_reads(fn ->
        StateManager.get_register(execution_id, :reg_100)
      end, 100)

      Logger.info("Cold cache read: #{cold_time}μs avg")
      Logger.info("Warm cache read: #{warm_time}μs avg")

      # Warm cache should be faster (though both are fast with ETS)
      improvement_ratio = cold_time / warm_time

      assert improvement_ratio >= 1.1,
             "Expected cache improvement, got #{Float.round(improvement_ratio, 2)}×"

      StateManager.stop(manager)
    end

    @tag :performance
    test "snapshot operations are efficient" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Set up significant state (1000 registers)
      Enum.each(1..1000, fn i ->
        StateManager.put_register(manager, :"reg_#{i}", %{
          id: i,
          data: "complex_data_#{i}",
          metadata: %{type: :test, created: DateTime.utc_now()}
        })
      end)

      # Benchmark snapshot creation
      snapshot_time = benchmark_execution(fn ->
        StateManager.create_snapshot(manager)
      end)

      # Snapshots should complete quickly even for large state
      assert snapshot_time < 100, "Snapshot creation too slow: #{snapshot_time}ms"

      Logger.info("Snapshot creation (1000 registers): #{snapshot_time}ms")

      StateManager.stop(manager)
    end
  end

  describe "Memory efficiency" do
    test "maintains reasonable memory usage under load" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      initial_memory = :erlang.memory(:processes)

      # Create significant state
      Enum.each(1..5000, fn i ->
        StateManager.put_register(manager, :"reg_#{i}", %{
          id: i,
          data: String.duplicate("x", 100),  # 100-byte string per register
          extra: List.duplicate(i, 10)
        })
      end)

      final_memory = :erlang.memory(:processes)
      memory_growth = final_memory - initial_memory

      # Get memory metrics
      metrics = StateManager.get_metrics(manager)

      Logger.info("Memory growth: #{div(memory_growth, 1_000_000)}MB")
      Logger.info("StateManager memory usage: #{inspect(metrics.memory_usage)}")

      # Memory growth should be reasonable (less than 50MB for this test)
      assert memory_growth < 50_000_000,
             "Excessive memory growth: #{div(memory_growth, 1_000_000)}MB"

      StateManager.stop(manager)
    end
  end

  describe "Error handling and edge cases" do
    test "handles invalid operations gracefully" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Test batch with invalid operations
      invalid_operations = [
        {:put, :reg_1, "valid"},
        {:invalid_op, :reg_2, "invalid"},
        {:put, :reg_3, "valid"}
      ]

      result = StateManager.batch_update(manager, invalid_operations)

      assert match?({:error, _}, result)

      StateManager.stop(manager)
    end

    test "handles manager restart correctly" do
      execution_id = "test_execution_#{System.unique_integer()}"

      {:ok, manager} = StateManager.start_link(execution_id: execution_id)

      # Set some data
      :ok = StateManager.put_register(manager, :reg_1, "persistent_value")

      # Stop manager
      StateManager.stop(manager)

      # Restart with same execution_id
      {:ok, new_manager} = StateManager.start_link(execution_id: execution_id)

      # Data should not persist (this is expected - state is in-memory)
      {:error, :not_found} = StateManager.get_register(new_manager, :reg_1)

      StateManager.stop(new_manager)
    end
  end

  describe "Cache functionality" do
    test "cache implements LRU eviction correctly" do
      {:ok, cache} = Cache.start_link(execution_id: "test", max_size: 3)

      # Fill cache to capacity
      Cache.put(cache, :key1, "value1")
      Cache.put(cache, :key2, "value2")
      Cache.put(cache, :key3, "value3")

      # All should be accessible
      assert {:ok, "value1"} = Cache.get(cache, :key1)
      assert {:ok, "value2"} = Cache.get(cache, :key2)
      assert {:ok, "value3"} = Cache.get(cache, :key3)

      # Add one more - should evict least recently used
      Cache.put(cache, :key4, "value4")

      # key2 should be evicted (least recently used after gets above)
      assert :miss = Cache.get(cache, :key2)
      assert {:ok, "value1"} = Cache.get(cache, :key1)
      assert {:ok, "value3"} = Cache.get(cache, :key3)
      assert {:ok, "value4"} = Cache.get(cache, :key4)

      Cache.stop(cache)
    end
  end

  # Helper functions for benchmarking

  defp benchmark_reads(fun, iterations) do
    # Warm up
    Enum.each(1..10, fn _ -> fun.() end)

    # Actual benchmark
    start_time = System.monotonic_time(:microsecond)

    Enum.each(1..iterations, fn _ -> fun.() end)

    end_time = System.monotonic_time(:microsecond)

    (end_time - start_time) / iterations
  end

  defp benchmark_execution(fun) do
    # Warm up
    fun.()

    # Actual benchmark
    start_time = System.monotonic_time(:millisecond)
    fun.()
    end_time = System.monotonic_time(:millisecond)

    end_time - start_time
  end
end
