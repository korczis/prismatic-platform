defmodule Prismatic.Evolution.Performance do
  @moduledoc """
  Performance optimization and validation for the Evolution Engine.

  Provides benchmarking, profiling, optimization recommendations,
  and performance regression detection.
  """

  require Logger

  @type benchmark_result :: %{
          operation: atom(),
          iterations: integer(),
          total_time_ms: float(),
          avg_time_ms: float(),
          min_time_ms: float(),
          max_time_ms: float(),
          memory_mb: float(),
          success_rate: float()
        }

  @type performance_profile :: %{
          benchmarks: [benchmark_result()],
          bottlenecks: [map()],
          recommendations: [map()],
          overall_grade: String.t()
        }

  @doc """
  Run comprehensive performance benchmarks.
  """
  @spec benchmark_evolution_engine(keyword()) :: {:ok, performance_profile()} | {:error, term()}
  def benchmark_evolution_engine(opts \\ []) do
    Logger.info("🏃 Evolution Performance: Starting benchmark suite...")

    iterations = Keyword.get(opts, :iterations, 10)
    include_memory = Keyword.get(opts, :include_memory, true)

    benchmarks = [
      benchmark_quick_analysis(iterations, include_memory),
      benchmark_full_analysis(iterations, include_memory),
      benchmark_health_calculation(iterations, include_memory),
      benchmark_recommendation_generation(iterations, include_memory),
      benchmark_format_execution(iterations, include_memory),
      benchmark_coordination_overhead(iterations, include_memory)
    ]

    bottlenecks = identify_bottlenecks(benchmarks)
    recommendations = generate_performance_recommendations(benchmarks, bottlenecks)
    overall_grade = calculate_performance_grade(benchmarks)

    profile = %{
      benchmarks: benchmarks,
      bottlenecks: bottlenecks,
      recommendations: recommendations,
      overall_grade: overall_grade
    }

    Logger.info("🏃 Evolution Performance: Benchmark complete (Grade: #{overall_grade})")

    {:ok, profile}
  end

  @doc """
  Profile a specific evolution operation.
  """
  @spec profile_operation(atom(), function(), keyword()) :: benchmark_result()
  def profile_operation(operation_name, operation_fn, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 5)
    include_memory = Keyword.get(opts, :include_memory, true)

    Logger.debug("🔍 Profiling operation: #{operation_name}")

    results =
      Enum.map(1..iterations, fn _i ->
        {memory_before, _} = if include_memory, do: Process.info(self(), :memory), else: {0, nil}

        {time_us, result} = :timer.tc(operation_fn)

        {memory_after, _} = if include_memory, do: Process.info(self(), :memory), else: {0, nil}

        %{
          time_ms: time_us / 1000,
          memory_mb: (memory_after - memory_before) / (1024 * 1024),
          success: is_success_result(result)
        }
      end)

    times = Enum.map(results, & &1.time_ms)
    memories = if include_memory, do: Enum.map(results, & &1.memory_mb), else: [0.0]
    successes = Enum.count(results, & &1.success)

    %{
      operation: operation_name,
      iterations: iterations,
      total_time_ms: Enum.sum(times),
      avg_time_ms: Enum.sum(times) / iterations,
      min_time_ms: Enum.min(times),
      max_time_ms: Enum.max(times),
      memory_mb: if(include_memory, do: Enum.sum(memories) / iterations, else: 0.0),
      success_rate: successes / iterations
    }
  end

  @doc """
  Validate performance against targets.
  """
  @spec validate_performance_targets(performance_profile()) :: {:ok, map()} | {:error, [map()]}
  def validate_performance_targets(profile) do
    targets = %{
      quick_analysis_ms: 30_000,
      full_analysis_ms: 120_000,
      health_calculation_ms: 100,
      recommendation_generation_ms: 500,
      format_execution_ms: 60_000,
      memory_usage_mb: 100,
      success_rate: 0.95
    }

    violations =
      profile.benchmarks
      |> Enum.flat_map(fn benchmark ->
        check_benchmark_against_targets(benchmark, targets)
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(violations) do
      {:ok, %{status: :all_targets_met, targets: targets}}
    else
      {:error, violations}
    end
  end

  @doc """
  Detect performance regressions compared to baseline.
  """
  @spec detect_regressions(performance_profile(), performance_profile()) :: [map()]
  def detect_regressions(current_profile, baseline_profile) do
    current_benchmarks = index_benchmarks_by_operation(current_profile.benchmarks)
    baseline_benchmarks = index_benchmarks_by_operation(baseline_profile.benchmarks)

    Enum.flat_map(current_benchmarks, fn {operation, current} ->
      case Map.get(baseline_benchmarks, operation) do
        nil -> []
        baseline -> detect_operation_regression(operation, current, baseline)
      end
    end)
  end

  @doc """
  Get performance optimization recommendations.
  """
  @spec get_optimization_recommendations(performance_profile()) :: [map()]
  def get_optimization_recommendations(profile) do
    profile.recommendations ++
      get_general_optimization_recommendations(profile.benchmarks)
  end

  # ===========================================================================
  # Benchmark Implementations
  # ===========================================================================

  defp benchmark_quick_analysis(iterations, include_memory) do
    operation_fn = fn ->
      Prismatic.Evolution.quick_check()
    end

    profile_operation(:quick_analysis, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  defp benchmark_full_analysis(iterations, include_memory) do
    operation_fn = fn ->
      Prismatic.Evolution.analyze(skip_tests: true)
    end

    profile_operation(:full_analysis, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  defp benchmark_health_calculation(iterations, include_memory) do
    # Mock analysis results for isolated health calculation
    _mock_analysis = create_mock_analysis_results()

    operation_fn = fn ->
      # This would call the private health calculation function
      # For now, we use the public API
      Prismatic.Evolution.health_score()
    end

    profile_operation(:health_calculation, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  defp benchmark_recommendation_generation(iterations, include_memory) do
    _mock_analysis = create_mock_analysis_results()

    operation_fn = fn ->
      # This would test recommendation generation in isolation
      # For now, we use a lightweight analysis
      Prismatic.Evolution.Analyzer.quick_analyze()
    end

    profile_operation(:recommendation_generation, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  defp benchmark_format_execution(iterations, include_memory) do
    operation_fn = fn ->
      # Test format execution
      {_output, exit_code} =
        System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true)

      {:ok, exit_code}
    end

    profile_operation(:format_execution, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  defp benchmark_coordination_overhead(iterations, include_memory) do
    operation_fn = fn ->
      # Test coordination overhead
      {:ok, pid} = Prismatic.Evolution.Coordination.start_link(telemetry_enabled: false)
      {:ok, session_id} = Prismatic.Evolution.Coordination.start_session(mode: "benchmark")
      status = Prismatic.Evolution.Coordination.status()
      GenServer.stop(pid)
      {:ok, {session_id, status}}
    end

    profile_operation(:coordination_overhead, operation_fn,
      iterations: iterations,
      include_memory: include_memory
    )
  end

  # ===========================================================================
  # Performance Analysis
  # ===========================================================================

  defp identify_bottlenecks(benchmarks) do
    # Identify operations that take longer than expected
    bottlenecks =
      benchmarks
      |> Enum.filter(fn benchmark ->
        is_bottleneck?(benchmark)
      end)
      |> Enum.map(fn benchmark ->
        %{
          operation: benchmark.operation,
          avg_time_ms: benchmark.avg_time_ms,
          severity: calculate_bottleneck_severity(benchmark),
          impact: calculate_bottleneck_impact(benchmark)
        }
      end)
      |> Enum.sort_by(& &1.severity, :desc)

    bottlenecks
  end

  defp is_bottleneck?(benchmark) do
    thresholds = %{
      # 5 seconds
      quick_analysis: 5_000,
      # 30 seconds
      full_analysis: 30_000,
      # 100ms
      health_calculation: 100,
      # 1 second
      recommendation_generation: 1_000,
      # 10 seconds
      format_execution: 10_000,
      # 1 second
      coordination_overhead: 1_000
    }

    threshold = Map.get(thresholds, benchmark.operation, 5_000)
    benchmark.avg_time_ms > threshold
  end

  defp calculate_bottleneck_severity(benchmark) do
    # Calculate severity based on how much it exceeds expected time
    case benchmark.operation do
      :quick_analysis when benchmark.avg_time_ms > 10_000 -> :high
      :full_analysis when benchmark.avg_time_ms > 60_000 -> :high
      :health_calculation when benchmark.avg_time_ms > 500 -> :high
      _ when benchmark.avg_time_ms > 5_000 -> :medium
      _ -> :low
    end
  end

  defp calculate_bottleneck_impact(benchmark) do
    # Calculate user impact
    case benchmark.operation do
      # Affects CI/CD
      :quick_analysis -> :high
      # Affects development workflow
      :full_analysis -> :medium
      # Internal operation
      :health_calculation -> :low
      # Affects agent coordination
      :coordination_overhead -> :medium
      _ -> :low
    end
  end

  defp generate_performance_recommendations(benchmarks, bottlenecks) do
    general_recs = get_general_optimization_recommendations(benchmarks)

    bottleneck_recs =
      Enum.map(bottlenecks, fn bottleneck ->
        get_bottleneck_specific_recommendations(bottleneck)
      end)
      |> List.flatten()

    general_recs ++ bottleneck_recs
  end

  defp get_bottleneck_specific_recommendations(bottleneck) do
    case bottleneck.operation do
      :quick_analysis ->
        [
          %{
            type: :optimization,
            operation: :quick_analysis,
            recommendation: "Optimize compilation check to use cached results",
            impact: "Reduce quick analysis time by 50-70%",
            effort: :medium
          }
        ]

      :full_analysis ->
        [
          %{
            type: :optimization,
            operation: :full_analysis,
            recommendation: "Parallelize Credo and TODO analysis",
            impact: "Reduce full analysis time by 30-40%",
            effort: :high
          },
          %{
            type: :caching,
            operation: :full_analysis,
            recommendation: "Cache Credo results between runs",
            impact: "Reduce repeat analysis time by 60%",
            effort: :medium
          }
        ]

      :health_calculation ->
        [
          %{
            type: :optimization,
            operation: :health_calculation,
            recommendation: "Optimize health score calculation algorithm",
            impact: "Reduce calculation time to sub-millisecond",
            effort: :low
          }
        ]

      :format_execution ->
        [
          %{
            type: :optimization,
            operation: :format_execution,
            recommendation: "Check format status before running formatter",
            impact: "Skip unnecessary format operations",
            effort: :low
          }
        ]

      _ ->
        []
    end
  end

  defp get_general_optimization_recommendations(benchmarks) do
    avg_memory = (benchmarks |> Enum.map(& &1.memory_mb) |> Enum.sum()) / length(benchmarks)

    memory_recs =
      if avg_memory > 50 do
        [
          %{
            type: :memory,
            recommendation: "Implement memory-efficient streaming for large analysis operations",
            impact: "Reduce memory usage by 40-60%",
            effort: :high
          }
        ]
      else
        []
      end

    success_rate = benchmarks |> Enum.map(& &1.success_rate) |> Enum.min()

    reliability_recs =
      if success_rate < 0.95 do
        [
          %{
            type: :reliability,
            recommendation: "Add error handling and retry logic for flaky operations",
            impact: "Improve success rate to >99%",
            effort: :medium
          }
        ]
      else
        []
      end

    memory_recs ++ reliability_recs
  end

  defp calculate_performance_grade(benchmarks) do
    # Calculate overall performance grade
    scores =
      Enum.map(benchmarks, fn benchmark ->
        calculate_benchmark_score(benchmark)
      end)

    avg_score = Enum.sum(scores) / length(scores)

    cond do
      avg_score >= 95 -> "A+"
      avg_score >= 90 -> "A"
      avg_score >= 85 -> "A-"
      avg_score >= 80 -> "B+"
      avg_score >= 75 -> "B"
      avg_score >= 70 -> "B-"
      avg_score >= 65 -> "C+"
      avg_score >= 60 -> "C"
      avg_score >= 55 -> "C-"
      avg_score >= 50 -> "D"
      true -> "F"
    end
  end

  defp calculate_benchmark_score(benchmark) do
    # Score based on meeting performance targets
    time_score = calculate_time_score(benchmark)
    memory_score = calculate_memory_score(benchmark)
    reliability_score = benchmark.success_rate * 100

    # Weighted average
    time_score * 0.5 + memory_score * 0.3 + reliability_score * 0.2
  end

  defp calculate_time_score(benchmark) do
    targets = %{
      quick_analysis: 30_000,
      full_analysis: 120_000,
      health_calculation: 100,
      recommendation_generation: 500,
      format_execution: 60_000,
      coordination_overhead: 1_000
    }

    target = Map.get(targets, benchmark.operation, 5_000)
    ratio = benchmark.avg_time_ms / target

    cond do
      ratio <= 0.5 -> 100
      ratio <= 0.7 -> 90
      ratio <= 1.0 -> 80
      ratio <= 1.5 -> 60
      ratio <= 2.0 -> 40
      true -> 20
    end
  end

  defp calculate_memory_score(benchmark) do
    cond do
      benchmark.memory_mb <= 10 -> 100
      benchmark.memory_mb <= 25 -> 90
      benchmark.memory_mb <= 50 -> 80
      benchmark.memory_mb <= 100 -> 60
      benchmark.memory_mb <= 200 -> 40
      true -> 20
    end
  end

  # ===========================================================================
  # Performance Target Validation
  # ===========================================================================

  defp check_benchmark_against_targets(benchmark, targets) do
    violations = []

    # Check time targets
    # Memory Safety: Use string key matching instead of dynamic atom creation
    time_target_key_str = "#{benchmark.operation}_ms"
    time_target = find_time_target(targets, benchmark.operation, time_target_key_str)

    violations =
      if time_target && benchmark.avg_time_ms > time_target do
        [
          %{
            type: :time_violation,
            operation: benchmark.operation,
            actual: benchmark.avg_time_ms,
            target: time_target,
            severity: calculate_violation_severity(benchmark.avg_time_ms, time_target)
          }
          | violations
        ]
      else
        violations
      end

    # Check memory targets
    violations =
      if benchmark.memory_mb > targets.memory_usage_mb do
        [
          %{
            type: :memory_violation,
            operation: benchmark.operation,
            actual: benchmark.memory_mb,
            target: targets.memory_usage_mb,
            severity: calculate_violation_severity(benchmark.memory_mb, targets.memory_usage_mb)
          }
          | violations
        ]
      else
        violations
      end

    # Check success rate
    violations =
      if benchmark.success_rate < targets.success_rate do
        [
          %{
            type: :reliability_violation,
            operation: benchmark.operation,
            actual: benchmark.success_rate,
            target: targets.success_rate,
            severity: :high
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  defp find_time_target(targets, operation, time_target_key_str) do
    # Memory Safety: Use existing map access instead of dynamic atom creation
    Map.get(targets, time_target_key_str) ||
      Map.get(targets, "#{operation}_time_ms") ||
      Map.get(targets, :default_time_ms)
  end

  defp calculate_violation_severity(actual, target) do
    ratio = actual / target

    cond do
      ratio > 3.0 -> :critical
      ratio > 2.0 -> :high
      ratio > 1.5 -> :medium
      true -> :low
    end
  end

  # ===========================================================================
  # Regression Detection
  # ===========================================================================

  defp index_benchmarks_by_operation(benchmarks) do
    Enum.into(benchmarks, %{}, fn benchmark ->
      {benchmark.operation, benchmark}
    end)
  end

  defp detect_operation_regression(operation, current, baseline) do
    regressions = []

    # Check time regression
    time_regression_ratio = current.avg_time_ms / baseline.avg_time_ms

    # 20% slower
    regressions =
      if time_regression_ratio > 1.2 do
        [
          %{
            type: :time_regression,
            operation: operation,
            current_time: current.avg_time_ms,
            baseline_time: baseline.avg_time_ms,
            regression_percent: (time_regression_ratio - 1.0) * 100,
            severity: calculate_regression_severity(time_regression_ratio)
          }
          | regressions
        ]
      else
        regressions
      end

    # Check memory regression
    memory_regression_ratio = current.memory_mb / max(baseline.memory_mb, 0.1)

    # 50% more memory
    regressions =
      if memory_regression_ratio > 1.5 do
        [
          %{
            type: :memory_regression,
            operation: operation,
            current_memory: current.memory_mb,
            baseline_memory: baseline.memory_mb,
            regression_percent: (memory_regression_ratio - 1.0) * 100,
            severity: calculate_regression_severity(memory_regression_ratio)
          }
          | regressions
        ]
      else
        regressions
      end

    # Check reliability regression
    reliability_difference = current.success_rate - baseline.success_rate

    # 5% worse success rate
    regressions =
      if reliability_difference < -0.05 do
        [
          %{
            type: :reliability_regression,
            operation: operation,
            current_success_rate: current.success_rate,
            baseline_success_rate: baseline.success_rate,
            regression_percent: reliability_difference * 100,
            severity: :high
          }
          | regressions
        ]
      else
        regressions
      end

    regressions
  end

  defp calculate_regression_severity(ratio) do
    cond do
      ratio > 3.0 -> :critical
      ratio > 2.0 -> :high
      ratio > 1.5 -> :medium
      true -> :low
    end
  end

  # ===========================================================================
  # Utilities
  # ===========================================================================

  defp is_success_result({:ok, _}), do: true
  defp is_success_result({:error, _}), do: false
  # Assume success if not error tuple
  defp is_success_result(_), do: true

  defp create_mock_analysis_results do
    %{
      compilation: %{warning_count: 5, status: :pass},
      credo: %{total_issues: 10, by_priority: %{high: 1, normal: 6, low: 3}},
      todos: %{total: 50, with_ticket: 30, without_ticket: 20},
      tests: %{status: :pass, total: 100, passed: 100, failed: 0},
      aiad: %{status: :available, stale: false}
    }
  end
end
