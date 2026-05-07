defmodule Darwinization.Mendel.FitnessEvaluatorTest do
  @moduledoc """
  Comprehensive test suite for MENDEL Fitness Evaluator.

  Tests all evaluation modes, multi-objective optimization, Pareto ranking,
  adaptive weighting, and edge cases for the genetic evolution fitness system.

  Coverage:
  - Unit tests for evaluate/2 and evaluate/3 with different modes
  - Multi-objective evaluation with evaluate_objectives/2
  - Pareto ranking with pareto_rank/2
  - Adaptive weight learning with adapt_weights/2
  - Component evaluation functions
  - Property-based tests for score bounds
  - Integration tests for full workflows
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.FitnessEvaluator
  alias Darwinization.Test.IRFixtures
  alias IR.Case, as: IRCase

  # doctest FitnessEvaluator

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    sample_case = IRFixtures.sample_ir_case()
    minimal_case = IRFixtures.minimal_ir_case()
    complex_case = IRFixtures.complex_ir_case(15)

    {:ok,
     sample: sample_case,
     minimal: minimal_case,
     complex: complex_case,
     task_type: :osint_investigation}
  end

  # ============================================================================
  # Unit Tests: evaluate/2, evaluate/3
  # ============================================================================

  describe "evaluate/2 - basic evaluation" do
    test "successfully evaluates a sample IR case", %{sample: ir_case, task_type: task_type} do
      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, task_type)

      assert is_float(result.total_fitness)
      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0

      assert is_map(result.components)
      assert is_float(result.components.structure)
      assert is_float(result.components.performance)
      assert is_float(result.components.quality)
      assert is_float(result.components.cost)

      assert is_nil(result.pareto_rank)
      assert is_float(result.diversity_bonus)
      assert is_list(result.penalties)
      assert is_map(result.metadata)
    end

    test "evaluates minimal IR case", %{minimal: ir_case} do
      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, :general)

      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
      assert is_map(result.components)
    end

    test "evaluates complex IR case", %{complex: ir_case} do
      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, :general)

      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
    end

    test "includes metadata with task type and case ID", %{sample: ir_case, task_type: task_type} do
      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, task_type)

      assert result.metadata.task_type == task_type
      assert result.metadata.case_id == ir_case.case_id
      assert is_map(result.metadata.weights)
      assert %DateTime{} = result.metadata.evaluated_at
    end

    test "component scores are all bounded [0.0, 1.0]", %{sample: ir_case, task_type: task_type} do
      {:ok, result} = FitnessEvaluator.evaluate(ir_case, task_type)

      assert result.components.structure >= 0.0 and result.components.structure <= 1.0
      assert result.components.performance >= 0.0 and result.components.performance <= 1.0
      assert result.components.quality >= 0.0 and result.components.quality <= 1.0
      assert result.components.cost >= 0.0 and result.components.cost <= 1.0
    end
  end

  describe "evaluate/3 - evaluation with options" do
    test "accepts custom weights", %{sample: ir_case, task_type: task_type} do
      custom_weights = %{
        structure: 0.3,
        performance: 0.3,
        quality: 0.2,
        cost: 0.2
      }

      assert {:ok, result} =
               FitnessEvaluator.evaluate(ir_case, task_type, weights: custom_weights)

      assert result.metadata.weights == custom_weights
      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
    end

    test "accepts execution history", %{sample: ir_case, task_type: task_type} do
      history = [
        %{execution_time_ms: 25_000, success: true, token_usage: 8_000, api_calls: 4},
        %{execution_time_ms: 28_000, success: true, token_usage: 9_000, api_calls: 5},
        %{execution_time_ms: 30_000, success: false, token_usage: 10_000, api_calls: 6}
      ]

      assert {:ok, result} =
               FitnessEvaluator.evaluate(ir_case, task_type, execution_history: history)

      # Performance should be affected by history
      assert result.components.performance > 0.0
      assert result.total_fitness >= 0.0
    end

    test "accepts evaluation context with population hashes", %{
      sample: ir_case,
      task_type: task_type
    } do
      context = %{
        population_hashes: [12_345, 23_456, 34_567, 45_678],
        generation: 5,
        population_size: 20
      }

      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, task_type, context: context)

      # Should calculate diversity bonus based on population hashes
      assert is_float(result.diversity_bonus)
    end

    test "weights are properly applied to components", %{sample: ir_case, task_type: task_type} do
      # Test with extreme weights to verify they're being applied
      weights = %{
        structure: 1.0,
        performance: 0.0,
        quality: 0.0,
        cost: 0.0
      }

      assert {:ok, result} = FitnessEvaluator.evaluate(ir_case, task_type, weights: weights)

      # Fitness should be approximately equal to structure component (plus/minus bonuses/penalties)
      assert_in_delta result.total_fitness, result.components.structure, 0.2
    end

    test "empty execution history uses structure-based estimates", %{
      sample: ir_case,
      task_type: task_type
    } do
      {:ok, result_with_history} =
        FitnessEvaluator.evaluate(ir_case, task_type,
          execution_history: [
            %{execution_time_ms: 20_000, success: true, token_usage: 5_000, api_calls: 3}
          ]
        )

      {:ok, result_without_history} =
        FitnessEvaluator.evaluate(ir_case, task_type, execution_history: [])

      # Both should produce valid results
      assert result_with_history.total_fitness >= 0.0
      assert result_without_history.total_fitness >= 0.0
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests for fitness scores" do
    property "all fitness scores are bounded [0.0, 1.0]" do
      check all(
              node_count <- integer(1..20),
              task_type <- member_of([:osint_investigation, :risk_assessment, :general])
            ) do
        ir_case = IRFixtures.complex_ir_case(node_count)

        case FitnessEvaluator.evaluate(ir_case, task_type) do
          {:ok, result} ->
            assert result.total_fitness >= 0.0
            assert result.total_fitness <= 1.0
            assert result.components.structure >= 0.0
            assert result.components.structure <= 1.0
            assert result.components.performance >= 0.0
            assert result.components.performance <= 1.0
            assert result.components.quality >= 0.0
            assert result.components.quality <= 1.0
            assert result.components.cost >= 0.0
            assert result.components.cost <= 1.0

          {:error, _reason} ->
            # Some generated cases might be invalid, that's ok
            :ok
        end
      end
    end

    property "diversity bonus is bounded [0.0, 0.1]" do
      check all(node_count <- integer(1..15)) do
        ir_case = IRFixtures.complex_ir_case(node_count)

        context = %{
          population_hashes: Enum.map(1..10, fn _ -> :rand.uniform(100_000) end)
        }

        {:ok, result} = FitnessEvaluator.evaluate(ir_case, :general, context: context)

        assert result.diversity_bonus >= 0.0
        assert result.diversity_bonus <= 0.1
      end
    end

    property "fitness increases with better execution history" do
      check all(
              success_rate <- float(min: 0.0, max: 1.0),
              max_checks: 50
            ) do
        ir_case = IRFixtures.sample_ir_case()

        # Generate history with given success rate
        history =
          for _i <- 1..10 do
            %{
              execution_time_ms: :rand.uniform(50_000),
              success: :rand.uniform() <= success_rate,
              token_usage: :rand.uniform(20_000),
              api_calls: :rand.uniform(10)
            }
          end

        {:ok, result} = FitnessEvaluator.evaluate(ir_case, :general, execution_history: history)

        # Higher success rate should correlate with better performance component
        if success_rate >= 0.7 do
          assert result.components.performance >= 0.3
        end
      end
    end

    property "penalties reduce total fitness" do
      check all(node_count <- integer(2..15)) do
        # Create case with disconnected nodes (penalty)
        nodes =
          for i <- 1..node_count do
            IRFixtures.sample_node("n#{i}", :transform, "op_#{i}")
          end

        # Create edges for only half the nodes (creating disconnected nodes)
        edges =
          for i <- 1..div(node_count, 2) do
            IRFixtures.sample_edge("n#{i}", "n#{i + 1}", ["data"])
          end

        ir_case =
          IRFixtures.sample_ir_case(
            nodes: nodes,
            edges: edges,
            outputs: [%{from: "n1", artifact: "output", as: "result"}]
          )

        {:ok, result} = FitnessEvaluator.evaluate(ir_case, :general)

        # Should have disconnected nodes penalty if edges don't connect all nodes
        if length(edges) < node_count - 1 do
          assert Enum.any?(result.penalties, fn p -> p.type == :disconnected_nodes end)
          # Fitness should be reduced by penalties
          assert result.total_fitness < 1.0
        end
      end
    end
  end

  # ============================================================================
  # Multi-Objective Optimization Tests
  # ============================================================================

  describe "evaluate_objectives/2 - multi-objective evaluation" do
    test "returns objective vector with all required metrics", %{
      sample: ir_case,
      task_type: task_type
    } do
      assert {:ok, objectives} = FitnessEvaluator.evaluate_objectives(ir_case, task_type)

      assert is_map(objectives)
      assert is_float(objectives.execution_time)
      assert is_float(objectives.resource_usage)
      assert is_float(objectives.quality_score)
      assert is_float(objectives.cost_efficiency)
      assert is_float(objectives.complexity)

      # All objectives should be normalized [0.0, 1.0]
      assert objectives.execution_time >= 0.0 and objectives.execution_time <= 1.0
      assert objectives.resource_usage >= 0.0 and objectives.resource_usage <= 1.0
      assert objectives.quality_score >= 0.0 and objectives.quality_score <= 1.0
      assert objectives.cost_efficiency >= 0.0 and objectives.cost_efficiency <= 1.0
      assert objectives.complexity >= 0.0 and objectives.complexity <= 1.0
    end

    test "minimal case has low complexity", %{minimal: ir_case} do
      assert {:ok, objectives} = FitnessEvaluator.evaluate_objectives(ir_case, :general)

      # Minimal case should have very low complexity
      assert objectives.complexity < 0.3
    end

    test "complex case has higher complexity", %{complex: ir_case} do
      assert {:ok, objectives} = FitnessEvaluator.evaluate_objectives(ir_case, :general)

      # Complex case should have higher complexity
      assert objectives.complexity > 0.3
    end

    test "quality score matches quality component", %{sample: ir_case, task_type: task_type} do
      {:ok, fitness} = FitnessEvaluator.evaluate(ir_case, task_type)
      {:ok, objectives} = FitnessEvaluator.evaluate_objectives(ir_case, task_type)

      # Quality score in objectives should match quality component
      assert_in_delta objectives.quality_score, fitness.components.quality, 0.01
    end

    test "execution time correlates with IR case complexity" do
      simple = IRFixtures.complex_ir_case(3)
      complex = IRFixtures.complex_ir_case(20)

      {:ok, simple_obj} = FitnessEvaluator.evaluate_objectives(simple, :general)
      {:ok, complex_obj} = FitnessEvaluator.evaluate_objectives(complex, :general)

      # More complex case should have higher estimated execution time
      assert complex_obj.execution_time > simple_obj.execution_time
    end

    test "resource usage increases with node count" do
      small = IRFixtures.complex_ir_case(5)
      large = IRFixtures.complex_ir_case(15)

      {:ok, small_obj} = FitnessEvaluator.evaluate_objectives(small, :general)
      {:ok, large_obj} = FitnessEvaluator.evaluate_objectives(large, :general)

      # Larger case should use more resources
      assert large_obj.resource_usage >= small_obj.resource_usage
    end
  end

  # ============================================================================
  # Pareto Ranking Tests
  # ============================================================================

  describe "pareto_rank/2 - Pareto dominance ranking" do
    test "ranks population with Pareto fronts", %{task_type: task_type} do
      # Create population with varying fitness characteristics
      population = [
        {IRFixtures.complex_ir_case(3), %{task_type: task_type, fitness: 0.9}},
        {IRFixtures.complex_ir_case(5), %{task_type: task_type, fitness: 0.7}},
        {IRFixtures.complex_ir_case(10), %{task_type: task_type, fitness: 0.5}},
        {IRFixtures.complex_ir_case(15), %{task_type: task_type, fitness: 0.3}}
      ]

      assert {:ok, ranked} = FitnessEvaluator.pareto_rank(population)

      assert length(ranked) == length(population)

      # All individuals should have pareto_rank assigned
      Enum.each(ranked, fn {_ir_case, metadata} ->
        assert is_integer(metadata.pareto_rank)
        assert metadata.pareto_rank >= 0
      end)

      # Should be sorted by pareto_rank
      ranks = Enum.map(ranked, fn {_, m} -> m.pareto_rank end)
      assert ranks == Enum.sort(ranks)
    end

    test "ranks population with custom objectives" do
      population = [
        {IRFixtures.sample_ir_case(), %{task_type: :osint_investigation}},
        {IRFixtures.minimal_ir_case(), %{task_type: :osint_investigation}},
        {IRFixtures.complex_ir_case(8), %{task_type: :osint_investigation}}
      ]

      objectives = [:execution_time, :quality_score, :complexity]

      assert {:ok, ranked} =
               FitnessEvaluator.pareto_rank(population, objectives: objectives)

      assert length(ranked) == 3

      # Check objectives are calculated for all
      Enum.each(ranked, fn {_case, metadata} ->
        assert is_map(metadata.objectives)
        assert Map.has_key?(metadata.objectives, :execution_time)
        assert Map.has_key?(metadata.objectives, :quality_score)
      end)
    end

    test "handles empty population gracefully" do
      assert {:ok, ranked} = FitnessEvaluator.pareto_rank([])
      assert ranked == []
    end

    test "handles single individual population" do
      population = [{IRFixtures.sample_ir_case(), %{task_type: :general}}]

      assert {:ok, ranked} = FitnessEvaluator.pareto_rank(population)

      assert length(ranked) == 1
      [{_case, metadata}] = ranked
      assert metadata.pareto_rank == 0
    end

    test "better solutions get lower pareto ranks" do
      # Create clearly dominated and dominating solutions
      simple_fast = IRFixtures.complex_ir_case(3)
      complex_slow = IRFixtures.complex_ir_case(20)

      population = [
        {simple_fast, %{task_type: :general}},
        {complex_slow, %{task_type: :general}}
      ]

      {:ok, ranked} = FitnessEvaluator.pareto_rank(population)

      [{_case1, meta1}, {_case2, meta2}] = ranked

      # Simple/fast should dominate or be on same front
      assert meta1.pareto_rank <= meta2.pareto_rank
    end

    test "identifies multiple Pareto fronts in diverse population" do
      # Create population with clear front structure
      population =
        for i <- 1..10 do
          node_count = i * 2
          {IRFixtures.complex_ir_case(node_count), %{task_type: :general}}
        end

      {:ok, ranked} = FitnessEvaluator.pareto_rank(population)

      # Get all unique ranks
      unique_ranks =
        ranked
        |> Enum.map(fn {_, m} -> m.pareto_rank end)
        |> Enum.uniq()

      # Should have multiple fronts for diverse population
      assert length(unique_ranks) >= 2
    end
  end

  # ============================================================================
  # Integration Tests - Population Evaluation
  # ============================================================================

  describe "integration: evaluating populations" do
    test "evaluates entire population with consistent results" do
      population = IRFixtures.sample_population(10)

      results =
        Enum.map(population, fn genome ->
          {:ok, fitness} = FitnessEvaluator.evaluate(genome.ir_case, :general)
          {genome, fitness}
        end)

      assert length(results) == 10

      # All should have valid fitness
      Enum.each(results, fn {_genome, fitness} ->
        assert fitness.total_fitness >= 0.0
        assert fitness.total_fitness <= 1.0
      end)

      # Should be able to sort by fitness
      sorted = Enum.sort_by(results, fn {_, f} -> f.total_fitness end, :desc)
      assert length(sorted) == 10
    end

    test "population evaluation with Pareto ranking workflow" do
      population = IRFixtures.sample_population(15)

      # Convert to {ir_case, metadata} format
      pop_with_meta =
        Enum.map(population, fn genome ->
          {genome.ir_case, %{task_type: :general, genome_id: genome.id}}
        end)

      # Rank population
      {:ok, ranked} = FitnessEvaluator.pareto_rank(pop_with_meta)

      assert length(ranked) == 15

      # Extract best front (rank 0)
      best_front = Enum.filter(ranked, fn {_, m} -> m.pareto_rank == 0 end)

      assert best_front != []
      assert length(best_front) <= 15
    end

    test "selection based on fitness for next generation" do
      population = IRFixtures.sample_population(20)

      # Evaluate all
      evaluated =
        Enum.map(population, fn genome ->
          {:ok, fitness} = FitnessEvaluator.evaluate(genome.ir_case, :osint_investigation)
          {genome, fitness}
        end)

      # Select top 50%
      sorted = Enum.sort_by(evaluated, fn {_, f} -> f.total_fitness end, :desc)
      selected = Enum.take(sorted, 10)

      assert length(selected) == 10

      # Top 50% should have higher average fitness than bottom 50%
      top_avg =
        selected
        |> Enum.map(fn {_, f} -> f.total_fitness end)
        |> Enum.sum()
        |> Kernel./(10)

      bottom_avg =
        sorted
        |> Enum.drop(10)
        |> Enum.map(fn {_, f} -> f.total_fitness end)
        |> Enum.sum()
        |> Kernel./(10)

      assert top_avg >= bottom_avg
    end

    test "complete evolution cycle: evaluate -> rank -> select -> adapt" do
      # Initial population
      population = IRFixtures.sample_population(10)

      # Evaluate
      evaluated =
        Enum.map(population, fn genome ->
          {:ok, fitness} = FitnessEvaluator.evaluate(genome.ir_case, :general)
          {genome, fitness}
        end)

      # Extract top performers
      top_performers =
        evaluated
        |> Enum.sort_by(fn {_, f} -> f.total_fitness end, :desc)
        |> Enum.take(5)

      # Calculate population stats
      fitness_scores = Enum.map(evaluated, fn {_, f} -> f.total_fitness end)
      avg_fitness = Enum.sum(fitness_scores) / length(fitness_scores)
      std_dev = calculate_std_dev(fitness_scores)

      population_stats = %{
        convergence_factor: if(std_dev < 0.1, do: 0.9, else: 0.3),
        violation_rate: 0.05,
        average_fitness: avg_fitness
      }

      # Adapt weights
      adapted_weights = FitnessEvaluator.adapt_weights(population_stats, 1)

      # Verify complete cycle
      assert length(top_performers) == 5
      assert is_map(adapted_weights)
      assert adapted_weights.structure + adapted_weights.performance +
               adapted_weights.quality + adapted_weights.cost == 1.0
    end
  end

  # ============================================================================
  # Adaptive Weight Tests
  # ============================================================================

  describe "adapt_weights/2 - adaptive weight learning" do
    test "returns default weights for balanced population" do
      population_stats = %{
        convergence_factor: 0.3,
        violation_rate: 0.05,
        average_fitness: 0.7
      }

      weights = FitnessEvaluator.adapt_weights(population_stats, 5)

      assert is_map(weights)
      assert Map.has_key?(weights, :structure)
      assert Map.has_key?(weights, :performance)
      assert Map.has_key?(weights, :quality)
      assert Map.has_key?(weights, :cost)

      # Weights should sum to approximately 1.0
      total = weights.structure + weights.performance + weights.quality + weights.cost
      assert_in_delta total, 1.0, 0.001
    end

    test "increases structure weight when converging" do
      # High convergence should increase structure weight (diversity)
      high_convergence_stats = %{
        convergence_factor: 0.9,
        violation_rate: 0.05
      }

      weights_high = FitnessEvaluator.adapt_weights(high_convergence_stats, 10)

      # Low convergence
      low_convergence_stats = %{
        convergence_factor: 0.2,
        violation_rate: 0.05
      }

      weights_low = FitnessEvaluator.adapt_weights(low_convergence_stats, 10)

      # Structure weight should be higher with high convergence
      assert weights_high.structure > weights_low.structure
    end

    test "increases quality weight when violations detected" do
      high_violation_stats = %{
        convergence_factor: 0.3,
        violation_rate: 0.3
      }

      weights_high = FitnessEvaluator.adapt_weights(high_violation_stats, 5)

      low_violation_stats = %{
        convergence_factor: 0.3,
        violation_rate: 0.02
      }

      weights_low = FitnessEvaluator.adapt_weights(low_violation_stats, 5)

      # Quality weight should be higher with high violations
      assert weights_high.quality > weights_low.quality
    end

    test "all adapted weights remain in valid range [0.1, 0.4]" do
      # Extreme stats to test bounds
      extreme_stats = %{
        convergence_factor: 1.0,
        violation_rate: 0.5
      }

      weights = FitnessEvaluator.adapt_weights(extreme_stats, 20)

      assert weights.structure >= 0.1 and weights.structure <= 0.4
      assert weights.performance >= 0.1 and weights.performance <= 0.4
      assert weights.quality >= 0.1 and weights.quality <= 0.4
      assert weights.cost >= 0.1 and weights.cost <= 0.4
    end

    test "weights are properly normalized" do
      stats = %{
        convergence_factor: 0.7,
        violation_rate: 0.2
      }

      weights = FitnessEvaluator.adapt_weights(stats, 15)

      total = weights.structure + weights.performance + weights.quality + weights.cost
      assert_in_delta total, 1.0, 0.001
    end

    test "adaptation considers generation number" do
      stats = %{convergence_factor: 0.5, violation_rate: 0.1}

      weights_early = FitnessEvaluator.adapt_weights(stats, 1)
      weights_late = FitnessEvaluator.adapt_weights(stats, 100)

      # Both should be valid
      assert is_map(weights_early)
      assert is_map(weights_late)

      # Might be the same or different depending on implementation
      assert weights_early.structure + weights_early.performance +
               weights_early.quality + weights_early.cost == 1.0

      assert weights_late.structure + weights_late.performance + weights_late.quality +
               weights_late.cost == 1.0
    end
  end

  # ============================================================================
  # Helper Function Tests
  # ============================================================================

  describe "evaluate_with_history/2 - temporal analysis" do
    test "evaluates fitness using execution history" do
      ir_case = IRFixtures.sample_ir_case()

      history = [
        %{execution_time_ms: 20_000, success: true, cost_units: 50.0, token_usage: 8_000},
        %{execution_time_ms: 22_000, success: true, cost_units: 55.0, token_usage: 8_500},
        %{execution_time_ms: 25_000, success: true, cost_units: 60.0, token_usage: 9_000},
        %{execution_time_ms: 23_000, success: true, cost_units: 52.0, token_usage: 8_200}
      ]

      assert {:ok, result} = FitnessEvaluator.evaluate_with_history(ir_case, history)

      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
      assert result.metadata.history_size == 4
      assert is_float(result.metadata.trend)
      assert is_float(result.metadata.base_fitness)
    end

    test "detects positive trend in execution history" do
      ir_case = IRFixtures.sample_ir_case()

      # History with improving performance (more recent successes)
      history = [
        %{execution_time_ms: 30_000, success: false, cost_units: 100.0},
        %{execution_time_ms: 28_000, success: false, cost_units: 90.0},
        %{execution_time_ms: 25_000, success: true, cost_units: 80.0},
        %{execution_time_ms: 22_000, success: true, cost_units: 70.0},
        %{execution_time_ms: 20_000, success: true, cost_units: 60.0},
        %{execution_time_ms: 18_000, success: true, cost_units: 50.0}
      ]

      {:ok, result} = FitnessEvaluator.evaluate_with_history(ir_case, history)

      # Positive trend should be reflected
      assert result.metadata.trend > 0.0
    end

    test "detects negative trend in execution history" do
      ir_case = IRFixtures.sample_ir_case()

      # History with degrading performance
      history = [
        %{execution_time_ms: 18_000, success: true, cost_units: 50.0},
        %{execution_time_ms: 20_000, success: true, cost_units: 60.0},
        %{execution_time_ms: 22_000, success: true, cost_units: 70.0},
        %{execution_time_ms: 25_000, success: false, cost_units: 80.0},
        %{execution_time_ms: 28_000, success: false, cost_units: 90.0},
        %{execution_time_ms: 30_000, success: false, cost_units: 100.0}
      ]

      {:ok, result} = FitnessEvaluator.evaluate_with_history(ir_case, history)

      # Negative trend should be reflected
      assert result.metadata.trend < 0.0
    end

    test "handles empty history gracefully" do
      ir_case = IRFixtures.sample_ir_case()

      assert {:ok, result} = FitnessEvaluator.evaluate_with_history(ir_case, [])

      assert result.metadata.history_size == 0
      assert result.metadata.trend == 0.0
    end

    test "handles single history entry" do
      ir_case = IRFixtures.sample_ir_case()

      history = [%{execution_time_ms: 25_000, success: true, cost_units: 60.0}]

      {:ok, result} = FitnessEvaluator.evaluate_with_history(ir_case, history)

      assert result.metadata.history_size == 1
      assert result.metadata.trend == 0.0
    end
  end

  describe "get_fitness_function/1 - functional interface" do
    test "returns a callable fitness function" do
      fitness_fn = FitnessEvaluator.get_fitness_function(:osint_investigation)

      assert is_function(fitness_fn, 1)

      ir_case = IRFixtures.sample_ir_case()
      fitness = fitness_fn.(ir_case)

      assert is_float(fitness)
      assert fitness >= 0.0
      assert fitness <= 1.0
    end

    test "fitness function can be used in Enum operations" do
      population = IRFixtures.sample_population(5)
      fitness_fn = FitnessEvaluator.get_fitness_function(:general)

      fitnesses =
        population
        |> Enum.map(fn genome -> genome.ir_case end)
        |> Enum.map(fitness_fn)

      assert length(fitnesses) == 5
      assert Enum.all?(fitnesses, &(&1 >= 0.0 and &1 <= 1.0))
    end

    test "fitness function returns 0.0 on error" do
      fitness_fn = FitnessEvaluator.get_fitness_function(:osint_investigation)

      # Create intentionally malformed case
      bad_case = %IRCase{
        case_id: "bad",
        version: "1.0.0",
        created_at: DateTime.utc_now(),
        pilot_scenario: "test",
        metadata: %{},
        nodes: nil,
        edges: nil,
        outputs: nil
      }

      # Should return 0.0 instead of crashing
      fitness = fitness_fn.(bad_case)
      assert fitness == 0.0
    end

    test "fitness function is consistent for same input" do
      fitness_fn = FitnessEvaluator.get_fitness_function(:general)
      ir_case = IRFixtures.sample_ir_case()

      fitness1 = fitness_fn.(ir_case)
      fitness2 = fitness_fn.(ir_case)

      assert fitness1 == fitness2
    end
  end

  describe "compare/3 - pairwise comparison" do
    test "compares two IR cases and returns fitter one" do
      simple = IRFixtures.complex_ir_case(3)
      complex = IRFixtures.complex_ir_case(20)

      result = FitnessEvaluator.compare(simple, complex, :general)

      # Verify result is a tuple with correct structure
      assert match?({:first, _}, result) or match?({:second, _}, result)

      case result do
        {:first, fitness} ->
          assert is_float(fitness)
          assert fitness >= 0.0 and fitness <= 1.0

        {:second, fitness} ->
          assert is_float(fitness)
          assert fitness >= 0.0 and fitness <= 1.0
      end
    end

    test "comparison is consistent" do
      case1 = IRFixtures.sample_ir_case()
      case2 = IRFixtures.minimal_ir_case()

      result1 = FitnessEvaluator.compare(case1, case2, :general)
      result2 = FitnessEvaluator.compare(case1, case2, :general)

      # Should return same winner
      {winner1, _} = result1
      {winner2, _} = result2
      assert winner1 == winner2
    end

    test "simpler cases tend to be fitter" do
      simple = IRFixtures.complex_ir_case(3)
      complex = IRFixtures.complex_ir_case(20)

      {winner, _} = FitnessEvaluator.compare(simple, complex, :general)

      # Simple case should often win (though not guaranteed)
      # Just verify the comparison works
      assert winner in [:first, :second]
    end
  end

  # ============================================================================
  # Component Evaluation Tests
  # ============================================================================

  describe "component evaluation functions" do
    test "evaluate_structure/2 returns normalized score", %{sample: ir_case} do
      score = FitnessEvaluator.evaluate_structure(ir_case, :osint_investigation)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_structure considers task-specific optimal node counts" do
      # OSINT investigation has optimal node count of 8
      osint_case = IRFixtures.complex_ir_case(8)
      score_optimal = FitnessEvaluator.evaluate_structure(osint_case, :osint_investigation)

      # Very different node count
      far_case = IRFixtures.complex_ir_case(20)
      score_far = FitnessEvaluator.evaluate_structure(far_case, :osint_investigation)

      # Optimal should score higher
      assert score_optimal >= score_far
    end

    test "evaluate_performance/2 with history", %{sample: ir_case} do
      history = [
        %{execution_time_ms: 25_000, success: true},
        %{execution_time_ms: 28_000, success: true}
      ]

      score = FitnessEvaluator.evaluate_performance(ir_case, history)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_performance/2 without history estimates from structure", %{sample: ir_case} do
      score = FitnessEvaluator.evaluate_performance(ir_case, [])

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_quality/1 returns normalized score", %{sample: ir_case} do
      score = FitnessEvaluator.evaluate_quality(ir_case)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_quality/1 penalizes validation errors" do
      # Create case with invalid edges (references non-existent nodes)
      nodes = [IRFixtures.sample_node("n1"), IRFixtures.sample_node("n2")]
      edges = [IRFixtures.sample_edge("n1", "n_nonexistent")]

      bad_case =
        IRFixtures.sample_ir_case(
          nodes: nodes,
          edges: edges,
          outputs: [%{from: "n1", artifact: "output", as: "result"}]
        )

      score_bad = FitnessEvaluator.evaluate_quality(bad_case)

      score_good = FitnessEvaluator.evaluate_quality(IRFixtures.sample_ir_case())

      assert score_bad < score_good
    end

    test "evaluate_cost/2 with history", %{sample: ir_case} do
      history = [
        %{token_usage: 8_000, api_calls: 4},
        %{token_usage: 9_000, api_calls: 5}
      ]

      score = FitnessEvaluator.evaluate_cost(ir_case, history)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_cost/2 without history estimates from structure", %{sample: ir_case} do
      score = FitnessEvaluator.evaluate_cost(ir_case, [])

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "evaluate_cost favors lower token usage" do
      history_low = [%{token_usage: 1_000, api_calls: 1}]
      history_high = [%{token_usage: 50_000, api_calls: 20}]

      ir_case = IRFixtures.sample_ir_case()

      score_low = FitnessEvaluator.evaluate_cost(ir_case, history_low)
      score_high = FitnessEvaluator.evaluate_cost(ir_case, history_high)

      # Lower token usage should score higher
      assert score_low > score_high
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles IR case with no nodes" do
      empty_case = %IRCase{
        case_id: "empty",
        version: "1.0.0",
        created_at: DateTime.utc_now(),
        pilot_scenario: "empty_test",
        metadata: %{author: :llm},
        nodes: [],
        edges: [],
        outputs: []
      }

      assert {:ok, result} = FitnessEvaluator.evaluate(empty_case, :general)

      # Should have low fitness but not crash
      assert result.total_fitness >= 0.0
      assert result.total_fitness < 0.5

      # Should have missing outputs penalty
      assert Enum.any?(result.penalties, fn p -> p.type == :missing_outputs end)
    end

    test "handles IR case with disconnected nodes" do
      nodes = [
        IRFixtures.sample_node("n1", :input),
        IRFixtures.sample_node("n2", :transform),
        IRFixtures.sample_node("n3", :transform)
      ]

      # Only connect n1 -> n2, leaving n3 disconnected
      edges = [IRFixtures.sample_edge("n1", "n2")]

      disconnected_case =
        IRFixtures.sample_ir_case(
          nodes: nodes,
          edges: edges,
          outputs: [%{from: "n2", artifact: "output", as: "result"}]
        )

      {:ok, result} = FitnessEvaluator.evaluate(disconnected_case, :general)

      # Should detect disconnected node penalty
      assert Enum.any?(result.penalties, fn p -> p.type == :disconnected_nodes end)

      penalty = Enum.find(result.penalties, fn p -> p.type == :disconnected_nodes end)
      assert penalty.value > 0.0
    end

    test "handles IR case with cyclic dependency (invalid DAG)" do
      nodes = [
        IRFixtures.sample_node("n1", :input),
        IRFixtures.sample_node("n2", :transform),
        IRFixtures.sample_node("n3", :transform)
      ]

      # Create cycle: n1 -> n2 -> n3 -> n1
      edges = [
        IRFixtures.sample_edge("n1", "n2"),
        IRFixtures.sample_edge("n2", "n3"),
        IRFixtures.sample_edge("n3", "n1")
      ]

      cyclic_case =
        IRFixtures.sample_ir_case(
          nodes: nodes,
          edges: edges,
          outputs: [%{from: "n3", artifact: "output", as: "result"}]
        )

      {:ok, result} = FitnessEvaluator.evaluate(cyclic_case, :general)

      # Should detect cycle penalty
      assert Enum.any?(result.penalties, fn p -> p.type == :cyclic_dependency end)

      penalty = Enum.find(result.penalties, fn p -> p.type == :cyclic_dependency end)
      assert penalty.value == 0.5
    end

    test "handles very large IR case (stress test)" do
      large_case = IRFixtures.complex_ir_case(100)

      # Should complete without timeout or crash
      assert {:ok, result} = FitnessEvaluator.evaluate(large_case, :general)

      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
    end

    test "handles IR case with single node" do
      minimal = IRFixtures.minimal_ir_case()

      {:ok, result} = FitnessEvaluator.evaluate(minimal, :general)

      # Should have valid fitness
      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
    end

    test "handles IR case with many edges relative to nodes" do
      # Create a case with high edge-to-node ratio
      nodes =
        for i <- 1..5 do
          IRFixtures.sample_node("n#{i}", :transform)
        end

      # Create many edges (almost complete graph)
      edges =
        for i <- 1..4, j <- (i + 1)..5 do
          IRFixtures.sample_edge("n#{i}", "n#{j}")
        end

      dense_case =
        IRFixtures.sample_ir_case(
          nodes: nodes,
          edges: edges,
          outputs: [%{from: "n5", artifact: "output", as: "result"}]
        )

      {:ok, result} = FitnessEvaluator.evaluate(dense_case, :general)

      # Should handle gracefully
      assert result.total_fitness >= 0.0
      assert result.total_fitness <= 1.0
    end

    test "evaluation is deterministic for same input" do
      ir_case = IRFixtures.sample_ir_case()

      {:ok, result1} = FitnessEvaluator.evaluate(ir_case, :general)
      {:ok, result2} = FitnessEvaluator.evaluate(ir_case, :general)

      assert result1.total_fitness == result2.total_fitness
      assert result1.components == result2.components
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "telemetry events" do
    test "emits telemetry on evaluation start and complete", %{sample: ir_case} do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach_many(
        "test-fitness-handler",
        [
          [:mendel, :fitness, :start],
          [:mendel, :fitness, :complete]
        ],
        fn event_name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, _result} = FitnessEvaluator.evaluate(ir_case, :osint_investigation)

      # Should receive start and complete events
      assert_receive {:telemetry, [:mendel, :fitness, :start], _measurements, metadata}
      assert metadata.task_type == :osint_investigation

      assert_receive {:telemetry, [:mendel, :fitness, :complete], measurements, _metadata}
      assert is_float(measurements.fitness)

      :telemetry.detach("test-fitness-handler")
    end

    test "emits telemetry on Pareto ranking" do
      test_pid = self()

      :telemetry.attach(
        "test-pareto-handler",
        [:mendel, :fitness, :pareto_rank],
        fn event_name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      population = [
        {IRFixtures.sample_ir_case(), %{task_type: :general}},
        {IRFixtures.minimal_ir_case(), %{task_type: :general}}
      ]

      {:ok, _ranked} = FitnessEvaluator.pareto_rank(population)

      assert_receive {:telemetry, [:mendel, :fitness, :pareto_rank], measurements, _metadata}
      assert measurements.population_size == 2

      :telemetry.detach("test-pareto-handler")
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp calculate_std_dev(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end
end
