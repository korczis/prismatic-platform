defmodule PrismaticMycelialNx.Evolution.EvolutionBenchmarkTest do
  @moduledoc """
  Benchmark Tests for Evolution Orchestrator

  Uses Benchee to measure performance of:
  - Strategy analysis
  - Metrics operations
  - Rollback operations
  - Safety gate validation
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Evolution.{
    Metrics,
    QualityValidator,
    Rollback,
    SafetyGate,
    Strategy
  }

  @moduletag :benchmark
  @moduletag :evolution_benchmark

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create test fixtures
    {:ok, dag} = PrismaticMycelialNx.create_dag()

    # Pre-populate some metrics
    metrics =
      Enum.reduce(1..100, Metrics.new(), fn _, acc ->
        Metrics.record(acc, %{status: :success, duration_ms: 100, changes: []})
      end)

    # Create rollback stack
    rollback_stack =
      Enum.map(1..10, fn _ ->
        Rollback.create_point(%{config: %{}, metrics: %{}})
      end)

    {:ok,
     %{
       dag: dag,
       metrics: metrics,
       rollback_stack: rollback_stack
     }}
  end

  # ============================================================================
  # Benchee Benchmarks
  # ============================================================================

  @tag :benchmark
  test "strategy analysis benchmark", %{dag: dag} do
    strategies = [
      :performance_optimization,
      :pattern_refactoring,
      :architecture_improvement,
      :dependency_simplification,
      :quality_restoration
    ]

    Benchee.run(
      %{
        "single_strategy" => fn ->
          Strategy.analyze_platform(dag, [:performance_optimization])
        end,
        "all_strategies" => fn ->
          Strategy.analyze_platform(dag, strategies)
        end
      },
      time: 2,
      memory_time: 1,
      warmup: 0.5,
      print: [benchmarking: false],
      formatters: []
    )

    # Assertions for reasonable performance
    {time_single, _} =
      :timer.tc(fn ->
        Strategy.analyze_platform(dag, [:performance_optimization])
      end)

    {time_all, _} =
      :timer.tc(fn ->
        Strategy.analyze_platform(dag, strategies)
      end)

    # Single strategy should complete in under 1 second
    assert time_single < 1_000_000, "Single strategy took #{time_single}us"

    # All strategies should complete in under 5 seconds
    assert time_all < 5_000_000, "All strategies took #{time_all}us"
  end

  @tag :benchmark
  test "metrics operations benchmark", %{metrics: initial_metrics} do
    Benchee.run(
      %{
        "record_success" => fn ->
          Metrics.record(initial_metrics, %{
            status: :success,
            duration_ms: 100,
            changes: []
          })
        end,
        "record_failure" => fn ->
          Metrics.record(initial_metrics, %{
            status: :failed,
            duration_ms: 50
          })
        end,
        "summary" => fn ->
          Metrics.summary(initial_metrics)
        end,
        "export_prometheus" => fn ->
          Metrics.export(:prometheus, initial_metrics)
        end,
        "export_json" => fn ->
          Metrics.export(:json, initial_metrics)
        end
      },
      time: 1,
      memory_time: 0.5,
      warmup: 0.2,
      print: [benchmarking: false],
      formatters: []
    )

    # Verify operations are fast enough
    iterations = 10_000

    {time_record, _} =
      :timer.tc(fn ->
        Enum.reduce(1..iterations, initial_metrics, fn _, acc ->
          Metrics.record(acc, %{status: :success, duration_ms: 100})
        end)
      end)

    # 10k recordings should complete in under 1 second
    assert time_record < 1_000_000, "10k recordings took #{time_record}us"

    ops_per_second = iterations / (time_record / 1_000_000)
    assert ops_per_second > 10_000, "Should support >10k ops/s, got: #{ops_per_second}"
  end

  @tag :benchmark
  test "rollback operations benchmark", %{rollback_stack: stack} do
    state = %{config: %{}, metrics: %{}, active_evolutions: %{}}

    Benchee.run(
      %{
        "create_point" => fn ->
          Rollback.create_point(state)
        end,
        "info" => fn ->
          Rollback.info(stack)
        end
      },
      time: 1,
      memory_time: 0.5,
      warmup: 0.2,
      print: [benchmarking: false],
      formatters: []
    )

    # Verify operations are fast
    {time_create, _} =
      :timer.tc(fn ->
        Enum.map(1..1000, fn _ -> Rollback.create_point(state) end)
      end)

    # 1000 rollback point creations should complete in under 2 seconds
    assert time_create < 2_000_000, "1000 point creations took #{time_create}us"
  end

  @tag :benchmark
  test "safety gate benchmark" do
    analysis = %{
      recommendations:
        Enum.map(1..100, fn i ->
          %{
            type: :code_transformation,
            priority: Enum.random([:low, :medium, :high, :critical]),
            estimated_impact: :rand.uniform() * 0.5,
            description: "Recommendation #{i}"
          }
        end),
      affected_modules: Enum.map(1..20, fn i -> :"Module#{i}" end)
    }

    config = %{trinity_gate_enabled: true}

    Benchee.run(
      %{
        "structural_check" => fn ->
          SafetyGate.check_structural_consistency(analysis)
        end,
        "logical_check" => fn ->
          SafetyGate.check_logical_consistency(analysis)
        end,
        "formal_check" => fn ->
          SafetyGate.check_formal_necessity(analysis, config)
        end,
        "full_trinity_gate" => fn ->
          SafetyGate.validate_trinity_gate(analysis, config)
        end,
        "full_audit" => fn ->
          SafetyGate.full_safety_audit(analysis, config)
        end
      },
      time: 1,
      memory_time: 0.5,
      warmup: 0.2,
      print: [benchmarking: false],
      formatters: []
    )

    # Trinity gate should be fast
    {time_trinity, _} =
      :timer.tc(fn ->
        SafetyGate.validate_trinity_gate(analysis, config)
      end)

    # Trinity gate should complete in under 100ms
    assert time_trinity < 100_000, "Trinity gate took #{time_trinity}us"
  end

  # ============================================================================
  # Throughput Tests
  # ============================================================================

  @tag :benchmark
  test "metrics throughput under load" do
    iterations = 100_000
    metrics = Metrics.new()

    {time_us, final_metrics} =
      :timer.tc(fn ->
        Enum.reduce(1..iterations, metrics, fn i, acc ->
          status = if rem(i, 10) == 0, do: :failed, else: :success

          Metrics.record(acc, %{
            status: status,
            duration_ms: :rand.uniform(1000),
            changes: if(rem(i, 5) == 0, do: [%{}], else: [])
          })
        end)
      end)

    throughput = iterations / (time_us / 1_000_000)

    # Should achieve at least 50k ops/second
    assert throughput > 50_000,
           "Expected >50k ops/s, got: #{Float.round(throughput, 2)}"

    # Final metrics should be correct
    assert final_metrics.total == iterations
    assert final_metrics.success + final_metrics.failed == iterations
  end

  @tag :benchmark
  test "rollback stack management throughput" do
    state = %{config: %{}, metrics: %{}, active_evolutions: %{}}
    max_depth = 100
    operations = 10_000

    {time_us, _} =
      :timer.tc(fn ->
        Enum.reduce(1..operations, [], fn i, stack ->
          if rem(i, 10) == 0 and stack != [] do
            # Rollback
            case Rollback.rollback_n(stack, 1) do
              {:ok, new_stack, _} -> new_stack
              _ -> stack
            end
          else
            # Add point
            point = Rollback.create_point(state)
            [point | Enum.take(stack, max_depth - 1)]
          end
        end)
      end)

    throughput = operations / (time_us / 1_000_000)

    # Should achieve at least 5k ops/second
    assert throughput > 5_000,
           "Expected >5k ops/s, got: #{Float.round(throughput, 2)}"
  end

  # ============================================================================
  # Memory Usage Tests
  # ============================================================================

  @tag :benchmark
  test "metrics memory efficiency" do
    initial_memory = :erlang.memory(:total)

    # Create many metrics instances
    metrics_list =
      Enum.map(1..1000, fn _ ->
        Enum.reduce(1..100, Metrics.new(), fn _, acc ->
          Metrics.record(acc, %{status: :success, duration_ms: 100})
        end)
      end)

    final_memory = :erlang.memory(:total)
    memory_per_metrics = (final_memory - initial_memory) / 1000

    # Each metrics instance should use less than 100KB
    assert memory_per_metrics < 100_000,
           "Expected <100KB per metrics, got: #{memory_per_metrics / 1000}KB"

    # Keep reference to avoid GC
    assert length(metrics_list) == 1000
  end

  @tag :benchmark
  test "rollback point memory efficiency" do
    initial_memory = :erlang.memory(:total)

    state = %{
      config: %{some: "config", with: "data"},
      metrics: %{total: 1000, success: 900},
      active_evolutions: %{},
      evolution_history: Enum.map(1..10, fn i -> %{id: i} end)
    }

    # Create many rollback points
    points = Enum.map(1..1000, fn _ -> Rollback.create_point(state) end)

    final_memory = :erlang.memory(:total)
    memory_per_point = (final_memory - initial_memory) / 1000

    # Each rollback point should use less than 10KB
    assert memory_per_point < 10_000,
           "Expected <10KB per point, got: #{memory_per_point / 1000}KB"

    # Keep reference
    assert length(points) == 1000
  end

  # ============================================================================
  # Latency Percentile Tests
  # ============================================================================

  @tag :benchmark
  test "metrics recording latency percentiles" do
    metrics = Metrics.new()
    iterations = 1000

    latencies =
      Enum.map(1..iterations, fn _ ->
        {time, _} =
          :timer.tc(fn ->
            Metrics.record(metrics, %{status: :success, duration_ms: 100})
          end)

        time
      end)

    sorted = Enum.sort(latencies)
    p50 = Enum.at(sorted, div(iterations * 50, 100))
    p95 = Enum.at(sorted, div(iterations * 95, 100))
    p99 = Enum.at(sorted, div(iterations * 99, 100))

    # Latency requirements
    assert p50 < 50, "P50 should be <50us, got: #{p50}us"
    assert p95 < 200, "P95 should be <200us, got: #{p95}us"
    assert p99 < 500, "P99 should be <500us, got: #{p99}us"
  end

  @tag :benchmark
  test "safety gate latency percentiles" do
    analysis = %{
      recommendations:
        Enum.map(1..10, fn i ->
          %{type: :code_transformation, priority: :low, description: "Rec #{i}"}
        end),
      affected_modules: []
    }

    config = %{trinity_gate_enabled: true}
    iterations = 100

    latencies =
      Enum.map(1..iterations, fn _ ->
        {time, _} =
          :timer.tc(fn ->
            SafetyGate.validate_trinity_gate(analysis, config)
          end)

        time
      end)

    sorted = Enum.sort(latencies)
    p50 = Enum.at(sorted, div(iterations * 50, 100))
    p95 = Enum.at(sorted, div(iterations * 95, 100))
    p99 = Enum.at(sorted, div(iterations * 99, 100))

    # Safety gate latency requirements
    assert p50 < 10_000, "P50 should be <10ms, got: #{p50}us"
    assert p95 < 50_000, "P95 should be <50ms, got: #{p95}us"
    assert p99 < 100_000, "P99 should be <100ms, got: #{p99}us"
  end
end
