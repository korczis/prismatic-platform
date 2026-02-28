defmodule AiDrift.Uncertainty do
  @moduledoc """
  Layer 3: Uncertainty quantification orchestrator.

  Composes bootstrap variance estimation, threshold stability analysis,
  and margin computation from `PrismaticAlgorithms.Uncertainty` and
  `PrismaticAlgorithms.Integrity`.

  Provides confidence intervals around the calibrated probability and
  measures how stable the detection decision is near the threshold.
  """

  alias PrismaticAlgorithms.{Integrity, Uncertainty}

  @doc """
  Quantify uncertainty around a calibrated probability.

  ## Parameters

  - `calibrated_prob` — Calibrated P(drift) from Layer 2
  - `threshold` — Detection threshold from Policy
  - `raw_scores` — List of raw scores from individual ensemble tests
  - `opts` — Options:
    - `:n_bootstrap` — Number of bootstrap samples (default: 200)
    - `:confidence_level` — CI level (default: 0.95)
    - `:seed` — RNG seed (default: 42)
    - `:stability_scale` — Scale for stability function (default: 0.1)

  ## Returns

  `{:ok, uncertainty_result}` with variance, CI, stability, and margin.
  """
  @spec quantify(float(), float(), [number()], keyword()) ::
          {:ok, AiDrift.Types.uncertainty_result()} | {:error, String.t()}
  def quantify(calibrated_prob, threshold, raw_scores, opts \\ [])
      when is_number(calibrated_prob) and is_number(threshold) and is_list(raw_scores) do
    n_bootstrap = Keyword.get(opts, :n_bootstrap, 200)
    confidence_level = Keyword.get(opts, :confidence_level, 0.95)
    seed = Keyword.get(opts, :seed, 42)
    stability_scale = Keyword.get(opts, :stability_scale, 0.1)

    with {:ok, bootstrap_result} <- compute_bootstrap(raw_scores, n_bootstrap, confidence_level, seed),
         {:ok, stability} <- compute_stability(calibrated_prob, threshold, stability_scale),
         {:ok, margin} <- compute_margin(calibrated_prob, threshold) do
      {:ok,
       %{
         variance: bootstrap_result.variance,
         ci_lower: bootstrap_result.ci_lower,
         ci_upper: bootstrap_result.ci_upper,
         stability: stability,
         margin: margin
       }}
    end
  end

  @spec compute_bootstrap([number()], pos_integer(), float(), integer()) ::
          {:ok, %{variance: float(), ci_lower: float(), ci_upper: float()}}
          | {:error, String.t()}
  defp compute_bootstrap([single], _n_bootstrap, _confidence_level, _seed) do
    val = single / 1.0
    {:ok, %{variance: 0.0, ci_lower: val, ci_upper: val}}
  end

  defp compute_bootstrap(raw_scores, n_bootstrap, confidence_level, seed) do
    scores_tensor = Nx.tensor(raw_scores, type: :f64)

    case Uncertainty.bootstrap_variance(scores_tensor,
           n_bootstrap: n_bootstrap,
           confidence_level: confidence_level,
           seed: seed
         ) do
      {:ok, result} ->
        {:ok, extract_bootstrap_result(result)}

      {:error, reason} ->
        {:error, "Bootstrap failed: #{reason}"}
    end
  end

  @spec extract_bootstrap_result(map()) :: %{variance: float(), ci_lower: float(), ci_upper: float()}
  defp extract_bootstrap_result(result) do
    variance = safe_to_number(result.variance)

    {ci_lower, ci_upper} =
      case Map.get(result, :confidence_interval) do
        {lo, hi} -> {lo / 1.0, hi / 1.0}
        _ -> {safe_to_number(Map.get(result, :ci_lower, 0.0)), safe_to_number(Map.get(result, :ci_upper, 0.0))}
      end

    %{variance: variance, ci_lower: ci_lower, ci_upper: ci_upper}
  end

  @spec compute_stability(float(), float(), float()) ::
          {:ok, float()} | {:error, String.t()}
  defp compute_stability(prob, threshold, scale) do
    case Integrity.threshold_stability(prob, threshold, scale: scale) do
      {:ok, stability} when is_number(stability) ->
        {:ok, stability}

      {:ok, tensor} ->
        {:ok, Nx.to_number(tensor)}

      {:error, reason} ->
        {:error, "Stability computation failed: #{reason}"}
    end
  end

  @spec compute_margin(float(), float()) :: {:ok, float()} | {:error, String.t()}
  defp compute_margin(prob, threshold) do
    case Integrity.margin_to_threshold(prob, threshold) do
      {:ok, margin} when is_number(margin) ->
        {:ok, margin}

      {:ok, tensor} ->
        {:ok, Nx.to_number(tensor)}

      {:error, reason} ->
        {:error, "Margin computation failed: #{reason}"}
    end
  end

  @spec safe_to_number(term()) :: float()
  defp safe_to_number(val) when is_number(val), do: val / 1.0

  defp safe_to_number(tensor) do
    Nx.to_number(tensor) / 1.0
  rescue
    _ -> 0.0
  end
end
