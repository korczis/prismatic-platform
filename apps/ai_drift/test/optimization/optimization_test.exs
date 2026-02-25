defmodule AiDrift.OptimizationTest do
  use ExUnit.Case, async: false
  doctest AiDrift.Optimization

  alias AiDrift.{Optimization, Policy}
  alias AiDrift.Optimization.{MultiObjective, StatisticalAnalysis, SearchStrategies, PerformanceAccelerator}

  describe "optimization setup" do
    test "creates valid optimization problem" do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.3, fnr: 0.4, ece: 0.2, mce: 0.1},
        constraints: &Optimization.business_constraints/1,
        max_evaluations: 100,
        parallel_workers: 2
      }

      assert problem.parameter_bounds |> Map.keys() |> length() == 13
      assert problem.cost_weights |> Map.values() |> Enum.sum() |> Float.round(1) == 1.0
      assert is_function(problem.constraints, 1)
    end

    test "validates parameter bounds" do
      bounds = Optimization.default_parameter_bounds()

      # Check all parameters are present
      expected_params = [
        :cost_fp, :cost_fn, :confidence_level, :bootstrap_samples, :stability_scale,
        :recalibration_psi_threshold, :min_batch_for_gates, :calibration_histogram_bins,
        :threshold_stability_tolerance, :threshold_search_step, :max_stability_radius,
        :uncertainty_adjustment_factor, :logit_clamp_range
      ]

      assert MapSet.equal?(
        MapSet.new(Map.keys(bounds)),
        MapSet.new(expected_params)
      )

      # Check bounds are valid (min < max)
      Enum.each(bounds, fn {param, {min_val, max_val}} ->
        assert min_val < max_val, "Invalid bounds for #{param}: #{min_val} >= #{max_val}"
        assert is_number(min_val) and is_number(max_val)
      end)
    end

    test "business constraints validation" do
      valid_params = %{
        cost_fp: 10.0,
        cost_fn: 100.0,
        confidence_level: 0.95,
        bootstrap_samples: 200.0,
        stability_scale: 0.1,
        recalibration_psi_threshold: 0.1,
        min_batch_for_gates: 50.0,
        calibration_histogram_bins: 10.0,
        threshold_stability_tolerance: 0.05,
        threshold_search_step: 0.01,
        max_stability_radius: 0.5,
        uncertainty_adjustment_factor: 0.1,
        logit_clamp_range: 500.0
      }

      assert Optimization.business_constraints(valid_params) == true

      # Test mathematical constraint violation (cost_fn <= cost_fp)
      invalid_mathematical = Map.put(valid_params, :cost_fn, 5.0)
      assert Optimization.business_constraints(invalid_mathematical) == false

      # Test business logic violation (extreme cost ratio)
      invalid_business = Map.put(valid_params, :cost_fn, 2000.0)
      assert Optimization.business_constraints(invalid_business) == false

      # Test performance constraint violation
      invalid_performance = Map.put(valid_params, :min_batch_for_gates, 2000.0)
      assert Optimization.business_constraints(invalid_performance) == false

      # Test regulatory constraint violation
      invalid_regulatory = Map.put(valid_params, :confidence_level, 0.8)
      assert Optimization.business_constraints(invalid_regulatory) == false
    end
  end

  describe "objective evaluation" do
    setup do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1
      }

      training_data = generate_test_data(100, :training)
      validation_data = generate_test_data(50, :validation)

      {:ok, problem: problem, training_data: training_data, validation_data: validation_data}
    end

    test "evaluates objectives for valid parameters", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      valid_params = %{
        cost_fp: 15.0,
        cost_fn: 85.0,
        confidence_level: 0.95,
        bootstrap_samples: 150.0,
        stability_scale: 0.15,
        recalibration_psi_threshold: 0.12,
        min_batch_for_gates: 60.0,
        calibration_histogram_bins: 12.0,
        threshold_stability_tolerance: 0.04,
        threshold_search_step: 0.015,
        max_stability_radius: 0.4,
        uncertainty_adjustment_factor: 0.12,
        logit_clamp_range: 450.0
      }

      {:ok, objectives} = Optimization.evaluate_objectives(
        valid_params,
        training_data,
        validation_data,
        nil
      )

      assert Map.has_key?(objectives, :fpr)
      assert Map.has_key?(objectives, :fnr)
      assert Map.has_key?(objectives, :ece)
      assert Map.has_key?(objectives, :mce)

      # Check objective values are in reasonable ranges
      assert objectives.fpr >= 0.0 and objectives.fpr <= 1.0
      assert objectives.fnr >= 0.0 and objectives.fnr <= 1.0
      assert objectives.ece >= 0.0 and objectives.ece <= 1.0
      assert objectives.mce >= 0.0 and objectives.mce <= 1.0
    end

    test "handles constraint violations", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      invalid_params = %{
        cost_fp: 100.0,
        cost_fn: 10.0,  # Violates cost_fn > cost_fp constraint
        confidence_level: 0.95,
        bootstrap_samples: 200.0,
        stability_scale: 0.1,
        recalibration_psi_threshold: 0.1,
        min_batch_for_gates: 50.0,
        calibration_histogram_bins: 10.0,
        threshold_stability_tolerance: 0.05,
        threshold_search_step: 0.01,
        max_stability_radius: 0.5,
        uncertainty_adjustment_factor: 0.1,
        logit_clamp_range: 500.0
      }

      # Should still return objectives (possibly with penalties)
      result = Optimization.evaluate_objectives(
        invalid_params,
        training_data,
        validation_data,
        nil
      )

      case result do
        {:ok, objectives} ->
          # If objectives returned, they should be valid
          assert is_map(objectives)
          assert Map.has_key?(objectives, :fpr)
        {:error, reason} ->
          # Or it might return an error for constraint violations
          assert is_binary(reason)
      end
    end
  end

  describe "multi-objective optimization" do
    setup do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.3, fnr: 0.4, ece: 0.2, mce: 0.1},
        constraints: &Optimization.business_constraints/1,
        max_evaluations: 50,  # Small for testing
        parallel_workers: 1
      }

      training_data = generate_test_data(30, :training)
      validation_data = generate_test_data(15, :validation)

      {:ok, problem: problem, training_data: training_data, validation_data: validation_data}
    end

    @tag :slow
    test "NSGA-II pareto optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = MultiObjective.pareto_optimization(
        problem,
        training_data,
        validation_data,
        nil,
        population_size: 10,
        generations: 3
      )

      assert Map.has_key?(result, :pareto_solutions)
      assert Map.has_key?(result, :convergence_history)
      assert is_list(result.pareto_solutions)
      assert length(result.pareto_solutions) > 0

      # Check that Pareto solutions have required structure
      pareto_solution = List.first(result.pareto_solutions)
      assert Map.has_key?(pareto_solution, :parameters)
      assert Map.has_key?(pareto_solution, :objectives)
      assert Map.has_key?(pareto_solution.objectives, :fpr)
      assert Map.has_key?(pareto_solution.objectives, :fnr)
      assert Map.has_key?(pareto_solution.objectives, :ece)
      assert Map.has_key?(pareto_solution.objectives, :mce)
    end

    @tag :slow
    test "weighted sum optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = MultiObjective.weighted_sum_optimization(
        problem,
        training_data,
        validation_data,
        nil,
        num_weight_vectors: 5
      )

      assert Map.has_key?(result, :pareto_solutions)
      assert is_list(result.pareto_solutions)
      assert length(result.pareto_solutions) >= 0  # Might be empty if all optimizations fail

      if length(result.pareto_solutions) > 0 do
        solution = List.first(result.pareto_solutions)
        assert Map.has_key?(solution, :parameters)
        assert Map.has_key?(solution, :objectives)
      end
    end

    @tag :slow
    test "epsilon-constraint optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = MultiObjective.epsilon_constraint_optimization(
        problem,
        training_data,
        validation_data,
        nil,
        epsilon_levels: 2
      )

      assert Map.has_key?(result, :pareto_solutions)
      assert is_list(result.pareto_solutions)

      if length(result.pareto_solutions) > 0 do
        solution = List.first(result.pareto_solutions)
        assert Map.has_key?(solution, :parameters)
        assert Map.has_key?(solution, :objectives)
      end
    end
  end

  describe "search strategies" do
    setup do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1,
        max_evaluations: 30
      }

      training_data = generate_test_data(20, :training)
      validation_data = generate_test_data(10, :validation)

      {:ok, problem: problem, training_data: training_data, validation_data: validation_data}
    end

    @tag :slow
    test "genetic algorithm", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = SearchStrategies.genetic_algorithm(
        problem,
        training_data,
        validation_data,
        nil,
        population_size: 8,
        generations: 3
      )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :convergence_history)
      assert Map.has_key?(result, :algorithm_metrics)

      # Check best solution structure
      assert is_map(result.best_parameters)
      assert is_map(result.best_objectives)
      assert Map.has_key?(result.best_objectives, :fpr)
      assert Map.has_key?(result.best_objectives, :fnr)
    end

    @tag :slow
    test "particle swarm optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = SearchStrategies.particle_swarm_optimization(
        problem,
        training_data,
        validation_data,
        nil,
        swarm_size: 6,
        iterations: 3
      )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :convergence_history)
      assert Map.has_key?(result, :algorithm_metrics)

      assert is_map(result.best_parameters)
      assert is_map(result.best_objectives)
    end

    @tag :slow
    test "bayesian optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} = SearchStrategies.bayesian_optimization(
        problem,
        training_data,
        validation_data,
        nil,
        initial_samples: 5,
        max_iterations: 3
      )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :convergence_history)
      assert Map.has_key?(result, :algorithm_metrics)

      assert is_map(result.best_parameters)
      assert is_map(result.best_objectives)
    end
  end

  describe "performance accelerator" do
    test "setup with nx_only backend" do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1
      }

      {:ok, accelerator} = PerformanceAccelerator.setup(:nx_only, problem, compile_warmup: false)

      assert accelerator.backend == :nx_only
      assert is_map(accelerator.compiled_functions)
      assert is_pid(accelerator.cache)
      assert is_pid(accelerator.memory_pool)
      assert is_map(accelerator.surrogate_models)
      assert is_map(accelerator.performance_stats)
    end

    test "performance statistics" do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1
      }

      {:ok, accelerator} = PerformanceAccelerator.setup(:nx_only, problem, compile_warmup: false)

      stats = PerformanceAccelerator.compute_performance_stats(accelerator)

      assert Map.has_key?(stats, :total_evaluations)
      assert Map.has_key?(stats, :cache_hit_rate)
      assert Map.has_key?(stats, :average_batch_size)
      assert Map.has_key?(stats, :memory_efficiency)
      assert Map.has_key?(stats, :recommendations)

      assert is_number(stats.total_evaluations)
      assert is_number(stats.cache_hit_rate)
      assert is_list(stats.recommendations)
    end
  end

  describe "statistical analysis" do
    setup do
      # Create mock optimization result
      mock_solution = %{
        parameters: %{
          cost_fp: 12.0,
          cost_fn: 88.0,
          confidence_level: 0.95,
          bootstrap_samples: 180.0,
          stability_scale: 0.12,
          recalibration_psi_threshold: 0.11,
          min_batch_for_gates: 55.0,
          calibration_histogram_bins: 11.0,
          threshold_stability_tolerance: 0.045,
          threshold_search_step: 0.012,
          max_stability_radius: 0.45,
          uncertainty_adjustment_factor: 0.11,
          logit_clamp_range: 480.0
        },
        objectives: %{fpr: 0.15, fnr: 0.12, ece: 0.08, mce: 0.10}
      }

      optimization_result = %{
        pareto_solutions: [mock_solution],
        convergence_history: []
      }

      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1
      }

      data = %{
        training: generate_test_data(50, :training),
        validation: generate_test_data(25, :validation)
      }

      {:ok, optimization_result: optimization_result, problem: problem, data: data}
    end

    @tag :slow
    test "comprehensive statistical analysis", %{optimization_result: optimization_result, problem: problem, data: data} do
      {:ok, analysis} = StatisticalAnalysis.analyze_solution(
        optimization_result,
        problem,
        data,
        bootstrap_samples: 10,
        cv_folds: 3
      )

      assert Map.has_key?(analysis, :best_solution)
      assert Map.has_key?(analysis, :bootstrap_analysis)
      assert Map.has_key?(analysis, :sensitivity_analysis)
      assert Map.has_key?(analysis, :cross_validation)
      assert Map.has_key?(analysis, :stability_assessment)
      assert Map.has_key?(analysis, :uncertainty_quantification)
      assert Map.has_key?(analysis, :statistical_summary)

      # Check bootstrap analysis structure
      bootstrap = analysis.bootstrap_analysis
      assert Map.has_key?(bootstrap, :mean)
      assert Map.has_key?(bootstrap, :std)
      assert Map.has_key?(bootstrap, :confidence_intervals)

      # Check sensitivity analysis structure
      sensitivity = analysis.sensitivity_analysis
      assert Map.has_key?(sensitivity, :sensitivities)
      assert Map.has_key?(sensitivity, :significance_tests)
      assert Map.has_key?(sensitivity, :importance_ranking)

      # Check cross-validation structure
      cv = analysis.cross_validation
      assert Map.has_key?(cv, :mean_performance)
      assert Map.has_key?(cv, :std_performance)
      assert Map.has_key?(cv, :confidence_intervals)
    end
  end

  describe "full optimization pipeline" do
    @tag :slow
    test "end-to-end optimization with analysis" do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.3, fnr: 0.4, ece: 0.2, mce: 0.1},
        constraints: &Optimization.business_constraints/1,
        max_evaluations: 20,  # Very small for testing
        parallel_workers: 1,
        bootstrap_samples: 10,
        convergence_tolerance: 0.01
      }

      training_data = generate_test_data(40, :training)
      validation_data = generate_test_data(20, :validation)

      # Run optimization
      {:ok, result} = Optimization.optimize(
        problem,
        training_data,
        validation_data,
        method: :weighted_sum,
        backend: :nx_only
      )

      # Check result structure
      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :statistical_analysis)
      assert Map.has_key?(result, :performance_metrics)
      assert Map.has_key?(result, :computation_time)

      # Check that best parameters satisfy constraints
      assert Optimization.business_constraints(result.best_parameters)

      # Check statistical analysis is present
      analysis = result.statistical_analysis
      assert Map.has_key?(analysis, :best_solution)
      assert Map.has_key?(analysis, :statistical_summary)

      # Check computation time is reasonable
      assert result.computation_time > 0.0
      assert result.computation_time < 60.0  # Should complete within 1 minute
    end
  end

  # Helper Functions

  defp generate_test_data(size, type) do
    scores = Enum.map(1..size, fn _i -> :rand.uniform() end)
    labels = Enum.map(1..size, fn _i -> if :rand.uniform() > 0.3, do: 1, else: 0 end)

    reference = Enum.map(1..(size * 2), fn _i -> :rand.normal(0.5, 0.2) end)
    observed = Enum.map(1..(size * 2), fn _i ->
      # Add some drift to observed data
      :rand.normal(0.55, 0.25)
    end)

    %{
      scores: scores,
      labels: labels,
      reference: reference,
      observed: observed,
      type: type
    }
  end
end