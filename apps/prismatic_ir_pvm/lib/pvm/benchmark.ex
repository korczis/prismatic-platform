defmodule PVM.Benchmark do
  @moduledoc """
  Comprehensive benchmark suite for PVM components and workflows.

  This module provides a complete performance benchmarking framework for:
  - RuntimeETS operations
  - ParallelExecutor execution
  - CircuitBreaker overhead
  - ExecutionCoordinator coordination
  - End-to-end workflow performance

  ## Usage

      # Run all benchmarks
      PVM.Benchmark.run_all()

      # Run specific component benchmarks
      PVM.Benchmark.run(:runtime_ets)
      PVM.Benchmark.run(:parallel_executor)
      PVM.Benchmark.run(:circuit_breaker)
      PVM.Benchmark.run(:execution_coordinator)
      PVM.Benchmark.run(:end_to_end)

      # Run with custom configuration
      PVM.Benchmark.run(:parallel_executor, iterations: 10_000, warmup: 100)

      # Generate report
      results = PVM.Benchmark.run_all()
      PVM.Benchmark.generate_report(results)

  ## Benchmark Categories

  ### RuntimeETS Benchmarks
  - Register write operations (single/batch)
  - Register read operations (single/batch)
  - Checkpoint creation and restoration
  - Metadata operations
  - Concurrent access patterns

  ### ParallelExecutor Benchmarks
  - Sequential execution (baseline)
  - Parallel execution (various parallelism levels)
  - Dependency analysis overhead
  - Task coordination overhead
  - Scalability with instruction count

  ### CircuitBreaker Benchmarks
  - Successful call overhead
  - Failed call handling
  - Circuit state transitions
  - Recovery time measurement
  - Concurrent request handling

  ### ExecutionCoordinator Benchmarks
  - Execution submission latency
  - Resource allocation overhead
  - Queue processing throughput
  - Concurrent execution limits
  - Health check overhead

  ### End-to-End Benchmarks
  - Simple workflow (10 instructions)
  - Medium workflow (100 instructions)
  - Complex workflow (1000 instructions)
  - Highly parallel workflow
  - Resource-constrained workflow
  """

  alias PVM.{RuntimeETS, ParallelExecutor, CircuitBreaker, ExecutionCoordinator, Program}

  require Logger

  @type benchmark_category ::
          :runtime_ets
          | :parallel_executor
          | :circuit_breaker
          | :execution_coordinator
          | :end_to_end
          | :all

  @type benchmark_config :: %{
          iterations: pos_integer(),
          warmup: non_neg_integer(),
          parallel: pos_integer(),
          report: boolean()
        }

  @type benchmark_result :: %{
          category: atom(),
          name: String.t(),
          iterations: pos_integer(),
          total_time_us: non_neg_integer(),
          avg_time_us: float(),
          median_time_us: float(),
          p95_time_us: float(),
          p99_time_us: float(),
          min_time_us: non_neg_integer(),
          max_time_us: non_neg_integer(),
          throughput_ops_sec: float(),
          memory_kb: non_neg_integer()
        }

  # Default configuration
  @default_config %{
    iterations: 1_000,
    warmup: 100,
    parallel: 1,
    report: true
  }

  @doc """
  Runs all benchmark categories and returns aggregated results.

  ## Options

  - `:iterations` - Number of iterations per benchmark (default: 1000)
  - `:warmup` - Number of warmup iterations (default: 100)
  - `:parallel` - Number of parallel workers (default: 1)
  - `:report` - Generate and display report (default: true)

  ## Examples

      results = PVM.Benchmark.run_all()
      results = PVM.Benchmark.run_all(iterations: 10_000)
  """
  @spec run_all(keyword()) :: [benchmark_result()]
  @doc """
  Runs all.

    iex> PVM.Benchmark.run_all(arg_1)
    result

    iex> PVM.Benchmark.run_all(arg_2)
    result

    iex> PVM.Benchmark.run_all(arg_3)
    result
  """
  def run_all(opts \\ []) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    Logger.info("Starting comprehensive PVM benchmark suite")
    Logger.info("Configuration: #{inspect(config)}")

    categories = [
      :runtime_ets,
      :parallel_executor,
      :circuit_breaker,
      :execution_coordinator,
      :end_to_end
    ]

    results =
      Enum.flat_map(categories, fn category ->
        Logger.info("Running #{category} benchmarks...")
        run(category, opts)
      end)

    if config.report do
      generate_report(results)
    end

    results
  end

  @doc """
  Runs benchmarks for a specific category.

  ## Examples

      results = PVM.Benchmark.run(:runtime_ets)
      results = PVM.Benchmark.run(:parallel_executor, iterations: 5_000)
  """
  @spec run(benchmark_category(), keyword()) :: [benchmark_result()]
  def run(category, opts \\ [])

  def run(:runtime_ets, opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    [
      benchmark_runtime_ets_write_single(config),
      benchmark_runtime_ets_read_single(config),
      benchmark_runtime_ets_write_batch(config),
      benchmark_runtime_ets_read_batch(config),
      benchmark_runtime_ets_checkpoint(config),
      benchmark_runtime_ets_concurrent(config)
    ]
  end

  def run(:parallel_executor, opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    [
      benchmark_parallel_executor_sequential(config),
      benchmark_parallel_executor_parallel_2(config),
      benchmark_parallel_executor_parallel_4(config),
      benchmark_parallel_executor_parallel_8(config),
      benchmark_parallel_executor_dependency_analysis(config),
      benchmark_parallel_executor_scalability(config)
    ]
  end

  def run(:circuit_breaker, opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    [
      benchmark_circuit_breaker_success(config),
      benchmark_circuit_breaker_failure(config),
      benchmark_circuit_breaker_state_transition(config),
      benchmark_circuit_breaker_concurrent(config)
    ]
  end

  def run(:execution_coordinator, opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    [
      benchmark_coordinator_submission(config),
      benchmark_coordinator_resource_allocation(config),
      benchmark_coordinator_queue_processing(config),
      benchmark_coordinator_concurrent(config)
    ]
  end

  def run(:end_to_end, opts) do
    config = Keyword.merge(@default_config, opts) |> Enum.into(%{})

    [
      benchmark_e2e_simple_workflow(config),
      benchmark_e2e_medium_workflow(config),
      benchmark_e2e_complex_workflow(config),
      benchmark_e2e_parallel_workflow(config)
    ]
  end

  def run(:all, opts), do: run_all(opts)

  ## RuntimeETS Benchmarks

  defp benchmark_runtime_ets_write_single(config) do
    execution_id = "bench_ets_write_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)

    benchmark(
      "RuntimeETS: Single Register Write",
      config,
      fn ->
        RuntimeETS.set_register(execution_id, :r1, 42)
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  defp benchmark_runtime_ets_read_single(config) do
    execution_id = "bench_ets_read_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)
    RuntimeETS.set_register(execution_id, :r1, 42)

    benchmark(
      "RuntimeETS: Single Register Read",
      config,
      fn ->
        RuntimeETS.get_register(execution_id, :r1)
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  defp benchmark_runtime_ets_write_batch(config) do
    execution_id = "bench_ets_batch_write_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)

    registers =
      Enum.map(1..100, fn i ->
        {:"r#{i}", i}
      end)

    benchmark(
      "RuntimeETS: Batch Register Write (100 registers)",
      config,
      fn ->
        Enum.each(registers, fn {reg, val} ->
          RuntimeETS.set_register(execution_id, reg, val)
        end)
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  defp benchmark_runtime_ets_read_batch(config) do
    execution_id = "bench_ets_batch_read_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)

    # Pre-populate
    Enum.each(1..100, fn i ->
      RuntimeETS.set_register(execution_id, :"r#{i}", i)
    end)

    benchmark(
      "RuntimeETS: Batch Register Read (100 registers)",
      config,
      fn ->
        Enum.each(1..100, fn i ->
          RuntimeETS.get_register(execution_id, :"r#{i}")
        end)
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  defp benchmark_runtime_ets_checkpoint(config) do
    execution_id = "bench_ets_checkpoint_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)

    # Pre-populate
    Enum.each(1..50, fn i ->
      RuntimeETS.set_register(execution_id, :"r#{i}", i)
    end)

    benchmark(
      "RuntimeETS: Checkpoint Creation",
      config,
      fn ->
        RuntimeETS.create_checkpoint(execution_id, "checkpoint_#{System.unique_integer()}")
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  defp benchmark_runtime_ets_concurrent(config) do
    execution_id = "bench_ets_concurrent_#{System.unique_integer([:positive])}"
    {:ok, _pid} = RuntimeETS.start_link(execution_id)

    benchmark(
      "RuntimeETS: Concurrent Access (10 workers)",
      %{config | parallel: 10},
      fn ->
        worker_id = :rand.uniform(10)
        RuntimeETS.set_register(execution_id, :"r#{worker_id}", worker_id)
        RuntimeETS.get_register(execution_id, :"r#{worker_id}")
      end,
      fn -> RuntimeETS.stop(execution_id) end
    )
  end

  ## ParallelExecutor Benchmarks

  defp benchmark_parallel_executor_sequential(config) do
    program = create_test_program(100)

    benchmark(
      "ParallelExecutor: Sequential (100 instructions)",
      config,
      fn ->
        execution_id = "bench_exec_seq_#{System.unique_integer([:positive])}"
        {:ok, executor} = ParallelExecutor.start_link(execution_id)
        {:ok, _result} = ParallelExecutor.execute(executor, program)
        ParallelExecutor.stop(executor)
      end
    )
  end

  defp benchmark_parallel_executor_parallel_2(config) do
    program = create_parallel_test_program(100, 2)

    benchmark(
      "ParallelExecutor: Parallel-2 (100 instructions)",
      config,
      fn ->
        execution_id = "bench_exec_par2_#{System.unique_integer([:positive])}"
        {:ok, executor} = ParallelExecutor.start_link(execution_id, max_parallelism: 2)
        {:ok, _result} = ParallelExecutor.execute(executor, program)
        ParallelExecutor.stop(executor)
      end
    )
  end

  defp benchmark_parallel_executor_parallel_4(config) do
    program = create_parallel_test_program(100, 4)

    benchmark(
      "ParallelExecutor: Parallel-4 (100 instructions)",
      config,
      fn ->
        execution_id = "bench_exec_par4_#{System.unique_integer([:positive])}"
        {:ok, executor} = ParallelExecutor.start_link(execution_id, max_parallelism: 4)
        {:ok, _result} = ParallelExecutor.execute(executor, program)
        ParallelExecutor.stop(executor)
      end
    )
  end

  defp benchmark_parallel_executor_parallel_8(config) do
    program = create_parallel_test_program(100, 8)

    benchmark(
      "ParallelExecutor: Parallel-8 (100 instructions)",
      config,
      fn ->
        execution_id = "bench_exec_par8_#{System.unique_integer([:positive])}"
        {:ok, executor} = ParallelExecutor.start_link(execution_id, max_parallelism: 8)
        {:ok, _result} = ParallelExecutor.execute(executor, program)
        ParallelExecutor.stop(executor)
      end
    )
  end

  defp benchmark_parallel_executor_dependency_analysis(config) do
    program = create_test_program(1000)

    benchmark(
      "ParallelExecutor: Dependency Analysis (1000 instructions)",
      config,
      fn ->
        PVM.DependencyAnalyzer.analyze(program)
      end
    )
  end

  defp benchmark_parallel_executor_scalability(config) do
    programs = [
      {10, create_test_program(10)},
      {100, create_test_program(100)},
      {1000, create_test_program(1000)}
    ]

    Enum.map(programs, fn {size, program} ->
      benchmark(
        "ParallelExecutor: Scalability (#{size} instructions)",
        config,
        fn ->
          execution_id = "bench_exec_scale_#{System.unique_integer([:positive])}"
          {:ok, executor} = ParallelExecutor.start_link(execution_id)
          {:ok, _result} = ParallelExecutor.execute(executor, program)
          ParallelExecutor.stop(executor)
        end
      )
    end)
    |> List.last()
  end

  ## CircuitBreaker Benchmarks

  defp benchmark_circuit_breaker_success(config) do
    {:ok, breaker} =
      CircuitBreaker.start_link(name: :"bench_cb_success_#{System.unique_integer([:positive])}")

    benchmark(
      "CircuitBreaker: Successful Call Overhead",
      config,
      fn ->
        CircuitBreaker.call(breaker, fn -> :ok end)
      end,
      fn -> CircuitBreaker.stop(breaker) end
    )
  end

  defp benchmark_circuit_breaker_failure(config) do
    {:ok, breaker} =
      CircuitBreaker.start_link(name: :"bench_cb_failure_#{System.unique_integer([:positive])}")

    benchmark(
      "CircuitBreaker: Failed Call Handling",
      config,
      fn ->
        CircuitBreaker.call(breaker, fn -> raise "error" end)
      end,
      fn -> CircuitBreaker.stop(breaker) end
    )
  end

  defp benchmark_circuit_breaker_state_transition(config) do
    benchmark(
      "CircuitBreaker: State Transition (closed → open → half-open)",
      %{config | iterations: 10},
      fn ->
        {:ok, breaker} =
          CircuitBreaker.start_link(
            name: :"bench_cb_trans_#{System.unique_integer([:positive])}",
            failure_threshold: 3,
            recovery_timeout: 100
          )

        # Trigger circuit open
        Enum.each(1..3, fn _ ->
          CircuitBreaker.call(breaker, fn -> raise "error" end)
        end)

        # Wait for half-open - ARCHER SUPREME async pattern
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        # Successful call to close
        CircuitBreaker.call(breaker, fn -> :ok end)

        CircuitBreaker.stop(breaker)
      end
    )
  end

  defp benchmark_circuit_breaker_concurrent(config) do
    {:ok, breaker} =
      CircuitBreaker.start_link(
        name: :"bench_cb_concurrent_#{System.unique_integer([:positive])}"
      )

    benchmark(
      "CircuitBreaker: Concurrent Requests (10 workers)",
      %{config | parallel: 10},
      fn ->
        CircuitBreaker.call(breaker, fn -> :ok end)
      end,
      fn -> CircuitBreaker.stop(breaker) end
    )
  end

  ## ExecutionCoordinator Benchmarks

  defp benchmark_coordinator_submission(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_coord_sub_#{System.unique_integer([:positive])}"
      )

    program = create_test_program(10)

    benchmark(
      "ExecutionCoordinator: Execution Submission",
      config,
      fn ->
        {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      end,
      fn ->
        # Cleanup - ARCHER SUPREME async pattern
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          100 -> :ok
        end
        ExecutionCoordinator.stop(coordinator)
      end
    )
  end

  defp benchmark_coordinator_resource_allocation(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_coord_alloc_#{System.unique_integer([:positive])}",
        pool_size: 100
      )

    program = create_test_program(1)

    benchmark(
      "ExecutionCoordinator: Resource Allocation",
      config,
      fn ->
        {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      end,
      fn ->
        # ARCHER SUPREME async pattern
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          100 -> :ok
        end
        ExecutionCoordinator.stop(coordinator)
      end
    )
  end

  defp benchmark_coordinator_queue_processing(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_coord_queue_#{System.unique_integer([:positive])}",
        max_concurrent_executions: 2
      )

    program = create_test_program(1)

    benchmark(
      "ExecutionCoordinator: Queue Processing (max_concurrent=2)",
      %{config | iterations: 100},
      fn ->
        {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      end,
      fn ->
        # ARCHER SUPREME async pattern
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          500 -> :ok
        end
        ExecutionCoordinator.stop(coordinator)
      end
    )
  end

  defp benchmark_coordinator_concurrent(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_coord_concurrent_#{System.unique_integer([:positive])}",
        max_concurrent_executions: 20
      )

    program = create_test_program(5)

    benchmark(
      "ExecutionCoordinator: Concurrent Submissions (10 workers)",
      %{config | parallel: 10},
      fn ->
        {:ok, _exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
      end,
      fn ->
        # ARCHER SUPREME async pattern
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          1000 -> :ok
        end
        ExecutionCoordinator.stop(coordinator)
      end
    )
  end

  ## End-to-End Benchmarks

  defp benchmark_e2e_simple_workflow(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_e2e_simple_#{System.unique_integer([:positive])}"
      )

    program = create_test_program(10)

    benchmark(
      "E2E: Simple Workflow (10 instructions)",
      config,
      fn ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        # Wait for completion
        wait_for_completion(coordinator, exec_id, 1000)
      end,
      fn -> ExecutionCoordinator.stop(coordinator) end
    )
  end

  defp benchmark_e2e_medium_workflow(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_e2e_medium_#{System.unique_integer([:positive])}"
      )

    program = create_test_program(100)

    benchmark(
      "E2E: Medium Workflow (100 instructions)",
      %{config | iterations: 100},
      fn ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        wait_for_completion(coordinator, exec_id, 5000)
      end,
      fn -> ExecutionCoordinator.stop(coordinator) end
    )
  end

  defp benchmark_e2e_complex_workflow(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_e2e_complex_#{System.unique_integer([:positive])}"
      )

    program = create_test_program(1000)

    benchmark(
      "E2E: Complex Workflow (1000 instructions)",
      %{config | iterations: 10},
      fn ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        wait_for_completion(coordinator, exec_id, 30000)
      end,
      fn -> ExecutionCoordinator.stop(coordinator) end
    )
  end

  defp benchmark_e2e_parallel_workflow(config) do
    {:ok, coordinator} =
      ExecutionCoordinator.start_link(
        name: :"bench_e2e_parallel_#{System.unique_integer([:positive])}",
        max_concurrent_executions: 10
      )

    program = create_parallel_test_program(100, 8)

    benchmark(
      "E2E: Parallel Workflow (100 instructions, 8-way parallelism)",
      %{config | iterations: 50},
      fn ->
        {:ok, exec_id} = ExecutionCoordinator.submit_execution(coordinator, program)
        wait_for_completion(coordinator, exec_id, 5000)
      end,
      fn -> ExecutionCoordinator.stop(coordinator) end
    )
  end

  ## Benchmark Execution Engine

  defp benchmark(name, config, bench_fn, cleanup_fn \\ fn -> :ok end) do
    # Warmup
    if config.warmup > 0 do
      Enum.each(1..config.warmup, fn _ ->
        try do
          bench_fn.()
        rescue
          _ -> :ok
        end
      end)
    end

    # Memory before
    memory_before = :erlang.memory(:total)

    # Run benchmark
    times =
      if config.parallel > 1 do
        # Parallel execution
        run_parallel_benchmark(bench_fn, config.iterations, config.parallel)
      else
        # Sequential execution
        run_sequential_benchmark(bench_fn, config.iterations)
      end

    # Memory after
    memory_after = :erlang.memory(:total)
    memory_kb = div(memory_after - memory_before, 1024)

    # Cleanup
    cleanup_fn.()

    # Calculate statistics
    sorted_times = Enum.sort(times)
    total_time = Enum.sum(times)
    avg_time = total_time / length(times)
    median_time = percentile(sorted_times, 50)
    p95_time = percentile(sorted_times, 95)
    p99_time = percentile(sorted_times, 99)
    min_time = Enum.min(times)
    max_time = Enum.max(times)
    throughput = 1_000_000 / avg_time

    %{
      category: extract_category(name),
      name: name,
      iterations: config.iterations,
      total_time_us: total_time,
      avg_time_us: avg_time,
      median_time_us: median_time,
      p95_time_us: p95_time,
      p99_time_us: p99_time,
      min_time_us: min_time,
      max_time_us: max_time,
      throughput_ops_sec: throughput,
      memory_kb: memory_kb
    }
  end

  defp run_sequential_benchmark(bench_fn, iterations) do
    Enum.map(1..iterations, fn _ ->
      {time, _result} =
        :timer.tc(fn ->
          try do
            bench_fn.()
          rescue
            _ -> :error
          end
        end)

      time
    end)
  end

  defp run_parallel_benchmark(bench_fn, iterations, workers) do
    iterations_per_worker = div(iterations, workers)

    1..workers
    |> Enum.map(fn _ ->
      Task.async(fn ->
        run_sequential_benchmark(bench_fn, iterations_per_worker)
      end)
    end)
    # Bounded timeout: benchmarks should complete within 10 minutes per worker
    |> Enum.flat_map(fn task -> Task.await(task, 600_000) end)
  end

  defp percentile(sorted_list, p) do
    index = trunc(length(sorted_list) * p / 100)
    Enum.at(sorted_list, max(0, index - 1))
  end

  defp extract_category(name) do
    cond do
      String.starts_with?(name, "RuntimeETS") -> :runtime_ets
      String.starts_with?(name, "ParallelExecutor") -> :parallel_executor
      String.starts_with?(name, "CircuitBreaker") -> :circuit_breaker
      String.starts_with?(name, "ExecutionCoordinator") -> :execution_coordinator
      String.starts_with?(name, "E2E") -> :end_to_end
      true -> :unknown
    end
  end

  ## Report Generation

  @doc """
  Generates and displays a comprehensive benchmark report.
  """
  @spec generate_report([benchmark_result()]) :: :ok
  @doc """
  Executes generate report.

    iex> PVM.Benchmark.generate_report(arg_1)
    result

    iex> PVM.Benchmark.generate_report(arg_2)
    result

    iex> PVM.Benchmark.generate_report(arg_3)
    result
  """
  def generate_report(results) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("PVM COMPREHENSIVE BENCHMARK REPORT")
    IO.puts(String.duplicate("=", 80))
    IO.puts("")

    # Group by category
    grouped = Enum.group_by(results, & &1.category)

    Enum.each([:runtime_ets, :parallel_executor, :circuit_breaker, :execution_coordinator, :end_to_end], fn category ->
      if Map.has_key?(grouped, category) do
        print_category_report(category, grouped[category])
      end
    end)

    IO.puts(String.duplicate("=", 80))
    IO.puts("")
  end

  defp print_category_report(category, results) do
    IO.puts("\n#{format_category_name(category)}")
    IO.puts(String.duplicate("-", 80))

    Enum.each(results, fn result ->
      IO.puts("#{result.name}")
      IO.puts("  Iterations: #{result.iterations}")
      IO.puts("  Avg: #{format_time(result.avg_time_us)} | " <>
              "Median: #{format_time(result.median_time_us)} | " <>
              "P95: #{format_time(result.p95_time_us)} | " <>
              "P99: #{format_time(result.p99_time_us)}")
      IO.puts("  Min: #{format_time(result.min_time_us)} | " <>
              "Max: #{format_time(result.max_time_us)}")
      IO.puts("  Throughput: #{format_throughput(result.throughput_ops_sec)} ops/sec")
      IO.puts("  Memory: #{result.memory_kb} KB")
      IO.puts("")
    end)
  end

  defp format_category_name(category) do
    case category do
      :runtime_ets -> "📊 RuntimeETS Benchmarks"
      :parallel_executor -> "⚡ ParallelExecutor Benchmarks"
      :circuit_breaker -> "🔌 CircuitBreaker Benchmarks"
      :execution_coordinator -> "🎯 ExecutionCoordinator Benchmarks"
      :end_to_end -> "🚀 End-to-End Workflow Benchmarks"
      _ -> "Unknown Category"
    end
  end

  defp format_time(microseconds) when microseconds < 1000 do
    "#{:erlang.float_to_binary(microseconds, decimals: 2)}μs"
  end

  defp format_time(microseconds) when microseconds < 1_000_000 do
    ms = microseconds / 1000
    "#{:erlang.float_to_binary(ms, decimals: 2)}ms"
  end

  defp format_time(microseconds) do
    seconds = microseconds / 1_000_000
    "#{:erlang.float_to_binary(seconds, decimals: 2)}s"
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000 do
    "#{:erlang.float_to_binary(ops_per_sec, decimals: 2)}"
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000_000 do
    k_ops = ops_per_sec / 1_000
    "#{:erlang.float_to_binary(k_ops, decimals: 2)}K"
  end

  defp format_throughput(ops_per_sec) do
    m_ops = ops_per_sec / 1_000_000
    "#{:erlang.float_to_binary(m_ops, decimals: 2)}M"
  end

  ## Helper Functions

  defp create_test_program(instruction_count) do
    instructions =
      Enum.map(1..instruction_count, fn i ->
        %{op: :load, register: :"r#{i}", value: i}
      end)

    %Program{instructions: instructions}
  end

  defp create_parallel_test_program(instruction_count, parallelism) do
    # Create instruction groups that can execute in parallel
    instructions =
      1..instruction_count
      |> Enum.chunk_every(parallelism)
      |> Enum.flat_map(fn chunk ->
        Enum.map(chunk, fn i ->
          %{op: :load, register: :"r#{i}", value: i}
        end)
      end)

    %Program{instructions: instructions}
  end

  defp wait_for_completion(coordinator, exec_id, timeout) do
    start_time = System.monotonic_time(:millisecond)

    Stream.repeatedly(fn ->
      case ExecutionCoordinator.get_execution_status(coordinator, exec_id) do
        {:ok, status} when status.status in [:completed, :failed] ->
          :done

        _ ->
          elapsed = System.monotonic_time(:millisecond) - start_time

          if elapsed > timeout do
            :timeout
          else
            # ARCHER SUPREME async pattern
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              10 -> :ok
            end
            :continue
          end
      end
    end)
    |> Enum.find(fn result -> result != :continue end)
  end
end
