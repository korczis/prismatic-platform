defmodule PVM.GenServerExecutorTest do
  @moduledoc """
  Comprehensive test suite for GenServer-based PVM executor.

  Tests both functionality and performance improvements over the standard executor.
  """

  use ExUnit.Case, async: true

  alias PVM.{GenServerExecutor, Executor, Program, Runtime, Instruction}

  require Logger

  describe "GenServerExecutor functionality" do
    test "starts and stops successfully" do
      {:ok, executor} = GenServerExecutor.start_link()

      assert Process.alive?(executor)

      :ok = GenServerExecutor.stop(executor)

      # Give it a moment to shut down
      Process.sleep(10)
      refute Process.alive?(executor)
    end

    test "executes simple program successfully" do
      {:ok, executor} = GenServerExecutor.start_link()

      program = create_test_program()
      {:ok, result} = GenServerExecutor.execute(executor, program)

      assert %Runtime{} = result
      assert Runtime.stats(result).completed_instructions > 0

      GenServerExecutor.stop(executor)
    end

    test "handles program execution errors gracefully" do
      {:ok, executor} = GenServerExecutor.start_link()

      # Create program with invalid instruction
      program = create_invalid_program()

      assert {:error, _reason} = GenServerExecutor.execute(executor, program)

      GenServerExecutor.stop(executor)
    end

    test "provides execution statistics" do
      {:ok, executor} = GenServerExecutor.start_link()

      program = create_test_program()
      {:ok, _result} = GenServerExecutor.execute(executor, program)

      stats = GenServerExecutor.stats(executor)

      assert is_map(stats)
      assert stats.instructions_executed >= 0
      assert is_number(stats.execution_duration)

      GenServerExecutor.stop(executor)
    end

    test "supports concurrent program execution" do
      {:ok, executor} = GenServerExecutor.start_link(max_parallel_instructions: 4)

      programs = Enum.map(1..3, fn i -> create_test_program("program_#{i}") end)

      # Execute programs concurrently
      tasks = Enum.map(programs, fn program ->
        Task.async(fn ->
          GenServerExecutor.execute(executor, program)
        end)
      end)

      results = Task.await_many(tasks, 10_000)

      # All executions should succeed
      Enum.each(results, fn result ->
        assert {:ok, %Runtime{}} = result
      end)

      GenServerExecutor.stop(executor)
    end
  end

  describe "Performance optimizations" do
    @tag :performance
    test "GenServer executor is faster than sequential executor" do
      # Create moderately complex program
      program = create_complex_test_program()

      # Benchmark sequential executor
      sequential_time = benchmark_execution(fn ->
        Executor.execute(program)
      end)

      # Benchmark GenServer executor
      {:ok, genserver_executor} = GenServerExecutor.start_link(max_parallel_instructions: 8)

      genserver_time = benchmark_execution(fn ->
        GenServerExecutor.execute(genserver_executor, program)
      end)

      GenServerExecutor.stop(genserver_executor)

      Logger.info("Sequential executor: #{sequential_time}ms")
      Logger.info("GenServer executor: #{genserver_time}ms")

      # GenServer should be significantly faster (at least 1.5× improvement)
      improvement_ratio = sequential_time / genserver_time

      assert improvement_ratio >= 1.5,
             "Expected at least 1.5× improvement, got #{Float.round(improvement_ratio, 2)}×"
    end

    @tag :performance
    test "scales with parallel instructions" do
      {:ok, executor_small} = GenServerExecutor.start_link(max_parallel_instructions: 2)
      {:ok, executor_large} = GenServerExecutor.start_link(max_parallel_instructions: 8)

      program = create_parallel_test_program()

      # Benchmark with different parallelism levels
      time_small = benchmark_execution(fn ->
        GenServerExecutor.execute(executor_small, program)
      end)

      time_large = benchmark_execution(fn ->
        GenServerExecutor.execute(executor_large, program)
      end)

      GenServerExecutor.stop(executor_small)
      GenServerExecutor.stop(executor_large)

      Logger.info("Small pool (2): #{time_small}ms")
      Logger.info("Large pool (8): #{time_large}ms")

      # Larger pool should be faster for parallel workloads
      improvement = time_small / time_large

      assert improvement >= 1.2,
             "Expected scaling improvement, got #{Float.round(improvement, 2)}×"
    end

    @tag :performance
    test "cache effectiveness improves performance" do
      {:ok, executor} = GenServerExecutor.start_link()

      program = create_repetitive_test_program()

      # First execution (cold cache)
      time_first = benchmark_execution(fn ->
        GenServerExecutor.execute(executor, program)
      end)

      # Second execution (warm cache)
      time_second = benchmark_execution(fn ->
        GenServerExecutor.execute(executor, program)
      end)

      GenServerExecutor.stop(executor)

      Logger.info("First execution (cold): #{time_first}ms")
      Logger.info("Second execution (warm): #{time_second}ms")

      # Second execution should be faster due to caching
      cache_improvement = time_first / time_second

      assert cache_improvement >= 1.1,
             "Expected cache improvement, got #{Float.round(cache_improvement, 2)}×"
    end
  end

  describe "Memory efficiency" do
    test "maintains reasonable memory usage under load" do
      {:ok, executor} = GenServerExecutor.start_link()

      initial_memory = :erlang.memory(:processes)

      # Execute many programs
      programs = Enum.map(1..10, fn i -> create_test_program("load_test_#{i}") end)

      Enum.each(programs, fn program ->
        {:ok, _result} = GenServerExecutor.execute(executor, program)
      end)

      final_memory = :erlang.memory(:processes)
      memory_growth = final_memory - initial_memory

      GenServerExecutor.stop(executor)

      # Memory growth should be reasonable (less than 10MB)
      assert memory_growth < 10_000_000,
             "Excessive memory growth: #{div(memory_growth, 1_000_000)}MB"
    end
  end

  describe "Error handling" do
    test "recovers from worker failures" do
      {:ok, executor} = GenServerExecutor.start_link(max_parallel_instructions: 2)

      # Create program that will cause worker failure
      failing_program = create_failing_program()

      # This should fail gracefully
      assert {:error, _reason} = GenServerExecutor.execute(executor, failing_program)

      # Executor should still work for subsequent programs
      good_program = create_test_program()
      assert {:ok, _result} = GenServerExecutor.execute(executor, good_program)

      GenServerExecutor.stop(executor)
    end

    test "handles timeouts appropriately" do
      {:ok, executor} = GenServerExecutor.start_link()

      # Create program with very short timeout
      timeout_program = create_test_program()

      # Execute with very short timeout
      assert {:error, _reason} = GenServerExecutor.execute(executor, timeout_program, execution_timeout: 1)

      GenServerExecutor.stop(executor)
    end
  end

  # Test program creation helpers

  defp create_test_program(id \\ "test_program") do
    instructions = [
      %Instruction{
        id: "read_1",
        op: :read_data,
        args: %{source: "test_source"},
        inputs: [],
        outputs: ["reg_1"],
        metadata: %{}
      },
      %Instruction{
        id: "transform_1",
        op: :transform,
        args: %{operation: "test_transform"},
        inputs: ["reg_1"],
        outputs: ["reg_2"],
        metadata: %{}
      },
      %Instruction{
        id: "write_1",
        op: :write_output,
        args: %{destination: "test_output"},
        inputs: ["reg_2"],
        outputs: ["reg_3"],
        metadata: %{}
      }
    ]

    %Program{
      source_ir_id: id,
      instructions: instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  defp create_complex_test_program do
    instructions = [
      # Read operations
      %Instruction{id: "read_1", op: :read_data, args: %{source: "source_1"}, inputs: [], outputs: ["reg_1"], metadata: %{}},
      %Instruction{id: "read_2", op: :read_data, args: %{source: "source_2"}, inputs: [], outputs: ["reg_2"], metadata: %{}},
      %Instruction{id: "read_3", op: :read_data, args: %{source: "source_3"}, inputs: [], outputs: ["reg_3"], metadata: %{}},

      # Transform operations
      %Instruction{id: "transform_1", op: :transform, args: %{operation: "normalize"}, inputs: ["reg_1"], outputs: ["reg_4"], metadata: %{}},
      %Instruction{id: "transform_2", op: :transform, args: %{operation: "filter"}, inputs: ["reg_2"], outputs: ["reg_5"], metadata: %{}},
      %Instruction{id: "transform_3", op: :transform, args: %{operation: "enrich"}, inputs: ["reg_3"], outputs: ["reg_6"], metadata: %{}},

      # Aggregate operations
      %Instruction{id: "aggregate_1", op: :aggregate, args: %{operation: "merge"}, inputs: ["reg_4", "reg_5"], outputs: ["reg_7"], metadata: %{}},
      %Instruction{id: "aggregate_2", op: :aggregate, args: %{operation: "join"}, inputs: ["reg_6", "reg_7"], outputs: ["reg_8"], metadata: %{}},

      # Final output
      %Instruction{id: "output_1", op: :write_output, args: %{destination: "final_result"}, inputs: ["reg_8"], outputs: ["reg_9"], metadata: %{}}
    ]

    %Program{
      source_ir_id: "complex_test_program",
      instructions: instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  defp create_parallel_test_program do
    instructions = [
      # Parallel read operations (can execute concurrently)
      %Instruction{id: "parallel_read_1", op: :read_data, args: %{source: "source_1"}, inputs: [], outputs: ["reg_1"], metadata: %{}},
      %Instruction{id: "parallel_read_2", op: :read_data, args: %{source: "source_2"}, inputs: [], outputs: ["reg_2"], metadata: %{}},
      %Instruction{id: "parallel_read_3", op: :read_data, args: %{source: "source_3"}, inputs: [], outputs: ["reg_3"], metadata: %{}},
      %Instruction{id: "parallel_read_4", op: :read_data, args: %{source: "source_4"}, inputs: [], outputs: ["reg_4"], metadata: %{}},

      # Parallel transform operations
      %Instruction{id: "parallel_transform_1", op: :transform, args: %{operation: "process_1"}, inputs: ["reg_1"], outputs: ["reg_5"], metadata: %{}},
      %Instruction{id: "parallel_transform_2", op: :transform, args: %{operation: "process_2"}, inputs: ["reg_2"], outputs: ["reg_6"], metadata: %{}},
      %Instruction{id: "parallel_transform_3", op: :transform, args: %{operation: "process_3"}, inputs: ["reg_3"], outputs: ["reg_7"], metadata: %{}},
      %Instruction{id: "parallel_transform_4", op: :transform, args: %{operation: "process_4"}, inputs: ["reg_4"], outputs: ["reg_8"], metadata: %{}},

      # Final aggregation (depends on all transforms)
      %Instruction{
        id: "final_aggregate",
        op: :aggregate,
        args: %{operation: "combine_all"},
        inputs: ["reg_5", "reg_6", "reg_7", "reg_8"],
        outputs: ["reg_final"],
        metadata: %{}
      },

      # Output
      %Instruction{id: "final_output", op: :write_output, args: %{destination: "parallel_result"}, inputs: ["reg_final"], outputs: ["reg_output"], metadata: %{}}
    ]

    %Program{
      source_ir_id: "parallel_test_program",
      instructions: instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  defp create_repetitive_test_program do
    # Create program with repeated operations (good for cache testing)
    base_instructions = [
      %Instruction{id: "read_base", op: :read_data, args: %{source: "cache_test_source"}, inputs: [], outputs: ["reg_base"], metadata: %{}},
    ]

    # Create 5 identical transform operations
    transform_instructions = Enum.map(1..5, fn i ->
      %Instruction{
        id: "transform_#{i}",
        op: :transform,
        args: %{operation: "identical_operation"},  # Same operation - should be cacheable
        inputs: ["reg_base"],
        outputs: ["reg_transform_#{i}"],
        metadata: %{}
      }
    end)

    final_instruction = [
      %Instruction{
        id: "final_aggregate",
        op: :aggregate,
        args: %{operation: "merge_identical"},
        inputs: Enum.map(1..5, fn i -> "reg_transform_#{i}" end),
        outputs: ["reg_final"],
        metadata: %{}
      }
    ]

    all_instructions = base_instructions ++ transform_instructions ++ final_instruction

    %Program{
      source_ir_id: "repetitive_test_program",
      instructions: all_instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  defp create_invalid_program do
    instructions = [
      %Instruction{
        id: "invalid_1",
        op: :unknown_operation,  # This will cause an error
        args: %{},
        inputs: [],
        outputs: ["reg_1"],
        metadata: %{}
      }
    ]

    %Program{
      source_ir_id: "invalid_test_program",
      instructions: instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  defp create_failing_program do
    instructions = [
      %Instruction{
        id: "failing_instruction",
        op: :read_data,
        args: %{source: "non_existent_source"},  # This might cause failure
        inputs: [],
        outputs: ["reg_1"],
        metadata: %{should_fail: true}
      }
    ]

    %Program{
      source_ir_id: "failing_test_program",
      instructions: instructions,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  # Performance benchmarking helper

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
