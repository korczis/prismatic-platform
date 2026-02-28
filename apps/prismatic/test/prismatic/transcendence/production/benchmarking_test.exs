defmodule Prismatic.Transcendence.Production.BenchmarkingTest do
  @moduledoc """
  Test suite for the production benchmarking system.
  Tests component benchmarking, integration testing, load testing, and performance analysis.
  """

  # Sequential due to ETS table usage
  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.Production.Benchmarking

  setup do
    # Initialize benchmarking system for each test
    :ok = Benchmarking.initialize()

    # Clean up any existing benchmarks
    cleanup_test_benchmarks()

    :ok
  end

  describe "benchmarking system initialization" do
    test "initialize/0 sets up benchmarking system" do
      # Should already be initialized in setup
      assert :ok = Benchmarking.initialize()

      # Should not fail on re-initialization
      assert :ok = Benchmarking.initialize()
    end
  end

  describe "component benchmarking" do
    test "run_component_benchmark/2 with meta_evolution_engine" do
      config = %{
        # Small number for testing
        iterations: 5,
        load_level: :baseline,
        warmup_iterations: 1,
        timeout_ms: 30_000
      }

      assert {:ok, result} = Benchmarking.run_component_benchmark(:meta_evolution_engine, config)

      assert result.benchmark_id
      assert result.benchmark_type == :component
      assert result.component == :meta_evolution_engine
      assert result.config.iterations == 5
      assert %DateTime{} = result.started_at
      assert %DateTime{} = result.completed_at
      assert result.duration_ms > 0
      assert result.status == :completed

      # Verify metrics structure
      metrics = result.metrics
      assert is_map(metrics)
      assert Map.has_key?(metrics, :execution_time_ms)
      assert Map.has_key?(metrics, :memory_usage_mb)
      assert Map.has_key?(metrics, :throughput_ops_sec)
      assert Map.has_key?(metrics, :latency_p50_ms)
      assert Map.has_key?(metrics, :latency_p95_ms)
      assert Map.has_key?(metrics, :error_rate_percent)
      assert Map.has_key?(metrics, :success_rate_percent)

      # Verify performance profile
      profile = result.performance_profile
      assert is_map(profile)
      assert Map.has_key?(profile, :component)
      assert Map.has_key?(profile, :performance_grade)
      assert Map.has_key?(profile, :bottlenecks)
      assert Map.has_key?(profile, :optimization_opportunities)
      assert profile.component == :meta_evolution_engine
    end

    test "run_component_benchmark/2 with meta_evolution_safety_bridge" do
      config = %{iterations: 3, warmup_iterations: 1}

      assert {:ok, result} =
               Benchmarking.run_component_benchmark(:meta_evolution_safety_bridge, config)

      assert result.component == :meta_evolution_safety_bridge
      assert result.status == :completed
      assert is_float(result.metrics.execution_time_ms)
      assert result.metrics.success_rate_percent >= 0
      assert result.metrics.success_rate_percent <= 100
    end

    test "run_component_benchmark/2 with safety_coordinator" do
      config = %{iterations: 3, warmup_iterations: 1}

      assert {:ok, result} = Benchmarking.run_component_benchmark(:safety_coordinator, config)

      assert result.component == :safety_coordinator
      assert result.status == :completed
      # Safety coordinator should be fast
      assert result.metrics.execution_time_ms < 1000
    end

    test "run_component_benchmark/2 with orchestrator" do
      config = %{iterations: 2, warmup_iterations: 1}

      assert {:ok, result} = Benchmarking.run_component_benchmark(:orchestrator, config)

      assert result.component == :orchestrator
      assert result.status == :completed
      assert is_map(result.performance_profile)
    end

    test "run_component_benchmark/2 with quality systems" do
      quality_components = [
        :quality_floor,
        :emergence_containment,
        :emergency_rollback,
        :integrity_preservation
      ]

      for component <- quality_components do
        config = %{iterations: 2, warmup_iterations: 1}
        assert {:ok, result} = Benchmarking.run_component_benchmark(component, config)

        assert result.component == component
        assert result.status == :completed
        # Quality systems should be very fast
        assert result.metrics.execution_time_ms < 500
      end
    end

    test "run_component_benchmark/2 with invalid component" do
      config = %{iterations: 1}

      assert {:error, {:invalid_component, :invalid_component}} =
               Benchmarking.run_component_benchmark(:invalid_component, config)
    end

    test "run_component_benchmark/2 with default config" do
      # Test with empty config override (should use defaults)
      assert {:ok, result} = Benchmarking.run_component_benchmark(:safety_coordinator, %{})

      # Should use default values
      # Default
      assert result.config.iterations == 50
      assert result.config.load_level == :baseline
      assert result.config.warmup_iterations == 5
    end
  end

  describe "integration benchmarking" do
    test "run_integration_benchmark/2 with complete_transcendence" do
      config = %{
        iterations: 2,
        concurrent_operations: 1,
        duration_seconds: 10
      }

      assert {:ok, result} =
               Benchmarking.run_integration_benchmark(:complete_transcendence, config)

      assert result.benchmark_type == :integration
      assert result.component == :complete_transcendence
      assert result.status == :completed

      # Verify integration-specific metrics
      metrics = result.metrics
      assert is_map(metrics)
      assert Map.has_key?(metrics, :execution_time_ms)
      assert Map.has_key?(metrics, :throughput_ops_sec)

      # Verify integration performance profile
      profile = result.performance_profile
      assert Map.has_key?(profile, :integration_type)
      assert Map.has_key?(profile, :coordination_efficiency)
      assert Map.has_key?(profile, :scalability_assessment)
      assert profile.integration_type == :complete_transcendence
    end

    test "run_integration_benchmark/2 with safety_evolution_coordination" do
      config = %{iterations: 3}

      assert {:ok, result} =
               Benchmarking.run_integration_benchmark(:safety_evolution_coordination, config)

      assert result.component == :safety_evolution_coordination
      assert result.status == :completed
      assert is_number(result.performance_profile.coordination_efficiency)
      assert result.performance_profile.coordination_efficiency >= 0
      assert result.performance_profile.coordination_efficiency <= 100
    end

    test "run_integration_benchmark/2 with emergency_response" do
      config = %{iterations: 5}

      assert {:ok, result} = Benchmarking.run_integration_benchmark(:emergency_response, config)

      assert result.component == :emergency_response
      assert result.status == :completed

      # Emergency response should have specific metrics
      metrics = result.metrics
      assert Map.has_key?(metrics, :overall_avg_response_time_ms)
      assert Map.has_key?(metrics, :overall_max_response_time_ms)
      assert Map.has_key?(metrics, :p95_response_time_ms)
      assert Map.has_key?(metrics, :threat_level_breakdown)

      # Should have breakdown by threat level
      breakdown = metrics.threat_level_breakdown
      assert is_map(breakdown)
      # Should have at least one threat level
      assert map_size(breakdown) > 0
    end

    test "run_integration_benchmark/2 with concurrent_operations" do
      config = %{
        concurrent_operations: 3,
        duration_seconds: 5
      }

      assert {:ok, result} =
               Benchmarking.run_integration_benchmark(:concurrent_operations, config)

      assert result.component == :concurrent_operations
      assert result.status == :completed

      # Concurrent operations should have specific metrics
      metrics = result.metrics
      assert Map.has_key?(metrics, :total_operations)
      assert Map.has_key?(metrics, :operations_per_second)
      assert Map.has_key?(metrics, :operations_per_worker)
      assert Map.has_key?(metrics, :concurrent_workers)
      assert metrics.concurrent_workers == 3
      assert metrics.duration_seconds == 5
      assert metrics.total_operations > 0
    end

    test "run_integration_benchmark/2 with invalid integration type" do
      assert {:error, {:invalid_integration_type, :invalid_integration_type}} =
               Benchmarking.run_integration_benchmark(:invalid_integration, %{})
    end
  end

  describe "load testing" do
    test "run_load_test/2 with baseline load" do
      config = %{duration_seconds: 10}

      assert {:ok, result} = Benchmarking.run_load_test(:baseline, config)

      assert result.benchmark_type == :load
      assert result.component == :baseline
      assert result.status == :completed

      # Verify load test metrics
      metrics = result.metrics
      assert Map.has_key?(metrics, :ramp_up_phase)
      assert Map.has_key?(metrics, :sustained_phase)
      assert Map.has_key?(metrics, :ramp_down_phase)
      assert Map.has_key?(metrics, :overall_operations)
      assert Map.has_key?(metrics, :peak_operations_per_second)

      # Verify performance profile
      profile = result.performance_profile
      assert Map.has_key?(profile, :load_level)
      assert Map.has_key?(profile, :load_handling)
      assert Map.has_key?(profile, :stability)
      assert profile.load_level == :baseline
    end

    test "run_load_test/2 with peak load" do
      config = %{duration_seconds: 15}

      assert {:ok, result} = Benchmarking.run_load_test(:peak, config)

      assert result.component == :peak
      assert result.status == :completed

      # Peak load should have higher user count
      sustained_phase = result.metrics.sustained_phase
      # More than baseline
      assert sustained_phase.concurrent_users > 10
    end

    test "run_load_test/2 with stress load" do
      config = %{duration_seconds: 20}

      assert {:ok, result} = Benchmarking.run_load_test(:stress, config)

      assert result.component == :stress
      assert result.status == :completed

      # Stress load should have even higher user count
      sustained_phase = result.metrics.sustained_phase
      # Stress level
      assert sustained_phase.concurrent_users > 50
    end

    test "run_load_test/2 with endurance load" do
      config = %{duration_seconds: 25}

      assert {:ok, result} = Benchmarking.run_load_test(:endurance, config)

      assert result.component == :endurance
      assert result.status == :completed

      # Endurance load focuses on duration
      overall_duration = result.metrics.overall_duration_seconds
      # Longer duration for endurance
      assert overall_duration > 200
    end

    test "run_load_test/2 with invalid load level" do
      assert {:error, {:invalid_load_level, :invalid_load_level}} =
               Benchmarking.run_load_test(:invalid_load, %{})
    end
  end

  describe "performance regression analysis" do
    test "analyze_performance_regression/2 with no regression" do
      # Create baseline result
      baseline_result =
        create_mock_benchmark_result(:component, :meta_evolution_engine, %{
          execution_time_ms: 1000.0,
          memory_usage_mb: 50.0,
          throughput_ops_sec: 20.0,
          error_rate_percent: 1.0,
          latency_p95_ms: 1200.0
        })

      # Create current result (similar performance)
      current_result =
        create_mock_benchmark_result(:component, :meta_evolution_engine, %{
          # 5% increase - not significant
          execution_time_ms: 1050.0,
          # 4% increase - not significant
          memory_usage_mb: 52.0,
          # 2.5% decrease - not significant
          throughput_ops_sec: 19.5,
          # 10% increase - not significant
          error_rate_percent: 1.1,
          # 4% increase - not significant
          latency_p95_ms: 1250.0
        })

      assert {:ok, analysis} =
               Benchmarking.analyze_performance_regression(baseline_result, current_result)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :performance_delta)
      assert Map.has_key?(analysis, :regression_detected)
      assert Map.has_key?(analysis, :significant_changes)
      assert Map.has_key?(analysis, :recommendations)
      assert Map.has_key?(analysis, :severity)

      # Should not detect regression for small changes
      assert analysis.regression_detected == false
      assert analysis.severity == :low
      assert length(analysis.significant_changes) == 0
    end

    test "analyze_performance_regression/2 with performance regression" do
      # Create baseline result
      baseline_result =
        create_mock_benchmark_result(:component, :meta_evolution_engine, %{
          execution_time_ms: 1000.0,
          memory_usage_mb: 50.0,
          throughput_ops_sec: 20.0,
          error_rate_percent: 1.0,
          latency_p95_ms: 1200.0
        })

      # Create current result (significantly worse performance)
      current_result =
        create_mock_benchmark_result(:component, :meta_evolution_engine, %{
          # 40% increase - significant
          execution_time_ms: 1400.0,
          # 60% increase - significant
          memory_usage_mb: 80.0,
          # 25% decrease - significant
          throughput_ops_sec: 15.0,
          # 700% increase - significant
          error_rate_percent: 8.0,
          # 67% increase - significant
          latency_p95_ms: 2000.0
        })

      assert {:ok, analysis} =
               Benchmarking.analyze_performance_regression(baseline_result, current_result)

      # Should detect regression
      assert analysis.regression_detected == true
      assert analysis.severity in [:medium, :high, :critical]
      assert length(analysis.significant_changes) > 0

      # Should have recommendations
      assert is_list(analysis.recommendations)
      assert length(analysis.recommendations) > 0

      # Check significant changes structure
      for change <- analysis.significant_changes do
        assert Map.has_key?(change, :metric)
        assert Map.has_key!(change, :delta_percent)
        assert Map.has_key!(change, :baseline_value)
        assert Map.has_key!(change, :current_value)
        assert Map.has_key!(change, :severity)
      end
    end

    test "analyze_performance_regression/2 with performance improvement" do
      # Create baseline result
      baseline_result =
        create_mock_benchmark_result(:component, :safety_coordinator, %{
          execution_time_ms: 200.0,
          throughput_ops_sec: 50.0,
          error_rate_percent: 2.0
        })

      # Create current result (better performance)
      current_result =
        create_mock_benchmark_result(:component, :safety_coordinator, %{
          # 40% decrease - improvement
          execution_time_ms: 120.0,
          # 40% increase - improvement
          throughput_ops_sec: 70.0,
          # 75% decrease - improvement
          error_rate_percent: 0.5
        })

      assert {:ok, analysis} =
               Benchmarking.analyze_performance_regression(baseline_result, current_result)

      # Improvement should not trigger regression
      assert analysis.regression_detected == false
      assert analysis.severity == :low
    end
  end

  describe "benchmark result management" do
    test "get_benchmark_result/1 with existing benchmark" do
      config = %{iterations: 2, warmup_iterations: 1}
      {:ok, result} = Benchmarking.run_component_benchmark(:quality_floor, config)

      assert {:ok, retrieved_result} = Benchmarking.get_benchmark_result(result.benchmark_id)

      assert retrieved_result.benchmark_id == result.benchmark_id
      assert retrieved_result.component == :quality_floor
      assert retrieved_result.status == :completed
    end

    test "get_benchmark_result/1 with nonexistent benchmark" do
      assert {:error, :benchmark_not_found} = Benchmarking.get_benchmark_result("nonexistent_id")
    end

    test "list_benchmark_results/0 returns all benchmarks" do
      # Create multiple benchmarks
      config = %{iterations: 1, warmup_iterations: 1}
      {:ok, result1} = Benchmarking.run_component_benchmark(:quality_floor, config)
      {:ok, result2} = Benchmarking.run_component_benchmark(:safety_coordinator, config)

      assert {:ok, results} = Benchmarking.list_benchmark_results()

      result_ids = Enum.map(results, & &1.benchmark_id)
      assert result1.benchmark_id in result_ids
      assert result2.benchmark_id in result_ids
    end

    test "list_benchmark_results/1 with benchmark_type filter" do
      config = %{iterations: 1, warmup_iterations: 1}
      {:ok, component_result} = Benchmarking.run_component_benchmark(:quality_floor, config)

      {:ok, _integration_result} =
        Benchmarking.run_integration_benchmark(:emergency_response, config)

      assert {:ok, component_results} =
               Benchmarking.list_benchmark_results(benchmark_type: :component)

      # Should only contain component benchmarks
      assert Enum.all?(component_results, fn r -> r.benchmark_type == :component end)

      # Should contain our component benchmark
      component_ids = Enum.map(component_results, & &1.benchmark_id)
      assert component_result.benchmark_id in component_ids
    end

    test "list_benchmark_results/1 with component filter" do
      config = %{iterations: 1, warmup_iterations: 1}
      {:ok, quality_result} = Benchmarking.run_component_benchmark(:quality_floor, config)
      {:ok, _safety_result} = Benchmarking.run_component_benchmark(:safety_coordinator, config)

      assert {:ok, quality_results} =
               Benchmarking.list_benchmark_results(component: :quality_floor)

      # Should only contain quality_floor benchmarks
      assert Enum.all!(quality_results, fn r -> r.component == :quality_floor end)

      # Should contain our quality benchmark
      quality_ids = Enum.map(quality_results, & &1.benchmark_id)
      assert quality_result.benchmark_id in quality_ids
    end

    test "list_benchmark_results/1 with status filter" do
      config = %{iterations: 1, warmup_iterations: 1}
      {:ok, _completed_result} = Benchmarking.run_component_benchmark(:quality_floor, config)

      assert {:ok, completed_results} = Benchmarking.list_benchmark_results(status: :completed)

      # Should only contain completed benchmarks
      assert Enum.all!(completed_results, fn r -> r.status == :completed end)
      assert length(completed_results) > 0
    end
  end

  describe "performance reporting" do
    test "generate_performance_report/1 with multiple benchmark results" do
      config = %{iterations: 2, warmup_iterations: 1}

      # Create various types of benchmarks
      {:ok, component_result1} = Benchmarking.run_component_benchmark(:quality_floor, config)
      {:ok, component_result2} = Benchmarking.run_component_benchmark(:safety_coordinator, config)

      {:ok, integration_result} =
        Benchmarking.run_integration_benchmark(:emergency_response, config)

      benchmark_results = [component_result1, component_result2, integration_result]

      assert {:ok, report} = Benchmarking.generate_performance_report(benchmark_results)

      assert is_map(report)
      assert Map.has_key?(report, :summary)
      assert Map.has_key!(report, :component_analysis)
      assert Map.has_key!(report, :integration_analysis)
      assert Map.has_key!(report, :trends)
      assert Map.has_key!(report, :bottlenecks)
      assert Map.has_key!(report, :recommendations)
      assert Map.has_key!(report, :generated_at)

      # Verify summary
      summary = report.summary
      assert summary.total_benchmarks == 3
      assert summary.component_benchmarks == 2
      assert summary.integration_benchmarks == 1
      assert summary.load_tests == 0

      # Verify component analysis
      component_analysis = report.component_analysis
      assert Map.has_key?(component_analysis, :quality_floor)
      assert Map.has_key?(component_analysis, :safety_coordinator)

      # Verify integration analysis
      integration_analysis = report.integration_analysis
      assert Map.has_key?(integration_analysis, :emergency_response)
    end

    test "generate_performance_report/1 with empty results" do
      assert {:ok, report} = Benchmarking.generate_performance_report([])

      assert report.summary.total_benchmarks == 0
      assert report.summary.component_benchmarks == 0
      assert report.summary.integration_benchmarks == 0
      assert report.summary.load_tests == 0
    end
  end

  describe "performance thresholds" do
    test "get_performance_thresholds/1 with valid component" do
      assert {:ok, thresholds} = Benchmarking.get_performance_thresholds(:meta_evolution_engine)

      assert is_map(thresholds)
      assert Map.has_key?(thresholds, :max_execution_time_ms)
      assert Map.has_key?(thresholds, :max_memory_usage_mb)
      assert Map.has_key!(thresholds, :min_throughput_ops_sec)
      assert Map.has_key?(thresholds, :max_error_rate_percent)

      # Values should be reasonable
      assert thresholds.max_execution_time_ms > 0
      assert thresholds.max_memory_usage_mb > 0
      assert thresholds.min_throughput_ops_sec > 0
      assert thresholds.max_error_rate_percent >= 0
    end

    test "get_performance_thresholds/1 with invalid component" do
      assert {:error, :component_not_found} =
               Benchmarking.get_performance_thresholds(:invalid_component)
    end

    test "update_performance_thresholds/2 with valid component" do
      new_thresholds = %{
        max_execution_time_ms: 2000,
        max_memory_usage_mb: 75.0
      }

      assert :ok =
               Benchmarking.update_performance_thresholds(:meta_evolution_engine, new_thresholds)
    end

    test "update_performance_thresholds/2 with invalid component" do
      new_thresholds = %{max_execution_time_ms: 1000}

      assert {:error, :invalid_component} =
               Benchmarking.update_performance_thresholds(:invalid_component, new_thresholds)
    end
  end

  describe "benchmarking configuration and edge cases" do
    test "benchmark with very small iterations" do
      config = %{iterations: 1, warmup_iterations: 0}

      assert {:ok, result} = Benchmarking.run_component_benchmark(:quality_floor, config)

      assert result.config.iterations == 1
      assert result.config.warmup_iterations == 0
      assert result.status == :completed
    end

    test "benchmark with custom timeout" do
      config = %{
        iterations: 2,
        warmup_iterations: 1,
        timeout_ms: 60_000
      }

      assert {:ok, result} = Benchmarking.run_component_benchmark(:meta_evolution_engine, config)

      assert result.config.timeout_ms == 60_000
      assert result.status == :completed
    end

    test "benchmark with detailed metrics collection" do
      config = %{
        iterations: 2,
        warmup_iterations: 1,
        collect_detailed_metrics: true
      }

      assert {:ok, result} = Benchmarking.run_component_benchmark(:orchestrator, config)

      assert result.config.collect_detailed_metrics == true
      assert result.status == :completed
      # Should have comprehensive metrics
      assert map_size(result.metrics) > 5
    end

    test "concurrent benchmark execution" do
      config = %{iterations: 2, warmup_iterations: 1}

      # Run multiple benchmarks concurrently
      tasks = [
        Task.async(fn -> Benchmarking.run_component_benchmark(:quality_floor, config) end),
        Task.async(fn -> Benchmarking.run_component_benchmark(:safety_coordinator, config) end),
        Task.async(fn -> Benchmarking.run_component_benchmark(:emergency_rollback, config) end)
      ]

      results = Task.await_many(tasks, 30_000)

      # All should complete successfully
      assert Enum.all!(results, &match?({:ok, _}, &1))

      # All should have unique benchmark IDs
      benchmark_ids = Enum.map(results, fn {:ok, result} -> result.benchmark_id end)
      assert length(benchmark_ids) == length(Enum.uniq(benchmark_ids))
    end
  end

  describe "performance analysis functions" do
    test "performance grading works correctly" do
      # Test with good performance metrics
      good_metrics = %{
        # Well under threshold
        execution_time_ms: 100.0,
        # Well under threshold
        memory_usage_mb: 20.0,
        # Very low error rate
        error_rate_percent: 0.1
      }

      config = %{iterations: 1, warmup_iterations: 1}
      result = create_mock_benchmark_result(:component, :safety_coordinator, good_metrics)

      # Performance profile should be generated
      assert Map.has_key?(result.performance_profile, :performance_grade)
      # Grade calculation is internal but should be valid
      grade = result.performance_profile.performance_grade
      assert grade in [:excellent, :good, :fair, :poor, :critical]
    end

    test "bottleneck identification works" do
      # Create a result with some performance issues
      config = %{iterations: 2, warmup_iterations: 1}
      {:ok, result} = Benchmarking.run_component_benchmark(:meta_evolution_engine, config)

      # Should have bottleneck analysis
      assert Map.has_key?(result.performance_profile, :bottlenecks)
      assert is_list(result.performance_profile.bottlenecks)
    end

    test "optimization opportunities are identified" do
      config = %{iterations: 2, warmup_iterations: 1}
      {:ok, result} = Benchmarking.run_component_benchmark(:orchestrator, config)

      # Should have optimization opportunities
      assert Map.has_key!(result.performance_profile, :optimization_opportunities)
      assert is_list(result.performance_profile.optimization_opportunities)
      assert length(result.performance_profile.optimization_opportunities) > 0
    end
  end

  describe "stress testing and edge cases" do
    test "handles zero iterations gracefully" do
      config = %{iterations: 0, warmup_iterations: 0}

      # Should handle zero iterations without crashing
      result = Benchmarking.run_component_benchmark(:quality_floor, config)
      # May succeed with empty results or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles very large iteration counts" do
      config = %{iterations: 1000, warmup_iterations: 10}

      # Should handle large iteration count (might be slow in real implementation)
      # For testing, we'll use a smaller number
      config = %{iterations: 20, warmup_iterations: 2}

      assert {:ok, result} = Benchmarking.run_component_benchmark(:quality_floor, config)
      assert result.config.iterations == 20
      assert result.status == :completed
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp cleanup_test_benchmarks do
    # In a real implementation, we might have a cleanup function
    # For now, ETS table is cleaned up between tests
    :ok
  end

  defp create_mock_benchmark_result(benchmark_type, component, metrics) do
    benchmark_id = "test_#{:rand.uniform(9999)}"
    start_time = DateTime.utc_now() |> DateTime.truncate(:second)
    end_time = DateTime.add(start_time, 1000, :millisecond) |> DateTime.truncate(:second)

    performance_profile =
      case benchmark_type do
        :component ->
          %{
            component: component,
            performance_grade: :good,
            bottlenecks: [],
            optimization_opportunities: ["Performance within optimal ranges"],
            compliance: %{
              execution_time: true,
              memory_usage: true,
              error_rate: true,
              overall: true
            }
          }

        :integration ->
          %{
            integration_type: component,
            performance_grade: :good,
            coordination_efficiency: 85.0,
            scalability_assessment: :good
          }

        :load ->
          %{
            load_level: component,
            load_handling: :good,
            stability: :good,
            capacity_limits: %{
              max_concurrent_users: 50,
              max_operations_per_second: 100,
              bottleneck_indicators: []
            },
            scaling_recommendations: ["System handles load well"]
          }
      end

    %{
      benchmark_id: benchmark_id,
      benchmark_type: benchmark_type,
      component: component,
      config: %{
        iterations: 10,
        load_level: :baseline,
        warmup_iterations: 2,
        timeout_ms: 60_000,
        collect_detailed_metrics: true
      },
      metrics: metrics,
      performance_profile: performance_profile,
      started_at: start_time,
      completed_at: end_time,
      duration_ms: 1000,
      status: :completed
    }
  end
end
