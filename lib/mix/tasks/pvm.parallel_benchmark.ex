defmodule Mix.Tasks.Pvm.ParallelBenchmark do
  @moduledoc """
  Performance benchmarks for PVM parallel vs sequential execution.

  Compares parallel execution performance against sequential execution
  to validate performance improvements and identify optimization opportunities.

  ## Usage

      # Run all parallel vs sequential benchmarks
      mix pvm.parallel_benchmark

      # Run specific benchmark
      mix pvm.parallel_benchmark --suite parallel_vs_sequential

      # Run with specific parallelism settings
      mix pvm.parallel_benchmark --parallelism 16

      # Run with custom instruction counts
      mix pvm.parallel_benchmark --size large

  ## Benchmark Suites

  - **parallel_vs_sequential**: Direct comparison of execution modes
  - **dependency_impact**: How dependencies affect parallelization
  - **scalability**: Performance scaling with instruction count
  - **concurrency_stress**: Maximum parallelism validation

  ## Output Metrics

  - Execution time (sequential vs parallel)
  - Speedup ratio (parallel improvement)
  - Parallel efficiency
  - Throughput (instructions per second)
  - Memory usage comparison

  """

  use Mix.Task

  alias PVM.{DependencyAnalyzer, ParallelExecutor, Program, RuntimeETS}

  require Logger

  @shortdoc "Benchmarks parallel vs sequential PVM execution performance"

  @benchmark_sizes %{
    small: 100,
    medium: 1_000,
    large: 10_000,
    xlarge: 100_000
  }

  @parallelism_levels [1, 2, 4, 8, 16, 32]

  @default_iterations 10

  def run(args) do
    {opts, _args} = OptionParser.parse!(args,
      strict: [
        suite: :string,
        size: :string,
        parallelism: :integer,
        iterations: :integer,
        output: :string,
        verbose: :boolean
      ]
    )

    # Start required applications
    Application.ensure_all_started(:prismatic_ir_pvm)

    suite = opts[:suite] || "all"
    size = String.to_existing_atom(opts[:size] || "medium")
    parallelism = opts[:parallelism]
    iterations = opts[:iterations] || @default_iterations
    verbose = opts[:verbose] || false

    Mix.shell().info("""
    🎯 PVM Parallel Execution Benchmarks
    =====================================

    Suite: #{suite}
    Size: #{size} (#{@benchmark_sizes[size]} instructions)
    Iterations: #{iterations}
    Parallelism: #{parallelism || "adaptive"}

    """)

    results = case suite do
      "all" ->
        run_all_suites(size, parallelism, iterations, verbose)
      "parallel_vs_sequential" ->
        [run_parallel_vs_sequential_benchmark(size, parallelism, iterations, verbose)]
      "dependency_impact" ->
        [run_dependency_impact_benchmark(size, iterations, verbose)]
      "scalability" ->
        [run_scalability_benchmark(parallelism, iterations, verbose)]
      "concurrency_stress" ->
        [run_concurrency_stress_benchmark(size, iterations, verbose)]
      _ ->
        Mix.shell().info("❌ Unknown suite: #{suite}")
        []
    end

    if results != [] do
      print_summary(results, opts)
      maybe_save_results(results, opts)
    end

    :ok
  end

  ## Benchmark Suites

  def run_all_suites(size, parallelism, iterations, verbose) do
    Mix.shell().info("🎯 Running all benchmark suites...\n")

    [
      run_parallel_vs_sequential_benchmark(size, parallelism, iterations, verbose),
      run_dependency_impact_benchmark(size, iterations, verbose),
      run_scalability_benchmark(parallelism, iterations, verbose),
      run_concurrency_stress_benchmark(size, iterations, verbose)
    ]
  end

  def run_parallel_vs_sequential_benchmark(size, parallelism, iterations, verbose) do
    Mix.shell().info("📊 Parallel vs Sequential Benchmark")
    Mix.shell().info("=" <> String.duplicate("=", 35))

    instruction_count = @benchmark_sizes[size]

    # Generate test program with known parallel opportunities
    {program, expected_parallelism} = generate_parallel_test_program(instruction_count)

    Mix.shell().info("Instructions: #{instruction_count}")
    Mix.shell().info("Expected max parallelism: #{expected_parallelism}")

    # Sequential execution (parallelism = 1)
    Mix.shell().info("\n🔄 Sequential execution...")
    sequential_times = benchmark_execution_mode(program, 1, iterations, verbose)

    # Parallel execution
    target_parallelism = parallelism || min(expected_parallelism, 8)
    Mix.shell().info("\n⚡ Parallel execution (parallelism: #{target_parallelism})...")
    parallel_times = benchmark_execution_mode(program, target_parallelism, iterations, verbose)

    # Calculate metrics
    sequential_stats = analyze_times(sequential_times)
    parallel_stats = analyze_times(parallel_times)
    speedup = sequential_stats.mean_ms / parallel_stats.mean_ms
    efficiency = speedup / target_parallelism

    result = %{
      suite: "parallel_vs_sequential",
      size: size,
      instruction_count: instruction_count,
      expected_parallelism: expected_parallelism,
      target_parallelism: target_parallelism,
      sequential: sequential_stats,
      parallel: parallel_stats,
      speedup: speedup,
      efficiency: efficiency,
      iterations: iterations
    }

    print_parallel_vs_sequential_results(result)
    result
  end

  def run_dependency_impact_benchmark(size, iterations, verbose) do
    Mix.shell().info("\n🔗 Dependency Impact Benchmark")
    Mix.shell().info("=" <> String.duplicate("=", 30))

    instruction_count = @benchmark_sizes[size]

    # Test different dependency patterns
    dependency_patterns = [
      {"Independent", generate_independent_program(instruction_count)},
      {"Sequential Chain", generate_sequential_chain_program(instruction_count)},
      {"Mixed Dependencies", generate_mixed_dependency_program(instruction_count)},
      {"Tree Structure", generate_tree_dependency_program(instruction_count)}
    ]

    results = Enum.map(dependency_patterns, fn {pattern_name, {program, expected_parallelism}} ->
      Mix.shell().info("\nTesting #{pattern_name} (expected parallelism: #{expected_parallelism})...")

      times = benchmark_execution_mode(program, 8, iterations, verbose)
      stats = analyze_times(times)

      # Analyze actual parallelism achieved
      {:ok, dag} = DependencyAnalyzer.analyze(program.instructions)
      actual_parallelism = dag.max_parallelism

      %{
        pattern: pattern_name,
        expected_parallelism: expected_parallelism,
        actual_parallelism: actual_parallelism,
        execution_stats: stats,
        parallel_groups: length(dag.parallel_groups),
        total_dependencies: length(dag.dependencies)
      }
    end)

    result = %{
      suite: "dependency_impact",
      size: size,
      instruction_count: instruction_count,
      patterns: results,
      iterations: iterations
    }

    print_dependency_impact_results(result)
    result
  end

  def run_scalability_benchmark(target_parallelism, iterations, verbose) do
    Mix.shell().info("\n📈 Scalability Benchmark")
    Mix.shell().info("=" <> String.duplicate("=", 20))

    sizes = [:small, :medium, :large]
    parallelism = target_parallelism || 8

    Mix.shell().info("Target parallelism: #{parallelism}")

    results = Enum.map(sizes, fn size ->
      instruction_count = @benchmark_sizes[size]
      Mix.shell().info("\nTesting size: #{size} (#{instruction_count} instructions)...")

      {program, _} = generate_parallel_test_program(instruction_count)

      times = benchmark_execution_mode(program, parallelism, iterations, verbose)
      stats = analyze_times(times)

      throughput = instruction_count / (stats.mean_ms / 1000)  # instructions per second

      %{
        size: size,
        instruction_count: instruction_count,
        execution_stats: stats,
        throughput_ops_per_sec: throughput
      }
    end)

    result = %{
      suite: "scalability",
      parallelism: parallelism,
      sizes: results,
      iterations: iterations
    }

    print_scalability_results(result)
    result
  end

  def run_concurrency_stress_benchmark(size, iterations, verbose) do
    Mix.shell().info("\n🔥 Concurrency Stress Benchmark")
    Mix.shell().info("=" <> String.duplicate("=", 30))

    instruction_count = @benchmark_sizes[size]
    {program, expected_parallelism} = generate_parallel_test_program(instruction_count)

    Mix.shell().info("Instructions: #{instruction_count}")
    Mix.shell().info("Expected max parallelism: #{expected_parallelism}")

    # Test different parallelism levels
    test_levels = Enum.filter(@parallelism_levels, fn level -> level <= expected_parallelism end)

    results = Enum.map(test_levels, fn parallelism_level ->
      Mix.shell().info("\nTesting parallelism level: #{parallelism_level}...")

      times = benchmark_execution_mode(program, parallelism_level, iterations, verbose)
      stats = analyze_times(times)

      %{
        parallelism_level: parallelism_level,
        execution_stats: stats,
        throughput: instruction_count / (stats.mean_ms / 1000)
      }
    end)

    # Find optimal parallelism level
    best_result = Enum.max_by(results, & &1.throughput)

    result = %{
      suite: "concurrency_stress",
      size: size,
      instruction_count: instruction_count,
      expected_parallelism: expected_parallelism,
      parallelism_levels: results,
      optimal_parallelism: best_result.parallelism_level,
      optimal_throughput: best_result.throughput,
      iterations: iterations
    }

    print_concurrency_stress_results(result)
    result
  end

  ## Program Generators

  defp generate_parallel_test_program(instruction_count) do
    # Create a program with known parallel opportunities
    # Pattern: Groups of independent loads followed by dependent operations

    group_size = max(1, div(instruction_count, 10))
    num_groups = div(instruction_count, group_size * 2)

    instructions = Enum.flat_map(1..num_groups, fn group_idx ->
      base_reg = (group_idx - 1) * group_size

      # Generate group of independent loads
      loads = Enum.map(1..group_size, fn i ->
        reg = :"r#{base_reg + i}"
        %{op: :load, register: reg, value: i}
      end)

      # Generate dependent operations on the loads
      operations = if group_size > 1 do
        Enum.map(1..(group_size - 1), fn i ->
          input_reg = :"r#{base_reg + i}"
          output_reg = :"r#{base_reg + group_size + i}"
          %{op: :add, input: input_reg, value: 1, output: output_reg}
        end)
      else
        []
      end

      loads ++ operations
    end)

    # Fill remaining with independent operations if needed
    current_count = length(instructions)
    if current_count < instruction_count do
      remaining = instruction_count - current_count
      additional = Enum.map(1..remaining, fn i ->
        reg = :"r#{current_count + i}"
        %{op: :load, register: reg, value: i}
      end)
      instructions = instructions ++ additional
    end

    instructions = Enum.take(instructions, instruction_count)
    expected_parallelism = max(1, group_size)

    {%Program{instructions: instructions}, expected_parallelism}
  end

  defp generate_independent_program(instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      %{op: :load, register: :"r#{i}", value: i}
    end)

    {%Program{instructions: instructions}, instruction_count}
  end

  defp generate_sequential_chain_program(instruction_count) do
    instructions = [%{op: :load, register: :r1, value: 1}] ++
      Enum.map(2..instruction_count, fn i ->
        %{op: :add, input: :"r#{i-1}", value: 1, output: :"r#{i}"}
      end)

    {%Program{instructions: instructions}, 1}
  end

  defp generate_mixed_dependency_program(instruction_count) do
    # Mix of independent and dependent operations
    half = div(instruction_count, 2)

    # First half: independent operations
    independent = Enum.map(1..half, fn i ->
      %{op: :load, register: :"r#{i}", value: i}
    end)

    # Second half: operations that depend on first half
    dependent = Enum.map(1..half, fn i ->
      if i + half <= instruction_count do
        %{op: :add, input: :"r#{i}", value: 10, output: :"r#{i + half}"}
      else
        %{op: :nop}
      end
    end)
    |> Enum.filter(fn instr -> instr != %{op: :nop} end)

    instructions = independent ++ dependent
    instructions = Enum.take(instructions, instruction_count)

    {%Program{instructions: instructions}, half}
  end

  defp generate_tree_dependency_program(instruction_count) do
    # Tree structure: leaves can execute in parallel, then combine upward
    # For simplicity, create a binary tree pattern

    leaves = div(instruction_count, 2)

    # Generate leaf operations (independent)
    leaf_instructions = Enum.map(1..leaves, fn i ->
      %{op: :load, register: :"leaf#{i}", value: i}
    end)

    # Generate tree combination operations
    remaining = instruction_count - leaves
    tree_instructions = Enum.map(1..remaining, fn i ->
      if i * 2 <= leaves do
        # Combine two leaves
        left = :"leaf#{i * 2 - 1}"
        right = :"leaf#{i * 2}"
        %{op: :add, inputs: [left, right], output: :"tree#{i}"}
      else
        # Fill with independent operations
        %{op: :load, register: :"extra#{i}", value: i}
      end
    end)

    instructions = leaf_instructions ++ tree_instructions
    instructions = Enum.take(instructions, instruction_count)

    expected_parallelism = max(1, leaves)

    {%Program{instructions: instructions}, expected_parallelism}
  end

  ## Benchmarking Functions

  defp benchmark_execution_mode(program, parallelism, iterations, verbose) do
    times = Enum.map(1..iterations, fn iteration ->
      if verbose do
        IO.write("  Iteration #{iteration}/#{iterations}...")
      end

      execution_id = "bench-#{System.unique_integer()}"

      time = :timer.tc(fn ->
        {:ok, executor} = ParallelExecutor.start_link(execution_id, [
          max_parallelism: parallelism
        ])

        {:ok, _result} = ParallelExecutor.execute(executor, program)

        ParallelExecutor.stop(executor)

        # Clean up RuntimeETS
        case RuntimeETS.get_stats(execution_id) do
          {:ok, _} -> RuntimeETS.stop(execution_id)
          _ -> :ok
        end
      end)

      time_ms = elem(time, 0) / 1_000

      if verbose do
        Mix.shell().info(" #{Float.round(time_ms, 2)}ms")
      end

      time_ms
    end)

    if verbose do
      Mix.shell().info("  Completed #{iterations} iterations")
    end

    times
  end

  defp analyze_times(times) do
    count = length(times)
    sorted_times = Enum.sort(times)

    mean = Enum.sum(times) / count
    median = Enum.at(sorted_times, div(count, 2))
    min = Enum.min(times)
    max = Enum.max(times)

    p95_index = round(count * 0.95) - 1
    p99_index = round(count * 0.99) - 1

    p95 = Enum.at(sorted_times, max(0, p95_index))
    p99 = Enum.at(sorted_times, max(0, p99_index))

    # Calculate standard deviation
    variance = Enum.reduce(times, 0, fn time, acc ->
      acc + :math.pow(time - mean, 2)
    end) / count

    stddev = :math.sqrt(variance)

    %{
      mean_ms: mean,
      median_ms: median,
      min_ms: min,
      max_ms: max,
      p95_ms: p95,
      p99_ms: p99,
      stddev_ms: stddev,
      count: count
    }
  end

  ## Result Printing

  defp print_parallel_vs_sequential_results(result) do
    Mix.shell().info("""

    📊 Parallel vs Sequential Results
    ═══════════════════════════════════

    Instructions: #{result.instruction_count}
    Expected Parallelism: #{result.expected_parallelism}
    Target Parallelism: #{result.target_parallelism}

    Sequential Execution:
      Mean: #{Float.round(result.sequential.mean_ms, 2)}ms
      P95:  #{Float.round(result.sequential.p95_ms, 2)}ms
      P99:  #{Float.round(result.sequential.p99_ms, 2)}ms

    Parallel Execution:
      Mean: #{Float.round(result.parallel.mean_ms, 2)}ms
      P95:  #{Float.round(result.parallel.p95_ms, 2)}ms
      P99:  #{Float.round(result.parallel.p99_ms, 2)}ms

    Performance Improvement:
      Speedup: #{Float.round(result.speedup, 2)}x
      Efficiency: #{Float.round(result.efficiency * 100, 1)}%
      Throughput improvement: #{Float.round((result.speedup - 1) * 100, 1)}%

    #{speedup_assessment(result.speedup, result.target_parallelism)}
    """)
  end

  defp print_dependency_impact_results(result) do
    Mix.shell().info("""

    🔗 Dependency Impact Results
    ══════════════════════════════

    Instruction Count: #{result.instruction_count}
    """)

    Enum.each(result.patterns, fn pattern ->
      efficiency = pattern.actual_parallelism / max(1, pattern.expected_parallelism) * 100

      Mix.shell().info("""
      #{pattern.pattern}:
        Expected Parallelism: #{pattern.expected_parallelism}
        Actual Parallelism: #{pattern.actual_parallelism}
        Parallel Groups: #{pattern.parallel_groups}
        Dependencies: #{pattern.total_dependencies}
        Mean Execution: #{Float.round(pattern.execution_stats.mean_ms, 2)}ms
        Efficiency: #{Float.round(efficiency, 1)}%
      """)
    end)
  end

  defp print_scalability_results(result) do
    Mix.shell().info("""

    📈 Scalability Results
    ════════════════════════

    Parallelism Level: #{result.parallelism}
    """)

    Enum.each(result.sizes, fn size_result ->
      Mix.shell().info("""
      Size #{size_result.size} (#{size_result.instruction_count} instructions):
        Mean Execution: #{Float.round(size_result.execution_stats.mean_ms, 2)}ms
        Throughput: #{Float.round(size_result.throughput_ops_per_sec, 0)} ops/sec
        Instructions per ms: #{Float.round(size_result.instruction_count / size_result.execution_stats.mean_ms, 1)}
      """)
    end)
  end

  defp print_concurrency_stress_results(result) do
    Mix.shell().info("""

    🔥 Concurrency Stress Results
    ═══════════════════════════════

    Instruction Count: #{result.instruction_count}
    Expected Max Parallelism: #{result.expected_parallelism}
    Optimal Parallelism: #{result.optimal_parallelism}
    Peak Throughput: #{Float.round(result.optimal_throughput, 0)} ops/sec

    Performance by Parallelism Level:
    """)

    Enum.each(result.parallelism_levels, fn level_result ->
      marker = if level_result.parallelism_level == result.optimal_parallelism, do: " ⭐", else: "  "

      Mix.shell().info("""
      #{marker} Parallelism #{level_result.parallelism_level}:
          Mean: #{Float.round(level_result.execution_stats.mean_ms, 2)}ms
          Throughput: #{Float.round(level_result.throughput, 0)} ops/sec
      """)
    end)
  end

  defp print_summary(results, opts) do
    Mix.shell().info("""

    🎯 Benchmark Summary
    ══════════════════════

    Suites Run: #{length(results)}
    """)

    Enum.each(results, fn result ->
      case result.suite do
        "parallel_vs_sequential" ->
          Mix.shell().info("  ✅ Parallel vs Sequential: #{Float.round(result.speedup, 2)}x speedup")

        "dependency_impact" ->
          avg_efficiency = result.patterns
          |> Enum.map(fn p -> p.actual_parallelism / max(1, p.expected_parallelism) end)
          |> Enum.sum()
          |> Kernel./(length(result.patterns))

          Mix.shell().info("  ✅ Dependency Impact: #{Float.round(avg_efficiency * 100, 1)}% avg efficiency")

        "scalability" ->
          max_throughput = result.sizes
          |> Enum.map(& &1.throughput_ops_per_sec)
          |> Enum.max()

          Mix.shell().info("  ✅ Scalability: #{Float.round(max_throughput, 0)} peak ops/sec")

        "concurrency_stress" ->
          Mix.shell().info("  ✅ Concurrency Stress: #{result.optimal_parallelism} optimal parallelism")
      end
    end)

    if opts[:verbose] do
      Mix.shell().info("\n📋 Raw benchmark data available in results")
    end
  end

  defp speedup_assessment(speedup, parallelism) do
    cond do
      speedup >= parallelism * 0.8 ->
        "🎯 EXCELLENT: Near-linear speedup achieved"

      speedup >= parallelism * 0.6 ->
        "✅ GOOD: Solid parallel performance"

      speedup >= parallelism * 0.3 ->
        "⚠️  MODERATE: Some parallelization benefit"

      speedup >= 1.2 ->
        "🔄 LIMITED: Minimal parallel improvement"

      true ->
        "❌ POOR: Little to no parallel benefit"
    end
  end

  defp maybe_save_results(results, opts) do
    case opts[:output] do
      nil -> :ok
      filename ->
        Mix.shell().info("\n💾 Saving results to #{filename}")

        json_results = Jason.encode!(results, pretty: true)
        File.write!(filename, json_results)

        Mix.shell().info("✅ Results saved successfully")
    end
  end
end
