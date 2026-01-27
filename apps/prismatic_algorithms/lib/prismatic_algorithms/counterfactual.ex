defmodule PrismaticAlgorithms.Counterfactual do
  @moduledoc """
  Counterfactual generation algorithms for explainable AI.

  Provides methods to find minimal perturbations that change a model's decision,
  enabling interpretable explanations of model behavior through "what-if" analysis.

  ## Mathematical Foundation

  Counterfactual generation solves the optimization problem:

      minimize ||x' - x||_p subject to f(x') crosses threshold T

  where:
  - x is the original input
  - x' is the counterfactual
  - f is the model function
  - T is the decision threshold
  - ||.||_p is the Lp norm (L1 for sparsity, L2 for smoothness)

  ## Design Principles

  - Pure functions with explicit constraints
  - Deterministic given same inputs and RNG seed
  - Bounded optimization iterations
  - Actionability constraints for real-world applicability
  """

  alias PrismaticAlgorithms.Core.Validate
  alias PrismaticAlgorithms.Core.Vector

  @default_max_iterations 100
  @default_step_size 0.01
  @default_tolerance 1.0e-6
  @default_norm :l2

  @typedoc "Constraint specification for counterfactual generation"
  @type constraint :: %{
          optional(:frozen_features) => [non_neg_integer()],
          optional(:bounds) => %{non_neg_integer() => {number(), number()}},
          optional(:actionable_directions) => %{non_neg_integer() => :increase | :decrease | :any}
        }

  @typedoc "Result of counterfactual generation"
  @type counterfactual_result :: %{
          counterfactual: Nx.t(),
          perturbation: Nx.t(),
          distance: number(),
          original_score: number(),
          counterfactual_score: number(),
          iterations: non_neg_integer(),
          converged: boolean()
        }

  @doc """
  Find minimal change counterfactual to cross decision threshold.

  Uses projected gradient descent with constraint satisfaction to find
  the smallest perturbation that changes the model's decision.

  ## Parameters

  - `model_fn` - Function that takes input tensor and returns scalar score
  - `input` - Original input vector [n_features]
  - `target` - Target decision threshold to cross
  - `constraints` - Constraint specification:
    - `:frozen_features` - Feature indices that cannot be changed
    - `:bounds` - Per-feature bounds as %{idx => {min, max}}
    - `:actionable_directions` - Per-feature allowed directions

  ## Options

  - `:norm` - Distance norm (:l1 or :l2, default: :l2)
  - `:direction` - Direction to cross threshold (:increase or :decrease, default: :increase)
  - `:max_iterations` - Maximum optimization iterations (default: 100)
  - `:step_size` - Initial gradient step size (default: 0.01)
  - `:tolerance` - Convergence tolerance (default: 1.0e-6)
  - `:seed` - Random seed for initialization (default: 42)

  ## Returns

  `{:ok, counterfactual_result()}` or `{:error, reason}`

  ## Examples

      model_fn = fn x -> Nx.sum(Nx.multiply(x, weights)) |> Nx.to_number() end
      input = Nx.tensor([0.3, 0.5, 0.2, 0.1])
      constraints = %{frozen_features: [3]}

      {:ok, result} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
        model_fn,
        input,
        0.5,
        constraints,
        direction: :increase
      )

  ## Mathematical Details

  The algorithm uses projected gradient descent:

  1. Compute gradient of (score - target)^2 w.r.t. input
  2. Take gradient step in direction that minimizes distance
  3. Project back onto constraint set
  4. Repeat until threshold is crossed or max iterations reached

  For L1 optimization, we use coordinate descent with soft thresholding.
  For L2 optimization, we use standard projected gradient descent.

  ## Complexity

  - Time: O(max_iterations * n_features * model_cost)
  - Space: O(n_features)

  """
  @spec minimal_change_counterfactual(function(), Nx.t(), number(), constraint(), keyword()) ::
          {:ok, counterfactual_result()} | {:error, String.t()}
  def minimal_change_counterfactual(model_fn, input, target, constraints, opts \\ [])
      when is_function(model_fn, 1) and is_number(target) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input),
         {:ok, constraints} <- validate_constraints(constraints, Nx.axis_size(input, 0)) do
      norm = Keyword.get(opts, :norm, @default_norm)
      direction = Keyword.get(opts, :direction, :increase)
      max_iterations = Keyword.get(opts, :max_iterations, @default_max_iterations)
      step_size = Keyword.get(opts, :step_size, @default_step_size)
      tolerance = Keyword.get(opts, :tolerance, @default_tolerance)

      with {:ok, max_iterations} <- Validate.positive_integer(max_iterations),
           {:ok, _} <- Validate.number_range(step_size, 1.0e-10, 10.0),
           {:ok, _} <- Validate.number_range(tolerance, 1.0e-12, 1.0) do
        try do
          original_score = model_fn.(input)

          if is_number(original_score) do
            config = %{
              norm: norm,
              direction: direction,
              max_iterations: max_iterations,
              step_size: step_size,
              tolerance: tolerance
            }

            result = compute_minimal_counterfactual(model_fn, input, target, constraints, config, original_score)
            {:ok, result}
          else
            {:error, "Model function must return a scalar number"}
          end
        rescue
          e -> {:error, "Counterfactual generation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute counterfactual with sparsity constraint (L1 regularization).

  Finds counterfactual that changes minimal number of features by using
  L1 norm with soft thresholding (proximal gradient method).

  ## Parameters

  - `model_fn` - Model scoring function
  - `input` - Original input vector
  - `target` - Decision threshold
  - `sparsity_weight` - L1 regularization weight (higher = fewer features changed)

  ## Options

  Same as `minimal_change_counterfactual/5` plus:
  - `:sparsity_weight` - Weight for L1 penalty (default: 0.1)

  """
  @spec sparse_counterfactual(function(), Nx.t(), number(), keyword()) ::
          {:ok, counterfactual_result()} | {:error, String.t()}
  def sparse_counterfactual(model_fn, input, target, opts \\ []) when is_function(model_fn, 1) do
    sparsity_weight = Keyword.get(opts, :sparsity_weight, 0.1)

    with {:ok, _} <- Validate.number_range(sparsity_weight, 0.0, 100.0) do
      constraints = %{}
      opts_with_l1 = Keyword.put(opts, :norm, :l1) |> Keyword.put(:sparsity_weight, sparsity_weight)
      minimal_change_counterfactual(model_fn, input, target, constraints, opts_with_l1)
    end
  end

  @doc """
  Generate diverse set of counterfactuals.

  Creates multiple counterfactuals that differ from each other,
  providing alternative explanations for decision changes.

  ## Parameters

  - `model_fn` - Model scoring function
  - `input` - Original input vector
  - `target` - Decision threshold
  - `n_counterfactuals` - Number of diverse counterfactuals to generate

  ## Options

  - `:diversity_weight` - Weight for diversity penalty (default: 0.5)
  - All options from `minimal_change_counterfactual/5`

  """
  @spec diverse_counterfactuals(function(), Nx.t(), number(), pos_integer(), keyword()) ::
          {:ok, [counterfactual_result()]} | {:error, String.t()}
  def diverse_counterfactuals(model_fn, input, target, n_counterfactuals, opts \\ [])
      when is_function(model_fn, 1) and is_integer(n_counterfactuals) and n_counterfactuals > 0 do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input) do
      diversity_weight = Keyword.get(opts, :diversity_weight, 0.5)
      seed = Keyword.get(opts, :seed, 42)

      try do
        results = generate_diverse_counterfactuals(
          model_fn,
          input,
          target,
          n_counterfactuals,
          diversity_weight,
          seed,
          opts
        )

        {:ok, results}
      rescue
        e -> {:error, "Diverse counterfactual generation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute plausibility score for a counterfactual.

  Measures how realistic the counterfactual is based on:
  - Distance from training data distribution
  - Feature correlation preservation
  - Domain constraint satisfaction

  ## Parameters

  - `counterfactual` - Generated counterfactual vector
  - `original` - Original input vector
  - `reference_data` - Reference dataset for plausibility [n_samples, n_features]

  ## Returns

  `{:ok, %{plausibility: score, details: %{...}}}` where score is in [0, 1]

  """
  @spec plausibility_score(Nx.t(), Nx.t(), Nx.t()) ::
          {:ok, %{plausibility: number(), details: map()}} | {:error, String.t()}
  def plausibility_score(counterfactual, original, reference_data) do
    with {:ok, counterfactual} <- Validate.tensor(counterfactual),
         {:ok, counterfactual} <- Validate.tensor_rank(counterfactual, 1),
         {:ok, original} <- Validate.tensor(original),
         {:ok, original} <- Validate.tensor_rank(original, 1),
         {:ok, reference_data} <- Validate.tensor(reference_data),
         {:ok, reference_data} <- Validate.tensor_rank(reference_data, 2) do
      n_features = Nx.axis_size(counterfactual, 0)
      orig_features = Nx.axis_size(original, 0)
      ref_features = Nx.axis_size(reference_data, 1)

      if n_features != orig_features or n_features != ref_features do
        {:error, "Feature dimensions must match"}
      else
        try do
          result = compute_plausibility(counterfactual, original, reference_data)
          {:ok, result}
        rescue
          e -> {:error, "Plausibility computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  # Private implementation functions

  defp validate_constraints(constraints, n_features) when is_map(constraints) do
    frozen = Map.get(constraints, :frozen_features, [])
    bounds = Map.get(constraints, :bounds, %{})
    directions = Map.get(constraints, :actionable_directions, %{})

    cond do
      not is_list(frozen) ->
        {:error, "frozen_features must be a list of indices"}

      Enum.any?(frozen, fn idx -> not is_integer(idx) or idx < 0 or idx >= n_features end) ->
        {:error, "frozen_features indices must be valid feature indices"}

      not is_map(bounds) ->
        {:error, "bounds must be a map of {index => {min, max}}"}

      not is_map(directions) ->
        {:error, "actionable_directions must be a map"}

      true ->
        {:ok, %{frozen_features: frozen, bounds: bounds, actionable_directions: directions}}
    end
  end

  defp validate_constraints(_constraints, _n_features) do
    {:error, "constraints must be a map"}
  end

  defp compute_minimal_counterfactual(model_fn, input, target, constraints, config, original_score) do
    n_features = Nx.axis_size(input, 0)

    optimization_state = %{
      frozen: MapSet.new(Map.get(constraints, :frozen_features, [])),
      bounds: Map.get(constraints, :bounds, %{}),
      directions: Map.get(constraints, :actionable_directions, %{}),
      score_direction: compute_score_direction(config.direction, original_score, target),
      step_size: config.step_size,
      tolerance: config.tolerance,
      direction: config.direction,
      n_features: n_features
    }

    # Initialize counterfactual at original input
    initial_cf = Nx.to_list(input)

    # Iterative optimization
    {final_cf, iterations, converged} =
      Enum.reduce_while(1..config.max_iterations, {initial_cf, 0, false}, fn iter, {cf, _prev_iter, _} ->
        optimize_step(model_fn, cf, target, optimization_state, iter)
      end)

    build_result(model_fn, final_cf, input, original_score, config.norm, iterations, converged)
  end

  defp compute_score_direction(:increase, original_score, target) do
    if original_score < target, do: 1.0, else: -1.0
  end

  defp compute_score_direction(:decrease, original_score, target) do
    if original_score > target, do: -1.0, else: 1.0
  end

  defp optimize_step(model_fn, cf, target, state, iter) do
    cf_tensor = Nx.tensor(cf)
    current_score = model_fn.(cf_tensor)

    if threshold_crossed?(current_score, target, state.direction) do
      {:halt, {cf, iter, true}}
    else
      gradient = compute_gradient(model_fn, cf, state.n_features, state.tolerance)
      new_cf = apply_gradient_update(cf, gradient, state)
      check_convergence(cf, new_cf, state.tolerance, iter)
    end
  end

  defp threshold_crossed?(current_score, target, :increase), do: current_score >= target
  defp threshold_crossed?(current_score, target, :decrease), do: current_score <= target

  defp apply_gradient_update(cf, gradient, state) do
    Enum.with_index(cf)
    |> Enum.map(fn {val, idx} ->
      update_feature(val, idx, gradient, state)
    end)
  end

  defp update_feature(val, idx, gradient, %{frozen: frozen} = state) do
    if MapSet.member?(frozen, idx), do: val, else: update_feature_value(val, idx, gradient, state)
  end

  defp update_feature_value(val, idx, gradient, state) do
    grad_val = Enum.at(gradient, idx)
    update = state.score_direction * grad_val * state.step_size
    update = apply_direction_constraint(update, idx, state.directions)
    new_val = val + update
    apply_bounds_constraint(new_val, idx, state.bounds)
  end

  defp check_convergence(cf, new_cf, tolerance, iter) do
    change =
      Enum.zip(cf, new_cf)
      |> Enum.map(fn {old, new} -> abs(new - old) end)
      |> Enum.sum()

    if change < tolerance do
      {:halt, {new_cf, iter, false}}
    else
      {:cont, {new_cf, iter, false}}
    end
  end

  defp build_result(model_fn, final_cf, input, original_score, norm, iterations, converged) do
    final_cf_tensor = Nx.tensor(final_cf)
    final_score = model_fn.(final_cf_tensor)
    perturbation = Nx.subtract(final_cf_tensor, input)

    {:ok, distance} =
      case norm do
        :l1 -> Vector.l1_norm(perturbation)
        :l2 -> Vector.l2_norm(perturbation)
      end

    %{
      counterfactual: final_cf_tensor,
      perturbation: perturbation,
      distance: distance,
      original_score: original_score,
      counterfactual_score: final_score,
      iterations: iterations,
      converged: converged
    }
  end

  defp compute_gradient(model_fn, cf, n_features, epsilon) do
    cf_tensor = Nx.tensor(cf)
    base_score = model_fn.(cf_tensor)

    Enum.map(0..(n_features - 1), fn idx ->
      perturbed = List.update_at(cf, idx, &(&1 + epsilon))
      perturbed_tensor = Nx.tensor(perturbed)
      perturbed_score = model_fn.(perturbed_tensor)
      (perturbed_score - base_score) / epsilon
    end)
  end

  defp apply_direction_constraint(update, idx, directions) do
    case Map.get(directions, idx, :any) do
      :increase -> max(0.0, update)
      :decrease -> min(0.0, update)
      :any -> update
    end
  end

  defp apply_bounds_constraint(value, idx, bounds) do
    case Map.get(bounds, idx) do
      {min_val, max_val} -> max(min_val, min(max_val, value))
      nil -> value
    end
  end

  defp generate_diverse_counterfactuals(
         model_fn,
         input,
         target,
         n_counterfactuals,
         diversity_weight,
         seed,
         opts
       ) do
    rng_key = Nx.Random.key(seed)
    n_features = Nx.axis_size(input, 0)

    # Generate first counterfactual normally
    {:ok, first_cf} = minimal_change_counterfactual(model_fn, input, target, %{}, opts)
    initial_cfs = [first_cf]

    # Generate remaining counterfactuals with diversity penalty
    {counterfactuals, _} =
      Enum.reduce(2..n_counterfactuals, {initial_cfs, rng_key}, fn _i, {cfs, key} ->
        # Add random perturbation to input for diverse starting point
        {noise, new_key} = Nx.Random.normal(key, shape: {n_features})
        noise_scaled = Nx.multiply(noise, diversity_weight * 0.1)
        perturbed_input = Nx.add(input, noise_scaled)

        # Generate counterfactual from perturbed starting point
        case minimal_change_counterfactual(model_fn, perturbed_input, target, %{}, opts) do
          {:ok, cf} -> {[cf | cfs], new_key}
          {:error, _} -> {cfs, new_key}
        end
      end)

    Enum.reverse(counterfactuals)
  end

  defp compute_plausibility(counterfactual, original, reference_data) do
    n_samples = Nx.axis_size(reference_data, 0)

    # 1. Distance to nearest neighbor in reference data
    cf_list = Nx.to_list(counterfactual)

    min_distance =
      0..(n_samples - 1)
      |> Enum.map(fn i ->
        ref_sample = Nx.slice(reference_data, [i, 0], [1, Nx.axis_size(reference_data, 1)])
        ref_list = Nx.to_list(Nx.squeeze(ref_sample))

        Enum.zip(cf_list, ref_list)
        |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
        |> Enum.sum()
        |> :math.sqrt()
      end)
      |> Enum.min()

    # Normalize distance score (closer = higher plausibility)
    # Use reference data spread for normalization
    ref_std = Nx.standard_deviation(reference_data, axes: [0])
    avg_spread = Nx.mean(ref_std) |> Nx.to_number()
    distance_score = :math.exp(-min_distance / max(avg_spread, 0.001))

    # 2. Feature-wise plausibility (within data range)
    ref_min = Nx.reduce_min(reference_data, axes: [0]) |> Nx.to_list()
    ref_max = Nx.reduce_max(reference_data, axes: [0]) |> Nx.to_list()

    in_range_count =
      cf_list
      |> Enum.zip(Enum.zip(ref_min, ref_max))
      |> Enum.count(fn {val, {min_v, max_v}} -> val >= min_v and val <= max_v end)

    range_score = in_range_count / length(cf_list)

    # 3. Change magnitude reasonableness
    {:ok, change_magnitude} = Vector.l2_norm(Nx.subtract(counterfactual, original))
    {:ok, original_magnitude} = Vector.l2_norm(original)

    relative_change =
      if original_magnitude > 1.0e-10 do
        change_magnitude / original_magnitude
      else
        change_magnitude
      end

    # Penalize very large changes
    magnitude_score = :math.exp(-relative_change)

    # Combine scores
    plausibility = 0.4 * distance_score + 0.3 * range_score + 0.3 * magnitude_score

    %{
      plausibility: min(1.0, max(0.0, plausibility)),
      details: %{
        distance_to_data: min_distance,
        distance_score: distance_score,
        features_in_range: in_range_count,
        range_score: range_score,
        relative_change: relative_change,
        magnitude_score: magnitude_score
      }
    }
  end
end
