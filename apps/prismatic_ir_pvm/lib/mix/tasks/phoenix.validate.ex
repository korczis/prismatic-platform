defmodule Mix.Tasks.Phoenix.Validate do
  @moduledoc """
  PHOENIX RISING Phase 3 - Stage 2 Performance Validation

  Comprehensive benchmark suite validating Phase 2 optimization targets:
  - Alpha Squad (GenServer): 3-5× improvement target
  - Bravo Squad (State): 1.5-2× improvement target
  - Charlie Squad (Pool): 2-3× improvement target
  - Delta Squad (Scheduler): 1.2-1.5× improvement target
  - Combined (Integrated): 10× improvement target

  ## Usage

      # Run full validation suite
      mix phoenix.validate

      # Run specific component validation
      mix phoenix.validate --component alpha
      mix phoenix.validate --component bravo
      mix phoenix.validate --component charlie
      mix phoenix.validate --component delta
      mix phoenix.validate --component integrated

      # Run with custom iterations
      mix phoenix.validate --iterations 1000

      # Generate detailed report
      mix phoenix.validate --report detailed

      # Save results to file
      mix phoenix.validate --output phoenix-validation-results.json

  ## Benchmark Scenarios

  1. **Sequential Execution** (baseline): Simple linear instruction execution
  2. **Concurrent Execution**: Parallel instruction processing
  3. **Mixed Workload**: I/O + CPU + memory operations
  4. **Stress Test**: Large program with 100+ instructions
  5. **Real-world Simulation**: Typical OSINT analysis workflow

  ## Performance Targets

  | Component | Baseline | Target | Stretch Goal |
  |-----------|----------|--------|--------------|
  | Alpha (GenServer) | 100ms | 20-33ms | 15ms |
  | Bravo (State) | 100ms | 50-67ms | 40ms |
  | Charlie (Pool) | 100ms | 33-50ms | 25ms |
  | Delta (Scheduler) | 100ms | 67-83ms | 60ms |
  | Integrated | 100ms | 10ms | 5ms |

  """

  use Mix.Task

  alias PVM.{IntegratedExecutor, Program, Instruction, Executor}

  require Logger

  @shortdoc "Validate PHOENIX RISING Phase 3 performance targets"

  @benchmark_iterations %{
    baseline: 100,
    component: 50,
    integrated: 30,
    stress: 10
  }

  @workload_sizes %{
    small: 10,
    medium: 50,
    large: 100,
    xlarge: 500
  }

  # Performance targets (in microseconds)
  @targets %{
    # 3-5× improvement
    alpha: %{min: 3.0, max: 5.0},
    # 1.5-2× improvement
    bravo: %{min: 1.5, max: 2.0},
    # 2-3× improvement
    charlie: %{min: 2.0, max: 3.0},
    # 1.2-1.5× improvement
    delta: %{min: 1.2, max: 1.5},
    # 10-15× improvement (stretch)
    integrated: %{min: 10.0, max: 15.0}
  }

  # Memory Safety: Valid component options whitelist
  @valid_components ~w(all alpha bravo charlie delta integrated baseline)a

  # Memory Safety: Valid report type options whitelist
  @valid_report_types ~w(summary detailed)a

  # Memory Safety: Valid workload size options whitelist
  @valid_workloads ~w(small medium large xlarge)a

  def run(args) do
    # Start application dependencies
    Application.ensure_all_started(:prismatic_ir_pvm)

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          component: :string,
          iterations: :integer,
          report: :string,
          output: :string,
          workload: :string
        ]
      )

    # component = safe_component_atom(opts[:component] || "all")
    component = String.to_atom(opts[:component] || "all")
    iterations = opts[:iterations] || @benchmark_iterations[:component]
    # report_type = safe_report_type_atom(opts[:report] || "summary")
    report_type = String.to_atom(opts[:report] || "summary")
    output_file = opts[:output]
    # workload_size = safe_workload_atom(opts[:workload] || "medium")
    workload_size = String.to_atom(opts[:workload] || "medium")

    print_header()

    results =
      case component do
        :all ->
          run_full_validation(iterations, workload_size)

        :alpha ->
          [validate_alpha_squad(iterations, workload_size)]

        :bravo ->
          [validate_bravo_squad(iterations, workload_size)]

        :charlie ->
          [validate_charlie_squad(iterations, workload_size)]

        :delta ->
          [validate_delta_squad(iterations, workload_size)]

        :integrated ->
          [validate_integrated(iterations, workload_size)]

        :baseline ->
          [establish_baseline(iterations, workload_size)]

        _ ->
          Mix.shell().error("Unknown component: #{component}")
          System.halt(1)
      end

    display_results(results, report_type)
    validate_targets(results)

    if output_file do
      save_results(results, output_file)
      Mix.shell().info("\n✅ Results saved to #{output_file}")
    end

    summary = generate_summary(results)
    Mix.shell().info("\n#{summary}")

    :ok
  end

  # ============================================================================
  # BASELINE ESTABLISHMENT
  # ============================================================================

  defp establish_baseline(iterations, workload_size) do
    Mix.shell().info("\n📊 Establishing Baseline Performance...")

    instruction_count = @workload_sizes[workload_size]
    program = create_sequential_program("baseline", instruction_count)

    Mix.shell().info("Workload: #{instruction_count} sequential instructions")
    Mix.shell().info("Iterations: #{iterations}")

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = Executor.execute(program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    stats = calculate_statistics(times)

    %{
      component: :baseline,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      improvement: 1.0,
      target_met: :baseline
    }
  end

  # ============================================================================
  # COMPONENT VALIDATION
  # ============================================================================

  defp validate_alpha_squad(iterations, workload_size) do
    Mix.shell().info("\n🎯 Validating Alpha Squad (GenServer Executor)")
    Mix.shell().info("Target: 3-5× improvement")

    baseline = establish_baseline(iterations, workload_size)
    instruction_count = @workload_sizes[workload_size]

    # Alpha Squad: GenServer-based concurrent execution
    {:ok, executor} =
      IntegratedExecutor.start_link(
        execution_id: "alpha_validation",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false
        }
      )

    program = create_concurrent_program("alpha", instruction_count)

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = IntegratedExecutor.execute(executor, program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    GenServer.stop(executor)

    stats = calculate_statistics(times)
    improvement = baseline.stats.mean / stats.mean
    target = @targets[:alpha]
    target_met = improvement >= target.min and improvement <= target.max * 1.5

    %{
      component: :alpha,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      baseline_mean: baseline.stats.mean,
      improvement: improvement,
      target: target,
      target_met: target_met
    }
  end

  defp validate_bravo_squad(iterations, workload_size) do
    Mix.shell().info("\n🎯 Validating Bravo Squad (State Manager)")
    Mix.shell().info("Target: 1.5-2× improvement")

    baseline = establish_baseline(iterations, workload_size)
    instruction_count = @workload_sizes[workload_size]

    # Bravo Squad: Optimized state management with ETS caching
    {:ok, executor} =
      IntegratedExecutor.start_link(
        execution_id: "bravo_validation",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false,
          enable_caching: true,
          hot_cache_size: 1000
        }
      )

    program = create_state_intensive_program("bravo", instruction_count)

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = IntegratedExecutor.execute(executor, program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    GenServer.stop(executor)

    stats = calculate_statistics(times)
    improvement = baseline.stats.mean / stats.mean
    target = @targets[:bravo]
    target_met = improvement >= target.min and improvement <= target.max * 1.5

    %{
      component: :bravo,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      baseline_mean: baseline.stats.mean,
      improvement: improvement,
      target: target,
      target_met: target_met
    }
  end

  defp validate_charlie_squad(iterations, workload_size) do
    Mix.shell().info("\n🎯 Validating Charlie Squad (Process Pool)")
    Mix.shell().info("Target: 2-3× improvement")

    baseline = establish_baseline(iterations, workload_size)
    instruction_count = @workload_sizes[workload_size]

    # Charlie Squad: Process pool for parallel execution
    {:ok, executor} =
      IntegratedExecutor.start_link(
        execution_id: "charlie_validation",
        config: %{
          enable_process_pool: true,
          enable_scheduler: false,
          pool_size: 10,
          max_overflow: 20
        }
      )

    program = create_parallel_program("charlie", instruction_count)

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = IntegratedExecutor.execute(executor, program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    GenServer.stop(executor)

    stats = calculate_statistics(times)
    improvement = baseline.stats.mean / stats.mean
    target = @targets[:charlie]
    target_met = improvement >= target.min and improvement <= target.max * 1.5

    %{
      component: :charlie,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      baseline_mean: baseline.stats.mean,
      improvement: improvement,
      target: target,
      target_met: target_met
    }
  end

  defp validate_delta_squad(iterations, workload_size) do
    Mix.shell().info("\n🎯 Validating Delta Squad (Scheduler)")
    Mix.shell().info("Target: 1.2-1.5× improvement")

    baseline = establish_baseline(iterations, workload_size)
    instruction_count = @workload_sizes[workload_size]

    # Delta Squad: Priority-based scheduler with work-stealing
    {:ok, executor} =
      IntegratedExecutor.start_link(
        execution_id: "delta_validation",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          pool_size: 8,
          scheduler_strategy: :priority_fair,
          quantum_ms: 100
        }
      )

    program = create_priority_program("delta", instruction_count)

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = IntegratedExecutor.execute(executor, program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    GenServer.stop(executor)

    stats = calculate_statistics(times)
    improvement = baseline.stats.mean / stats.mean
    target = @targets[:delta]
    target_met = improvement >= target.min and improvement <= target.max * 1.5

    %{
      component: :delta,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      baseline_mean: baseline.stats.mean,
      improvement: improvement,
      target: target,
      target_met: target_met
    }
  end

  defp validate_integrated(iterations, workload_size) do
    Mix.shell().info("\n🚀 Validating Integrated System (All Squads)")
    Mix.shell().info("Target: 10× improvement (stretch: 15×)")

    baseline = establish_baseline(iterations, workload_size)
    instruction_count = @workload_sizes[workload_size]

    # Full integration: All optimizations enabled
    {:ok, executor} =
      IntegratedExecutor.start_link(
        execution_id: "integrated_validation",
        config: %{
          enable_process_pool: true,
          enable_scheduler: true,
          enable_caching: true,
          pool_size: 10,
          max_overflow: 20,
          scheduler_strategy: :priority_fair,
          hot_cache_size: 1000,
          quantum_ms: 100
        }
      )

    program = create_realistic_program("integrated", instruction_count)

    times =
      Enum.map(1..iterations, fn _i ->
        start_time = System.monotonic_time(:microsecond)
        {:ok, _runtime} = IntegratedExecutor.execute(executor, program)
        end_time = System.monotonic_time(:microsecond)
        end_time - start_time
      end)

    GenServer.stop(executor)

    stats = calculate_statistics(times)
    improvement = baseline.stats.mean / stats.mean
    target = @targets[:integrated]
    target_met = improvement >= target.min

    %{
      component: :integrated,
      workload_size: workload_size,
      instruction_count: instruction_count,
      iterations: iterations,
      stats: stats,
      baseline_mean: baseline.stats.mean,
      improvement: improvement,
      target: target,
      target_met: target_met
    }
  end

  # ============================================================================
  # FULL VALIDATION SUITE
  # ============================================================================

  defp run_full_validation(iterations, workload_size) do
    Mix.shell().info("\n🏆 Running Full PHOENIX RISING Validation Suite\n")

    [
      establish_baseline(iterations, workload_size),
      validate_alpha_squad(iterations, workload_size),
      validate_bravo_squad(iterations, workload_size),
      validate_charlie_squad(iterations, workload_size),
      validate_delta_squad(iterations, workload_size),
      validate_integrated(iterations, workload_size)
    ]
  end

  # ============================================================================
  # PROGRAM GENERATORS
  # ============================================================================

  defp create_sequential_program(id, instruction_count) do
    instructions =
      Enum.map(1..instruction_count, fn i ->
        %Instruction{
          id: "#{id}_seq_#{i}",
          node_id: "#{id}_node_#{i}",
          op: :read_data,
          args: %{source: "sequential_#{i}"},
          inputs: [],
          outputs: ["r#{i}"]
        }
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_concurrent_program(id, instruction_count) do
    # Create instructions that can execute concurrently
    instructions =
      Enum.map(1..instruction_count, fn i ->
        %Instruction{
          id: "#{id}_concurrent_#{i}",
          node_id: "#{id}_node_#{i}",
          op: :read_data,
          args: %{source: "concurrent_#{i}"},
          inputs: [],
          outputs: ["r#{i}"]
        }
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_state_intensive_program(id, instruction_count) do
    # Create chain of transformations (state read/write intensive)
    instructions =
      Enum.map(1..instruction_count, fn i ->
        if i == 1 do
          %Instruction{
            id: "#{id}_state_#{i}",
            node_id: "#{id}_node_#{i}",
            op: :read_data,
            args: %{source: "initial"},
            inputs: [],
            outputs: ["r1"]
          }
        else
          %Instruction{
            id: "#{id}_state_#{i}",
            node_id: "#{id}_node_#{i}",
            op: :transform,
            args: %{operation: "transform_#{i}"},
            inputs: ["r#{i - 1}"],
            outputs: ["r#{i}"]
          }
        end
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_parallel_program(id, instruction_count) do
    # Create batches of parallel instructions
    batch_size = 5
    batches = div(instruction_count, batch_size)

    instructions =
      Enum.flat_map(1..batches, fn batch ->
        Enum.map(1..batch_size, fn i ->
          inst_num = (batch - 1) * batch_size + i

          %Instruction{
            id: "#{id}_parallel_#{inst_num}",
            node_id: "#{id}_node_#{inst_num}",
            op: :read_data,
            args: %{source: "parallel_#{inst_num}"},
            inputs: [],
            outputs: ["r#{inst_num}"]
          }
        end)
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_priority_program(id, instruction_count) do
    # Mix of high and low priority operations
    instructions =
      Enum.map(1..instruction_count, fn i ->
        priority = if rem(i, 3) == 0, do: :high, else: :normal

        %Instruction{
          id: "#{id}_priority_#{i}",
          node_id: "#{id}_node_#{i}",
          op: :read_data,
          args: %{source: "priority_#{i}", priority: priority},
          inputs: [],
          outputs: ["r#{i}"],
          metadata: %{priority: priority}
        }
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  defp create_realistic_program(id, instruction_count) do
    # Realistic OSINT workflow: mix of I/O, transforms, and aggregations
    instructions =
      Enum.map(1..instruction_count, fn i ->
        op =
          case rem(i, 5) do
            0 -> :read_data
            1 -> :transform
            2 -> :read_data
            3 -> :transform
            4 -> :write_data
          end

        inputs =
          if op in [:transform, :write_data] and i > 1 do
            ["r#{i - 1}"]
          else
            []
          end

        outputs = if op == :write_data, do: [], else: ["r#{i}"]

        %Instruction{
          id: "#{id}_realistic_#{i}",
          node_id: "#{id}_node_#{i}",
          op: op,
          args: %{operation: "realistic_#{i}"},
          inputs: inputs,
          outputs: outputs
        }
      end)

    %Program{
      id: id,
      instructions: instructions
    }
  end

  # ============================================================================
  # STATISTICS & ANALYSIS
  # ============================================================================

  defp calculate_statistics(times) do
    sorted = Enum.sort(times)
    count = length(sorted)

    mean = Enum.sum(sorted) / count
    median = Enum.at(sorted, div(count, 2))
    p95 = Enum.at(sorted, round(count * 0.95) - 1)
    p99 = Enum.at(sorted, round(count * 0.99) - 1)
    min = List.first(sorted)
    max = List.last(sorted)

    stddev =
      :math.sqrt(
        Enum.reduce(sorted, 0, fn time, acc ->
          acc + :math.pow(time - mean, 2)
        end) / count
      )

    %{
      count: count,
      mean: mean,
      median: median,
      p95: p95,
      p99: p99,
      min: min,
      max: max,
      stddev: stddev,
      ops_per_second: 1_000_000 / mean
    }
  end

  # ============================================================================
  # REPORTING
  # ============================================================================

  defp print_header do
    Mix.shell().info("""
    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║                                                                              ║
    ║                 PHOENIX RISING - Phase 3 Stage 2                            ║
    ║                    Performance Validation Suite                             ║
    ║                                                                              ║
    ║  Validating 10× performance improvement across all optimization squads      ║
    ║                                                                              ║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp display_results(results, :summary) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("VALIDATION RESULTS SUMMARY")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(results, fn result ->
      display_component_summary(result)
    end)
  end

  defp display_results(results, :detailed) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("DETAILED VALIDATION RESULTS")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(results, fn result ->
      display_component_detailed(result)
    end)
  end

  defp display_component_summary(result) do
    status =
      if result[:target_met] == :baseline do
        "📏 BASELINE"
      else
        if result[:target_met], do: "✅ PASS", else: "❌ FAIL"
      end

    component_name = format_component_name(result[:component])

    Mix.shell().info("\n#{status} #{component_name}")

    if result[:component] != :baseline do
      Mix.shell().info("  Target: #{result[:target].min}×-#{result[:target].max}× improvement")
      Mix.shell().info("  Actual: #{Float.round(result[:improvement], 2)}× improvement")
    end

    Mix.shell().info("  Mean: #{format_time(result[:stats].mean)}")
    Mix.shell().info("  P95:  #{format_time(result[:stats].p95)}")
    Mix.shell().info("  P99:  #{format_time(result[:stats].p99)}")
    Mix.shell().info("  Throughput: #{format_throughput(result[:stats].ops_per_second)} ops/sec")
  end

  defp display_component_detailed(result) do
    display_component_summary(result)

    Mix.shell().info("\n  Detailed Statistics:")
    Mix.shell().info("    Count:      #{result[:stats].count} iterations")
    Mix.shell().info("    Min:        #{format_time(result[:stats].min)}")
    Mix.shell().info("    Max:        #{format_time(result[:stats].max)}")
    Mix.shell().info("    Median:     #{format_time(result[:stats].median)}")
    Mix.shell().info("    Std Dev:    #{format_time(result[:stats].stddev)}")
    Mix.shell().info("    Workload:   #{result[:instruction_count]} instructions")
  end

  defp validate_targets(results) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("TARGET VALIDATION")
    Mix.shell().info(String.duplicate("=", 80))

    component_results = Enum.filter(results, fn r -> r[:component] != :baseline end)

    passed = Enum.count(component_results, fn r -> r[:target_met] end)
    total = length(component_results)

    Mix.shell().info("\nComponents Passed: #{passed}/#{total}")

    if passed == total do
      Mix.shell().info("\n🎉 ALL PERFORMANCE TARGETS MET! 🎉")
    else
      Mix.shell().info("\n⚠️  Some targets not met. Review results above.")
    end
  end

  defp generate_summary(results) do
    baseline = Enum.find(results, fn r -> r[:component] == :baseline end)
    integrated = Enum.find(results, fn r -> r[:component] == :integrated end)

    if baseline && integrated do
      improvement = integrated[:improvement]
      target = integrated[:target].min

      """
      ╔══════════════════════════════════════════════════════════════════════════════╗
      ║                          VALIDATION COMPLETE                                 ║
      ╠══════════════════════════════════════════════════════════════════════════════╣
      ║  Baseline:    #{format_time(baseline[:stats].mean)} (mean execution time)
      ║  Integrated:  #{format_time(integrated[:stats].mean)} (mean execution time)
      ║  Improvement: #{Float.round(improvement, 2)}× (target: #{Float.round(target, 1)}×)
      ║  Status:      #{if integrated[:target_met], do: "✅ TARGET MET", else: "❌ BELOW TARGET"}
      ╚══════════════════════════════════════════════════════════════════════════════╝
      """
    else
      "Summary generation requires baseline and integrated results"
    end
  end

  # ============================================================================
  # UTILITIES
  # ============================================================================

  defp format_component_name(component) do
    case component do
      :baseline -> "Baseline (Sequential PVM Executor)"
      :alpha -> "Alpha Squad (GenServer Executor)"
      :bravo -> "Bravo Squad (State Manager)"
      :charlie -> "Charlie Squad (Process Pool)"
      :delta -> "Delta Squad (Scheduler)"
      :integrated -> "Integrated System (All Optimizations)"
      _ -> "Unknown Component"
    end
  end

  defp format_time(microseconds) when microseconds < 1_000 do
    "#{Float.round(microseconds, 2)}μs"
  end

  defp format_time(microseconds) when microseconds < 1_000_000 do
    "#{Float.round(microseconds / 1_000, 2)}ms"
  end

  defp format_time(microseconds) do
    "#{Float.round(microseconds / 1_000_000, 2)}s"
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000 do
    Float.round(ops_per_sec, 2)
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000_000 do
    "#{Float.round(ops_per_sec / 1_000, 2)}K"
  end

  defp format_throughput(ops_per_sec) do
    "#{Float.round(ops_per_sec / 1_000_000, 2)}M"
  end

  defp save_results(results, filename) do
    data = %{
      timestamp: DateTime.utc_now(),
      phoenix_phase: "Phase 3 - Stage 2",
      validation_type: "Performance Targets",
      results: results,
      system_info: %{
        otp_release: System.otp_release(),
        elixir_version: System.version(),
        schedulers: System.schedulers_online(),
        system_architecture: to_string(:erlang.system_info(:system_architecture))
      }
    }

    json_data = Jason.encode!(data, pretty: true)
    File.write!(filename, json_data)
  end

  # Memory Safety: Safe component atom conversion with whitelist
  defp safe_component_atom(component) when is_binary(component) do
    case String.downcase(component) do
      "all" -> :all
      "alpha" -> :alpha
      "bravo" -> :bravo
      "charlie" -> :charlie
      "delta" -> :delta
      "integrated" -> :integrated
      "baseline" -> :baseline
      # Default to all for unknown components
      _other -> :all
    end
  end

  defp safe_component_atom(component) when is_atom(component) do
    if component in @valid_components, do: component, else: :all
  end

  # Memory Safety: Safe report type atom conversion with whitelist
  defp safe_report_type_atom(report_type) when is_binary(report_type) do
    case String.downcase(report_type) do
      "summary" -> :summary
      "detailed" -> :detailed
      # Default to summary for unknown types
      _other -> :summary
    end
  end

  defp safe_report_type_atom(report_type) when is_atom(report_type) do
    if report_type in @valid_report_types, do: report_type, else: :summary
  end

  # Memory Safety: Safe workload atom conversion with whitelist
  defp safe_workload_atom(workload) when is_binary(workload) do
    case String.downcase(workload) do
      "small" -> :small
      "medium" -> :medium
      "large" -> :large
      "xlarge" -> :xlarge
      # Default to medium for unknown workloads
      _other -> :medium
    end
  end

  defp safe_workload_atom(workload) when is_atom(workload) do
    if workload in @valid_workloads, do: workload, else: :medium
  end
end
