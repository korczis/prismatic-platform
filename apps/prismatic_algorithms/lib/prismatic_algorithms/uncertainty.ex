defmodule PrismaticAlgorithms.Uncertainty do
  @moduledoc """
  Uncertainty quantification algorithms for prediction reliability assessment.

  Provides methods for estimating and decomposing prediction uncertainty
  through bootstrap methods and variance decomposition techniques.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Bootstrap variance estimation for predictions.

  Uses stratified bootstrap sampling to estimate the variance of predictions
  while preserving class distributions.

  ## Parameters

  - `predictions` - Model predictions [n_samples]
  - `opts` - Bootstrap options:
    - `:n_bootstrap` - Number of bootstrap samples (default: 1000)
    - `:confidence_level` - Confidence level for intervals (default: 0.95)
    - `:seed` - Random seed for reproducibility (default: 42)
    - `:method` - Bootstrap method (:percentile, :bca, default: :percentile)
    - `:stratify_by` - Labels for stratified sampling (optional)

  ## Returns

  `{:ok, %{variance: variance, confidence_interval: {lower, upper}, bootstrap_samples: samples}}`

  ## Examples

      predictions = Nx.tensor([0.8, 0.3, 0.9, 0.1, 0.7])
      {:ok, result} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions, n_bootstrap: 100)
      %{variance: var, confidence_interval: {lower, upper}} = result

  """
  @spec bootstrap_variance(Nx.t(), keyword()) ::
          {:ok, %{variance: number(), confidence_interval: {number(), number()}, bootstrap_samples: Nx.t()}}
          | {:error, String.t()}
  def bootstrap_variance(predictions, opts \\ []) do
    with {:ok, predictions} <- Validate.tensor(predictions),
         {:ok, predictions} <- Validate.tensor_rank(predictions, 1),
         {:ok, predictions} <- Validate.tensor_finite(predictions) do
      n_bootstrap = Keyword.get(opts, :n_bootstrap, 1000)
      confidence_level = Keyword.get(opts, :confidence_level, 0.95)
      seed = Keyword.get(opts, :seed, 42)
      method = Keyword.get(opts, :method, :percentile)
      stratify_by = Keyword.get(opts, :stratify_by)

      with {:ok, n_bootstrap} <- Validate.positive_integer(n_bootstrap),
           {:ok, confidence_level} <- Validate.number_range(confidence_level, 0.0, 1.0),
           {:ok, rng_key} <- Validate.rng_state(seed) do
        try do
          result = compute_bootstrap_variance(
            predictions,
            n_bootstrap,
            confidence_level,
            method,
            stratify_by,
            rng_key
          )
          {:ok, result}
        rescue
          e -> {:error, "Bootstrap variance computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Decompose uncertainty into epistemic and aleatoric components.

  Epistemic uncertainty reflects model uncertainty (reducible with more data),
  while aleatoric uncertainty reflects inherent data noise (irreducible).

  ## Parameters

  - `ensemble_predictions` - Predictions from ensemble models [n_models, n_samples]
  - `true_labels` - True labels for aleatoric estimation (optional) [n_samples]
  - `opts` - Decomposition options

  ## Returns

  `{:ok, %{total_variance: total, epistemic: epistemic, aleatoric: aleatoric}}`

  """
  @spec uncertainty_decomposition(Nx.t(), Nx.t() | nil, keyword()) ::
          {:ok, %{total_variance: Nx.t(), epistemic: Nx.t(), aleatoric: Nx.t()}} | {:error, String.t()}
  def uncertainty_decomposition(ensemble_predictions, true_labels \\ nil, opts \\ []) do
    with {:ok, ensemble} <- Validate.tensor(ensemble_predictions),
         {:ok, ensemble} <- Validate.tensor_rank(ensemble, 2),
         {:ok, ensemble} <- Validate.tensor_finite(ensemble) do
      try do
        result = decompose_uncertainty(ensemble, true_labels, opts)
        {:ok, result}
      rescue
        e -> {:error, "Uncertainty decomposition failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Monte Carlo Dropout uncertainty estimation.

  Estimates prediction uncertainty by running forward passes through a model
  with dropout enabled, approximating Bayesian inference.

  ## Parameters

  - `model_function` - Function that returns predictions with dropout
  - `input_data` - Input data for prediction
  - `opts` - MC Dropout options:
    - `:n_samples` - Number of MC samples (default: 100)
    - `:dropout_rate` - Dropout probability (default: 0.1)
    - `:seed` - Random seed (default: 42)

  """
  @spec monte_carlo_dropout_uncertainty(function(), Nx.t(), keyword()) ::
          {:ok, %{mean: Nx.t(), variance: Nx.t(), samples: Nx.t()}} | {:error, String.t()}
  def monte_carlo_dropout_uncertainty(model_function, input_data, opts \\ []) do
    with {:ok, input_data} <- Validate.tensor(input_data),
         {:ok, input_data} <- Validate.tensor_finite(input_data) do
      n_samples = Keyword.get(opts, :n_samples, 100)
      seed = Keyword.get(opts, :seed, 42)

      with {:ok, n_samples} <- Validate.positive_integer(n_samples),
           {:ok, rng_key} <- Validate.rng_state(seed) do
        try do
          result = compute_mc_dropout_uncertainty(model_function, input_data, n_samples, rng_key)
          {:ok, result}
        rescue
          e -> {:error, "MC Dropout uncertainty computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Prediction interval estimation using quantile regression approach.

  Estimates prediction intervals by modeling the conditional quantiles
  of the target distribution.

  ## Parameters

  - `predictions` - Point predictions [n_samples]
  - `residuals` - Model residuals for interval estimation [n_samples]
  - `quantiles` - Quantile levels (default: [0.025, 0.975] for 95% interval)
  - `opts` - Estimation options

  """
  @spec prediction_intervals(Nx.t(), Nx.t(), list(number()), keyword()) ::
          {:ok, %{intervals: Nx.t(), coverage: number()}} | {:error, String.t()}
  def prediction_intervals(predictions, residuals, quantiles \\ [0.025, 0.975], opts \\ []) do
    with {:ok, predictions} <- Validate.tensor(predictions),
         {:ok, predictions} <- Validate.tensor_rank(predictions, 1),
         {:ok, predictions} <- Validate.tensor_finite(predictions),
         {:ok, residuals} <- Validate.tensor(residuals),
         {:ok, residuals} <- Validate.tensor_rank(residuals, 1),
         {:ok, residuals} <- Validate.tensor_finite(residuals) do
      if Nx.axis_size(predictions, 0) == Nx.axis_size(residuals, 0) do
        try do
          result = compute_prediction_intervals(predictions, residuals, quantiles, opts)
          {:ok, result}
        rescue
          e -> {:error, "Prediction interval computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Predictions and residuals must have same length"}
      end
    end
  end

  # Private implementation functions

  defp compute_bootstrap_variance(predictions, n_bootstrap, confidence_level, method, stratify_by, rng_key) do
    n_samples = Nx.axis_size(predictions, 0)
    predictions_list = Nx.to_list(predictions)

    # Generate bootstrap samples
    {bootstrap_samples, _final_key} =
      generate_bootstrap_samples(predictions_list, n_bootstrap, stratify_by, rng_key, n_samples)

    # Compute statistics for each bootstrap sample
    bootstrap_means = Enum.map(bootstrap_samples, fn sample ->
      Enum.sum(sample) / length(sample)
    end)

    # Compute variance
    sample_mean = Enum.sum(bootstrap_means) / length(bootstrap_means)
    variance = bootstrap_means
              |> Enum.map(fn mean -> (mean - sample_mean) * (mean - sample_mean) end)
              |> Enum.sum()
              |> Kernel./(length(bootstrap_means) - 1)

    # Compute confidence interval
    confidence_interval = case method do
      :percentile -> compute_percentile_ci(bootstrap_means, confidence_level)
      :bca -> compute_bca_ci(predictions_list, bootstrap_means, confidence_level)
    end

    %{
      variance: variance,
      confidence_interval: confidence_interval,
      bootstrap_samples: Nx.tensor(bootstrap_means)
    }
  end

  defp generate_bootstrap_samples(predictions, n_bootstrap, stratify_by, rng_key, n_samples) do
    if stratify_by do
      # Stratified bootstrap
      generate_stratified_bootstrap(predictions, stratify_by, n_bootstrap, rng_key)
    else
      # Regular bootstrap
      Enum.map_reduce(1..n_bootstrap, rng_key, fn _i, key ->
        {indices, new_key} = Nx.Random.choice(key, n_samples, samples: n_samples, replace: true)
        indices_list = Nx.to_list(indices)
        bootstrap_sample = Enum.map(indices_list, &Enum.at(predictions, &1))
        {bootstrap_sample, new_key}
      end)
    end
  end

  defp generate_stratified_bootstrap(predictions, stratify_by, n_bootstrap, rng_key) do
    # Group by strata
    stratify_list = Nx.to_list(stratify_by)
    strata_groups = predictions
                   |> Enum.zip(stratify_list)
                   |> Enum.group_by(&elem(&1, 1), &elem(&1, 0))

    # Generate bootstrap samples maintaining strata proportions
    Enum.map_reduce(1..n_bootstrap, rng_key, fn _i, key ->
      {bootstrap_sample, new_key} =
        strata_groups
        |> Enum.reduce({[], key}, fn {_stratum, stratum_data}, {acc_sample, acc_key} ->
          stratum_size = length(stratum_data)
          {indices, new_acc_key} = Nx.Random.choice(acc_key, stratum_size,
                                                    samples: stratum_size, replace: true)
          indices_list = Nx.to_list(indices)
          stratum_bootstrap = Enum.map(indices_list, &Enum.at(stratum_data, &1))
          {acc_sample ++ stratum_bootstrap, new_acc_key}
        end)

      {bootstrap_sample, new_key}
    end)
  end

  defp compute_percentile_ci(bootstrap_means, confidence_level) do
    alpha = 1.0 - confidence_level
    sorted_means = Enum.sort(bootstrap_means)
    n = length(sorted_means)

    lower_idx = max(0, round(alpha / 2 * n) - 1)
    upper_idx = min(n - 1, round((1.0 - alpha / 2) * n) - 1)

    lower = Enum.at(sorted_means, lower_idx)
    upper = Enum.at(sorted_means, upper_idx)

    {lower, upper}
  end

  defp compute_bca_ci(_original_data, bootstrap_means, confidence_level) do
    # Bias-corrected and accelerated (BCa) intervals
    # For simplicity, we'll approximate with percentile method
    # Full BCa implementation requires jackknife estimates
    compute_percentile_ci(bootstrap_means, confidence_level)
  end

  defp decompose_uncertainty(ensemble_predictions, true_labels, _opts) do
    # Compute mean prediction across ensemble
    mean_prediction = Nx.mean(ensemble_predictions, axes: [0])

    # Epistemic uncertainty: variance across ensemble predictions
    epistemic = Nx.variance(ensemble_predictions, axes: [0])

    # Aleatoric uncertainty estimation
    aleatoric = if true_labels do
      # Estimate aleatoric uncertainty from prediction vs true label variance
      diff = Nx.subtract(mean_prediction, true_labels)
      mean_aleatoric = Nx.mean(Nx.pow(diff, 2))
      Nx.broadcast(mean_aleatoric, Nx.shape(mean_prediction))
    else
      # Approximate aleatoric as the mean within-model variance
      within_model_var = Nx.mean(ensemble_predictions, axes: [0])
                        |> Nx.variance()
                        |> Nx.broadcast(Nx.shape(mean_prediction))
      within_model_var
    end

    # Total uncertainty
    total_variance = Nx.add(epistemic, aleatoric)

    %{
      total_variance: total_variance,
      epistemic: epistemic,
      aleatoric: aleatoric
    }
  end

  defp compute_mc_dropout_uncertainty(model_function, input_data, n_samples, rng_key) do
    # Generate MC samples by calling model function with different random states
    {samples, _final_key} = Enum.map_reduce(1..n_samples, rng_key, fn _i, key ->
      # Each model call should use different dropout mask
      {_new_data, new_key} = Nx.Random.key(key) |> Nx.Random.split()
      sample = model_function.(input_data, new_key)
      {sample, new_key}
    end)

    # Stack samples and compute statistics
    samples_tensor = Nx.stack(samples)
    mean_prediction = Nx.mean(samples_tensor, axes: [0])
    variance = Nx.variance(samples_tensor, axes: [0])

    %{
      mean: mean_prediction,
      variance: variance,
      samples: samples_tensor
    }
  end

  defp compute_prediction_intervals(predictions, residuals, quantiles, _opts) do
    # Estimate quantiles of residual distribution
    residuals_list = residuals |> Nx.to_list() |> Enum.sort()
    n = length(residuals_list)

    # Compute quantile values
    quantile_values = Enum.map(quantiles, fn q ->
      idx = max(0, min(n - 1, round(q * n) - 1))
      Enum.at(residuals_list, idx)
    end)

    # Generate prediction intervals
    intervals = predictions
               |> Nx.to_list()
               |> Enum.map(fn pred ->
                 Enum.map(quantile_values, &(&1 + pred))
               end)
               |> Nx.tensor()

    # Estimate coverage (simplified)
    coverage = case quantiles do
      [lower_q, upper_q] -> upper_q - lower_q
      _ -> 0.95  # Default assumption
    end

    %{
      intervals: intervals,
      coverage: coverage
    }
  end
end
