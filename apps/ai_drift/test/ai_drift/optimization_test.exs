defmodule AiDrift.OptimizationUnitTest do
  use ExUnit.Case, async: true

  alias AiDrift.Optimization

  doctest AiDrift.Optimization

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
        :cost_fp,
        :cost_fn,
        :confidence_level,
        :bootstrap_samples,
        :stability_scale,
        :recalibration_psi_threshold,
        :min_batch_for_gates,
        :calibration_histogram_bins,
        :threshold_stability_tolerance,
        :threshold_search_step,
        :max_stability_radius,
        :uncertainty_adjustment_factor,
        :logit_clamp_range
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

  describe "optimization methods" do
    setup do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        # Use more lenient constraints for testing
        constraints: &lenient_constraints/1,
        # Small for testing
        max_evaluations: 20,
        parallel_workers: 1
      }

      training_data = generate_test_data(60, :training)
      validation_data = generate_test_data(30, :validation)

      {:ok, problem: problem, training_data: training_data, validation_data: validation_data}
    end

    test "weighted sum optimization", %{
      problem: problem,
      training_data: training_data,
      validation_data: validation_data
    } do
      {:ok, result} =
        Optimization.optimize(
          problem,
          training_data,
          validation_data,
          method: :weighted_sum,
          num_samples: 10
        )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :pareto_solutions)
      assert Map.has_key?(result, :statistical_analysis)
      assert Map.has_key?(result, :computation_time)

      # Check that best parameters satisfy lenient constraints used in optimization
      assert lenient_constraints(result.best_parameters)

      # Check objectives structure
      objectives = result.best_objectives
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

    test "genetic algorithm optimization", %{
      problem: problem,
      training_data: training_data,
      validation_data: validation_data
    } do
      {:ok, result} =
        Optimization.optimize(
          problem,
          training_data,
          validation_data,
          method: :genetic_algorithm,
          population_size: 6,
          generations: 3
        )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :statistical_analysis)

      # Check constraint satisfaction
      assert lenient_constraints(result.best_parameters)
    end

    test "pareto optimization", %{problem: problem, training_data: training_data, validation_data: validation_data} do
      {:ok, result} =
        Optimization.optimize(
          problem,
          training_data,
          validation_data,
          method: :pareto_optimal,
          num_samples: 15
        )

      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :best_objectives)
      assert Map.has_key?(result, :pareto_solutions)

      # Check that we have a Pareto front
      assert is_list(result.pareto_solutions)
      assert result.pareto_solutions != []

      # Check constraint satisfaction for all Pareto solutions
      Enum.each(result.pareto_solutions, fn solution ->
        assert lenient_constraints(solution.parameters)
      end)
    end
  end

  describe "objective evaluation" do
    setup do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.25, fnr: 0.25, ece: 0.25, mce: 0.25},
        constraints: &Optimization.business_constraints/1
      }

      training_data = generate_test_data(50, :training)
      validation_data = generate_test_data(25, :validation)

      {:ok, problem: problem, training_data: training_data, validation_data: validation_data}
    end

    test "evaluates objectives for valid parameters", %{
      problem: _problem,
      training_data: training_data,
      validation_data: validation_data
    } do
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

      {:ok, objectives} =
        Optimization.evaluate_objectives(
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
  end

  describe "full optimization pipeline" do
    test "end-to-end optimization with analysis" do
      problem = %Optimization{
        parameter_bounds: Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.3, fnr: 0.4, ece: 0.2, mce: 0.1},
        # Use more lenient constraints for testing
        constraints: &lenient_constraints/1,
        # Very small for testing
        max_evaluations: 10,
        parallel_workers: 1
      }

      training_data = generate_test_data(60, :training)
      validation_data = generate_test_data(30, :validation)

      # Run optimization
      {:ok, result} =
        Optimization.optimize(
          problem,
          training_data,
          validation_data,
          method: :weighted_sum,
          num_samples: 8
        )

      # Check result structure
      assert Map.has_key?(result, :best_parameters)
      assert Map.has_key?(result, :statistical_analysis)
      assert Map.has_key?(result, :performance_metrics)
      assert Map.has_key?(result, :computation_time)

      # Check that best parameters satisfy lenient constraints used in optimization
      assert lenient_constraints(result.best_parameters)

      # Check statistical analysis is present
      analysis = result.statistical_analysis
      assert Map.has_key?(analysis, :solution_quality)
      assert Map.has_key?(analysis, :parameter_confidence)
      assert Map.has_key?(analysis, :performance_summary)

      # Check computation time is reasonable
      assert result.computation_time > 0.0
      # Should complete quickly
      assert result.computation_time < 30.0
    end
  end

  # Helper Functions

  # More lenient constraints for testing
  defp lenient_constraints(params) do
    # Basic mathematical constraints only
    params.cost_fn > params.cost_fp and
      params.bootstrap_samples >= 100 and
      params.confidence_level > 0.5 and params.confidence_level < 1.0 and
      params.min_batch_for_gates <= 1000 and
      params.calibration_histogram_bins <= 100 and
      params.bootstrap_samples <= 5000
  end

  defp generate_test_data(size, type) do
    scores = Enum.map(1..size, fn _i -> :rand.uniform() end)
    labels = Enum.map(1..size, fn _i -> if :rand.uniform() > 0.3, do: 1, else: 0 end)

    reference = Enum.map(1..(size * 2), fn _i -> :rand.uniform() end)

    observed =
      Enum.map(1..(size * 2), fn _i ->
        # Add some drift to observed data
        :rand.uniform() + 0.1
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
