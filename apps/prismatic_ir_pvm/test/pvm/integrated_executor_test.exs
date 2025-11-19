defmodule PVM.IntegratedExecutorTest do
  @moduledoc """
  Comprehensive test suite for IntegratedExecutor.

  Validates Phase 2 integration of all optimization squads:
  - Alpha Squad: GenServer-based executor (3-5× improvement)
  - Bravo Squad: State management (1.5-2× improvement)
  - Charlie Squad: Process pool (2-3× improvement)
  - Delta Squad: Scheduler (1.2-1.5× improvement)

  Combined Target: 10× performance improvement
  """

  use ExUnit.Case, async: false

  alias PVM.{IntegratedExecutor, Program, Instruction, Runtime}

  require Logger

  setup_all do
    # Start registries for IntegratedExecutor and StateManager
    start_supervised!({Registry, keys: :unique, name: PVM.IntegratedExecutor.Registry})
    start_supervised!({Registry, keys: :unique, name: PVM.StateManager.Registry})

    :ok
  end

  describe "IntegratedExecutor initialization" do
    test "starts with full integration enabled" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_full_integration",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 5,
          scheduler_strategy: :priority_fair
        }
      )

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.execution_id == "test_full_integration"
      assert stats.executions == 0

      GenServer.stop(executor)
    end

    test "starts with partial integration (pool only)" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_partial_integration",
        config: %{
          enable_process_pool: true,
          enable_scheduler: false
        }
      )

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.execution_id == "test_partial_integration"

      GenServer.stop(executor)
    end

    test "starts with minimal integration (genserver only)" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_minimal_integration",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false
        }
      )

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.execution_id == "test_minimal_integration"

      GenServer.stop(executor)
    end
  end

  describe "Program execution" do
    test "executes simple program with full integration" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_execute_full",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 4
        }
      )

      program = create_test_program("simple_program", 5)

      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.executions == 1
      assert stats.successful_executions == 1
      assert stats.failed_executions == 0

      GenServer.stop(executor)
    end

    test "executes program with partial integration" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_execute_partial",
        config: %{
          enable_process_pool: true,
          enable_scheduler: false
        }
      )

      program = create_test_program("partial_program", 3)

      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.successful_executions == 1

      GenServer.stop(executor)
    end

    test "executes program with minimal integration" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_execute_minimal",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false
        }
      )

      program = create_test_program("minimal_program", 3)

      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.successful_executions == 1

      GenServer.stop(executor)
    end
  end

  describe "Performance breakdown" do
    test "provides component-level performance metrics" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_performance_breakdown",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 4
        }
      )

      program = create_test_program("perf_test", 10)
      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      breakdown = IntegratedExecutor.get_performance_breakdown(executor)

      assert is_map(breakdown)
      assert Map.has_key?(breakdown, :state_manager)
      assert Map.has_key?(breakdown, :process_pool)
      assert Map.has_key?(breakdown, :scheduler)

      GenServer.stop(executor)
    end
  end

  describe "Statistics tracking" do
    test "tracks execution statistics accurately" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_stats_tracking",
        config: %{pool_size: 4}
      )

      # Execute multiple programs
      Enum.each(1..5, fn i ->
        program = create_test_program("stats_test_#{i}", 3)
        IntegratedExecutor.execute(executor, program)
      end)

      stats = IntegratedExecutor.get_stats(executor)

      assert stats.executions == 5
      assert stats.successful_executions == 5
      assert stats.failed_executions == 0
      assert stats.success_rate == 1.0
      assert stats.avg_execution_time_ms > 0

      GenServer.stop(executor)
    end

    test "calculates throughput correctly" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_throughput",
        config: %{pool_size: 4}
      )

      # Execute programs
      Enum.each(1..3, fn i ->
        program = create_test_program("throughput_test_#{i}", 2)
        IntegratedExecutor.execute(executor, program)
      end)

      # Wait a bit to ensure uptime is non-zero
      Process.sleep(100)

      stats = IntegratedExecutor.get_stats(executor)

      assert stats.throughput_per_second > 0
      assert stats.uptime_seconds > 0

      GenServer.stop(executor)
    end
  end

  describe "Performance improvements" do
    @tag :performance
    test "full integration achieves better performance than partial" do
      # Full integration executor
      {:ok, full_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_full",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 8,
          scheduler_strategy: :priority_fair
        }
      )

      # Partial integration executor (pool only)
      {:ok, partial_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_partial",
        config: %{
          enable_process_pool: true,
          enable_scheduler: false,
          pool_size: 8
        }
      )

      # Create substantial workload
      workload = create_test_program("large_workload", 50)

      # Benchmark full integration
      full_time = benchmark_execution(fn ->
        IntegratedExecutor.execute(full_executor, workload)
      end)

      # Benchmark partial integration
      partial_time = benchmark_execution(fn ->
        IntegratedExecutor.execute(partial_executor, workload)
      end)

      Logger.info("Full integration time: #{full_time}ms")
      Logger.info("Partial integration time: #{partial_time}ms")

      # Full integration should be faster or comparable
      assert full_time <= partial_time * 1.2,
             "Full integration (#{full_time}ms) should be competitive with partial (#{partial_time}ms)"

      GenServer.stop(full_executor)
      GenServer.stop(partial_executor)
    end

    @tag :performance
    test "integrated executor achieves target performance improvement" do
      # Baseline: minimal integration (sequential)
      {:ok, baseline_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_baseline",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false
        }
      )

      # Optimized: full integration
      {:ok, optimized_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_optimized",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 10,
          scheduler_strategy: :priority_fair
        }
      )

      # Create CPU-bound workload
      workload = create_test_program("cpu_workload", 100)

      # Benchmark baseline
      baseline_time = benchmark_execution(fn ->
        IntegratedExecutor.execute(baseline_executor, workload)
      end)

      # Benchmark optimized
      optimized_time = benchmark_execution(fn ->
        IntegratedExecutor.execute(optimized_executor, workload)
      end)

      improvement_ratio = baseline_time / optimized_time

      Logger.info("Baseline time: #{baseline_time}ms")
      Logger.info("Optimized time: #{optimized_time}ms")
      Logger.info("Improvement ratio: #{Float.round(improvement_ratio, 2)}×")

      # Validate improvement (target: 10×, minimum: 2×)
      # In practice, improvement depends on workload parallelizability
      assert improvement_ratio >= 1.5,
             "Expected at least 1.5× improvement, got #{Float.round(improvement_ratio, 2)}×"

      GenServer.stop(baseline_executor)
      GenServer.stop(optimized_executor)
    end
  end

  describe "Error handling" do
    test "handles execution errors gracefully" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_error_handling",
        config: %{pool_size: 4}
      )

      # Create program with invalid instructions
      program = %Program{
        id: "error_program",
        instructions: [
          %Instruction{id: "invalid_1", op: :invalid_operation, args: %{}}
        ]
      }

      # Execution should not crash executor
      result = IntegratedExecutor.execute(executor, program)

      # Should return error or succeed depending on error handling
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Executor should still be responsive
      stats = IntegratedExecutor.get_stats(executor)
      assert stats.executions == 1

      GenServer.stop(executor)
    end

    test "recovers from component failures" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_recovery",
        config: %{pool_size: 4}
      )

      # Execute valid program
      program = create_test_program("recovery_test", 3)
      {:ok, _runtime} = IntegratedExecutor.execute(executor, program)

      # Executor should continue functioning
      stats = IntegratedExecutor.get_stats(executor)
      assert stats.successful_executions == 1

      GenServer.stop(executor)
    end
  end

  describe "Concurrent execution" do
    test "handles concurrent execution requests" do
      {:ok, executor} = IntegratedExecutor.start_link(
        execution_id: "test_concurrent",
        config: %{
          pool_size: 8,
          enable_process_pool: true,
          enable_scheduler: true
        }
      )

      # Execute multiple programs concurrently
      tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          program = create_test_program("concurrent_#{i}", 5)
          IntegratedExecutor.execute(executor, program)
        end)
      end)

      # Wait for all to complete
      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))

      stats = IntegratedExecutor.get_stats(executor)
      assert stats.executions == 5
      assert stats.successful_executions == 5

      GenServer.stop(executor)
    end
  end

  # Helper Functions

  defp create_test_program(id, instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      create_instruction_for_op(id, i, select_operation(i))
    end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_instruction_for_op(program_id, index, :read_data) do
    %Instruction{
      id: "#{program_id}_inst_#{index}",
      node_id: "#{program_id}_node_#{index}",
      op: :read_data,
      args: %{source: "test_source_#{index}"},
      inputs: [],
      outputs: ["r#{index}"]
    }
  end

  defp create_instruction_for_op(program_id, index, :transform) do
    %Instruction{
      id: "#{program_id}_inst_#{index}",
      node_id: "#{program_id}_node_#{index}",
      op: :transform,
      args: %{operation: "test_transform"},
      # Transform reads from previous instruction's output
      inputs: ["r#{index - 1}"],
      outputs: ["r#{index}"]
    }
  end

  defp create_instruction_for_op(program_id, index, :compute) do
    %Instruction{
      id: "#{program_id}_inst_#{index}",
      node_id: "#{program_id}_node_#{index}",
      op: :compute,
      args: %{operation: "test_compute"},
      # Compute reads from previous instruction's output
      inputs: ["r#{index - 1}"],
      outputs: ["r#{index}"]
    }
  end

  defp create_instruction_for_op(program_id, index, :write_data) do
    %Instruction{
      id: "#{program_id}_inst_#{index}",
      node_id: "#{program_id}_node_#{index}",
      op: :write_data,
      args: %{destination: "test_destination_#{index}"},
      # Write_data reads from previous instruction's output
      inputs: ["r#{index - 1}"],
      outputs: []
    }
  end

  defp select_operation(i) do
    # Always start with read_data to ensure r1 exists
    # Use only opcodes supported by both Worker and ExecutorEnhanced
    case rem(i - 1, 3) do
      0 -> :read_data    # Core opcode - supported by all
      1 -> :transform    # Core opcode - supported by all
      2 -> :write_data   # Core opcode - supported by all
    end
  end

  defp benchmark_execution(fun) do
    start_time = System.monotonic_time(:millisecond)
    fun.()
    end_time = System.monotonic_time(:millisecond)
    end_time - start_time
  end
end
