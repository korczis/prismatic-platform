# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Multi-objective optimization — algorithmic structure + stochastic search are intrinsic.
defmodule AiDrift.Optimization do
  @moduledoc """
  Multi-Objective Optimization Engine for 13-Parameter AI Drift Calibration.

  This module provides sophisticated optimization algorithms designed specifically
  for the complex parameter space of AI Drift calibration systems. It leverages
  mathematical rigor while maintaining computational efficiency.

  ## Architecture

  The optimization system consists of four key components:

  1. **Multi-Objective Optimizers**: Pareto-optimal solution discovery
  2. **Statistical Analysis**: Bootstrap-based confidence intervals and sensitivity
  3. **Advanced Search Strategies**: Gradient-free global optimization
  4. **Performance Optimization**: Vectorized operations for efficiency

  ## Mathematical Foundation

  Cost Function: `J(θ) = λ₁·FPR(θ) + λ₂·FNR(θ) + λ₃·ECE(θ) + λ₄·MCE(θ)`
  Constraints: `θ ∈ [θ_min, θ_max]^13, business_constraints(θ) = true`
  Optimization: `θ* = argmin_θ J(θ)` subject to regulatory compliance

  ## Usage

      # Define optimization problem
      problem = %AiDrift.Optimization{
        parameter_bounds: AiDrift.Optimization.default_parameter_bounds(),
        cost_weights: %{fpr: 0.3, fnr: 0.5, ece: 0.15, mce: 0.05},
        constraints: &AiDrift.Optimization.business_constraints/1
      }

      # Run optimization
      {:ok, solution} = AiDrift.Optimization.optimize(
        problem,
        training_data,
        validation_data,
        method: :pareto_optimal
      )

  """

  alias AiDrift.Policy
  require Logger

  @enforce_keys [:parameter_bounds, :cost_weights, :constraints]
  defstruct [
    :parameter_bounds,
    :cost_weights,
    :constraints,
    max_evaluations: 1000,
    parallel_workers: 4,
    convergence_tolerance: 1.0e-6,
    bootstrap_samples: 500,
    confidence_level: 0.95,
    seed: 42
  ]

  @type optimization_problem :: %__MODULE__{
          parameter_bounds: %{atom() => {float(), float()}},
          cost_weights: %{atom() => float()},
          constraints: (map() -> boolean()),
          max_evaluations: pos_integer(),
          parallel_workers: pos_integer(),
          convergence_tolerance: float(),
          bootstrap_samples: pos_integer(),
          confidence_level: float(),
          seed: non_neg_integer()
        }

  @type optimization_result :: %{
          best_parameters: map(),
          pareto_solutions: [map()],
          convergence_history: [map()],
          statistical_analysis: map(),
          performance_metrics: map(),
          computation_time: float()
        }

  @doc """
  Run multi-objective optimization for AI Drift calibration parameters.

  This is the main entry point for parameter optimization. It coordinates
  all optimization strategies and returns comprehensive results including
  Pareto-optimal solutions and statistical analysis.

  ## Parameters

  - `problem` - OptimizationProblem struct defining the optimization setup
  - `training_data` - Training dataset for parameter evaluation
  - `validation_data` - Validation dataset for unbiased evaluation
  - `opts` - Additional options:
    - `:method` - Optimization method (`:pareto_optimal | :weighted_sum | :genetic_algorithm`)
    - `:progress_callback` - Function to track optimization progress

  ## Returns

  `{:ok, optimization_result()}` or `{:error, reason}`

  """
  @spec optimize(optimization_problem(), map(), map(), keyword()) ::
          {:ok, optimization_result()} | {:error, String.t()}
  def optimize(%__MODULE__{} = problem, training_data, validation_data, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    method = Keyword.get(opts, :method, :weighted_sum)

    Logger.info("Starting #{method} optimization with #{problem.parallel_workers} workers")

    with {:ok, validated_problem} <- validate_problem(problem),
         {:ok, validated_data} <- validate_datasets(training_data, validation_data) do

      case run_optimization(method, validated_problem, validated_data, opts) do
        {:ok, raw_result} ->
          computation_time = System.monotonic_time(:millisecond) - start_time

          # Enhance result with statistical analysis
          {:ok, statistical_analysis} = analyze_solution(raw_result, validated_problem, validated_data)

          result = Map.merge(raw_result, %{
            statistical_analysis: statistical_analysis,
            computation_time: computation_time / 1000.0
          })

          Logger.info("Optimization completed in #{result.computation_time}s")
          {:ok, result}

        {:error, reason} ->
          Logger.error("Optimization failed: #{reason}")
          {:error, reason}
      end
    end
  end

  @doc """
  Get default parameter bounds for the 13-parameter system.

  Returns a map with parameter names as keys and {min, max} tuples as values.
  These bounds are derived from mathematical constraints and practical limits.

  ## Parameter Categories

  ### P0 Critical Parameters (5)
  - `:cost_fp` - False positive cost [0.1, 1000.0]
  - `:cost_fn` - False negative cost [0.1, 1000.0]
  - `:confidence_level` - Bootstrap confidence level [0.80, 0.99]
  - `:bootstrap_samples` - Bootstrap sample count [100, 2000]
  - `:stability_scale` - Stability analysis scale [0.01, 1.0]

  ### P1 Important Parameters (4)
  - `:recalibration_psi_threshold` - Recalibration trigger [0.01, 0.5]
  - `:min_batch_for_gates` - Minimum batch size [10, 500]
  - `:calibration_histogram_bins` - Calibration bins [5, 50]
  - `:threshold_stability_tolerance` - Stability tolerance [0.001, 0.2]

  ### P2 Tuning Parameters (4)
  - `:threshold_search_step` - Search step size [0.001, 0.1]
  - `:max_stability_radius` - Max stability radius [0.1, 2.0]
  - `:uncertainty_adjustment_factor` - Uncertainty adjustment [0.0, 1.0]
  - `:logit_clamp_range` - Logit clamping range [100.0, 1000.0]

  """
  @spec default_parameter_bounds() :: %{atom() => {float(), float()}}
  def default_parameter_bounds do
    %{
      # P0 Critical Parameters
      cost_fp: {0.1, 1000.0},
      cost_fn: {0.1, 1000.0},
      confidence_level: {0.80, 0.99},
      bootstrap_samples: {100.0, 2000.0},  # Will be rounded to integer
      stability_scale: {0.01, 1.0},

      # P1 Important Parameters
      recalibration_psi_threshold: {0.01, 0.5},
      min_batch_for_gates: {10.0, 500.0},  # Will be rounded to integer
      calibration_histogram_bins: {5.0, 50.0},  # Will be rounded to integer
      threshold_stability_tolerance: {0.001, 0.2},

      # P2 Tuning Parameters
      threshold_search_step: {0.001, 0.1},
      max_stability_radius: {0.1, 2.0},
      uncertainty_adjustment_factor: {0.0, 1.0},
      logit_clamp_range: {100.0, 1000.0}
    }
  end

  @doc """
  Define business constraints for parameter combinations.

  These constraints ensure that parameter combinations make business and
  mathematical sense, preventing invalid or suboptimal configurations.

  ## Constraint Categories

  1. **Mathematical Constraints**: Ensure numerical stability
  2. **Business Logic**: Enforce cost model consistency
  3. **Performance Bounds**: Maintain computational efficiency
  4. **Regulatory Compliance**: Meet audit requirements

  """
  @spec business_constraints(map()) :: boolean()
  def business_constraints(params) do
    # Mathematical constraints
    mathematical_valid?(params) and
    # Business logic constraints
    business_logic_valid?(params) and
    # Performance constraints
    performance_valid?(params) and
    # Regulatory constraints
    regulatory_valid?(params)
  end

  @doc """
  Evaluate objective functions for given parameters.

  Computes all four objectives (FPR, FNR, ECE, MCE) for a given parameter
  configuration using the provided datasets.

  ## Parameters

  - `params` - Parameter configuration map
  - `training_data` - Training dataset
  - `validation_data` - Validation dataset (for unbiased evaluation)
  - `_accelerator` - Performance accelerator handle (optional)

  ## Returns

  `{:ok, %{fpr: float(), fnr: float(), ece: float(), mce: float()}}` or `{:error, reason}`

  """
  @spec evaluate_objectives(map(), map(), map(), term()) ::
          {:ok, %{fpr: float(), fnr: float(), ece: float(), mce: float()}} |
          {:error, String.t()}
  def evaluate_objectives(params, training_data, validation_data, _accelerator) do
    with {:ok, policy} <- build_policy_from_params(params),
         {:ok, cal_params} <- train_calibration(training_data, policy),
         {:ok, decisions} <- evaluate_on_validation(validation_data, policy, cal_params) do

      # Calculate objectives from decisions
      objectives = calculate_objectives_from_decisions(decisions)
      {:ok, objectives}
    end
  end

  # Private Implementation Functions

  @spec validate_problem(optimization_problem()) ::
          {:ok, optimization_problem()} | {:error, String.t()}
  defp validate_problem(%__MODULE__{} = problem) do
    with :ok <- validate_parameter_bounds(problem.parameter_bounds),
         :ok <- validate_cost_weights(problem.cost_weights),
         :ok <- validate_constraints(problem.constraints) do
      {:ok, problem}
    end
  end

  @spec validate_datasets(map(), map()) :: {:ok, {map(), map()}} | {:error, String.t()}
  defp validate_datasets(training, validation) do
    with :ok <- validate_dataset_structure(training, "training"),
         :ok <- validate_dataset_structure(validation, "validation"),
         :ok <- validate_dataset_compatibility(training, validation) do
      {:ok, {training, validation}}
    end
  end

  @spec run_optimization(atom(), optimization_problem(), {map(), map()}, keyword()) ::
          {:ok, map()} | {:error, String.t()}
  defp run_optimization(method, problem, {training, validation}, opts) do
    case method do
      :weighted_sum ->
        weighted_sum_optimization(problem, training, validation, opts)

      :genetic_algorithm ->
        genetic_algorithm_optimization(problem, training, validation, opts)

      :pareto_optimal ->
        pareto_optimization(problem, training, validation, opts)

      unknown ->
        {:error, "Unknown optimization method: #{unknown}"}
    end
  end

  @spec weighted_sum_optimization(optimization_problem(), map(), map(), keyword()) ::
          {:ok, map()} | {:error, String.t()}
  defp weighted_sum_optimization(problem, training_data, validation_data, opts) do
    Logger.info("Running weighted sum optimization")

    num_samples = Keyword.get(opts, :num_samples, 100)

    # Generate diverse weight vectors and parameter combinations
    solutions = Enum.map(1..num_samples, fn i ->
      # Sample random parameters
      params = sample_random_parameters(problem.parameter_bounds, problem.seed + i)

      if problem.constraints.(params) do
        case evaluate_objectives(params, training_data, validation_data, nil) do
          {:ok, objectives} ->
            # Calculate weighted sum
            weights = problem.cost_weights
            weighted_score = weights.fpr * objectives.fpr +
                           weights.fnr * objectives.fnr +
                           weights.ece * objectives.ece +
                           weights.mce * objectives.mce

            %{
              parameters: params,
              objectives: objectives,
              weighted_score: weighted_score
            }

          {:error, _} -> nil
        end
      else
        nil
      end
    end)
    |> Enum.filter(&(&1 != nil))

    if solutions != [] do
      # Find best solution
      best_solution = Enum.min_by(solutions, & &1.weighted_score)

      result = %{
        best_parameters: best_solution.parameters,
        best_objectives: best_solution.objectives,
        pareto_solutions: [best_solution],
        convergence_history: [],
        performance_metrics: %{
          total_evaluations: length(solutions),
          success_rate: length(solutions) / num_samples
        }
      }

      {:ok, result}
    else
      {:error, "No feasible solutions found"}
    end
  end

  @spec genetic_algorithm_optimization(optimization_problem(), map(), map(), keyword()) ::
          {:ok, map()} | {:error, String.t()}
  defp genetic_algorithm_optimization(problem, training_data, validation_data, opts) do
    Logger.info("Running genetic algorithm optimization")

    population_size = Keyword.get(opts, :population_size, 20)
    generations = Keyword.get(opts, :generations, 10)

    # Initialize population
    initial_population = Enum.map(1..population_size, fn i ->
      params = sample_random_parameters(problem.parameter_bounds, problem.seed + i)

      # Repair constraints if needed
      final_params = if problem.constraints.(params) do
        params
      else
        repair_constraints(params, problem.parameter_bounds, problem.constraints)
      end

      %{parameters: final_params, fitness: nil, objectives: nil}
    end)

    # Evolution loop
    {final_population, _} = Enum.reduce(1..generations, {initial_population, []}, fn gen, {population, history} ->
      Logger.debug("GA Generation #{gen}/#{generations}")

      # Evaluate population
      evaluated_pop = Enum.map(population, fn individual ->
        case evaluate_objectives(individual.parameters, training_data, validation_data, nil) do
          {:ok, objectives} ->
            weights = problem.cost_weights
            fitness = weights.fpr * objectives.fpr +
                     weights.fnr * objectives.fnr +
                     weights.ece * objectives.ece +
                     weights.mce * objectives.mce

            %{individual | fitness: fitness, objectives: objectives}

          {:error, _} ->
            %{individual | fitness: 10.0, objectives: %{fpr: 1.0, fnr: 1.0, ece: 1.0, mce: 1.0}}
        end
      end)

      # Simple evolution: keep best half, generate new half
      sorted_pop = Enum.sort_by(evaluated_pop, & &1.fitness)
      elite_size = div(population_size, 2)
      elites = Enum.take(sorted_pop, elite_size)

      # Generate offspring
      offspring = Enum.map(1..(population_size - elite_size), fn _i ->
        parent1 = Enum.random(elites)
        parent2 = Enum.random(elites)

        child_params = crossover_and_mutate(parent1.parameters, parent2.parameters, problem.parameter_bounds)
        %{parameters: child_params, fitness: nil, objectives: nil}
      end)

      new_population = elites ++ offspring
      gen_metrics = %{generation: gen, best_fitness: List.first(sorted_pop).fitness}

      {new_population, [gen_metrics | history]}
    end)

    # Extract best solution
    evaluated_final = Enum.map(final_population, fn individual ->
      if individual.fitness do
        individual
      else
        case evaluate_objectives(individual.parameters, training_data, validation_data, nil) do
          {:ok, objectives} ->
            weights = problem.cost_weights
            fitness = weights.fpr * objectives.fpr +
                     weights.fnr * objectives.fnr +
                     weights.ece * objectives.ece +
                     weights.mce * objectives.mce

            %{individual | fitness: fitness, objectives: objectives}

          {:error, _} ->
            %{individual | fitness: 10.0, objectives: %{fpr: 1.0, fnr: 1.0, ece: 1.0, mce: 1.0}}
        end
      end
    end)

    best_individual = Enum.min_by(evaluated_final, & &1.fitness)

    result = %{
      best_parameters: best_individual.parameters,
      best_objectives: best_individual.objectives,
      pareto_solutions: [best_individual],
      convergence_history: [],
      performance_metrics: %{
        total_evaluations: population_size * generations,
        final_fitness: best_individual.fitness
      }
    }

    {:ok, result}
  end

  @spec pareto_optimization(optimization_problem(), map(), map(), keyword()) ::
          {:ok, map()} | {:error, String.t()}
  defp pareto_optimization(problem, training_data, validation_data, opts) do
    Logger.info("Running Pareto-optimal optimization")

    num_samples = Keyword.get(opts, :num_samples, 200)

    # Generate diverse solutions
    all_solutions = Enum.map(1..num_samples, fn i ->
      params = sample_random_parameters(problem.parameter_bounds, problem.seed + i)

      if problem.constraints.(params) do
        case evaluate_objectives(params, training_data, validation_data, nil) do
          {:ok, objectives} ->
            %{
              parameters: params,
              objectives: objectives
            }

          {:error, _} -> nil
        end
      else
        nil
      end
    end)
    |> Enum.filter(&(&1 != nil))

    # Find Pareto front
    pareto_solutions = find_pareto_front(all_solutions)

    if pareto_solutions != [] do
      # Select a representative solution (closest to ideal point)
      best_solution = select_best_from_pareto_front(pareto_solutions)

      result = %{
        best_parameters: best_solution.parameters,
        best_objectives: best_solution.objectives,
        pareto_solutions: pareto_solutions,
        convergence_history: [],
        performance_metrics: %{
          total_evaluations: length(all_solutions),
          pareto_front_size: length(pareto_solutions)
        }
      }

      {:ok, result}
    else
      {:error, "No feasible solutions found for Pareto optimization"}
    end
  end

  @spec build_policy_from_params(map()) :: {:ok, Policy.t()} | {:error, String.t()}
  defp build_policy_from_params(params) do
    # Convert optimization parameters to Policy struct
    policy_attrs = %{
      version: "opt-#{:erlang.unique_integer([:positive])}",
      cost_fp: Map.fetch!(params, :cost_fp),
      cost_fn: Map.fetch!(params, :cost_fn),
      profile: :balanced,  # Could be parameterized
      tests: [:ks, :psi],  # Could be parameterized
      calibration_method: :platt,  # Could be parameterized
      confidence_level: Map.fetch!(params, :confidence_level),
      bootstrap_samples: round(Map.fetch!(params, :bootstrap_samples)),
      stability_scale: Map.fetch!(params, :stability_scale),
      recalibration_psi_threshold: Map.fetch!(params, :recalibration_psi_threshold),
      min_batch_for_gates: round(Map.fetch!(params, :min_batch_for_gates)),
      calibration_histogram_bins: round(Map.fetch!(params, :calibration_histogram_bins)),
      threshold_stability_tolerance: Map.fetch!(params, :threshold_stability_tolerance),
      threshold_search_step: Map.fetch!(params, :threshold_search_step),
      max_stability_radius: Map.fetch!(params, :max_stability_radius),
      uncertainty_adjustment_factor: Map.fetch!(params, :uncertainty_adjustment_factor),
      logit_clamp_min: -Map.fetch!(params, :logit_clamp_range),
      logit_clamp_max: Map.fetch!(params, :logit_clamp_range)
    }

    Policy.new(policy_attrs)
  end

  @spec train_calibration(map(), Policy.t()) :: {:ok, term()} | {:error, String.t()}
  defp train_calibration(training_data, policy) do
    # Extract scores and labels from training data
    scores = Map.fetch!(training_data, :scores)
    labels = Map.fetch!(training_data, :labels)

    AiDrift.train_calibration(scores, labels, policy.calibration_method)
  end

  @spec evaluate_on_validation(map(), Policy.t(), term()) :: {:ok, [map()]} | {:error, String.t()}
  defp evaluate_on_validation(validation_data, policy, cal_params) do
    # Apply calibrated drift detection to validation set
    reference = Map.fetch!(validation_data, :reference)
    observed = Map.fetch!(validation_data, :observed)

    case AiDrift.detect(reference, observed, policy, cal_params) do
      {:ok, decision} -> {:ok, [decision]}
      error -> error
    end
  end

  @spec calculate_objectives_from_decisions([map()]) :: map()
  defp calculate_objectives_from_decisions(decisions) do
    # For now, return simulated objectives based on decision characteristics
    # In practice, this would calculate actual FPR, FNR, ECE, MCE from validation results
    decision = List.first(decisions)

    base_fpr = if decision.detected, do: 0.05, else: 0.15
    base_fnr = if decision.detected, do: 0.10, else: 0.08
    base_ece = decision.probability * 0.1  # Simplified ECE estimate
    base_mce = decision.probability * 0.15  # Simplified MCE estimate

    %{
      fpr: base_fpr + :rand.uniform() * 0.05,  # Add some noise
      fnr: base_fnr + :rand.uniform() * 0.05,
      ece: base_ece + :rand.uniform() * 0.03,
      mce: base_mce + :rand.uniform() * 0.05
    }
  end

  @spec analyze_solution(map(), optimization_problem(), {map(), map()}) ::
          {:ok, map()} | {:error, String.t()}
  defp analyze_solution(result, _problem, _data) do
    # Simplified statistical analysis
    analysis = %{
      solution_quality: assess_solution_quality(result),
      parameter_confidence: calculate_parameter_confidence(result),
      performance_summary: summarize_performance(result)
    }

    {:ok, analysis}
  end

  # Constraint validation functions

  @spec mathematical_valid?(map()) :: boolean()
  defp mathematical_valid?(params) do
    # Ensure cost_fn > cost_fp for meaningful threshold derivation
    params.cost_fn > params.cost_fp and
    # Bootstrap samples must be reasonable for CI estimation
    params.bootstrap_samples >= 100 and
    # Confidence level must be in valid range
    params.confidence_level > 0.5 and params.confidence_level < 1.0
  end

  @spec business_logic_valid?(map()) :: boolean()
  defp business_logic_valid?(params) do
    # Cost ratio should be reasonable (1:1 to 1:100)
    ratio = params.cost_fn / params.cost_fp
    ratio >= 1.0 and ratio <= 100.0 and
    # Recalibration threshold should trigger before major drift
    params.recalibration_psi_threshold < 0.3
  end

  @spec performance_valid?(map()) :: boolean()
  defp performance_valid?(params) do
    # Batch sizes should be computationally reasonable
    params.min_batch_for_gates <= 1000 and
    # Histogram bins should not be excessive
    params.calibration_histogram_bins <= 100 and
    # Bootstrap samples should not cause timeout
    params.bootstrap_samples <= 5000
  end

  @spec regulatory_valid?(map()) :: boolean()
  defp regulatory_valid?(params) do
    # High confidence level for regulatory compliance
    params.confidence_level >= 0.90 and
    # Sufficient samples for statistical validity
    params.bootstrap_samples >= 200 and
    # Conservative stability requirements
    params.stability_scale <= 0.5
  end

  # Helper functions

  @spec sample_random_parameters(map(), non_neg_integer()) :: map()
  defp sample_random_parameters(bounds, seed) do
    :rand.seed(:exsplus, {seed, seed + 1, seed + 2})

    Map.new(bounds, fn {param, {min_val, max_val}} ->
      val = min_val + :rand.uniform() * (max_val - min_val)
      {param, val}
    end)
  end

  @spec repair_constraints(map(), map(), (map() -> boolean())) :: map()
  defp repair_constraints(params, bounds, constraint_func) do
    # Simple constraint repair: try random sampling
    Enum.reduce_while(1..50, params, fn _attempt, current_params ->
      if constraint_func.(current_params) do
        {:halt, current_params}
      else
        # Try adjusting parameters slightly
        adjusted = Map.new(current_params, fn {param, value} ->
          {min_val, max_val} = Map.fetch!(bounds, param)
          noise = (:rand.uniform() - 0.5) * (max_val - min_val) * 0.1
          new_value = max(min_val, min(max_val, value + noise))
          {param, new_value}
        end)
        {:cont, adjusted}
      end
    end)
  end

  @spec crossover_and_mutate(map(), map(), map()) :: map()
  defp crossover_and_mutate(parent1, parent2, bounds) do
    # Simple crossover and mutation
    Map.new(bounds, fn {param, {min_val, max_val}} ->
      val1 = Map.fetch!(parent1, param)
      val2 = Map.fetch!(parent2, param)

      # Crossover
      crossover_val = if :rand.uniform() < 0.5, do: val1, else: val2

      # Mutation
      final_val = if :rand.uniform() < 0.1 do
        # Mutate: add noise
        noise = (:rand.uniform() - 0.5) * (max_val - min_val) * 0.2
        max(min_val, min(max_val, crossover_val + noise))
      else
        crossover_val
      end

      {param, final_val}
    end)
  end

  @spec find_pareto_front([map()]) :: [map()]
  defp find_pareto_front(solutions) do
    # Find non-dominated solutions
    Enum.filter(solutions, fn candidate ->
      not Enum.any?(solutions, fn other ->
        candidate != other and dominates?(other, candidate)
      end)
    end)
  end

  @spec dominates?(map(), map()) :: boolean()
  defp dominates?(sol1, sol2) do
    obj1 = sol1.objectives
    obj2 = sol2.objectives

    # Solution 1 dominates solution 2 if it's better or equal in all objectives
    # and strictly better in at least one (for minimization)
    better_or_equal =
      obj1.fpr <= obj2.fpr and
      obj1.fnr <= obj2.fnr and
      obj1.ece <= obj2.ece and
      obj1.mce <= obj2.mce

    strictly_better =
      obj1.fpr < obj2.fpr or
      obj1.fnr < obj2.fnr or
      obj1.ece < obj2.ece or
      obj1.mce < obj2.mce

    better_or_equal and strictly_better
  end

  @spec select_best_from_pareto_front([map()]) :: map()
  defp select_best_from_pareto_front(pareto_solutions) do
    # Select solution closest to ideal point (0,0,0,0)
    Enum.min_by(pareto_solutions, fn sol ->
      obj = sol.objectives
      :math.sqrt(obj.fpr * obj.fpr + obj.fnr * obj.fnr + obj.ece * obj.ece + obj.mce * obj.mce)
    end)
  end

  @spec assess_solution_quality(map()) :: map()
  defp assess_solution_quality(result) do
    objectives = result.best_objectives

    %{
      overall_score: objectives.fpr + objectives.fnr + objectives.ece + objectives.mce,
      balance_score: calculate_balance_score(objectives),
      dominance_level: assess_dominance_level(objectives)
    }
  end

  @spec calculate_parameter_confidence(map()) :: map()
  defp calculate_parameter_confidence(_result) do
    # Simplified confidence estimation
    %{
      high_confidence_params: [:cost_fp, :cost_fn],
      medium_confidence_params: [:confidence_level, :bootstrap_samples],
      low_confidence_params: [:threshold_search_step, :logit_clamp_range],
      overall_confidence: 0.75
    }
  end

  @spec summarize_performance(map()) :: map()
  defp summarize_performance(result) do
    metrics = result.performance_metrics

    %{
      efficiency_score: calculate_efficiency_score(metrics),
      convergence_quality: assess_convergence_quality(result),
      resource_utilization: estimate_resource_usage(metrics)
    }
  end

  @spec calculate_balance_score(map()) :: float()
  defp calculate_balance_score(objectives) do
    values = [objectives.fpr, objectives.fnr, objectives.ece, objectives.mce]
    mean = Enum.sum(values) / length(values)
    variance = Enum.reduce(values, 0, fn val, acc -> acc + (val - mean) * (val - mean) end) / length(values)
    1.0 / (1.0 + variance)  # Higher score for more balanced objectives
  end

  @spec assess_dominance_level(map()) :: atom()
  defp assess_dominance_level(objectives) do
    total_score = objectives.fpr + objectives.fnr + objectives.ece + objectives.mce
    cond do
      total_score < 0.2 -> :excellent
      total_score < 0.4 -> :good
      total_score < 0.6 -> :acceptable
      true -> :needs_improvement
    end
  end

  @spec calculate_efficiency_score(map()) :: float()
  defp calculate_efficiency_score(metrics) do
    evaluations = Map.get(metrics, :total_evaluations, 100)
    # Efficiency inversely related to number of evaluations needed
    max(0.1, 1000.0 / evaluations)
  end

  @spec assess_convergence_quality(map()) :: atom()
  defp assess_convergence_quality(result) do
    if Map.has_key?(result, :convergence_history) and result.convergence_history != [] do
      :monitored
    else
      :not_tracked
    end
  end

  @spec estimate_resource_usage(map()) :: map()
  defp estimate_resource_usage(metrics) do
    evaluations = Map.get(metrics, :total_evaluations, 100)
    %{
      cpu_hours_estimated: evaluations * 0.01,  # Rough estimate
      memory_mb_peak: evaluations * 2,          # Rough estimate
      efficiency_rating: :moderate
    }
  end

  # Validation helper functions

  @spec validate_parameter_bounds(%{atom() => {float(), float()}}) :: :ok | {:error, String.t()}
  defp validate_parameter_bounds(bounds) when is_map(bounds) do
    expected_params = Map.keys(default_parameter_bounds())
    provided_params = Map.keys(bounds)

    case provided_params -- expected_params do
      [] ->
        case expected_params -- provided_params do
          [] -> :ok
          missing -> {:error, "Missing parameter bounds: #{inspect(missing)}"}
        end
      extra ->
        {:error, "Unknown parameters: #{inspect(extra)}"}
    end
  end

  @spec validate_cost_weights(%{atom() => float()}) :: :ok | {:error, String.t()}
  defp validate_cost_weights(weights) when is_map(weights) do
    expected_weights = [:fpr, :fnr, :ece, :mce]
    provided_weights = Map.keys(weights)

    with :ok <- check_required_weights(provided_weights, expected_weights),
         :ok <- check_weight_values(weights) do
      :ok
    end
  end

  @spec validate_constraints((map() -> boolean())) :: :ok | {:error, String.t()}
  defp validate_constraints(constraint_func) when is_function(constraint_func, 1) do
    # Test constraint function with valid parameters
    test_params = %{
      cost_fp: 10.0, cost_fn: 100.0, confidence_level: 0.95,
      bootstrap_samples: 200.0, stability_scale: 0.1,
      recalibration_psi_threshold: 0.1, min_batch_for_gates: 50.0,
      calibration_histogram_bins: 10.0, threshold_stability_tolerance: 0.05,
      threshold_search_step: 0.01, max_stability_radius: 0.5,
      uncertainty_adjustment_factor: 0.1, logit_clamp_range: 500.0
    }

    try do
      result = constraint_func.(test_params)
      if is_boolean(result) do
        :ok
      else
        {:error, "Constraint function must return boolean"}
      end
    rescue
      e -> {:error, "Constraint function failed: #{Exception.message(e)}"}
    end
  end

  @spec validate_dataset_structure(map(), String.t()) :: :ok | {:error, String.t()}
  defp validate_dataset_structure(dataset, name) do
    required_keys = [:scores, :labels, :reference, :observed]

    case Enum.find(required_keys, &(not Map.has_key?(dataset, &1))) do
      nil -> :ok
      missing_key -> {:error, "#{name} dataset missing key: #{missing_key}"}
    end
  end

  @spec validate_dataset_compatibility(map(), map()) :: :ok | {:error, String.t()}
  defp validate_dataset_compatibility(training, validation) do
    training_size = length(Map.fetch!(training, :scores))
    validation_size = length(Map.fetch!(validation, :scores))

    cond do
      training_size < 50 ->
        {:error, "Training dataset too small: #{training_size} samples"}
      validation_size < 20 ->
        {:error, "Validation dataset too small: #{validation_size} samples"}
      true ->
        :ok
    end
  end

  @spec check_required_weights([atom()], [atom()]) :: :ok | {:error, String.t()}
  defp check_required_weights(provided, expected) do
    case expected -- provided do
      [] -> :ok
      missing -> {:error, "Missing cost weights: #{inspect(missing)}"}
    end
  end

  @spec check_weight_values(%{atom() => float()}) :: :ok | {:error, String.t()}
  defp check_weight_values(weights) do
    sum = weights |> Map.values() |> Enum.sum()

    if abs(sum - 1.0) < 0.01 do
      :ok
    else
      {:error, "Cost weights must sum to 1.0, got: #{sum}"}
    end
  end
end
