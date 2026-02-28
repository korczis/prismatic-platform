defmodule PVM.ParallelExecutorTest do
  @moduledoc """
  Tests for PVM.ParallelExecutor module.
  """

  use ExUnit.Case, async: false

  alias PVM.{ParallelExecutor, Program, RuntimeETS}

  setup do
    execution_id = "test-parallel-#{System.unique_integer()}"

    # Clean up any existing processes
    on_exit(fn ->
      # Clean up RuntimeETS if it exists
      case RuntimeETS.get_stats(execution_id) do
        {:ok, _} -> RuntimeETS.stop(execution_id)
        _ -> :ok
      end
    end)

    %{execution_id: execution_id}
  end

  describe "parallel executor lifecycle" do
    test "starts and stops successfully", %{execution_id: execution_id} do
      assert {:ok, pid} = ParallelExecutor.start_link(execution_id)
      assert Process.alive?(pid)

      assert :ok = ParallelExecutor.stop(pid)
      refute Process.alive?(pid)
    end

    test "starts with custom configuration", %{execution_id: execution_id} do
      opts = [
        max_parallelism: 16,
        task_timeout: 60_000,
        checkpoint_interval: 20
      ]

      assert {:ok, pid} = ParallelExecutor.start_link(execution_id, opts)
      assert Process.alive?(pid)

      assert :ok = ParallelExecutor.stop(pid)
    end

    test "get status returns correct information", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      assert {:ok, status} = ParallelExecutor.get_status(pid)

      assert status.execution_id == execution_id
      assert status.current_group == 0
      assert status.total_groups == 0
      assert status.active_tasks == 0
      assert status.completed_instructions == 0
      assert status.failed_instructions == 0
      assert status.progress == 0.0

      ParallelExecutor.stop(pid)
    end
  end

  describe "simple instruction execution" do
    test "executes single instruction", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.execution_id == execution_id
      assert result.success == true
      assert result.completed_instructions == 1
      assert result.failed_instructions == 0
      assert result.total_duration_ms > 0

      # Verify the register was set
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)

      ParallelExecutor.stop(pid)
    end

    test "executes multiple independent instructions in parallel", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :load, register: :r2, value: 24},
          %{op: :load, register: :r3, value: 8}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.success == true
      assert result.completed_instructions == 3
      assert result.failed_instructions == 0

      # Verify all registers were set
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 24} = RuntimeETS.get_register(execution_id, :r2)
      assert {:ok, 8} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "respects register dependencies", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :add, input: :r1, value: 8, output: :r2}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.success == true
      assert result.completed_instructions == 2
      assert result.failed_instructions == 0

      # Verify sequential execution results
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 50} = RuntimeETS.get_register(execution_id, :r2)

      ParallelExecutor.stop(pid)
    end
  end

  describe "complex dependency scenarios" do
    test "executes complex dependency graph correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},              # Group 0
          %{op: :load, register: :r2, value: 20},              # Group 0 (parallel with above)
          %{op: :add, inputs: [:r1, :r2], output: :r3},        # Group 1 (depends on r1, r2)
          %{op: :load, register: :r4, value: 5},               # Group 1 (parallel with above)
          %{op: :multiply, inputs: [:r3, :r4], output: :r5}    # Group 2 (depends on r3, r4)
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.success == true
      assert result.completed_instructions == 5
      assert result.failed_instructions == 0

      # Verify computation results
      assert {:ok, 10} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 20} = RuntimeETS.get_register(execution_id, :r2)
      assert {:ok, 30} = RuntimeETS.get_register(execution_id, :r3)  # 10 + 20
      assert {:ok, 5} = RuntimeETS.get_register(execution_id, :r4)
      assert {:ok, 150} = RuntimeETS.get_register(execution_id, :r5)  # 30 * 5

      ParallelExecutor.stop(pid)
    end

    test "handles long sequential chains", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 1},
          %{op: :add, input: :r1, value: 1, output: :r2},  # r2 = 2
          %{op: :add, input: :r2, value: 1, output: :r3},  # r3 = 3
          %{op: :add, input: :r3, value: 1, output: :r4},  # r4 = 4
          %{op: :add, input: :r4, value: 1, output: :r5}   # r5 = 5
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.success == true
      assert result.completed_instructions == 5

      # Verify sequential computation
      assert {:ok, 1} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 2} = RuntimeETS.get_register(execution_id, :r2)
      assert {:ok, 3} = RuntimeETS.get_register(execution_id, :r3)
      assert {:ok, 4} = RuntimeETS.get_register(execution_id, :r4)
      assert {:ok, 5} = RuntimeETS.get_register(execution_id, :r5)

      ParallelExecutor.stop(pid)
    end

    test "handles multiple parallel branches", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          # Branch 1: r1 -> r2 -> r3
          %{op: :load, register: :r1, value: 100},
          %{op: :add, input: :r1, value: 1, output: :r2},
          %{op: :add, input: :r2, value: 1, output: :r3},

          # Branch 2: r4 -> r5 -> r6
          %{op: :load, register: :r4, value: 200},
          %{op: :add, input: :r4, value: 2, output: :r5},
          %{op: :add, input: :r5, value: 2, output: :r6},

          # Final merge: r3 + r6 -> r7
          %{op: :add, inputs: [:r3, :r6], output: :r7}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)

      assert result.success == true
      assert result.completed_instructions == 7

      # Verify branch results
      assert {:ok, 102} = RuntimeETS.get_register(execution_id, :r3)  # 100 + 1 + 1
      assert {:ok, 204} = RuntimeETS.get_register(execution_id, :r6)  # 200 + 2 + 2
      assert {:ok, 306} = RuntimeETS.get_register(execution_id, :r7)  # 102 + 204

      ParallelExecutor.stop(pid)
    end
  end

  describe "arithmetic operations" do
    test "executes add operations correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 15},
          %{op: :load, register: :r2, value: 25},
          %{op: :add, inputs: [:r1, :r2], output: :r3}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      assert {:ok, 40} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "executes subtract operations correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 50},
          %{op: :load, register: :r2, value: 30},
          %{op: :subtract, inputs: [:r1, :r2], output: :r3}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      assert {:ok, 20} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "executes multiply operations correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 6},
          %{op: :load, register: :r2, value: 7},
          %{op: :multiply, inputs: [:r1, :r2], output: :r3}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "executes divide operations correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 84},
          %{op: :load, register: :r2, value: 2},
          %{op: :divide, inputs: [:r1, :r2], output: :r3}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      assert {:ok, 42.0} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "handles division by zero", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :load, register: :r2, value: 0},
          %{op: :divide, inputs: [:r1, :r2], output: :r3}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == false
      assert result.failed_instructions == 1

      ParallelExecutor.stop(pid)
    end
  end

  describe "store operations" do
    test "executes store operations correctly", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :store, source: :r1, target: :r2}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r2)

      ParallelExecutor.stop(pid)
    end
  end

  describe "no-operation instructions" do
    test "handles nop instructions", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :nop},
          %{op: :load, register: :r1, value: 42},
          %{op: :nop}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true
      assert result.completed_instructions == 3

      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)

      ParallelExecutor.stop(pid)
    end
  end

  describe "error handling and fault tolerance" do
    test "handles unknown operations gracefully", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :unknown_operation, register: :r2},
          %{op: :load, register: :r3, value: 24}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == false
      assert result.failed_instructions == 1
      assert result.completed_instructions == 2

      # Valid instructions should still complete
      assert {:ok, 42} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 24} = RuntimeETS.get_register(execution_id, :r3)

      ParallelExecutor.stop(pid)
    end

    test "isolates task failures", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},    # Should succeed
          %{op: :load, register: :r2, value: 20},    # Should succeed
          %{op: :divide, inputs: [:r1, :r2], output: :r3},  # Should succeed: 10/20 = 0.5
          %{op: :load, register: :r4, value: 0},     # Should succeed
          %{op: :divide, inputs: [:r1, :r4], output: :r5},  # Should fail: division by zero
          %{op: :load, register: :r6, value: 30}     # Should succeed
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == false
      assert result.failed_instructions == 1
      assert result.completed_instructions == 5

      # Successful operations should complete
      assert {:ok, 10} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 20} = RuntimeETS.get_register(execution_id, :r2)
      assert {:ok, 0.5} = RuntimeETS.get_register(execution_id, :r3)
      assert {:ok, 0} = RuntimeETS.get_register(execution_id, :r4)
      assert {:ok, 30} = RuntimeETS.get_register(execution_id, :r6)

      # Failed operation should not have result
      assert {:error, :not_found} = RuntimeETS.get_register(execution_id, :r5)

      ParallelExecutor.stop(pid)
    end

    test "handles malformed instructions gracefully", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :add},  # Missing required fields
          %{op: :load, register: :r2, value: 24}
        ]
      }

      # Should not crash, even with malformed instruction
      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.failed_instructions >= 1

      ParallelExecutor.stop(pid)
    end
  end

  describe "execution with options" do
    test "respects dependency analysis options", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :load, register: :r2, value: 24}
        ]
      }

      # Execute with strict ordering
      assert {:ok, result} = ParallelExecutor.execute(pid, program, [
        dependency_analysis: [strict_ordering: true]
      ])

      assert result.success == true
      assert result.completed_instructions == 2

      ParallelExecutor.stop(pid)
    end

    test "respects execution timeout", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      # Should complete well within timeout
      assert {:ok, result} = ParallelExecutor.execute(pid, program, [timeout: 5000])
      assert result.success == true

      ParallelExecutor.stop(pid)
    end
  end

  describe "performance and efficiency metrics" do
    test "calculates parallel efficiency metrics", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},
          %{op: :load, register: :r2, value: 20},
          %{op: :load, register: :r3, value: 30},
          %{op: :add, inputs: [:r1, :r2], output: :r4},
          %{op: :add, inputs: [:r3], value: 40, output: :r5},
          %{op: :multiply, inputs: [:r4, :r5], output: :r6}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      # Should have efficiency metrics
      assert is_float(result.parallel_efficiency)
      assert result.parallel_efficiency > 0.0
      assert result.max_concurrent_tasks > 0

      ParallelExecutor.stop(pid)
    end

    test "measures execution duration", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42},
          %{op: :add, input: :r1, value: 8, output: :r2}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true
      assert result.total_duration_ms > 0
      assert is_integer(result.total_duration_ms)

      ParallelExecutor.stop(pid)
    end
  end

  describe "status monitoring during execution" do
    test "tracks execution progress", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      # Create a longer-running program for status monitoring
      program = %Program{
        instructions: Enum.map(1..10, fn i ->
          %{op: :load, register: :"r#{i}", value: i}
        end)
      }

      # Start execution in a task so we can check status
      task = Task.async(fn ->
        ParallelExecutor.execute(pid, program)
      end)

      # Give it a moment to start
      :timer.sleep(10)

      # Check status (may or may not catch it mid-execution due to speed)
      {:ok, status} = ParallelExecutor.get_status(pid)
      assert status.execution_id == execution_id

      # Wait for completion
      assert {:ok, result} = Task.await(task)
      assert result.success == true

      # Final status should show completion
      {:ok, final_status} = ParallelExecutor.get_status(pid)
      assert final_status.completed_instructions == 10

      ParallelExecutor.stop(pid)
    end
  end

  describe "integration with RuntimeETS" do
    test "correctly integrates with RuntimeETS for register operations", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 100},
          %{op: :add, input: :r1, value: 23, output: :r2}
        ]
      }

      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == true

      # Verify direct RuntimeETS access works
      assert {:ok, 100} = RuntimeETS.get_register(execution_id, :r1)
      assert {:ok, 123} = RuntimeETS.get_register(execution_id, :r2)

      # Verify RuntimeETS stats are updated
      assert {:ok, stats} = RuntimeETS.get_stats(execution_id)
      assert stats.register_count >= 2

      ParallelExecutor.stop(pid)
    end

    test "handles RuntimeETS failures gracefully", %{execution_id: execution_id} do
      {:ok, pid} = ParallelExecutor.start_link(execution_id)

      # Stop the underlying RuntimeETS to simulate failure
      RuntimeETS.stop(execution_id)

      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 42}
        ]
      }

      # Should handle the failure gracefully
      assert {:ok, result} = ParallelExecutor.execute(pid, program)
      assert result.success == false

      ParallelExecutor.stop(pid)
    end
  end
end
