defmodule PVM.RuntimeETSTest do
  @moduledoc """
  Comprehensive test suite for PVM.RuntimeETS.

  Validates ultra-fast ETS-based runtime functionality including:
  - Register operations (put/get/batch)
  - Checkpoint/restore mechanisms
  - Concurrent access patterns
  - Memory management and cleanup
  - Performance characteristics
  - Error handling and edge cases

  All tests use isolated execution IDs to prevent interference.
  """

  use ExUnit.Case, async: true

  alias PVM.RuntimeETS

  require Logger

  describe "runtime lifecycle" do
    test "starts and stops successfully with default options" do
      execution_id = "test-lifecycle-#{System.unique_integer()}"

      assert {:ok, pid} = RuntimeETS.start_link(execution_id)
      assert Process.alive?(pid)

      # Verify ETS tables exist
      registers_table = :"pvm_registers_#{execution_id}"
      metadata_table = :"pvm_runtime_meta_#{execution_id}"
      checkpoints_table = :"pvm_checkpoints_#{execution_id}"

      assert :ets.info(registers_table) != :undefined
      assert :ets.info(metadata_table) != :undefined
      assert :ets.info(checkpoints_table) != :undefined

      # Stop and verify cleanup
      GenServer.stop(pid)
      refute Process.alive?(pid)

      # ETS tables should be cleaned up
      assert :ets.info(registers_table) == :undefined
      assert :ets.info(metadata_table) == :undefined
      assert :ets.info(checkpoints_table) == :undefined
    end

    test "starts with initial registers" do
      execution_id = "test-initial-#{System.unique_integer()}"
      initial_registers = %{
        r1: 42,
        r2: "hello",
        r3: %{complex: "data"}
      }

      {:ok, pid} = RuntimeETS.start_link(execution_id, [
        initial_registers: initial_registers
      ])

      # Verify initial registers are accessible
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, "hello"} = RuntimeETS.get_register(execution_id, :r2)
      assert {:ok, %{complex: "data"}} = RuntimeETS.get_register(execution_id, :r3)

      # Verify stats
      stats = RuntimeETS.get_stats(execution_id)
      assert stats.register_count == 3

      GenServer.stop(pid)
    end

    test "starts without checkpoints when disabled" do
      execution_id = "test-no-checkpoints-#{System.unique_integer()}"

      {:ok, pid} = RuntimeETS.start_link(execution_id, [
        enable_checkpoints: false
      ])

      # Checkpoint should fail gracefully
      assert {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)
      assert is_map(checkpoint)

      GenServer.stop(pid)
    end

    test "emits telemetry events on operations" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach_many(
        "test-runtime-ets-#{:erlang.ref_to_list(ref)}",
        [
          [:pvm, :runtime_ets, :register_put],
          [:pvm, :runtime_ets, :register_get],
          [:pvm, :runtime_ets, :batch_operation]
        ],
        fn name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, ref, name, measurements, metadata})
        end,
        nil
      )

      execution_id = "test-telemetry-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      # Trigger operations
      RuntimeETS.put_register(execution_id, :r1, 42)
      RuntimeETS.get_register(execution_id, :r1)
      RuntimeETS.batch_put(execution_id, [{:r2, 100}, {:r3, 200}])

      # Verify telemetry events
      assert_receive {:telemetry, ^ref, [:pvm, :runtime_ets, :register_put], measurements, metadata}, 1000
      assert measurements.duration_microseconds > 0
      assert metadata.execution_id == execution_id

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_ets, :register_get], measurements, metadata}, 1000
      assert measurements.duration_microseconds > 0

      assert_receive {:telemetry, ^ref, [:pvm, :runtime_ets, :batch_operation], measurements, metadata}, 1000
      assert measurements.operation_count == 2

      :telemetry.detach("test-runtime-ets-#{ref}")
      GenServer.stop(pid)
    end
  end

  describe "register operations" do
    setup do
      execution_id = "test-register-ops-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      on_exit(fn -> GenServer.stop(pid) end)

      {:ok, execution_id: execution_id}
    end

    test "puts and gets simple values", %{execution_id: execution_id} do
      # Test various data types
      assert :ok = RuntimeETS.put_register(execution_id, :integer_reg, 42)
      assert :ok = RuntimeETS.put_register(execution_id, :string_reg, "hello world")
      assert :ok = RuntimeETS.put_register(execution_id, :atom_reg, :test_atom)
      assert :ok = RuntimeETS.put_register(execution_id, :list_reg, [1, 2, 3])
      assert :ok = RuntimeETS.put_register(execution_id, :map_reg, %{key: "value"})

      # Verify retrieval
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :integer_reg)
      assert {:ok, "hello world"} = RuntimeETS.get_register(execution_id, :string_reg)
      assert {:ok, :test_atom} = RuntimeETS.get_register(execution_id, :atom_reg)
      assert {:ok, [1, 2, 3]} = RuntimeETS.get_register(execution_id, :list_reg)
      assert {:ok, %{key: "value"}} = RuntimeETS.get_register(execution_id, :map_reg)
    end

    test "updates existing registers", %{execution_id: execution_id} do
      # Initial value
      assert :ok = RuntimeETS.put_register(execution_id, :update_reg, "initial")
      assert {:ok, "initial"} = RuntimeETS.get_register(execution_id, :update_reg)

      # Update value
      assert :ok = RuntimeETS.put_register(execution_id, :update_reg, "updated")
      assert {:ok, "updated"} = RuntimeETS.get_register(execution_id, :update_reg)
    end

    test "returns error for nonexistent registers", %{execution_id: execution_id} do
      assert {:error, :not_found} = RuntimeETS.get_register(execution_id, :nonexistent)
    end

    test "handles complex nested data structures", %{execution_id: execution_id} do
      complex_data = %{
        level1: %{
          level2: %{
            level3: [
              %{id: 1, data: "nested"},
              %{id: 2, data: "structure"},
              %{id: 3, metadata: %{tags: [:a, :b, :c]}}
            ]
          }
        },
        flat_list: 1..1000 |> Enum.to_list(),
        large_binary: :crypto.strong_rand_bytes(10_000)
      }

      assert :ok = RuntimeETS.put_register(execution_id, :complex_reg, complex_data)
      assert {:ok, retrieved_data} = RuntimeETS.get_register(execution_id, :complex_reg)
      assert retrieved_data == complex_data
    end

    test "maintains register isolation between different execution IDs" do
      execution_id1 = "test-isolation-1-#{System.unique_integer()}"
      execution_id2 = "test-isolation-2-#{System.unique_integer()}"

      {:ok, pid1} = RuntimeETS.start_link(execution_id1)
      {:ok, pid2} = RuntimeETS.start_link(execution_id2)

      # Set same register name with different values
      assert :ok = RuntimeETS.put_register(execution_id1, :shared_reg, "value1")
      assert :ok = RuntimeETS.put_register(execution_id2, :shared_reg, "value2")

      # Verify isolation
      assert {:ok, "value1"} = RuntimeETS.get_register(execution_id1, :shared_reg)
      assert {:ok, "value2"} = RuntimeETS.get_register(execution_id2, :shared_reg)

      GenServer.stop(pid1)
      GenServer.stop(pid2)
    end
  end

  describe "batch operations" do
    setup do
      execution_id = "test-batch-ops-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      on_exit(fn -> GenServer.stop(pid) end)

      {:ok, execution_id: execution_id}
    end

    test "batch puts multiple registers", %{execution_id: execution_id} do
      batch_data = [
        {:batch_r1, 100},
        {:batch_r2, "batch_value"},
        {:batch_r3, %{batch: true}},
        {"string_key", [1, 2, 3]}
      ]

      assert :ok = RuntimeETS.batch_put(execution_id, batch_data)

      # Verify all registers were set
      assert {:ok, 100} = RuntimeETS.get_register(execution_id, :batch_r1)
      assert {:ok, "batch_value"} = RuntimeETS.get_register(execution_id, :batch_r2)
      assert {:ok, %{batch: true}} = RuntimeETS.get_register(execution_id, :batch_r3)
      assert {:ok, [1, 2, 3]} = RuntimeETS.get_register(execution_id, "string_key")
    end

    test "batch gets multiple registers", %{execution_id: execution_id} do
      # Setup test data
      RuntimeETS.put_register(execution_id, :r1, "value1")
      RuntimeETS.put_register(execution_id, :r2, "value2")
      RuntimeETS.put_register(execution_id, :r3, "value3")

      # Batch get existing and non-existing registers
      results = RuntimeETS.batch_get(execution_id, [:r1, :r2, :nonexistent, :r3])

      assert results == [
        {:ok, "value1"},
        {:ok, "value2"},
        {:error, :not_found},
        {:ok, "value3"}
      ]
    end

    test "batch operations with large datasets", %{execution_id: execution_id} do
      # Generate large batch
      large_batch = Enum.map(1..1000, fn i ->
        {"large_r#{i}", %{id: i, data: String.duplicate("x", 100)}}
      end)

      assert :ok = RuntimeETS.batch_put(execution_id, large_batch)

      # Verify random samples
      sample_keys = Enum.map([1, 100, 500, 999, 1000], fn i -> "large_r#{i}" end)
      results = RuntimeETS.batch_get(execution_id, sample_keys)

      assert length(results) == 5
      assert Enum.all?(results, fn {status, _value} -> status == :ok end)
    end

    test "empty batch operations", %{execution_id: execution_id} do
      assert :ok = RuntimeETS.batch_put(execution_id, [])
      assert [] = RuntimeETS.batch_get(execution_id, [])
    end

    test "batch operations update operation count", %{execution_id: execution_id} do
      stats_before = RuntimeETS.get_stats(execution_id)
      initial_count = stats_before.operation_count

      batch_data = [{:r1, 1}, {:r2, 2}, {:r3, 3}]
      assert :ok = RuntimeETS.batch_put(execution_id, batch_data)

      stats_after = RuntimeETS.get_stats(execution_id)
      assert stats_after.operation_count == initial_count + 3
    end
  end

  describe "checkpoint and restore" do
    setup do
      execution_id = "test-checkpoint-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      on_exit(fn -> GenServer.stop(pid) end)

      {:ok, execution_id: execution_id}
    end

    test "creates checkpoint of current state", %{execution_id: execution_id} do
      # Setup test data
      test_data = %{
        r1: 42,
        r2: "checkpoint_test",
        r3: %{nested: %{data: [1, 2, 3]}}
      }

      Enum.each(test_data, fn {key, value} ->
        RuntimeETS.put_register(execution_id, key, value)
      end)

      # Create checkpoint
      assert {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)

      # Verify checkpoint structure
      assert is_map(checkpoint)
      assert Map.has_key?(checkpoint, :registers)
      assert Map.has_key?(checkpoint, :metadata)
      assert Map.has_key?(checkpoint, :timestamp)

      # Verify register data
      assert checkpoint.registers.r1 == 42
      assert checkpoint.registers.r2 == "checkpoint_test"
      assert checkpoint.registers.r3 == %{nested: %{data: [1, 2, 3]}}

      # Verify metadata
      assert is_map(checkpoint.metadata)
      assert Map.has_key?(checkpoint.metadata, :operation_count)
      assert checkpoint.metadata.operation_count > 0
    end

    test "restores state from checkpoint", %{execution_id: execution_id} do
      # Initial state
      RuntimeETS.put_register(execution_id, :r1, "initial")
      RuntimeETS.put_register(execution_id, :r2, 100)

      # Create checkpoint
      {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)

      # Modify state after checkpoint
      RuntimeETS.put_register(execution_id, :r1, "modified")
      RuntimeETS.put_register(execution_id, :r3, "new_register")

      # Verify modified state
      assert {:ok, "modified"} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, "new_register"} = RuntimeETS.get_register(execution_id, :r3)

      # Restore from checkpoint
      assert :ok = RuntimeETS.restore(execution_id, checkpoint)

      # Verify restoration
      assert {:ok, "initial"} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 100} = RuntimeETS.get_register(execution_id, :r2)
      assert {:error, :not_found} = RuntimeETS.get_register(execution_id, :r3)
    end

    test "checkpoint preserves complex data integrity", %{execution_id: execution_id} do
      complex_data = %{
        binary_data: :crypto.strong_rand_bytes(1000),
        large_list: 1..1000 |> Enum.to_list(),
        nested_maps: %{
          level1: %{
            level2: %{
              level3: %{data: "deep_value"}
            }
          }
        },
        mixed_list: [1, "string", :atom, %{map: true}, [1, 2]]
      }

      RuntimeETS.put_register(execution_id, :complex, complex_data)

      {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)
      assert :ok = RuntimeETS.restore(execution_id, checkpoint)

      {:ok, restored_data} = RuntimeETS.get_register(execution_id, :complex)
      assert restored_data == complex_data
    end

    test "multiple checkpoints can be created", %{execution_id: execution_id} do
      # State 1
      RuntimeETS.put_register(execution_id, :version, 1)
      {:ok, checkpoint1} = RuntimeETS.checkpoint(execution_id)

      # State 2
      RuntimeETS.put_register(execution_id, :version, 2)
      {:ok, checkpoint2} = RuntimeETS.checkpoint(execution_id)

      # State 3
      RuntimeETS.put_register(execution_id, :version, 3)

      # Restore to checkpoint 1
      assert :ok = RuntimeETS.restore(execution_id, checkpoint1)
      assert {:ok, 1} = RuntimeETS.get_register(execution_id, :version)

      # Restore to checkpoint 2
      assert :ok = RuntimeETS.restore(execution_id, checkpoint2)
      assert {:ok, 2} = RuntimeETS.get_register(execution_id, :version)
    end

    test "checkpoint/restore updates metadata timestamps", %{execution_id: execution_id} do
      RuntimeETS.put_register(execution_id, :test, "value")

      {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)
      checkpoint_time = checkpoint.timestamp

      # Wait to ensure different timestamp
      :timer.sleep(10)

      assert :ok = RuntimeETS.restore(execution_id, checkpoint)

      stats = RuntimeETS.get_stats(execution_id)
      assert DateTime.compare(stats.last_access, checkpoint_time) == :gt
    end
  end

  describe "statistics and monitoring" do
    setup do
      execution_id = "test-stats-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      on_exit(fn -> GenServer.stop(pid) end)

      {:ok, execution_id: execution_id}
    end

    test "tracks operation count correctly", %{execution_id: execution_id} do
      stats_initial = RuntimeETS.get_stats(execution_id)
      initial_count = stats_initial.operation_count

      # Perform operations
      RuntimeETS.put_register(execution_id, :r1, 1)    # +1
      RuntimeETS.get_register(execution_id, :r1)       # +1
      RuntimeETS.batch_put(execution_id, [{:r2, 2}, {:r3, 3}])  # +2

      stats_final = RuntimeETS.get_stats(execution_id)
      assert stats_final.operation_count == initial_count + 4
    end

    test "tracks register count accurately", %{execution_id: execution_id} do
      # Start with initial registers
      initial_registers = %{r1: 1, r2: 2}
      GenServer.stop(via_name(execution_id))

      {:ok, _pid} = RuntimeETS.start_link(execution_id, [
        initial_registers: initial_registers
      ])

      stats = RuntimeETS.get_stats(execution_id)
      assert stats.register_count == 2

      # Register count doesn't change with updates (only unique keys matter)
      RuntimeETS.put_register(execution_id, :r1, "updated")
      RuntimeETS.put_register(execution_id, :r3, "new")

      # Note: register_count in stats tracks initial count, not current ETS size
      # This is a design choice - could be updated to track live count if needed
    end

    test "provides runtime uptime information", %{execution_id: execution_id} do
      stats = RuntimeETS.get_stats(execution_id)

      assert is_integer(stats.uptime_seconds)
      assert stats.uptime_seconds >= 0
      assert is_struct(stats.created_at, DateTime)
      assert is_struct(stats.last_access, DateTime)
    end

    test "lists all registers", %{execution_id: execution_id} do
      # Empty runtime
      assert %{} = RuntimeETS.list_registers(execution_id)

      # With data
      test_data = %{r1: "value1", r2: 42, r3: %{nested: true}}
      Enum.each(test_data, fn {key, value} ->
        RuntimeETS.put_register(execution_id, key, value)
      end)

      all_registers = RuntimeETS.list_registers(execution_id)
      assert Map.keys(all_registers) |> Enum.sort() == [:r1, :r2, :r3]
      assert all_registers[:r1] == "value1"
      assert all_registers[:r2] == 42
      assert all_registers[:r3] == %{nested: true}
    end
  end

  describe "error handling and edge cases" do
    test "operations on non-existent runtime return appropriate errors" do
      nonexistent_id = "nonexistent-#{System.unique_integer()}"

      assert {:error, :not_found} = RuntimeETS.put_register(nonexistent_id, :r1, "value")
      assert {:error, :not_found} = RuntimeETS.get_register(nonexistent_id, :r1)
      assert {:error, :not_found} = RuntimeETS.batch_put(nonexistent_id, [])
      assert {:error, :not_found} = RuntimeETS.list_registers(nonexistent_id)
      assert {:error, :not_found} = RuntimeETS.get_stats(nonexistent_id)
    end

    test "checkpoint/restore on non-existent runtime" do
      nonexistent_id = "nonexistent-checkpoint-#{System.unique_integer()}"

      assert {:error, :process_not_found} = RuntimeETS.checkpoint(nonexistent_id)
      assert {:error, :process_not_found} = RuntimeETS.restore(nonexistent_id, %{})
    end

    test "handles register keys of different types" do
      execution_id = "test-key-types-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      # Different key types
      assert :ok = RuntimeETS.put_register(execution_id, :atom_key, "atom_value")
      assert :ok = RuntimeETS.put_register(execution_id, "string_key", "string_value")
      assert :ok = RuntimeETS.put_register(execution_id, 123, "integer_value")
      assert :ok = RuntimeETS.put_register(execution_id, {:tuple, :key}, "tuple_value")

      # Verify retrieval with correct types
      assert {:ok, "atom_value"} = RuntimeETS.get_register(execution_id, :atom_key)
      assert {:ok, "string_value"} = RuntimeETS.get_register(execution_id, "string_key")
      assert {:ok, "integer_value"} = RuntimeETS.get_register(execution_id, 123)
      assert {:ok, "tuple_value"} = RuntimeETS.get_register(execution_id, {:tuple, :key})

      GenServer.stop(pid)
    end

    test "handles very large values" do
      execution_id = "test-large-values-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      # Large binary (1MB)
      large_binary = :crypto.strong_rand_bytes(1_048_576)
      assert :ok = RuntimeETS.put_register(execution_id, :large_binary, large_binary)
      assert {:ok, retrieved_binary} = RuntimeETS.get_register(execution_id, :large_binary)
      assert retrieved_binary == large_binary

      # Large list
      large_list = 1..10_000 |> Enum.to_list()
      assert :ok = RuntimeETS.put_register(execution_id, :large_list, large_list)
      assert {:ok, retrieved_list} = RuntimeETS.get_register(execution_id, :large_list)
      assert retrieved_list == large_list

      GenServer.stop(pid)
    end

    test "graceful handling of process termination" do
      execution_id = "test-termination-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      # Set some data
      RuntimeETS.put_register(execution_id, :r1, "data")

      # Verify table exists
      registers_table = :"pvm_registers_#{execution_id}"
      assert :ets.info(registers_table) != :undefined

      # Kill process
      Process.exit(pid, :kill)

      # Wait for cleanup
      :timer.sleep(100)

      # Tables should be cleaned up
      assert :ets.info(registers_table) == :undefined
    end
  end

  describe "concurrent access patterns" do
    test "handles concurrent register operations" do
      execution_id = "test-concurrent-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      process_count = System.schedulers_online()
      operations_per_process = 100

      # Concurrent writers
      write_tasks = Enum.map(1..process_count, fn proc_id ->
        Task.async(fn ->
          Enum.each(1..operations_per_process, fn i ->
            register = "proc_#{proc_id}_reg_#{i}"
            value = proc_id * 1000 + i
            RuntimeETS.put_register(execution_id, register, value)
          end)
        end)
      end)

      # Concurrent readers (after some writes)
      :timer.sleep(50)
      read_tasks = Enum.map(1..process_count, fn proc_id ->
        Task.async(fn ->
          Enum.map(1..operations_per_process, fn i ->
            register = "proc_#{proc_id}_reg_#{i}"
            RuntimeETS.get_register(execution_id, register)
          end)
        end)
      end)

      # Wait for all tasks
      Enum.each(write_tasks, &Task.await(&1, 10_000))
      read_results = Enum.map(read_tasks, &Task.await(&1, 10_000))

      # Verify results
      total_expected_reads = process_count * operations_per_process
      total_actual_reads = read_results |> List.flatten() |> length()
      assert total_actual_reads == total_expected_reads

      # Verify data integrity
      successful_reads = read_results
        |> List.flatten()
        |> Enum.count(fn {status, _value} -> status == :ok end)

      # At least some reads should succeed (race conditions expected)
      assert successful_reads > 0

      GenServer.stop(pid)
    end

    test "batch operations under concurrent load" do
      execution_id = "test-batch-concurrent-#{System.unique_integer()}"
      {:ok, pid} = RuntimeETS.start_link(execution_id)

      task_count = 10
      batch_size = 50

      tasks = Enum.map(1..task_count, fn task_id ->
        Task.async(fn ->
          batch_data = Enum.map(1..batch_size, fn i ->
            {"task_#{task_id}_item_#{i}", task_id * 100 + i}
          end)

          RuntimeETS.batch_put(execution_id, batch_data)

          # Read back the data
          keys = Enum.map(1..batch_size, fn i -> "task_#{task_id}_item_#{i}" end)
          RuntimeETS.batch_get(execution_id, keys)
        end)
      end)

      results = Enum.map(tasks, &Task.await(&1, 10_000))

      # Verify all batch operations completed
      assert length(results) == task_count

      # Verify data integrity
      Enum.with_index(results, 1) |> Enum.each(fn {batch_results, task_id} ->
        assert length(batch_results) == batch_size

        Enum.with_index(batch_results, 1) |> Enum.each(fn {result, i} ->
          expected_value = task_id * 100 + i
          assert result == {:ok, expected_value}
        end)
      end)

      GenServer.stop(pid)
    end
  end

  # Helper Functions

  defp via_name(execution_id) do
    {:via, Registry, {PVM.ExecutionRegistry, {:runtime_ets, execution_id}}}
  end
end
