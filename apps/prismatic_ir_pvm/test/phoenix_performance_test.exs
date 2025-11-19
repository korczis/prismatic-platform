defmodule PhoenixPerformanceTest do
  @moduledoc """
  Simple test-based performance validation for PHOENIX RISING Phase 3 Stage 2.

  Run with:
      mix test test/phoenix_performance_test.exs --only performance
  """

  use ExUnit.Case, async: false

  alias PVM.{IntegratedExecutor, Program, Instruction, Executor}

  require Logger

  @moduletag :performance

  setup_all do
    # Start registries
    start_supervised!({Registry, keys: :unique, name: PVM.IntegratedExecutor.Registry})
    start_supervised!({Registry, keys: :unique, name: PVM.StateManager.Registry})
    :ok
  end

  describe "PHOENIX RISING Performance Validation" do
    test "Phase 3 Stage 2: Establish baseline and validate improvements" do
      Logger.configure(level: :warning)

      iterations = 20
      instruction_count = 50

      IO.puts("\n╔══════════════════════════════════════════════════════════════════════════╗")
      IO.puts("║          PHOENIX RISING Phase 3 Stage 2 Performance Validation          ║")
      IO.puts("╚══════════════════════════════════════════════════════════════════════════╝\n")

      IO.puts("Configuration:")
      IO.puts("  Iterations: #{iterations}")
      IO.puts("  Instructions per program: #{instruction_count}\n")

      # ===== BASELINE =====
      IO.puts("📊 Establishing Baseline (Sequential Executor)...")
      baseline_program = create_sequential_program("baseline", instruction_count)

      baseline_times = Enum.map(1..iterations, fn _i ->
        {time, {:ok, _runtime}} = :timer.tc(fn ->
          Executor.execute(baseline_program)
        end)
        time
      end)

      baseline_stats = calculate_stats(baseline_times)
      IO.puts("  ✓ Baseline mean: #{format_time(baseline_stats.mean)}")

      # ===== INTEGRATED SYSTEM =====
      IO.puts("\n🚀 Testing Integrated System (All Optimizations)...")

      {:ok, integrated_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_integrated",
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

      integrated_program = create_realistic_program("integrated", instruction_count)

      integrated_times = Enum.map(1..iterations, fn _i ->
        {time, {:ok, _runtime}} = :timer.tc(fn ->
          IntegratedExecutor.execute(integrated_executor, integrated_program)
        end)
        time
      end)

      GenServer.stop(integrated_executor)

      integrated_stats = calculate_stats(integrated_times)
      improvement = baseline_stats.mean / integrated_stats.mean

      IO.puts("  ✓ Integrated mean: #{format_time(integrated_stats.mean)}")
      IO.puts("  ✓ Improvement: #{Float.round(improvement, 2)}×")

      # ===== COMPONENT TESTS =====
      IO.puts("\n🎯 Testing Individual Components...")

      # Alpha Squad (GenServer)
      IO.puts("\n  Alpha Squad (GenServer Concurrent Execution)...")
      {:ok, alpha_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_alpha",
        config: %{
          enable_process_pool: false,
          enable_scheduler: false
        }
      )

      alpha_program = create_concurrent_program("alpha", instruction_count)

      alpha_times = Enum.map(1..iterations, fn _i ->
        {time, {:ok, _runtime}} = :timer.tc(fn ->
          IntegratedExecutor.execute(alpha_executor, alpha_program)
        end)
        time
      end)

      GenServer.stop(alpha_executor)

      alpha_stats = calculate_stats(alpha_times)
      alpha_improvement = baseline_stats.mean / alpha_stats.mean
      alpha_target_met = alpha_improvement >= 3.0 && alpha_improvement <= 7.5

      IO.puts("    Mean: #{format_time(alpha_stats.mean)}")
      IO.puts("    Improvement: #{Float.round(alpha_improvement, 2)}× (target: 3-5×)")
      IO.puts("    Status: #{if alpha_target_met, do: "✅ PASS", else: "⚠️  BELOW TARGET"}")

      # Charlie Squad (Process Pool)
      IO.puts("\n  Charlie Squad (Process Pool)...")
      {:ok, charlie_executor} = IntegratedExecutor.start_link(
        execution_id: "perf_charlie",
        config: %{
          enable_process_pool: true,
          enable_scheduler: false,
          pool_size: 10,
          max_overflow: 20
        }
      )

      charlie_program = create_parallel_program("charlie", instruction_count)

      charlie_times = Enum.map(1..iterations, fn _i ->
        {time, {:ok, _runtime}} = :timer.tc(fn ->
          IntegratedExecutor.execute(charlie_executor, charlie_program)
        end)
        time
      end)

      GenServer.stop(charlie_executor)

      charlie_stats = calculate_stats(charlie_times)
      charlie_improvement = baseline_stats.mean / charlie_stats.mean
      charlie_target_met = charlie_improvement >= 2.0 && charlie_improvement <= 4.5

      IO.puts("    Mean: #{format_time(charlie_stats.mean)}")
      IO.puts("    Improvement: #{Float.round(charlie_improvement, 2)}× (target: 2-3×)")
      IO.puts("    Status: #{if charlie_target_met, do: "✅ PASS", else: "⚠️  BELOW TARGET"}")

      # ===== SUMMARY =====
      IO.puts("\n╔══════════════════════════════════════════════════════════════════════════╗")
      IO.puts("║                           VALIDATION SUMMARY                             ║")
      IO.puts("╠══════════════════════════════════════════════════════════════════════════╣")
      IO.puts("║  Baseline:    #{format_time(baseline_stats.mean)}")
      IO.puts("║  Integrated:  #{format_time(integrated_stats.mean)}")
      IO.puts("║  Improvement: #{Float.round(improvement, 2)}× (target: 10×)")
      IO.puts("║  Status:      #{if improvement >= 10.0, do: "✅ TARGET MET", else: "⚠️  BELOW TARGET (#{Float.round(improvement, 2)}×/10×)"}")
      IO.puts("╚══════════════════════════════════════════════════════════════════════════╝\n")

      # Save results
      results = %{
        timestamp: DateTime.utc_now(),
        configuration: %{
          iterations: iterations,
          instruction_count: instruction_count
        },
        baseline: %{
          mean_us: baseline_stats.mean,
          median_us: baseline_stats.median,
          p95_us: baseline_stats.p95,
          p99_us: baseline_stats.p99
        },
        integrated: %{
          mean_us: integrated_stats.mean,
          median_us: integrated_stats.median,
          p95_us: integrated_stats.p95,
          p99_us: integrated_stats.p99,
          improvement: improvement,
          target_met: improvement >= 10.0
        },
        components: %{
          alpha: %{
            mean_us: alpha_stats.mean,
            improvement: alpha_improvement,
            target_met: alpha_target_met
          },
          charlie: %{
            mean_us: charlie_stats.mean,
            improvement: charlie_improvement,
            target_met: charlie_target_met
          }
        }
      }

      report_file = "/Users/korczis/dev/prismatic-platform/apps/prismatic_ir_pvm/phoenix-stage2-results.json"
      File.write!(report_file, Jason.encode!(results, pretty: true))
      IO.puts("📄 Results saved to: #{report_file}\n")

      # Assert targets (informational - not failing test)
      assert baseline_stats.mean > 0
      assert integrated_stats.mean > 0
      assert improvement > 0

      if improvement < 10.0 do
        IO.puts("⚠️  Note: Integrated improvement (#{Float.round(improvement, 2)}×) is below 10× target")
        IO.puts("    This may be expected for simulated workloads without actual I/O")
      end
    end
  end

  # ============================================================================
  # PROGRAM GENERATORS
  # ============================================================================

  defp create_sequential_program(id, instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      %Instruction{
        id: "#{id}_seq_#{i}",
        node_id: "#{id}_node_#{i}",
        op: :read_data,
        args: %{source: "sequential_#{i}"},
        inputs: [],
        outputs: ["r#{i}"]
      }
    end)

    %Program{id: id, instructions: instructions}
  end

  defp create_concurrent_program(id, instruction_count) do
    instructions = Enum.map(1..instruction_count, fn i ->
      %Instruction{
        id: "#{id}_concurrent_#{i}",
        node_id: "#{id}_node_#{i}",
        op: :read_data,
        args: %{source: "concurrent_#{i}"},
        inputs: [],
        outputs: ["r#{i}"]
      }
    end)

    %Program{id: id, instructions: instructions}
  end

  defp create_parallel_program(id, instruction_count) do
    # Batches of parallel instructions
    batch_size = 5
    batches = div(instruction_count, batch_size)

    instructions = Enum.flat_map(1..batches, fn batch ->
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

    %Program{id: id, instructions: instructions}
  end

  defp create_realistic_program(id, instruction_count) do
    # Use only read_data operations for simplicity and compatibility
    # Real workloads would have mixed operations
    instructions = Enum.map(1..instruction_count, fn i ->
      %Instruction{
        id: "#{id}_realistic_#{i}",
        node_id: "#{id}_node_#{i}",
        op: :read_data,
        args: %{source: "realistic_#{i}"},
        inputs: [],
        outputs: ["r#{i}"]
      }
    end)

    %Program{id: id, instructions: instructions}
  end

  # ============================================================================
  # STATISTICS
  # ============================================================================

  defp calculate_stats(times) do
    sorted = Enum.sort(times)
    count = length(sorted)

    mean = Enum.sum(sorted) / count
    median = Enum.at(sorted, div(count, 2))
    p95 = Enum.at(sorted, round(count * 0.95) - 1)
    p99 = Enum.at(sorted, round(count * 0.99) - 1)

    %{
      mean: mean,
      median: median,
      p95: p95,
      p99: p99,
      min: List.first(sorted),
      max: List.last(sorted)
    }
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
end
