defmodule PrismaticAlgorithms.Attribution do
  @moduledoc """
  Feature attribution algorithms for model interpretability.

  Provides methods for understanding how individual features contribute
  to model predictions, essential for explainable AI applications.

  ## Mathematical Foundation

  Feature attribution assigns importance scores to input features,
  answering "how much does each feature contribute to the prediction?"

  Key methods:
  - **Leave-One-Out (LOO)**: Measures importance by feature ablation
  - **Additive Attribution**: Linear decomposition of prediction
  - **Permutation Importance**: Measures importance by shuffling features
  - **Gradient-based**: Uses model gradients for attribution

  ## Design Principles

  - Pure functions with explicit model function parameters
  - Deterministic given same inputs and RNG seed
  - Handles both classification and regression models
  - Supports custom baseline specifications
  """

  alias PrismaticAlgorithms.Core.Validate

  @default_baseline :zero
  @default_n_permutations 100

  @typedoc "Attribution result with feature importance scores"
  @type attribution_result :: %{
          attributions: Nx.t(),
          baseline_prediction: number(),
          sum_of_attributions: number(),
          completeness_error: number()
        }

  @typedoc "LOO attribution result"
  @type loo_result :: %{
          attributions: Nx.t(),
          original_prediction: number(),
          ablated_predictions: Nx.t(),
          most_important_features: [non_neg_integer()]
        }

  @typedoc "Permutation importance result"
  @type permutation_result :: %{
          importances: Nx.t(),
          importance_std: Nx.t(),
          rankings: [non_neg_integer()]
        }

  @doc """
  Compute leave-one-out feature attribution.

  Measures feature importance by removing each feature one at a time
  and observing the change in model prediction.

  ## Parameters

  - `model_fn` - Function that takes input tensor and returns scalar prediction
  - `input` - Input vector for attribution [n_features]

  ## Options

  - `:baseline` - Baseline value for ablated features
    - `:zero` - Replace with 0 (default)
    - `:mean` - Replace with feature mean (requires `:reference_data`)
    - `{:value, v}` - Replace with specific value v
  - `:reference_data` - Reference dataset for mean baseline [n_samples, n_features]

  ## Returns

  `{:ok, loo_result()}` containing:
  - `:attributions` - Importance score for each feature (original - ablated)
  - `:original_prediction` - Prediction on original input
  - `:ablated_predictions` - Prediction with each feature ablated
  - `:most_important_features` - Indices sorted by importance

  ## Examples

      model_fn = fn x -> Nx.sum(Nx.multiply(x, weights)) |> Nx.to_number() end
      input = Nx.tensor([0.5, 0.3, 0.8, 0.2])

      {:ok, result} = PrismaticAlgorithms.Attribution.leave_one_out_attribution(model_fn, input)
      # %{
      #   attributions: #Nx.Tensor<[0.15, 0.09, 0.24, 0.06]>,
      #   original_prediction: 0.54,
      #   ...
      # }

  ## Mathematical Details

  LOO attribution for feature i is computed as:

      A_i = f(x) - f(x_{-i})

  where x_{-i} is x with feature i set to baseline value.

  Properties:
  - Positive attribution: feature increases prediction
  - Negative attribution: feature decreases prediction
  - Magnitude indicates importance
  - Does not satisfy efficiency (sum may not equal prediction)

  ## Complexity

  - Time: O(n_features * model_cost)
  - Space: O(n_features)

  """
  @spec leave_one_out_attribution(function(), Nx.t(), keyword()) ::
          {:ok, loo_result()} | {:error, String.t()}
  def leave_one_out_attribution(model_fn, input, opts \\ []) when is_function(model_fn, 1) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input) do
      baseline = Keyword.get(opts, :baseline, @default_baseline)
      reference_data = Keyword.get(opts, :reference_data)

      try do
        result = compute_loo_attribution(model_fn, input, baseline, reference_data)
        {:ok, result}
      rescue
        e -> {:error, "LOO attribution failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute additive (linear) feature attribution.

  Decomposes the prediction as a weighted sum of feature contributions.

  ## Parameters

  - `features` - Feature values [n_features]
  - `weights` - Feature weights/coefficients [n_features]

  ## Options

  - `:intercept` - Model intercept/bias term (default: 0.0)

  ## Returns

  `{:ok, attribution_result()}` containing:
  - `:attributions` - Per-feature contributions (feature * weight)
  - `:baseline_prediction` - Prediction when all features are zero (intercept)
  - `:sum_of_attributions` - Sum of all attributions
  - `:completeness_error` - Should be 0 for linear models

  ## Examples

      features = Nx.tensor([0.5, 0.3, 0.8])
      weights = Nx.tensor([0.4, 0.2, 0.3])

      {:ok, result} = PrismaticAlgorithms.Attribution.additive_attribution(
        features,
        weights,
        intercept: 0.1
      )
      # %{
      #   attributions: #Nx.Tensor<[0.2, 0.06, 0.24]>,
      #   baseline_prediction: 0.1,
      #   sum_of_attributions: 0.5,
      #   completeness_error: 0.0
      # }

  ## Mathematical Details

  For a linear model f(x) = w^T x + b, the attribution for feature i is:

      A_i = w_i * x_i

  This satisfies the completeness property:

      sum(A_i) = f(x) - f(0) = f(x) - b

  """
  @spec additive_attribution(Nx.t(), Nx.t(), keyword()) ::
          {:ok, attribution_result()} | {:error, String.t()}
  def additive_attribution(features, weights, opts \\ []) do
    with {:ok, features} <- Validate.tensor(features),
         {:ok, features} <- Validate.tensor_rank(features, 1),
         {:ok, features} <- Validate.tensor_finite(features),
         {:ok, weights} <- Validate.tensor(weights),
         {:ok, weights} <- Validate.tensor_rank(weights, 1),
         {:ok, weights} <- Validate.tensor_finite(weights) do
      if Nx.axis_size(features, 0) != Nx.axis_size(weights, 0) do
        {:error, "Features and weights must have same dimension"}
      else
        intercept = Keyword.get(opts, :intercept, 0.0)

        try do
          result = compute_additive_attribution(features, weights, intercept)
          {:ok, result}
        rescue
          e -> {:error, "Additive attribution failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute permutation feature importance.

  Measures feature importance by shuffling each feature and observing
  the decrease in model performance.

  ## Parameters

  - `model_fn` - Model prediction function
  - `inputs` - Input data [n_samples, n_features]
  - `targets` - True target values [n_samples]

  ## Options

  - `:n_permutations` - Number of permutation iterations (default: 100)
  - `:metric` - Performance metric (:mse, :mae, :accuracy, default: :mse)
  - `:seed` - Random seed for reproducibility (default: 42)

  ## Returns

  `{:ok, permutation_result()}` containing:
  - `:importances` - Mean importance for each feature
  - `:importance_std` - Standard deviation of importance
  - `:rankings` - Feature indices sorted by importance (most important first)

  ## Examples

      model_fn = fn x -> predict(model, x) end
      inputs = Nx.tensor([[0.1, 0.2], [0.3, 0.4], [0.5, 0.6]])
      targets = Nx.tensor([0, 1, 1])

      {:ok, result} = PrismaticAlgorithms.Attribution.permutation_importance(
        model_fn,
        inputs,
        targets,
        n_permutations: 50
      )

  ## Mathematical Details

  Permutation importance for feature i is:

      I_i = performance_original - mean(performance_permuted_i)

  where performance_permuted_i is computed over random shuffles of feature i.

  Properties:
  - Positive importance: shuffling hurts performance (feature is useful)
  - Zero importance: feature is not used by model
  - Negative importance: feature may be misleading (rare)

  """
  @spec permutation_importance(function(), Nx.t(), Nx.t(), keyword()) ::
          {:ok, permutation_result()} | {:error, String.t()}
  def permutation_importance(model_fn, inputs, targets, opts \\ []) when is_function(model_fn, 1) do
    with {:ok, inputs} <- Validate.tensor(inputs),
         {:ok, inputs} <- Validate.tensor_rank(inputs, 2),
         {:ok, inputs} <- Validate.tensor_finite(inputs),
         {:ok, targets} <- Validate.tensor(targets),
         {:ok, targets} <- Validate.tensor_rank(targets, 1),
         {:ok, targets} <- Validate.tensor_finite(targets) do
      n_samples = Nx.axis_size(inputs, 0)
      n_targets = Nx.axis_size(targets, 0)

      if n_samples != n_targets do
        {:error, "Number of input samples must match number of targets"}
      else
        n_permutations = Keyword.get(opts, :n_permutations, @default_n_permutations)
        metric = Keyword.get(opts, :metric, :mse)
        seed = Keyword.get(opts, :seed, 42)

        with {:ok, n_permutations} <- Validate.positive_integer(n_permutations) do
          try do
            result = compute_permutation_importance(model_fn, inputs, targets, n_permutations, metric, seed)
            {:ok, result}
          rescue
            e -> {:error, "Permutation importance failed: #{Exception.message(e)}"}
          end
        end
      end
    end
  end

  @doc """
  Compute gradient-based feature attribution (saliency).

  Uses finite differences to approximate gradients of the model
  with respect to input features.

  ## Parameters

  - `model_fn` - Model prediction function
  - `input` - Input vector [n_features]

  ## Options

  - `:epsilon` - Step size for finite differences (default: 1e-5)
  - `:method` - Gradient method (:forward, :central, default: :central)
  - `:multiply_by_input` - Whether to multiply gradient by input (default: false)

  ## Returns

  `{:ok, %{gradients: Nx.t(), attributions: Nx.t()}}`

  ## Mathematical Details

  The gradient attribution (saliency) is:

      S_i = dF/dx_i

  If `:multiply_by_input` is true, we compute gradient * input:

      A_i = x_i * dF/dx_i

  This is related to integrated gradients with a zero baseline.

  """
  @spec gradient_attribution(function(), Nx.t(), keyword()) ::
          {:ok, %{gradients: Nx.t(), attributions: Nx.t()}} | {:error, String.t()}
  def gradient_attribution(model_fn, input, opts \\ []) when is_function(model_fn, 1) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input) do
      epsilon = Keyword.get(opts, :epsilon, 1.0e-5)
      method = Keyword.get(opts, :method, :central)
      multiply_by_input = Keyword.get(opts, :multiply_by_input, false)

      try do
        result = compute_gradient_attribution(model_fn, input, epsilon, method, multiply_by_input)
        {:ok, result}
      rescue
        e -> {:error, "Gradient attribution failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute integrated gradients attribution.

  Computes attribution by integrating gradients along a path from
  baseline to input.

  ## Parameters

  - `model_fn` - Model prediction function
  - `input` - Input vector [n_features]
  - `baseline` - Baseline input (default: zeros)

  ## Options

  - `:n_steps` - Number of integration steps (default: 50)
  - `:epsilon` - Gradient computation step size (default: 1e-5)

  ## Returns

  `{:ok, %{attributions: Nx.t(), convergence_delta: number()}}`

  ## Mathematical Details

  Integrated gradients for feature i:

      IG_i = (x_i - x'_i) * integral_0^1 (dF/dx_i at x' + t*(x - x')) dt

  where x' is the baseline.

  Properties:
  - Satisfies completeness: sum(IG_i) = f(x) - f(x')
  - Satisfies sensitivity: if feature i changes prediction, IG_i != 0
  - Implementation invariance across functionally equivalent models

  """
  @spec integrated_gradients(function(), Nx.t(), Nx.t() | nil, keyword()) ::
          {:ok, %{attributions: Nx.t(), convergence_delta: number()}} | {:error, String.t()}
  def integrated_gradients(model_fn, input, baseline \\ nil, opts \\ [])
      when is_function(model_fn, 1) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input) do
      n_features = Nx.axis_size(input, 0)

      # Use zero baseline if not provided
      baseline_tensor =
        case baseline do
          nil -> Nx.broadcast(0.0, {n_features})
          b -> b
        end

      with {:ok, baseline_tensor} <- Validate.tensor(baseline_tensor),
           {:ok, baseline_tensor} <- Validate.tensor_rank(baseline_tensor, 1) do
        if Nx.axis_size(baseline_tensor, 0) != n_features do
          {:error, "Baseline must have same dimension as input"}
        else
          n_steps = Keyword.get(opts, :n_steps, 50)
          epsilon = Keyword.get(opts, :epsilon, 1.0e-5)

          with {:ok, n_steps} <- Validate.positive_integer(n_steps) do
            try do
              result = compute_integrated_gradients(model_fn, input, baseline_tensor, n_steps, epsilon)
              {:ok, result}
            rescue
              e -> {:error, "Integrated gradients failed: #{Exception.message(e)}"}
            end
          end
        end
      end
    end
  end

  @doc """
  Compute SHAP-style attribution using sampling.

  Approximates Shapley values using random coalition sampling.

  ## Parameters

  - `model_fn` - Model prediction function
  - `input` - Input vector [n_features]
  - `reference_data` - Reference dataset for marginalizing features [n_samples, n_features]

  ## Options

  - `:n_samples` - Number of coalition samples (default: 1000)
  - `:seed` - Random seed for reproducibility (default: 42)

  ## Returns

  `{:ok, %{attributions: Nx.t(), baseline_value: number()}}`

  """
  @spec shapley_sampling(function(), Nx.t(), Nx.t(), keyword()) ::
          {:ok, %{attributions: Nx.t(), baseline_value: number()}} | {:error, String.t()}
  def shapley_sampling(model_fn, input, reference_data, opts \\ [])
      when is_function(model_fn, 1) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_rank(input, 1),
         {:ok, input} <- Validate.tensor_finite(input),
         {:ok, reference_data} <- Validate.tensor(reference_data),
         {:ok, reference_data} <- Validate.tensor_rank(reference_data, 2) do
      n_features = Nx.axis_size(input, 0)
      ref_features = Nx.axis_size(reference_data, 1)

      if n_features != ref_features do
        {:error, "Input and reference data must have same number of features"}
      else
        n_samples = Keyword.get(opts, :n_samples, 1000)
        seed = Keyword.get(opts, :seed, 42)

        with {:ok, n_samples} <- Validate.positive_integer(n_samples) do
          try do
            result = compute_shapley_sampling(model_fn, input, reference_data, n_samples, seed)
            {:ok, result}
          rescue
            e -> {:error, "Shapley sampling failed: #{Exception.message(e)}"}
          end
        end
      end
    end
  end

  @doc """
  Normalize attributions to sum to a target value.

  Useful for ensuring completeness property after approximation.

  ## Parameters

  - `attributions` - Raw attribution values [n_features]
  - `target_sum` - Desired sum of attributions

  ## Returns

  `{:ok, normalized_attributions}`

  """
  @spec normalize_attributions(Nx.t(), number()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def normalize_attributions(attributions, target_sum) when is_number(target_sum) do
    with {:ok, attributions} <- Validate.tensor(attributions),
         {:ok, attributions} <- Validate.tensor_finite(attributions) do
      try do
        current_sum = Nx.sum(attributions) |> Nx.to_number()

        normalized =
          if abs(current_sum) > 1.0e-10 do
            Nx.multiply(attributions, target_sum / current_sum)
          else
            # If sum is zero, distribute target equally
            n_features = Nx.axis_size(attributions, 0)
            Nx.broadcast(target_sum / n_features, Nx.shape(attributions))
          end

        {:ok, normalized}
      rescue
        e -> {:error, "Attribution normalization failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp compute_loo_attribution(model_fn, input, baseline, reference_data) do
    n_features = Nx.axis_size(input, 0)
    input_list = Nx.to_list(input)

    # Compute baseline values for each feature
    baseline_values =
      case baseline do
        :zero ->
          List.duplicate(0.0, n_features)

        :mean when reference_data != nil ->
          0..(n_features - 1)
          |> Enum.map(fn j ->
            column = Nx.slice(reference_data, [0, j], [Nx.axis_size(reference_data, 0), 1])
            Nx.mean(column) |> Nx.to_number()
          end)

        :mean ->
          List.duplicate(0.0, n_features)

        {:value, v} ->
          List.duplicate(v, n_features)
      end

    # Get original prediction
    original_prediction = model_fn.(input)

    # Compute ablated predictions
    ablated_predictions =
      0..(n_features - 1)
      |> Enum.map(fn i ->
        ablated = List.replace_at(input_list, i, Enum.at(baseline_values, i))
        model_fn.(Nx.tensor(ablated))
      end)

    # Compute attributions (importance = original - ablated)
    attributions =
      ablated_predictions
      |> Enum.map(&(original_prediction - &1))

    # Find most important features
    most_important =
      attributions
      |> Enum.with_index()
      |> Enum.sort_by(fn {attr, _idx} -> -abs(attr) end)
      |> Enum.map(fn {_attr, idx} -> idx end)

    %{
      attributions: Nx.tensor(attributions),
      original_prediction: original_prediction,
      ablated_predictions: Nx.tensor(ablated_predictions),
      most_important_features: most_important
    }
  end

  defp compute_additive_attribution(features, weights, intercept) do
    # Compute per-feature contributions
    attributions = Nx.multiply(features, weights)

    sum_of_attributions = Nx.sum(attributions) |> Nx.to_number()

    # For linear models, baseline prediction is the intercept
    baseline_prediction = intercept

    # Full prediction
    full_prediction = sum_of_attributions + intercept

    # Completeness error (should be 0 for linear models)
    completeness_error = abs(full_prediction - (baseline_prediction + sum_of_attributions))

    %{
      attributions: attributions,
      baseline_prediction: baseline_prediction,
      sum_of_attributions: sum_of_attributions,
      completeness_error: completeness_error
    }
  end

  defp compute_permutation_importance(model_fn, inputs, targets, n_permutations, metric, seed) do
    n_samples = Nx.axis_size(inputs, 0)
    n_features = Nx.axis_size(inputs, 1)
    rng_key = Nx.Random.key(seed)

    # Compute original performance
    original_predictions = compute_all_predictions(model_fn, inputs, n_samples, n_features)
    targets_list = Nx.to_list(targets)
    original_preds_list = Nx.to_list(original_predictions)
    original_performance = compute_metric(original_preds_list, targets_list, metric)

    # Pre-extract inputs list once
    inputs_list = extract_inputs_list(inputs, n_samples, n_features)

    # Config struct to reduce arity
    perm_config = %{
      n_samples: n_samples,
      n_permutations: n_permutations,
      targets_list: targets_list,
      metric: metric,
      original_performance: original_performance
    }

    # For each feature, compute importance
    {importance_means, importance_stds, _} =
      Enum.reduce(0..(n_features - 1), {[], [], rng_key}, fn feature_idx, {means, stds, key} ->
        compute_feature_importance(model_fn, inputs_list, feature_idx, perm_config, key, means, stds)
      end)

    build_importance_result(importance_means, importance_stds)
  end

  defp compute_all_predictions(model_fn, inputs, n_samples, n_features) do
    0..(n_samples - 1)
    |> Enum.map(fn i ->
      row = Nx.slice(inputs, [i, 0], [1, n_features])
      model_fn.(Nx.squeeze(row))
    end)
    |> Nx.tensor()
  end

  defp extract_inputs_list(inputs, n_samples, n_features) do
    0..(n_samples - 1)
    |> Enum.map(fn i ->
      row = Nx.slice(inputs, [i, 0], [1, n_features])
      Nx.to_list(Nx.squeeze(row))
    end)
  end

  defp compute_feature_importance(model_fn, inputs_list, feature_idx, perm_config, key, means, stds) do
    {perm_performances, new_key} =
      Enum.map_reduce(1..perm_config.n_permutations, key, fn _perm_idx, k ->
        run_single_permutation(model_fn, inputs_list, feature_idx, perm_config, k)
      end)

    importances = Enum.map(perm_performances, &(perm_config.original_performance - &1))
    mean_importance = Enum.sum(importances) / length(importances)
    std_importance = compute_std(importances, mean_importance)

    {[mean_importance | means], [std_importance | stds], new_key}
  end

  defp run_single_permutation(model_fn, inputs_list, feature_idx, perm_config, k) do
    {shuffled_tensor, k2} = Nx.Random.shuffle(k, Nx.iota({perm_config.n_samples}))
    shuffled_indices_list = Nx.to_list(shuffled_tensor)

    feature_values = Enum.map(inputs_list, &Enum.at(&1, feature_idx))
    shuffled_feature = Enum.map(shuffled_indices_list, &Enum.at(feature_values, &1))

    permuted_preds =
      inputs_list
      |> Enum.with_index()
      |> Enum.map(fn {row, i} ->
        permuted_row = List.replace_at(row, feature_idx, Enum.at(shuffled_feature, i))
        model_fn.(Nx.tensor(permuted_row))
      end)

    perm_perf = compute_metric(permuted_preds, perm_config.targets_list, perm_config.metric)
    {perm_perf, k2}
  end

  defp build_importance_result(importance_means, importance_stds) do
    means = Enum.reverse(importance_means)
    stds = Enum.reverse(importance_stds)

    rankings =
      means
      |> Enum.with_index()
      |> Enum.sort_by(fn {imp, _idx} -> -imp end)
      |> Enum.map(fn {_imp, idx} -> idx end)

    %{
      importances: Nx.tensor(means),
      importance_std: Nx.tensor(stds),
      rankings: rankings
    }
  end

  defp compute_metric(predictions, targets, metric) do
    case metric do
      :mse ->
        Enum.zip(predictions, targets)
        |> Enum.map(fn {p, t} -> (p - t) * (p - t) end)
        |> then(fn errors -> Enum.sum(errors) / length(errors) end)

      :mae ->
        Enum.zip(predictions, targets)
        |> Enum.map(fn {p, t} -> abs(p - t) end)
        |> then(fn errors -> Enum.sum(errors) / length(errors) end)

      :accuracy ->
        Enum.zip(predictions, targets)
        |> Enum.count(fn {p, t} ->
          # Round prediction for classification
          round(p) == round(t)
        end)
        |> then(&(&1 / length(predictions)))
    end
  end

  defp compute_std(values, mean) do
    variance =
      values
      |> Enum.map(&((&1 - mean) * (&1 - mean)))
      |> Enum.sum()
      |> then(&(&1 / max(1, length(values) - 1)))

    :math.sqrt(variance)
  end

  defp compute_gradient_attribution(model_fn, input, epsilon, method, multiply_by_input) do
    n_features = Nx.axis_size(input, 0)
    input_list = Nx.to_list(input)

    gradients =
      0..(n_features - 1)
      |> Enum.map(fn i ->
        case method do
          :forward ->
            perturbed = List.update_at(input_list, i, &(&1 + epsilon))
            f_original = model_fn.(input)
            f_perturbed = model_fn.(Nx.tensor(perturbed))
            (f_perturbed - f_original) / epsilon

          :central ->
            forward = List.update_at(input_list, i, &(&1 + epsilon))
            backward = List.update_at(input_list, i, &(&1 - epsilon))
            f_forward = model_fn.(Nx.tensor(forward))
            f_backward = model_fn.(Nx.tensor(backward))
            (f_forward - f_backward) / (2 * epsilon)
        end
      end)

    gradients_tensor = Nx.tensor(gradients)

    attributions =
      if multiply_by_input do
        Nx.multiply(gradients_tensor, input)
      else
        gradients_tensor
      end

    %{
      gradients: gradients_tensor,
      attributions: attributions
    }
  end

  defp compute_integrated_gradients(model_fn, input, baseline, n_steps, epsilon) do
    n_features = Nx.axis_size(input, 0)
    input_list = Nx.to_list(input)
    baseline_list = Nx.to_list(baseline)

    # Compute difference
    diff = Enum.zip(input_list, baseline_list) |> Enum.map(fn {x, b} -> x - b end)

    # Integrate gradients along path
    integrated_grads =
      Enum.map(0..(n_features - 1), fn feature_idx ->
        gradient_sum = integrate_feature_gradient(model_fn, baseline_list, diff, feature_idx, n_steps, epsilon)
        avg_gradient = gradient_sum / (n_steps + 1)
        avg_gradient * Enum.at(diff, feature_idx)
      end)

    attributions = Nx.tensor(integrated_grads)

    # Compute convergence delta
    convergence_delta = compute_convergence_delta(model_fn, input, baseline, attributions)

    %{
      attributions: attributions,
      convergence_delta: convergence_delta
    }
  end

  defp integrate_feature_gradient(model_fn, baseline_list, diff, feature_idx, n_steps, epsilon) do
    Enum.map(0..n_steps, fn step ->
      alpha = step / n_steps
      interp = interpolate_point(baseline_list, diff, alpha)
      compute_central_diff_gradient(model_fn, interp, feature_idx, epsilon)
    end)
    |> Enum.sum()
  end

  defp interpolate_point(baseline_list, diff, alpha) do
    Enum.zip(baseline_list, diff)
    |> Enum.map(fn {b, d} -> b + alpha * d end)
  end

  defp compute_central_diff_gradient(model_fn, interp, feature_idx, epsilon) do
    forward = List.update_at(interp, feature_idx, &(&1 + epsilon))
    backward = List.update_at(interp, feature_idx, &(&1 - epsilon))
    f_forward = model_fn.(Nx.tensor(forward))
    f_backward = model_fn.(Nx.tensor(backward))
    (f_forward - f_backward) / (2 * epsilon)
  end

  defp compute_convergence_delta(model_fn, input, baseline, attributions) do
    f_input = model_fn.(input)
    f_baseline = model_fn.(baseline)
    expected_diff = f_input - f_baseline
    actual_sum = Nx.sum(attributions) |> Nx.to_number()
    abs(expected_diff - actual_sum)
  end

  defp compute_shapley_sampling(model_fn, input, reference_data, n_samples, seed) do
    n_features = Nx.axis_size(input, 0)
    n_ref_samples = Nx.axis_size(reference_data, 0)
    input_list = Nx.to_list(input)

    rng_key = Nx.Random.key(seed)

    # Compute baseline value (average prediction on reference data)
    baseline_value =
      0..(n_ref_samples - 1)
      |> Enum.map(fn i ->
        row = Nx.slice(reference_data, [i, 0], [1, n_features])
        model_fn.(Nx.squeeze(row))
      end)
      |> Enum.sum()
      |> then(&(&1 / n_ref_samples))

    # Sample coalitions and compute marginal contributions
    {attribution_sums, _} =
      Enum.reduce(1..n_samples, {List.duplicate(0.0, n_features), rng_key}, fn _sample, {sums, key} ->
        # Random permutation
        {perm_tensor, key2} = Nx.Random.shuffle(key, Nx.iota({n_features}))
        perm_list = Nx.to_list(perm_tensor)

        # Random reference sample for marginalization
        {ref_idx_tensor, key3} = Nx.Random.randint(key2, 0, n_ref_samples, shape: {})
        ref_idx = Nx.to_number(ref_idx_tensor)
        ref_row = Nx.slice(reference_data, [ref_idx, 0], [1, n_features])
        ref_list = Nx.to_list(Nx.squeeze(ref_row))

        # Compute marginal contributions for each feature in this permutation
        {new_sums, _} =
          Enum.reduce(Enum.with_index(perm_list), {sums, ref_list}, fn {feature_idx, _pos_in_perm}, {acc_sums, current_coalition} ->
            # Prediction with coalition excluding feature
            f_without = model_fn.(Nx.tensor(current_coalition))

            # Add feature to coalition
            new_coalition = List.replace_at(current_coalition, feature_idx, Enum.at(input_list, feature_idx))

            # Prediction with coalition including feature
            f_with = model_fn.(Nx.tensor(new_coalition))

            # Marginal contribution
            marginal = f_with - f_without

            # Update sum for this feature
            updated_sums = List.update_at(acc_sums, feature_idx, &(&1 + marginal))

            {updated_sums, new_coalition}
          end)

        {new_sums, key3}
      end)

    # Average attributions
    attributions = Enum.map(attribution_sums, &(&1 / n_samples))

    %{
      attributions: Nx.tensor(attributions),
      baseline_value: baseline_value
    }
  end
end
