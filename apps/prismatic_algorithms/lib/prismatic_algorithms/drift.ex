defmodule PrismaticAlgorithms.Drift do
  @moduledoc """
  Distribution drift detection algorithms for model monitoring.

  Provides methods for detecting and quantifying distributional shifts
  between reference and observed data distributions, essential for
  monitoring model performance in production.

  ## Mathematical Foundation

  Distribution drift detection measures how much a distribution has
  changed over time. Key metrics include:

  - **PSI (Population Stability Index)**: Measures overall distribution shift
  - **KL Divergence**: Asymmetric measure of distribution difference
  - **JS Divergence**: Symmetric variant of KL divergence
  - **Wasserstein Distance**: Earth mover's distance between distributions

  ## Design Principles

  - Numerical stability for extreme probability values
  - Handles edge cases (empty bins, zero probabilities)
  - Supports both discrete and continuous distributions
  - Pure functions with deterministic behavior
  """

  alias PrismaticAlgorithms.Core.Validate

  @epsilon 1.0e-10

  @typedoc "PSI result with detailed breakdown"
  @type psi_result :: %{
          psi: number(),
          bin_contributions: [number()],
          interpretation: :no_drift | :moderate_drift | :significant_drift
        }

  @typedoc "Drift detection result"
  @type drift_result :: %{
          detected: boolean(),
          score: number(),
          threshold: number(),
          details: map()
        }

  @doc """
  Compute Population Stability Index between expected and observed distributions.

  PSI measures the shift between a reference (expected) distribution and an
  observed distribution, commonly used for monitoring model inputs and outputs.

  ## Parameters

  - `expected` - Expected (reference) distribution as binned proportions [n_bins]
  - `observed` - Observed distribution as binned proportions [n_bins]

  ## Options

  - `:epsilon` - Small value added for numerical stability (default: 1e-10)

  ## Returns

  `{:ok, psi_result()}` containing:
  - `:psi` - Overall PSI value
  - `:bin_contributions` - Per-bin contribution to PSI
  - `:interpretation` - Qualitative interpretation

  ## Interpretation Guidelines

  | PSI Value | Interpretation |
  |-----------|----------------|
  | < 0.1     | No significant drift |
  | 0.1 - 0.25| Moderate drift, investigation recommended |
  | > 0.25    | Significant drift, action required |

  ## Examples

      expected = Nx.tensor([0.3, 0.4, 0.2, 0.1])
      observed = Nx.tensor([0.25, 0.35, 0.25, 0.15])

      {:ok, result} = PrismaticAlgorithms.Drift.population_stability_index(expected, observed)
      # %{psi: 0.042, interpretation: :no_drift, ...}

  ## Mathematical Details

  PSI is computed as:

      PSI = sum((O_i - E_i) * ln(O_i / E_i))

  where O_i and E_i are the observed and expected proportions in bin i.

  The formula can also be written as:

      PSI = sum(E_i * ln(E_i / O_i)) + sum(O_i * ln(O_i / E_i))

  which shows PSI is the sum of forward and reverse KL divergences.

  ## Complexity

  - Time: O(n_bins)
  - Space: O(n_bins)

  """
  @spec population_stability_index(Nx.t(), Nx.t(), keyword()) ::
          {:ok, psi_result()} | {:error, String.t()}
  def population_stability_index(expected, observed, opts \\ []) do
    with {:ok, expected} <- Validate.tensor(expected),
         {:ok, expected} <- Validate.tensor_rank(expected, 1),
         {:ok, expected} <- Validate.tensor_finite(expected),
         {:ok, observed} <- Validate.tensor(observed),
         {:ok, observed} <- Validate.tensor_rank(observed, 1),
         {:ok, observed} <- Validate.tensor_finite(observed) do
      if Nx.axis_size(expected, 0) != Nx.axis_size(observed, 0) do
        {:error, "Expected and observed must have same number of bins"}
      else
        epsilon = Keyword.get(opts, :epsilon, @epsilon)

        try do
          result = compute_psi(expected, observed, epsilon)
          {:ok, result}
        rescue
          e -> {:error, "PSI computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute KL divergence between two discrete probability distributions.

  KL divergence measures the information lost when Q is used to approximate P.
  It is asymmetric: KL(P||Q) != KL(Q||P).

  ## Parameters

  - `p` - True distribution (what we're measuring from) [n_bins]
  - `q` - Approximate distribution [n_bins]

  ## Options

  - `:epsilon` - Small value for numerical stability (default: 1e-10)

  ## Returns

  `{:ok, kl_divergence}` where kl_divergence >= 0

  ## Examples

      p = Nx.tensor([0.4, 0.3, 0.2, 0.1])
      q = Nx.tensor([0.25, 0.25, 0.25, 0.25])

      {:ok, kl} = PrismaticAlgorithms.Drift.kl_divergence(p, q)
      # kl ~= 0.108

  ## Mathematical Details

  KL divergence is defined as:

      KL(P||Q) = sum(P_i * ln(P_i / Q_i))

  Properties:
  - KL(P||Q) >= 0 (Gibbs' inequality)
  - KL(P||Q) = 0 iff P = Q
  - Not symmetric: KL(P||Q) != KL(Q||P) in general
  - Not a metric (does not satisfy triangle inequality)

  """
  @spec kl_divergence(Nx.t(), Nx.t(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def kl_divergence(p, q, opts \\ []) do
    with {:ok, p} <- Validate.tensor(p),
         {:ok, p} <- Validate.tensor_rank(p, 1),
         {:ok, p} <- Validate.tensor_finite(p),
         {:ok, q} <- Validate.tensor(q),
         {:ok, q} <- Validate.tensor_rank(q, 1),
         {:ok, q} <- Validate.tensor_finite(q) do
      if Nx.axis_size(p, 0) != Nx.axis_size(q, 0) do
        {:error, "Distributions must have same dimension"}
      else
        epsilon = Keyword.get(opts, :epsilon, @epsilon)

        try do
          kl = compute_kl_divergence(p, q, epsilon)
          {:ok, kl}
        rescue
          e -> {:error, "KL divergence computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute Jensen-Shannon divergence between two distributions.

  JS divergence is a symmetric and bounded version of KL divergence,
  always in [0, ln(2)] for natural log (or [0, 1] for log base 2).

  ## Parameters

  - `p` - First distribution [n_bins]
  - `q` - Second distribution [n_bins]

  ## Options

  - `:base` - Logarithm base (:natural or :base_2, default: :natural)
  - `:epsilon` - Numerical stability constant (default: 1e-10)

  ## Returns

  `{:ok, js_divergence}` where 0 <= js_divergence <= ln(2) (or 1 for base 2)

  ## Examples

      p = Nx.tensor([0.5, 0.3, 0.2])
      q = Nx.tensor([0.3, 0.4, 0.3])

      {:ok, js} = PrismaticAlgorithms.Drift.js_divergence(p, q)

  ## Mathematical Details

  JS divergence is defined as:

      JS(P||Q) = 0.5 * KL(P||M) + 0.5 * KL(Q||M)

  where M = 0.5 * (P + Q) is the mixture distribution.

  Properties:
  - Symmetric: JS(P||Q) = JS(Q||P)
  - Bounded: 0 <= JS <= ln(2)
  - sqrt(JS) is a proper metric

  """
  @spec js_divergence(Nx.t(), Nx.t(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def js_divergence(p, q, opts \\ []) do
    with {:ok, p} <- Validate.tensor(p),
         {:ok, p} <- Validate.tensor_rank(p, 1),
         {:ok, p} <- Validate.tensor_finite(p),
         {:ok, q} <- Validate.tensor(q),
         {:ok, q} <- Validate.tensor_rank(q, 1),
         {:ok, q} <- Validate.tensor_finite(q) do
      if Nx.axis_size(p, 0) != Nx.axis_size(q, 0) do
        {:error, "Distributions must have same dimension"}
      else
        epsilon = Keyword.get(opts, :epsilon, @epsilon)
        base = Keyword.get(opts, :base, :natural)

        try do
          js = compute_js_divergence(p, q, epsilon, base)
          {:ok, js}
        rescue
          e -> {:error, "JS divergence computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Generate exponential decay weights for time series data.

  Creates weights that decrease exponentially with age, giving more
  importance to recent observations.

  ## Parameters

  - `n` - Number of time points
  - `decay_rate` - Decay rate parameter (higher = faster decay)

  ## Options

  - `:normalize` - Whether to normalize weights to sum to 1 (default: true)
  - `:order` - Order of weights (:newest_first or :oldest_first, default: :newest_first)

  ## Returns

  `{:ok, weights}` as tensor of length n

  ## Examples

      # 5 time points, decay rate 0.1
      {:ok, weights} = PrismaticAlgorithms.Drift.exponential_decay_weights(5, 0.1)
      # weights ~= [0.344, 0.279, 0.226, 0.183, 0.148] (newest to oldest)

  ## Mathematical Details

  Weights are computed as:

      w_i = exp(-decay_rate * i)

  where i is the age (0 for newest, n-1 for oldest).

  The decay_rate controls the half-life:
      half_life = ln(2) / decay_rate

  """
  @spec exponential_decay_weights(pos_integer(), number(), keyword()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def exponential_decay_weights(n, decay_rate, opts \\ []) do
    with {:ok, n} <- Validate.positive_integer(n),
         {:ok, _} <- Validate.number_range(decay_rate, 0.0, 100.0) do
      normalize = Keyword.get(opts, :normalize, true)
      order = Keyword.get(opts, :order, :newest_first)

      try do
        weights = compute_exponential_weights(n, decay_rate, normalize, order)
        {:ok, weights}
      rescue
        e -> {:error, "Weight computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute half-life decay weights.

  Convenience function for exponential decay with specified half-life.

  ## Parameters

  - `n` - Number of time points
  - `half_life` - Number of periods for weight to halve

  ## Examples

      # Weights halve every 3 periods
      {:ok, weights} = PrismaticAlgorithms.Drift.half_life_weights(10, 3)

  """
  @spec half_life_weights(pos_integer(), number(), keyword()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def half_life_weights(n, half_life, opts \\ []) do
    with {:ok, _} <- Validate.number_range(half_life, 0.001, 10_000.0) do
      decay_rate = :math.log(2.0) / half_life
      exponential_decay_weights(n, decay_rate, opts)
    end
  end

  @doc """
  Detect drift using configurable thresholds and metrics.

  Comprehensive drift detection combining multiple metrics with
  configurable sensitivity.

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observed` - Observed distribution [n_bins]

  ## Options

  - `:metric` - Primary metric (:psi, :kl, :js, default: :psi)
  - `:threshold` - Drift detection threshold (default: metric-dependent)
  - `:secondary_metrics` - Additional metrics to compute (default: [])

  ## Returns

  `{:ok, drift_result()}` with detection result and details

  ## Examples

      reference = Nx.tensor([0.25, 0.25, 0.25, 0.25])
      observed = Nx.tensor([0.35, 0.35, 0.15, 0.15])

      {:ok, result} = PrismaticAlgorithms.Drift.detect_drift(
        reference,
        observed,
        metric: :psi,
        threshold: 0.1
      )

  """
  @spec detect_drift(Nx.t(), Nx.t(), keyword()) ::
          {:ok, drift_result()} | {:error, String.t()}
  def detect_drift(reference, observed, opts \\ []) do
    with {:ok, reference} <- Validate.tensor(reference),
         {:ok, reference} <- Validate.tensor_rank(reference, 1),
         {:ok, observed} <- Validate.tensor(observed),
         {:ok, observed} <- Validate.tensor_rank(observed, 1) do
      if Nx.axis_size(reference, 0) != Nx.axis_size(observed, 0) do
        {:error, "Reference and observed must have same dimension"}
      else
        metric = Keyword.get(opts, :metric, :psi)
        secondary_metrics = Keyword.get(opts, :secondary_metrics, [])

        threshold =
          Keyword.get(opts, :threshold, default_threshold(metric))

        try do
          result = compute_drift_detection(reference, observed, metric, threshold, secondary_metrics)
          {:ok, result}
        rescue
          e -> {:error, "Drift detection failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Bin continuous data into histogram for drift comparison.

  Converts continuous data into binned proportions suitable for
  PSI and other drift metrics.

  ## Parameters

  - `data` - Continuous data values [n_samples]
  - `n_bins` - Number of bins

  ## Options

  - `:method` - Binning method (:equal_width, :equal_frequency, default: :equal_width)
  - `:min_val` - Minimum bin edge (default: data min)
  - `:max_val` - Maximum bin edge (default: data max)

  ## Returns

  `{:ok, %{proportions: Nx.t(), bin_edges: Nx.t(), counts: Nx.t()}}`

  """
  @spec bin_data(Nx.t(), pos_integer(), keyword()) ::
          {:ok, %{proportions: Nx.t(), bin_edges: Nx.t(), counts: Nx.t()}} | {:error, String.t()}
  def bin_data(data, n_bins, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 1),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, n_bins} <- Validate.positive_integer(n_bins) do
      method = Keyword.get(opts, :method, :equal_width)

      try do
        result = compute_binning(data, n_bins, method, opts)
        {:ok, result}
      rescue
        e -> {:error, "Binning failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute rolling PSI for time series drift monitoring.

  Tracks PSI over sliding windows to detect gradual or sudden drift.

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observations` - Time series of observations [n_time_points, n_bins]
  - `window_size` - Size of rolling window

  ## Returns

  `{:ok, %{psi_series: Nx.t(), drift_points: [indices], trend: :stable | :increasing | :decreasing}}`

  """
  @spec rolling_psi(Nx.t(), Nx.t(), pos_integer(), keyword()) ::
          {:ok, %{psi_series: Nx.t(), drift_points: [non_neg_integer()], trend: atom()}} | {:error, String.t()}
  def rolling_psi(reference, observations, window_size, opts \\ []) do
    with {:ok, reference} <- Validate.tensor(reference),
         {:ok, reference} <- Validate.tensor_rank(reference, 1),
         {:ok, observations} <- Validate.tensor(observations),
         {:ok, observations} <- Validate.tensor_rank(observations, 2),
         {:ok, window_size} <- Validate.positive_integer(window_size) do
      n_bins_ref = Nx.axis_size(reference, 0)
      n_bins_obs = Nx.axis_size(observations, 1)
      n_time_points = Nx.axis_size(observations, 0)

      cond do
        n_bins_ref != n_bins_obs ->
          {:error, "Reference and observation bins must match"}

        window_size > n_time_points ->
          {:error, "Window size cannot exceed number of time points"}

        true ->
          threshold = Keyword.get(opts, :threshold, 0.1)

          try do
            result = compute_rolling_psi(reference, observations, window_size, threshold)
            {:ok, result}
          rescue
            e -> {:error, "Rolling PSI computation failed: #{Exception.message(e)}"}
          end
      end
    end
  end

  @doc """
  Compute weighted drift score with time decay.

  Combines recent and historical drift measurements with exponential
  time weighting.

  ## Parameters

  - `psi_history` - Historical PSI values [n_time_points]
  - `decay_rate` - Exponential decay rate

  ## Returns

  `{:ok, weighted_score}`

  """
  @spec weighted_drift_score(Nx.t(), number()) ::
          {:ok, number()} | {:error, String.t()}
  def weighted_drift_score(psi_history, decay_rate) do
    with {:ok, psi_history} <- Validate.tensor(psi_history),
         {:ok, psi_history} <- Validate.tensor_rank(psi_history, 1),
         {:ok, psi_history} <- Validate.tensor_finite(psi_history),
         {:ok, _} <- Validate.number_range(decay_rate, 0.0, 100.0) do
      try do
        n = Nx.axis_size(psi_history, 0)
        {:ok, weights} = exponential_decay_weights(n, decay_rate)

        psi_list = Nx.to_list(psi_history)
        weights_list = Nx.to_list(weights)

        weighted_sum =
          Enum.zip(psi_list, weights_list)
          |> Enum.map(fn {p, w} -> p * w end)
          |> Enum.sum()

        {:ok, weighted_sum}
      rescue
        e -> {:error, "Weighted drift computation failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp compute_psi(expected, observed, epsilon) do
    expected_list = Nx.to_list(expected)
    observed_list = Nx.to_list(observed)

    # Normalize to ensure they sum to 1
    exp_sum = Enum.sum(expected_list)
    obs_sum = Enum.sum(observed_list)

    expected_norm = Enum.map(expected_list, &(&1 / max(exp_sum, epsilon)))
    observed_norm = Enum.map(observed_list, &(&1 / max(obs_sum, epsilon)))

    # Compute per-bin PSI contributions
    bin_contributions =
      Enum.zip(expected_norm, observed_norm)
      |> Enum.map(fn {e, o} ->
        e_safe = max(e, epsilon)
        o_safe = max(o, epsilon)
        (o_safe - e_safe) * :math.log(o_safe / e_safe)
      end)

    psi = Enum.sum(bin_contributions)

    interpretation =
      cond do
        psi < 0.1 -> :no_drift
        psi < 0.25 -> :moderate_drift
        true -> :significant_drift
      end

    %{
      psi: psi,
      bin_contributions: bin_contributions,
      interpretation: interpretation
    }
  end

  defp compute_kl_divergence(p, q, epsilon) do
    p_list = Nx.to_list(p)
    q_list = Nx.to_list(q)

    # Normalize
    p_sum = Enum.sum(p_list)
    q_sum = Enum.sum(q_list)

    p_norm = Enum.map(p_list, &(&1 / max(p_sum, epsilon)))
    q_norm = Enum.map(q_list, &(&1 / max(q_sum, epsilon)))

    # KL(P||Q) = sum(P * log(P/Q))
    kl =
      Enum.zip(p_norm, q_norm)
      |> Enum.map(fn {pi, qi} ->
        pi_safe = max(pi, epsilon)
        qi_safe = max(qi, epsilon)

        if pi_safe > epsilon do
          pi_safe * :math.log(pi_safe / qi_safe)
        else
          0.0
        end
      end)
      |> Enum.sum()

    max(0.0, kl)
  end

  defp compute_js_divergence(p, q, epsilon, base) do
    p_list = Nx.to_list(p)
    q_list = Nx.to_list(q)

    # Normalize
    p_sum = Enum.sum(p_list)
    q_sum = Enum.sum(q_list)

    p_norm = Enum.map(p_list, &(&1 / max(p_sum, epsilon)))
    q_norm = Enum.map(q_list, &(&1 / max(q_sum, epsilon)))

    # Compute mixture M = 0.5*(P + Q)
    m = Enum.zip(p_norm, q_norm) |> Enum.map(fn {pi, qi} -> 0.5 * (pi + qi) end)

    # JS = 0.5 * KL(P||M) + 0.5 * KL(Q||M)
    kl_pm = compute_kl_from_lists(p_norm, m, epsilon)
    kl_qm = compute_kl_from_lists(q_norm, m, epsilon)

    js = 0.5 * kl_pm + 0.5 * kl_qm

    # Convert to base 2 if requested
    case base do
      :base_2 -> js / :math.log(2.0)
      :natural -> js
    end
  end

  defp compute_kl_from_lists(p, q, epsilon) do
    Enum.zip(p, q)
    |> Enum.map(fn {pi, qi} ->
      pi_safe = max(pi, epsilon)
      qi_safe = max(qi, epsilon)

      if pi_safe > epsilon do
        pi_safe * :math.log(pi_safe / qi_safe)
      else
        0.0
      end
    end)
    |> Enum.sum()
    |> max(0.0)
  end

  defp compute_exponential_weights(n, decay_rate, normalize, order) do
    # Generate raw weights
    weights =
      0..(n - 1)
      |> Enum.map(fn i -> :math.exp(-decay_rate * i) end)

    # Apply order
    weights =
      case order do
        :newest_first -> weights
        :oldest_first -> Enum.reverse(weights)
      end

    # Normalize if requested
    weights =
      if normalize do
        total = Enum.sum(weights)
        Enum.map(weights, &(&1 / total))
      else
        weights
      end

    Nx.tensor(weights)
  end

  defp default_threshold(metric) do
    case metric do
      :psi -> 0.1
      :kl -> 0.1
      :js -> 0.05
      _ -> 0.1
    end
  end

  defp compute_drift_detection(reference, observed, metric, threshold, secondary_metrics) do
    # Compute primary metric
    {score, details} =
      case metric do
        :psi ->
          psi_result = compute_psi(reference, observed, @epsilon)
          {psi_result.psi, %{psi_details: psi_result}}

        :kl ->
          kl = compute_kl_divergence(reference, observed, @epsilon)
          {kl, %{}}

        :js ->
          js = compute_js_divergence(reference, observed, @epsilon, :natural)
          {js, %{}}
      end

    # Compute secondary metrics
    secondary_results =
      Enum.reduce(secondary_metrics, %{}, fn sec_metric, acc ->
        case sec_metric do
          :kl when metric != :kl ->
            kl = compute_kl_divergence(reference, observed, @epsilon)
            Map.put(acc, :kl, kl)

          :js when metric != :js ->
            js = compute_js_divergence(reference, observed, @epsilon, :natural)
            Map.put(acc, :js, js)

          :psi when metric != :psi ->
            psi_result = compute_psi(reference, observed, @epsilon)
            Map.put(acc, :psi, psi_result.psi)

          _ ->
            acc
        end
      end)

    %{
      detected: score >= threshold,
      score: score,
      threshold: threshold,
      details: Map.merge(details, %{secondary_metrics: secondary_results})
    }
  end

  defp compute_binning(data, n_bins, method, opts) do
    data_list = Nx.to_list(data)
    n_samples = length(data_list)

    min_val = Keyword.get(opts, :min_val, Enum.min(data_list))
    max_val = Keyword.get(opts, :max_val, Enum.max(data_list))

    # Add small buffer to max to include boundary values
    max_val_adj = max_val + (max_val - min_val) * 0.001

    bin_edges =
      case method do
        :equal_width ->
          step = (max_val_adj - min_val) / n_bins
          Enum.map(0..n_bins, fn i -> min_val + i * step end)

        :equal_frequency ->
          sorted = Enum.sort(data_list)
          quantiles = Enum.map(0..n_bins, fn i -> i / n_bins end)

          Enum.map(quantiles, fn q ->
            idx = min(round(q * (n_samples - 1)), n_samples - 1)
            Enum.at(sorted, idx)
          end)
      end

    # Count values in each bin
    counts =
      Enum.map(0..(n_bins - 1), fn i ->
        low = Enum.at(bin_edges, i)
        high = Enum.at(bin_edges, i + 1)

        Enum.count(data_list, fn v ->
          v >= low and v < high
        end)
      end)

    # Convert to proportions
    total = Enum.sum(counts)

    proportions =
      if total > 0 do
        Enum.map(counts, &(&1 / total))
      else
        Enum.map(counts, fn _ -> 1.0 / n_bins end)
      end

    %{
      proportions: Nx.tensor(proportions),
      bin_edges: Nx.tensor(bin_edges),
      counts: Nx.tensor(counts)
    }
  end

  defp compute_rolling_psi(reference, observations, window_size, threshold) do
    n_time_points = Nx.axis_size(observations, 0)
    n_bins = Nx.axis_size(observations, 1)

    # Compute PSI for each window
    psi_values =
      0..(n_time_points - window_size)
      |> Enum.map(fn start_idx ->
        # Aggregate observations in window
        window_data =
          start_idx..(start_idx + window_size - 1)
          |> Enum.map(fn t ->
            row = Nx.slice(observations, [t, 0], [1, n_bins])
            Nx.to_list(Nx.squeeze(row))
          end)

        # Average across window
        aggregated =
          Enum.zip_with(window_data, fn vals -> Enum.sum(vals) / length(vals) end)

        # Compute PSI
        psi_result = compute_psi(reference, Nx.tensor(aggregated), @epsilon)
        psi_result.psi
      end)

    # Find drift points
    drift_points =
      psi_values
      |> Enum.with_index()
      |> Enum.filter(fn {psi, _idx} -> psi >= threshold end)
      |> Enum.map(fn {_psi, idx} -> idx end)

    # Determine trend
    trend =
      if length(psi_values) >= 3 do
        first_third = Enum.take(psi_values, div(length(psi_values), 3)) |> mean()
        last_third = Enum.take(psi_values, -div(length(psi_values), 3)) |> mean()

        cond do
          last_third - first_third > 0.05 -> :increasing
          first_third - last_third > 0.05 -> :decreasing
          true -> :stable
        end
      else
        :stable
      end

    %{
      psi_series: Nx.tensor(psi_values),
      drift_points: drift_points,
      trend: trend
    }
  end

  defp mean([]), do: 0.0
  defp mean(list), do: Enum.sum(list) / length(list)
end
