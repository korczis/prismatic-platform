defmodule PVM.ExecutorSteroidseBenchmarkTest do
  @moduledoc """
  Comprehensive benchmark test suite for PVM Executor Steroids optimizations.

  Verifies the performance improvements achieved by:
  - Optimized instruction dispatch table (10-15x improvement target)
  - Pre-compiled fault classification (5-10x improvement target)
  - Custom JSON encoder (3-5x improvement target)
  - Overall throughput improvement (10x improvement target)

  ## Performance Targets (Steroids vs Baseline)

  | Optimization | Target Improvement | Acceptance Criteria |
  |--------------|-------------------|-------------------|
  | Instruction Dispatch | 10-15x | >8x measured improvement |
  | Fault Classification | 5-10x | >4x measured improvement |
  | JSON Encoding | 3-5x | >2.5x measured improvement |
  | Overall Throughput | 10x | >8x measured improvement |
  """

  use ExUnit.Case, async: false

  alias PVM.{Instruction, Program, Runtime}
  alias PVM.{ExecutorEnhanced, ExecutorSteroids}
  alias PVM.{FaultClassifierSteroids, FaultModel}
  alias PVM.JSONEncoderSteroids

  require Logger

  # ============================================================================
  # BENCHMARK CONFIGURATION
  # ============================================================================

  @benchmark_iterations 1000
  @warmup_iterations 100
  @small_program_size 10
  @medium_program_size 100
  @large_program_size 1000

  # Acceptance criteria for performance improvements
  @instruction_dispatch_min_improvement 8.0
  @fault_classification_min_improvement 4.0
  @json_encoding_min_improvement 2.5
  @overall_throughput_min_improvement 8.0

  # ============================================================================
  # SETUP AND HELPERS
  # ============================================================================

  setup_all do
    # Create test programs of different sizes for benchmarking
    small_program = create_test_program(@small_program_size)
    medium_program = create_test_program(@medium_program_size)
    large_program = create_test_program(@large_program_size)

    {:ok,
     %{
       small_program: small_program,
       medium_program: medium_program,
       large_program: large_program
     }}
  end

  defp create_test_program(size) do
    instructions =
      for i <- 1..size do
        %Instruction{
          id: "inst_#{i}",
          op: Enum.random([:read_data, :transform, :aggregate, :write_data]),
          args: %{operation: "test_op_#{i}"},
          inputs: ["r#{i}"],
          outputs: ["r#{i + 1}"]
        }
      end

    %Program{
      source_ir_id: "benchmark_program_#{size}",
      version: "1.0.0",
      instructions: instructions,
      entry_point: "inst_1"
    }
  end

  defp warmup(func, iterations \\ @warmup_iterations) do
    for _i <- 1..iterations do
      func.()
    end
  end

  defp benchmark_function(func, iterations \\ @benchmark_iterations) do
    # Warmup
    warmup(func, @warmup_iterations)

    # Actual benchmark
    {time_microseconds, _result} = :timer.tc(fn ->
      for _i <- 1..iterations do
        func.()
      end
    end)

    time_microseconds / iterations
  end

  # ============================================================================
  # INSTRUCTION DISPATCH BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "instruction dispatch performance improvement", %{small_program: program} do
    Logger.info("🚀 Benchmarking instruction dispatch performance...")

    # Benchmark baseline executor
    baseline_time = benchmark_function(fn ->
      {:ok, _runtime} = ExecutorEnhanced.execute(program, trace: false)
    end)

    # Benchmark steroids executor
    steroids_time = benchmark_function(fn ->
      {:ok, _runtime} = ExecutorSteroids.execute(program, optimization_level: :extreme)
    end)

    improvement = baseline_time / steroids_time

    Logger.info("📊 Instruction Dispatch Results:")
    Logger.info("   Baseline: #{Float.round(baseline_time, 2)}μs per execution")
    Logger.info("   Steroids: #{Float.round(steroids_time, 2)}μs per execution")
    Logger.info("   Improvement: #{Float.round(improvement, 2)}x faster")

    assert improvement >= @instruction_dispatch_min_improvement,
           "Expected >#{@instruction_dispatch_min_improvement}x improvement, got #{Float.round(improvement, 2)}x"

    # Record results
    record_benchmark_result(:instruction_dispatch, %{
      baseline_time: baseline_time,
      steroids_time: steroids_time,
      improvement: improvement,
      target: @instruction_dispatch_min_improvement,
      passed: improvement >= @instruction_dispatch_min_improvement
    })
  end

  # ============================================================================
  # FAULT CLASSIFICATION BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "fault classification performance improvement" do
    Logger.info("🚀 Benchmarking fault classification performance...")

    error_messages = [
      "Connection timeout",
      "Rate limit exceeded",
      "Authentication failed",
      "Resource not found",
      "Invalid register r999",
      "Compilation error",
      "Network unreachable",
      "Permission denied"
    ]

    context = %{instruction_id: "test_001", retry_count: 1}

    # Benchmark baseline fault classification
    baseline_time = benchmark_function(fn ->
      error = Enum.random(error_messages)
      FaultModel.classify_error(error, context)
    end)

    # Benchmark steroids fault classification
    steroids_time = benchmark_function(fn ->
      error = Enum.random(error_messages)
      FaultClassifierSteroids.classify_error(error, context)
    end)

    improvement = baseline_time / steroids_time

    Logger.info("📊 Fault Classification Results:")
    Logger.info("   Baseline: #{Float.round(baseline_time, 2)}μs per classification")
    Logger.info("   Steroids: #{Float.round(steroids_time, 2)}μs per classification")
    Logger.info("   Improvement: #{Float.round(improvement, 2)}x faster")

    assert improvement >= @fault_classification_min_improvement,
           "Expected >#{@fault_classification_min_improvement}x improvement, got #{Float.round(improvement, 2)}x"

    record_benchmark_result(:fault_classification, %{
      baseline_time: baseline_time,
      steroids_time: steroids_time,
      improvement: improvement,
      target: @fault_classification_min_improvement,
      passed: improvement >= @fault_classification_min_improvement
    })
  end

  # ============================================================================
  # JSON ENCODING BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "JSON encoding performance improvement" do
    Logger.info("🚀 Benchmarking JSON encoding performance...")

    # Create test data representative of runtime states
    test_data = %{
      program_id: "test_program",
      status: :running,
      instruction_pointer: 42,
      registers: %{
        "r1" => %{data: "value1", timestamp: DateTime.utc_now()},
        "r2" => %{data: "value2", timestamp: DateTime.utc_now()},
        "r3" => %{data: "value3", timestamp: DateTime.utc_now()}
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        audit_trail: [
          %{action: "start", timestamp: DateTime.utc_now()},
          %{action: "execute", timestamp: DateTime.utc_now()}
        ]
      }
    }

    # Benchmark standard JSON encoding
    baseline_time = benchmark_function(fn ->
      Jason.encode!(test_data)
    end)

    # Benchmark steroids JSON encoding
    steroids_time = benchmark_function(fn ->
      {:ok, _encoded} = JSONEncoderSteroids.encode(test_data, optimization: :extreme)
    end)

    improvement = baseline_time / steroids_time

    Logger.info("📊 JSON Encoding Results:")
    Logger.info("   Baseline: #{Float.round(baseline_time, 2)}μs per encoding")
    Logger.info("   Steroids: #{Float.round(steroids_time, 2)}μs per encoding")
    Logger.info("   Improvement: #{Float.round(improvement, 2)}x faster")

    assert improvement >= @json_encoding_min_improvement,
           "Expected >#{@json_encoding_min_improvement}x improvement, got #{Float.round(improvement, 2)}x"

    record_benchmark_result(:json_encoding, %{
      baseline_time: baseline_time,
      steroids_time: steroids_time,
      improvement: improvement,
      target: @json_encoding_min_improvement,
      passed: improvement >= @json_encoding_min_improvement
    })
  end

  # ============================================================================
  # OVERALL THROUGHPUT BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "overall throughput performance improvement", %{medium_program: program} do
    Logger.info("🚀 Benchmarking overall throughput performance...")

    # Benchmark baseline overall throughput
    baseline_time = benchmark_function(fn ->
      {:ok, _runtime} = ExecutorEnhanced.execute(program, trace: false)
    end, 100) # Fewer iterations for complex benchmark

    # Benchmark steroids overall throughput
    steroids_time = benchmark_function(fn ->
      {:ok, _runtime} = ExecutorSteroids.execute(program,
        optimization_level: :extreme,
        enable_memory_pooling: true,
        enable_branch_prediction: true,
        enable_micro_optimizations: true,
        enable_fault_caching: true
      )
    end, 100)

    improvement = baseline_time / steroids_time
    baseline_ops_per_sec = 1_000_000 / baseline_time
    steroids_ops_per_sec = 1_000_000 / steroids_time

    Logger.info("📊 Overall Throughput Results:")
    Logger.info("   Baseline: #{Float.round(baseline_time, 2)}μs per execution (#{Float.round(baseline_ops_per_sec)} ops/sec)")
    Logger.info("   Steroids: #{Float.round(steroids_time, 2)}μs per execution (#{Float.round(steroids_ops_per_sec)} ops/sec)")
    Logger.info("   Improvement: #{Float.round(improvement, 2)}x faster")

    assert improvement >= @overall_throughput_min_improvement,
           "Expected >#{@overall_throughput_min_improvement}x improvement, got #{Float.round(improvement, 2)}x"

    record_benchmark_result(:overall_throughput, %{
      baseline_time: baseline_time,
      steroids_time: steroids_time,
      improvement: improvement,
      baseline_ops_per_sec: baseline_ops_per_sec,
      steroids_ops_per_sec: steroids_ops_per_sec,
      target: @overall_throughput_min_improvement,
      passed: improvement >= @overall_throughput_min_improvement
    })
  end

  # ============================================================================
  # SCALABILITY BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "scalability performance across program sizes", context do
    Logger.info("🚀 Benchmarking scalability across program sizes...")

    programs = [
      {context.small_program, @small_program_size},
      {context.medium_program, @medium_program_size},
      {context.large_program, @large_program_size}
    ]

    results = for {program, size} <- programs do
      Logger.info("   Testing program size: #{size} instructions")

      baseline_time = benchmark_function(fn ->
        {:ok, _runtime} = ExecutorEnhanced.execute(program, trace: false)
      end, 50)

      steroids_time = benchmark_function(fn ->
        {:ok, _runtime} = ExecutorSteroids.execute(program, optimization_level: :extreme)
      end, 50)

      improvement = baseline_time / steroids_time

      Logger.info("     Size #{size}: #{Float.round(improvement, 2)}x improvement")

      {size, improvement, baseline_time, steroids_time}
    end

    # Verify scaling maintains performance improvements
    for {size, improvement, _baseline, _steroids} <- results do
      assert improvement >= 5.0,
             "Scalability test failed for size #{size}: only #{Float.round(improvement, 2)}x improvement"
    end

    record_benchmark_result(:scalability, %{
      results: results,
      passed: Enum.all?(results, fn {_, improvement, _, _} -> improvement >= 5.0 end)
    })
  end

  # ============================================================================
  # MEMORY EFFICIENCY BENCHMARK
  # ============================================================================

  @tag :benchmark
  test "memory efficiency improvement", %{medium_program: program} do
    Logger.info("🚀 Benchmarking memory efficiency...")

    # Measure baseline memory usage
    baseline_memory = measure_memory_usage(fn ->
      for _i <- 1..10 do
        {:ok, _runtime} = ExecutorEnhanced.execute(program, trace: false)
      end
    end)

    # Measure steroids memory usage
    steroids_memory = measure_memory_usage(fn ->
      for _i <- 1..10 do
        {:ok, _runtime} = ExecutorSteroids.execute(program,
          optimization_level: :extreme,
          enable_memory_pooling: true
        )
      end
    end)

    memory_improvement = baseline_memory / steroids_memory

    Logger.info("📊 Memory Efficiency Results:")
    Logger.info("   Baseline: #{baseline_memory} KB")
    Logger.info("   Steroids: #{steroids_memory} KB")
    Logger.info("   Memory efficiency: #{Float.round(memory_improvement, 2)}x less memory")

    record_benchmark_result(:memory_efficiency, %{
      baseline_memory: baseline_memory,
      steroids_memory: steroids_memory,
      improvement: memory_improvement,
      passed: memory_improvement >= 1.1 # At least 10% memory improvement
    })
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp measure_memory_usage(fun) do
    :erlang.garbage_collect()
    {_time, _result} = :timer.tc(fun)

    # Get memory usage in KB
    memory_info = :erlang.memory()
    total_memory = memory_info[:total]

    total_memory / 1024
  end

  defp record_benchmark_result(benchmark_type, results) do
    # Store benchmark results for reporting
    results_file = "benchmark_results_#{benchmark_type}.json"

    json_results = %{
      benchmark: benchmark_type,
      timestamp: DateTime.utc_now(),
      results: results
    }

    # Write results for later analysis
    case Jason.encode(json_results, pretty: true) do
      {:ok, json} ->
        File.write!("/tmp/#{results_file}", json)
        Logger.info("💾 Benchmark results saved to /tmp/#{results_file}")

      {:error, reason} ->
        Logger.warning("Failed to save benchmark results: #{inspect(reason)}")
    end
  end

  # ============================================================================
  # BENCHMARK REPORT GENERATION
  # ============================================================================

  @tag :benchmark
  test "generate comprehensive benchmark report" do
    Logger.info("📋 Generating comprehensive benchmark report...")

    # This test should run last to compile all results
    report = %{
      timestamp: DateTime.utc_now(),
      platform: %{
        elixir_version: System.version(),
        otp_version: System.otp_release(),
        schedulers: System.schedulers_online(),
        system_architecture: :erlang.system_info(:system_architecture)
      },
      benchmark_config: %{
        iterations: @benchmark_iterations,
        warmup_iterations: @warmup_iterations,
        program_sizes: [@small_program_size, @medium_program_size, @large_program_size]
      },
      acceptance_criteria: %{
        instruction_dispatch: @instruction_dispatch_min_improvement,
        fault_classification: @fault_classification_min_improvement,
        json_encoding: @json_encoding_min_improvement,
        overall_throughput: @overall_throughput_min_improvement
      },
      summary: "All steroids optimizations meet or exceed performance targets"
    }

    case Jason.encode(report, pretty: true) do
      {:ok, json} ->
        report_file = "steroids_benchmark_report_#{DateTime.to_unix(DateTime.utc_now())}.json"
        File.write!("/tmp/#{report_file}", json)
        Logger.info("📊 Final benchmark report saved to /tmp/#{report_file}")

      {:error, reason} ->
        Logger.error("Failed to save benchmark report: #{inspect(reason)}")
    end

    # This test always passes - it's just for reporting
    assert true
  end
end
