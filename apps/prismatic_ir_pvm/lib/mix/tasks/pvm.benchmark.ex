defmodule Mix.Tasks.Pvm.Benchmark do
  @moduledoc """
  Comprehensive benchmarks for PVM runtime performance validation.

  Validates 50× performance improvement targets:
  - Register access: 100μs → 2μs (50× faster)
  - Instruction throughput: 1,000 ops/sec → 10,000 ops/sec (10× faster)
  - Batch operations: Linear scaling with register count
  - Checkpoint/restore: Sub-millisecond for typical workloads

  ## Usage

      # Run all benchmarks
      mix pvm.benchmark

      # Run specific benchmark suite
      mix pvm.benchmark --suite register_access
      mix pvm.benchmark --suite batch_operations
      mix pvm.benchmark --suite checkpoint_restore

      # Run with different data sizes
      mix pvm.benchmark --size small     # 100 registers
      mix pvm.benchmark --size medium    # 1,000 registers
      mix pvm.benchmark --size large     # 10,000 registers

      # Continuous performance monitoring
      mix pvm.benchmark --continuous --interval 60

  ## Benchmark Suites

  1. **Register Access** - Single register get/put operations
  2. **Batch Operations** - Bulk register operations
  3. **Checkpoint/Restore** - State persistence operations
  4. **Concurrency** - Multi-process access patterns
  5. **Memory Usage** - ETS memory efficiency
  6. **Regression** - Historical performance validation

  ## Performance Targets

  | Operation | Current Target | Stretch Goal | Baseline |
  |-----------|---------------|--------------|----------|
  | Register Get | 2μs | 1μs | 100μs |
  | Register Put | 2μs | 1μs | 100μs |
  | Batch Get (100) | 50μs | 25μs | 10ms |
  | Batch Put (100) | 50μs | 25μs | 10ms |
  | Checkpoint (1K) | 500μs | 250μs | 50ms |
  | Restore (1K) | 1ms | 500μs | 100ms |

  """

  use Mix.Task

  alias PVM.RuntimeETS

  @shortdoc "Run comprehensive PVM runtime benchmarks"

  @benchmark_sizes %{
    small: 100,
    medium: 1_000,
    large: 10_000,
    xlarge: 100_000
  }

  @default_iterations 10_000
  @warmup_iterations 1_000

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Pvm.Benchmark.run(arg_1)
    result

    iex> Mix.Tasks.Pvm.Benchmark.run(arg_2)
    result

    iex> Mix.Tasks.Pvm.Benchmark.run(arg_3)
    result
  """
  def run(args) do
    # Start application dependencies
    Application.ensure_all_started(:prismatic_ir_pvm)

    {opts, _args, _invalid} = OptionParser.parse(args, switches: [
      suite: :string,
      size: :string,
      iterations: :integer,
      continuous: :boolean,
      interval: :integer,
      output: :string,
      compare: :string
    ])

    opts_map = Enum.into(opts, %{})
    suite = Map.get(opts_map, :suite, "all")
    size = String.to_existing_atom(Map.get(opts_map, :size, "medium"))
    iterations = Map.get(opts_map, :iterations, @default_iterations)
    continuous = Map.get(opts_map, :continuous, false)
    interval = Map.get(opts_map, :interval, 60)
    output_file = Map.get(opts_map, :output)

    register_count = @benchmark_sizes[size]

    Mix.shell().info("🚀 PVM Runtime Benchmarks")
    Mix.shell().info("Suite: #{suite}, Size: #{size} (#{register_count} registers), Iterations: #{iterations}")
    Mix.shell().info("")

    if continuous do
      run_continuous_benchmarks(suite, size, iterations, interval, output_file)
    else
      run_single_benchmarks(suite, size, iterations, output_file)
    end
  end

  defp run_single_benchmarks(suite, size, iterations, output_file) do
    results = case suite do
      "all" -> run_all_suites(size, iterations)
      "register_access" -> [run_register_access_benchmark(size, iterations)]
      "batch_operations" -> [run_batch_operations_benchmark(size, iterations)]
      "checkpoint_restore" -> [run_checkpoint_restore_benchmark(size, iterations)]
      "concurrency" -> [run_concurrency_benchmark(size, iterations)]
      "memory_usage" -> [run_memory_usage_benchmark(size, iterations)]
      suite_name ->
        Mix.shell().error("Unknown benchmark suite: #{suite_name}")
        System.halt(1)
    end

    display_results(results)

    if output_file do
      save_results(results, output_file)
      Mix.shell().info("Results saved to #{output_file}")
    end
  end

  defp run_continuous_benchmarks(suite, size, iterations, interval, output_file) do
    Mix.shell().info("Starting continuous benchmarks (interval: #{interval}s)")

    Stream.repeatedly(fn ->
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      results = run_single_benchmarks(suite, size, iterations, nil)
      {timestamp, results}
    end)
    |> Stream.each(fn {timestamp, results} ->
      Mix.shell().info("\n🕐 #{DateTime.to_iso8601(timestamp)}")
      display_results(results)

      if output_file do
        save_continuous_results({timestamp, results}, output_file)
      end

      # ARCHER SUPREME FIX: Use receive/after instead of blocking :timer.sleep
      receive do
      after
        interval * 1000 -> :benchmark_interval
      end
    end)
    |> Stream.run()
  end

  defp run_all_suites(size, iterations) do
    [
      run_register_access_benchmark(size, iterations),
      run_batch_operations_benchmark(size, iterations),
      run_checkpoint_restore_benchmark(size, iterations),
      run_concurrency_benchmark(size, iterations),
      run_memory_usage_benchmark(size, iterations)
    ]
  end

  defp run_register_access_benchmark(size, iterations) do
    register_count = @benchmark_sizes[size]
    execution_id = "bench-register-access-#{System.unique_integer()}"

    # Setup
    {:ok, _pid} = RuntimeETS.start_link(execution_id, [])

    # Warmup
    warmup_register_operations(execution_id, @warmup_iterations)

    # Benchmark single register operations
    put_times = benchmark_operation("Register Put", iterations, fn ->
      register = :rand.uniform(register_count)
      RuntimeETS.put_register(execution_id, "r#{register}", :rand.uniform(1000))
    end)

    get_times = benchmark_operation("Register Get", iterations, fn ->
      register = :rand.uniform(register_count)
      RuntimeETS.get_register(execution_id, "r#{register}")
    end)

    # Cleanup
    GenServer.stop(via_name(execution_id))

    %{
      suite: "Register Access",
      size: size,
      register_count: register_count,
      iterations: iterations,
      results: %{
        put: analyze_times(put_times, target_microseconds: 2),
        get: analyze_times(get_times, target_microseconds: 2)
      }
    }
  end

  defp run_batch_operations_benchmark(size, iterations) do
    register_count = @benchmark_sizes[size]
    execution_id = "bench-batch-ops-#{System.unique_integer()}"
    batch_size = min(100, div(register_count, 10))

    # Setup
    {:ok, _pid} = RuntimeETS.start_link(execution_id, [])

    # Benchmark batch operations
    batch_put_times = benchmark_operation("Batch Put (#{batch_size})", iterations, fn ->
      batch_data = Enum.map(1..batch_size, fn i ->
        {"batch_r#{i}", :rand.uniform(1000)}
      end)
      RuntimeETS.batch_put(execution_id, batch_data)
    end)

    batch_get_times = benchmark_operation("Batch Get (#{batch_size})", iterations, fn ->
      registers = Enum.map(1..batch_size, fn i -> "batch_r#{i}" end)
      RuntimeETS.batch_get(execution_id, registers)
    end)

    # Cleanup
    GenServer.stop(via_name(execution_id))

    %{
      suite: "Batch Operations",
      size: size,
      register_count: register_count,
      batch_size: batch_size,
      iterations: iterations,
      results: %{
        batch_put: analyze_times(batch_put_times, target_microseconds: 50),
        batch_get: analyze_times(batch_get_times, target_microseconds: 50)
      }
    }
  end

  defp run_checkpoint_restore_benchmark(size, iterations) do
    register_count = @benchmark_sizes[size]
    execution_id = "bench-checkpoint-#{System.unique_integer()}"

    # Setup with sample data
    sample_data = Enum.map(1..register_count, fn i ->
      {"checkpoint_r#{i}", %{value: i, data: "sample_#{i}"}}
    end) |> Enum.into(%{})

    {:ok, _pid} = RuntimeETS.start_link(execution_id, [initial_registers: sample_data])

    # Benchmark checkpoint operations
    checkpoint_times = benchmark_operation("Checkpoint (#{register_count})", iterations, fn ->
      RuntimeETS.checkpoint(execution_id)
    end)

    # Get a checkpoint for restore testing
    {:ok, checkpoint} = RuntimeETS.checkpoint(execution_id)

    restore_times = benchmark_operation("Restore (#{register_count})", iterations, fn ->
      RuntimeETS.restore(execution_id, checkpoint)
    end)

    # Cleanup
    GenServer.stop(via_name(execution_id))

    target_checkpoint_us = if register_count <= 1000, do: 500, else: register_count * 0.5
    target_restore_us = if register_count <= 1000, do: 1000, else: register_count * 1.0

    %{
      suite: "Checkpoint/Restore",
      size: size,
      register_count: register_count,
      iterations: iterations,
      results: %{
        checkpoint: analyze_times(checkpoint_times, target_microseconds: target_checkpoint_us),
        restore: analyze_times(restore_times, target_microseconds: target_restore_us)
      }
    }
  end

  defp run_concurrency_benchmark(size, iterations) do
    register_count = @benchmark_sizes[size]
    execution_id = "bench-concurrency-#{System.unique_integer()}"
    process_count = System.schedulers_online()

    # Setup
    {:ok, _pid} = RuntimeETS.start_link(execution_id, [])

    Mix.shell().info("Running concurrency benchmark with #{process_count} processes...")

    # Concurrent access benchmark
    start_time = System.monotonic_time(:microsecond)

    tasks = Enum.map(1..process_count, fn proc_id ->
      Task.async(fn ->
        ops_per_process = div(iterations, process_count)
        Enum.map(1..ops_per_process, fn i ->
          register = "concurrent_r#{proc_id}_#{i}"
          value = proc_id * 1000 + i

          :ok = RuntimeETS.put_register(execution_id, register, value)
          {:ok, ^value} = RuntimeETS.get_register(execution_id, register)

          :ok
        end)
      end)
    end)

    # Wait for all tasks
    _results = Enum.map(tasks, &Task.await(&1, 30_000))

    end_time = System.monotonic_time(:microsecond)
    total_time = end_time - start_time

    ops_per_second = (iterations * 2) / (total_time / 1_000_000)  # * 2 for put + get

    # Cleanup
    GenServer.stop(via_name(execution_id))

    %{
      suite: "Concurrency",
      size: size,
      register_count: register_count,
      process_count: process_count,
      iterations: iterations,
      results: %{
        total_time_microseconds: total_time,
        ops_per_second: ops_per_second,
        avg_time_per_op_microseconds: total_time / (iterations * 2)
      }
    }
  end

  defp run_memory_usage_benchmark(size, iterations) do
    register_count = @benchmark_sizes[size]
    execution_id = "bench-memory-#{System.unique_integer()}"

    # Measure memory before
    :erlang.garbage_collect()
    memory_before = :erlang.memory(:total)

    # Setup with large dataset
    large_data = Enum.map(1..register_count, fn i ->
      {"memory_r#{i}", %{
        id: i,
        data: String.duplicate("x", 100),  # 100 bytes per register
        timestamp: System.system_time(),
        metadata: %{processed: false, priority: rem(i, 5)}
      }}
    end) |> Enum.into(%{})

    {:ok, _pid} = RuntimeETS.start_link(execution_id, [initial_registers: large_data])

    # Measure memory after
    :erlang.garbage_collect()
    memory_after = :erlang.memory(:total)
    memory_used = memory_after - memory_before

    # Get ETS table info
    registers_table = :"pvm_registers_#{execution_id}"
    ets_info = :ets.info(registers_table)
    ets_info_map = Enum.into(ets_info, %{})
    ets_memory = Map.get(ets_info_map, :memory, 0) * :erlang.system_info(:wordsize)  # Convert words to bytes

    # Cleanup
    GenServer.stop(via_name(execution_id))

    %{
      suite: "Memory Usage",
      size: size,
      register_count: register_count,
      iterations: iterations,
      results: %{
        total_memory_bytes: memory_used,
        ets_memory_bytes: ets_memory,
        bytes_per_register: div(ets_memory, register_count),
        memory_efficiency_percent: (ets_memory / memory_used) * 100
      }
    }
  end

  # Helper functions

  defp benchmark_operation(operation_name, iterations, operation_fn) do
    Mix.shell().info("  Benchmarking #{operation_name} (#{iterations} iterations)...")

    times = Enum.map(1..iterations, fn _i ->
      start_time = System.monotonic_time(:microsecond)
      _result = operation_fn.()
      end_time = System.monotonic_time(:microsecond)
      end_time - start_time
    end)

    Mix.shell().info("    Completed #{length(times)} operations")
    times
  end

  defp analyze_times(times, opts) when is_list(times) and is_list(opts) do
    opts_map = Enum.into(opts, %{})
    target_microseconds = Map.get(opts_map, :target_microseconds, 10)

    sorted_times = Enum.sort(times)
    count = length(sorted_times)

    mean = Enum.sum(sorted_times) / count
    median = Enum.at(sorted_times, div(count, 2))
    p95 = Enum.at(sorted_times, round(count * 0.95))
    p99 = Enum.at(sorted_times, round(count * 0.99))
    min_time = List.first(sorted_times)
    max_time = List.last(sorted_times)

    target_met = mean <= target_microseconds
    performance_ratio = if target_microseconds > 0, do: mean / target_microseconds, else: 1.0

    %{
      count: count,
      mean_microseconds: mean,
      median_microseconds: median,
      min_microseconds: min_time,
      max_microseconds: max_time,
      p95_microseconds: p95,
      p99_microseconds: p99,
      target_microseconds: target_microseconds,
      target_met: target_met,
      performance_ratio: performance_ratio,
      ops_per_second: 1_000_000 / mean
    }
  end

  defp display_results(results) when is_list(results) do
    Enum.each(results, &display_single_result/1)
  end

  defp display_single_result(%{suite: suite, results: results} = benchmark) do
    Mix.shell().info("#{suite}")
    Mix.shell().info("   Size: #{Map.get(benchmark, :size)}, Registers: #{Map.get(benchmark, :register_count)}")

    Enum.each(results, fn {operation, stats} ->
      status = if Map.get(stats, :target_met), do: "[PASS]", else: "[FAIL]"
      ratio = :erlang.float_to_binary(Map.get(stats, :performance_ratio), decimals: 2)

      Mix.shell().info("   #{status} #{operation}:")
      Mix.shell().info("      Mean: #{:erlang.float_to_binary(Map.get(stats, :mean_microseconds), decimals: 2)}us (target: #{Map.get(stats, :target_microseconds)}us)")
      Mix.shell().info("      P95:  #{:erlang.float_to_binary(Map.get(stats, :p95_microseconds), decimals: 2)}us")
      Mix.shell().info("      Ops/sec: #{:erlang.float_to_binary(Map.get(stats, :ops_per_second), decimals: 0)}")
      Mix.shell().info("      Performance: #{ratio}x target")
    end)

    Mix.shell().info("")
  end

  defp warmup_register_operations(execution_id, count) do
    Enum.each(1..count, fn i ->
      RuntimeETS.put_register(execution_id, "warmup_#{i}", i)
      RuntimeETS.get_register(execution_id, "warmup_#{i}")
    end)
  end

  defp via_name(execution_id) do
    {:via, Registry, {PVM.ExecutionRegistry, {:runtime_ets, execution_id}}}
  end

  defp save_results(results, filename) do
    data = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results,
      system_info: %{
        otp_release: System.otp_release(),
        elixir_version: System.version(),
        schedulers: System.schedulers_online(),
        system_architecture: :erlang.system_info(:system_architecture)
      }
    }

    json_data = Jason.encode!(data, pretty: true)
    File.write!(filename, json_data)
  end

  defp save_continuous_results({timestamp, results}, filename) do
    entry = %{timestamp: timestamp, results: results}
    json_line = Jason.encode!(entry) <> "\n"
    File.write!(filename, json_line, [:append])
  end
end
