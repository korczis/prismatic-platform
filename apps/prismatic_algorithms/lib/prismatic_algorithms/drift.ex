defmodule PrismaticAlgorithms.Drift do
  @moduledoc ~S"""
  # Distribution Drift Detection - Production ML Model Monitoring

  **Comprehensive drift detection algorithms for maintaining model reliability in production environments**

  Mathematical foundation for monitoring distribution changes that indicate model degradation,
  data pipeline issues, or environmental shifts requiring intervention.
  """

  alias PrismaticAlgorithms.Core.Validate

  @epsilon 1.0e-10  # Small constant to prevent log(0) in computations

  @doc ~S"""
  Population Stability Index (PSI) - Industry standard drift metric.

  PSI quantifies distributional differences using bin-wise divergence analysis.
  Widely used in credit scoring, fraud detection, and model monitoring.

  ## Mathematical Definition

  PSI = Σᵢ (Aᵢ - Eᵢ) × ln(Aᵢ/Eᵢ)

  Where:
  - Eᵢ = expected proportion in bin i (reference distribution)
  - Aᵢ = actual proportion in bin i (observed distribution)

  ## Parameters

  - `reference` - Reference distribution [n_bins] (baseline/training)
  - `observed` - Observed distribution [n_bins] (production/validation)
  - `opts` - PSI computation options (default: [])

  ## Returns

  ```
  {:ok, %{
    psi: psi_value,
    risk_level: :no_drift | :moderate | :significant,
    bin_contributions: [per_bin_psi_values]
  }}
  ```

  ## Examples

      # Stable distribution (no drift)
      iex> reference = Nx.tensor([0.3, 0.5, 0.2])
      iex> observed = Nx.tensor([0.31, 0.49, 0.2])
      iex> {:ok, result} = Drift.psi(reference, observed)
      iex> result.risk_level
      :no_drift

      # Significant drift requiring intervention
      iex> reference = Nx.tensor([0.3, 0.5, 0.2])
      iex> observed = Nx.tensor([0.6, 0.2, 0.2])
      iex> {:ok, result} = Drift.psi(reference, observed)
      iex> result.risk_level
      :significant
  """
  @spec population_stability_index(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def population_stability_index(reference, observed, opts \\ []), do: psi(reference, observed, opts)

  @spec psi(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def psi(reference, observed, _opts \\ []) do
    with {:ok, reference} <- validate_distribution(reference),
         {:ok, observed} <- validate_distribution(observed) do

      if Nx.axis_size(reference, 0) == Nx.axis_size(observed, 0) do
        try do
          result = compute_psi(reference, observed, @epsilon)
          {:ok, result}
        rescue
          e -> {:error, "PSI computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Reference and observed distributions must have same number of bins"}
      end
    end
  end

  # Private helper functions

  defp validate_distribution(tensor) do
    with {:ok, tensor} <- Validate.tensor(tensor),
         {:ok, tensor} <- Validate.tensor_rank(tensor, 1),
         {:ok, tensor} <- Validate.tensor_finite(tensor),
         {:ok, tensor} <- Validate.tensor_range(tensor, 0.0, 1.0) do

      # Check if sums to approximately 1.0 (probability distribution)
      total = Nx.sum(tensor) |> Nx.to_number()
      if abs(total - 1.0) < 1.0e-6 do
        {:ok, tensor}
      else
        {:error, "Distribution must sum to 1.0, got #{total}"}
      end
    end
  end

  defp compute_psi(reference, observed, epsilon) do
    ref_list = Nx.to_list(reference)
    obs_list = Nx.to_list(observed)

    bin_contributions = ref_list
    |> Enum.zip(obs_list)
    |> Enum.map(fn {ref_prop, obs_prop} ->
      # Add epsilon to prevent log(0)
      safe_ref = max(ref_prop, epsilon)
      safe_obs = max(obs_prop, epsilon)

      (obs_prop - ref_prop) * :math.log(safe_obs / safe_ref)
    end)

    total_psi = Enum.sum(bin_contributions)

    risk_level = case total_psi do
      psi when psi < 0.1 -> :no_drift
      psi when psi < 0.25 -> :moderate
      _ -> :significant
    end

    %{
      psi: total_psi,
      risk_level: risk_level,
      bin_contributions: bin_contributions
    }
  end

  @doc ~S"""
  Detect drift using configurable thresholds and metrics.

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observed` - Observed distribution [n_bins]
  - `opts` - Detection options

  ## Returns

  - `{:ok, drift_detected?}` - Boolean drift detection result
  """
  @spec detect_drift(Nx.t(), Nx.t(), keyword()) :: {:ok, boolean()} | {:error, String.t()}
  def detect_drift(reference, observed, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.1)

    case psi(reference, observed, opts) do
      {:ok, result} -> {:ok, result.psi >= threshold}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc ~S"""


  **KL Divergence - Information-Theoretic Drift Measurement**

  Kullback-Leibler divergence measures the information gained when updating
  from reference distribution to observed distribution. This asymmetric measure
  is fundamental in information theory and provides deep insights into distributional
  changes that complement symmetric measures like PSI.

  ## Mathematical Foundation

  KL(P||Q) = Σᵢ Pᵢ × ln(Pᵢ/Qᵢ)

  Where P is the "true" distribution and Q is the approximating distribution.

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observed` - Observed distribution [n_bins]
  - `opts` - Computation options (default: [])

  ## Returns

  `{:ok, %{kl_divergence: float(), interpretation: atom()}}` or `{:error, String.t()}`

  ## Examples

      reference = Nx.tensor([0.5, 0.3, 0.2])
      observed = Nx.tensor([0.4, 0.4, 0.2])

      {:ok, result} = PrismaticAlgorithms.Drift.kl_divergence(reference, observed)
      # => %{kl_divergence: 0.0513, interpretation: :low_divergence}

  """
  @spec kl_divergence(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def kl_divergence(reference, observed, _opts \\ []) do
    with {:ok, reference} <- validate_distribution(reference),
         {:ok, observed} <- validate_distribution(observed) do

      if Nx.axis_size(reference, 0) == Nx.axis_size(observed, 0) do
        try do
          result = compute_kl_divergence(reference, observed, @epsilon)
          {:ok, result}
        rescue
          e -> {:error, "KL divergence computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Reference and observed distributions must have same number of bins"}
      end
    end
  end

  @doc ~S"""


  **Jensen-Shannon Divergence - Symmetric Information Distance**

  Jensen-Shannon divergence provides a symmetric, bounded alternative to KL divergence.
  It satisfies metric properties and is particularly useful for comparing distributions
  when neither should be considered the "true" reference.

  ## Mathematical Foundation

  JS(P,Q) = ½[KL(P||M) + KL(Q||M)] where M = ½(P + Q)

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observed` - Observed distribution [n_bins]
  - `opts` - Computation options (default: [])

  ## Returns

  `{:ok, %{js_divergence: float(), similarity_percentage: float()}}` or `{:error, String.t()}`

  ## Examples

      reference = Nx.tensor([0.5, 0.3, 0.2])
      observed = Nx.tensor([0.4, 0.4, 0.2])

      {:ok, result} = PrismaticAlgorithms.Drift.js_divergence(reference, observed)
      # => %{js_divergence: 0.0128, similarity_percentage: 98.7}

  """
  @spec js_divergence(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def js_divergence(reference, observed, _opts \\ []) do
    with {:ok, reference} <- validate_distribution(reference),
         {:ok, observed} <- validate_distribution(observed) do

      if Nx.axis_size(reference, 0) == Nx.axis_size(observed, 0) do
        try do
          result = compute_js_divergence(reference, observed, @epsilon)
          {:ok, result}
        rescue
          e -> {:error, "JS divergence computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Reference and observed distributions must have same number of bins"}
      end
    end
  end

  @doc ~S"""


  **Exponential Decay Weights - Temporal Weighting Foundation**

  Generate exponentially decaying weights for time-series drift analysis.
  More recent observations receive higher weights, following the exponential
  decay model common in financial time series and signal processing.

  ## Mathematical Foundation

  w(i) = e^(-λ × i) where λ is the decay rate

  ## Parameters

  - `n` - Number of time points
  - `decay_rate` - Exponential decay parameter
  - `opts` - Options (default: [])

  ## Returns

  `{:ok, Nx.t()}` - Decay weights tensor or `{:error, String.t()}`

  ## Examples

      {:ok, weights} = PrismaticAlgorithms.Drift.exponential_decay_weights(5, 0.1)
      # => Tensor with shape {5} [1.0, 0.905, 0.819, 0.741, 0.670]

  """
  @spec exponential_decay_weights(pos_integer(), number(), keyword()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def exponential_decay_weights(n, decay_rate, opts \\ []) do
    with {:ok, _} <- Validate.positive_integer(n),
         {:ok, _} <- Validate.number_range(decay_rate, 0.0, 10.0) do
      try do
        normalize = Keyword.get(opts, :normalize, true)
        weights = compute_exponential_weights(n, decay_rate, normalize)
        {:ok, weights}
      rescue
        e -> {:error, "Weight computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""


  **Half-Life Weights - Scientific Parameterization**

  Generate exponentially decaying weights using half-life parameterization.
  This provides intuitive scientific interpretation common in pharmacology,
  physics, and other domains where decay processes are naturally described
  by half-life rather than decay rate.

  ## Mathematical Foundation

  w(i) = (1/2)^(i/t₁/₂) where t₁/₂ is the half-life

  ## Parameters

  - `n` - Number of time points
  - `half_life` - Half-life parameter (time for 50% decay)
  - `opts` - Options (default: [])

  ## Returns

  `{:ok, Nx.t()}` - Half-life decay weights or `{:error, String.t()}`

  ## Examples

      {:ok, weights} = PrismaticAlgorithms.Drift.half_life_weights(5, 3.0)
      # => Weights with 50% decay at t=3

  """
  @spec half_life_weights(pos_integer(), number(), keyword()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def half_life_weights(n, half_life, opts \\ []) do
    with {:ok, _} <- Validate.number_range(half_life, 0.001, 10_000.0) do
      decay_rate = :math.log(2.0) / half_life
      exponential_decay_weights(n, decay_rate, opts)
    end
  end

  @doc ~S"""


  **Weighted Drift Score - Temporal Aggregation**

  Aggregate multiple drift scores using temporal weighting to emphasize
  recent observations while maintaining historical context. Commonly used
  in streaming drift detection and time-series monitoring systems.

  ## Parameters

  - `drift_scores` - List of historical drift scores
  - `weights` - Temporal weights tensor
  - `opts` - Aggregation options (default: [])

  ## Returns

  `{:ok, weighted_score}` - Weighted aggregation result or `{:error, String.t()}`

  ## Examples

      scores = [0.05, 0.12, 0.18, 0.15, 0.09]
      {:ok, weights} = PrismaticAlgorithms.Drift.exponential_decay_weights(5, 0.2)
      {:ok, weighted_score} = PrismaticAlgorithms.Drift.weighted_drift_score(scores, weights)

  """
  @spec weighted_drift_score(list(number()), Nx.t(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def weighted_drift_score(drift_scores, weights, _opts \\ []) when is_list(drift_scores) do
    if length(drift_scores) == Nx.axis_size(weights, 0) do
      try do
        score_tensor = Nx.tensor(drift_scores)
        weighted_sum = Nx.dot(score_tensor, weights) |> Nx.to_number()
        weight_sum = Nx.sum(weights) |> Nx.to_number()

        if weight_sum > 0 do
          {:ok, weighted_sum / weight_sum}
        else
          {:error, "Weight sum cannot be zero"}
        end
      rescue
        e -> {:error, "Weighted score computation failed: #{Exception.message(e)}"}
      end
    else
      {:error, "Drift scores and weights must have same length"}
    end
  end

  @doc ~S"""


  **Bin Data - Histogram Creation for Drift Analysis**

  Convert continuous data into binned distributions suitable for drift detection.
  Supports multiple binning strategies including equal-width and equal-frequency
  methods with configurable bin edges.

  ## Parameters

  - `data` - Continuous data tensor [n_samples]
  - `n_bins` - Number of histogram bins
  - `opts` - Binning options (default: [])

  ## Options

  - `:method` - `:equal_width` or `:equal_frequency` (default: `:equal_width`)
  - `:min_val` - Minimum bin edge (default: data minimum)
  - `:max_val` - Maximum bin edge (default: data maximum)

  ## Returns

  `{:ok, %{proportions: Nx.t(), bin_edges: Nx.t(), counts: Nx.t()}}` or `{:error, String.t()}`

  ## Examples

      data = Nx.tensor([1.0, 2.0, 2.5, 3.0, 4.0, 4.5, 5.0])
      {:ok, result} = PrismaticAlgorithms.Drift.bin_data(data, 3)
      # => %{proportions: [0.286, 0.429, 0.286], bin_edges: [1.0, 2.33, 3.67, 5.0], counts: [2, 3, 2]}

  """
  @spec bin_data(Nx.t(), pos_integer(), keyword()) ::
          {:ok, %{proportions: Nx.t(), bin_edges: Nx.t(), counts: Nx.t()}} | {:error, String.t()}
  def bin_data(data, n_bins, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 1),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, n_bins} <- Validate.positive_integer(n_bins) do
      try do
        method = Keyword.get(opts, :method, :equal_width)
        result = compute_binning(data, n_bins, method, opts)
        {:ok, result}
      rescue
        e -> {:error, "Binning failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""


  **Rolling PSI - Time Series Drift Monitoring**

  Compute Population Stability Index over sliding windows to detect gradual
  or sudden drift patterns in time-series data. Essential for monitoring
  model performance degradation over time.

  ## Parameters

  - `reference` - Reference distribution [n_bins]
  - `observations` - Time series of observations [n_time_points, n_bins]
  - `window_size` - Size of rolling window
  - `opts` - Rolling computation options (default: [])

  ## Returns

  `{:ok, %{psi_series: Nx.t(), timestamps: list(), drift_alerts: list()}}` or `{:error, String.t()}`

  ## Examples

      reference = Nx.tensor([0.3, 0.5, 0.2])
      time_series = Nx.tensor([[0.31, 0.49, 0.2], [0.32, 0.48, 0.2], [0.4, 0.4, 0.2]])

      {:ok, result} = PrismaticAlgorithms.Drift.rolling_psi(reference, time_series, 2)
      # => Rolling PSI calculations with drift detection

  """
  @spec rolling_psi(Nx.t(), Nx.t(), pos_integer(), keyword()) ::
          {:ok, %{psi_series: Nx.t(), timestamps: list(), drift_alerts: list()}} | {:error, String.t()}
  def rolling_psi(reference, observations, window_size, opts \\ []) do
    with {:ok, reference} <- validate_distribution(reference),
         {:ok, observations} <- Validate.tensor(observations),
         {:ok, observations} <- Validate.tensor_rank(observations, 2),
         {:ok, window_size} <- Validate.positive_integer(window_size) do

      if Nx.axis_size(observations, 1) == Nx.axis_size(reference, 0) do
        try do
          threshold = Keyword.get(opts, :threshold, 0.1)
          result = compute_rolling_psi(reference, observations, window_size, threshold)
          {:ok, result}
        rescue
          e -> {:error, "Rolling PSI computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Observations must have same number of features as reference"}
      end
    end
  end

  # Private computation functions

  defp compute_kl_divergence(reference, observed, epsilon) do
    ref_list = Nx.to_list(reference)
    obs_list = Nx.to_list(observed)

    kl_value = ref_list
    |> Enum.zip(obs_list)
    |> Enum.map(fn {ref_prop, obs_prop} ->
      safe_ref = max(ref_prop, epsilon)
      safe_obs = max(obs_prop, epsilon)
      ref_prop * :math.log(safe_ref / safe_obs)
    end)
    |> Enum.sum()

    interpretation = case kl_value do
      kl when kl < 0.05 -> :low_divergence
      kl when kl < 0.15 -> :moderate_divergence
      _ -> :high_divergence
    end

    %{kl_divergence: kl_value, interpretation: interpretation}
  end

  defp compute_js_divergence(reference, observed, epsilon) do
    ref_list = Nx.to_list(reference)
    obs_list = Nx.to_list(observed)

    # Calculate Jensen midpoint
    midpoint = Enum.zip(ref_list, obs_list)
    |> Enum.map(fn {r, o} -> (r + o) / 2.0 end)

    # Calculate KL(ref || midpoint) + KL(obs || midpoint)
    kl1 = ref_list
    |> Enum.zip(midpoint)
    |> Enum.map(fn {ref_prop, mid_prop} ->
      safe_ref = max(ref_prop, epsilon)
      safe_mid = max(mid_prop, epsilon)
      ref_prop * :math.log(safe_ref / safe_mid)
    end)
    |> Enum.sum()

    kl2 = obs_list
    |> Enum.zip(midpoint)
    |> Enum.map(fn {obs_prop, mid_prop} ->
      safe_obs = max(obs_prop, epsilon)
      safe_mid = max(mid_prop, epsilon)
      obs_prop * :math.log(safe_obs / safe_mid)
    end)
    |> Enum.sum()

    js_value = 0.5 * (kl1 + kl2)
    similarity_percentage = (1.0 - js_value) * 100.0

    %{js_divergence: js_value, similarity_percentage: max(0.0, similarity_percentage)}
  end

  defp compute_exponential_weights(n, decay_rate, normalize) do
    weights = 0..(n-1)
    |> Enum.map(fn i -> :math.exp(-decay_rate * i) end)

    if normalize do
      total = Enum.sum(weights)
      normalized_weights = Enum.map(weights, fn w -> w / total end)
      Nx.tensor(normalized_weights)
    else
      Nx.tensor(weights)
    end
  end

  defp compute_binning(data, n_bins, method, opts) do
    data_list = Nx.to_list(data)
    min_val = Keyword.get(opts, :min_val, Enum.min(data_list))
    max_val = Keyword.get(opts, :max_val, Enum.max(data_list))

    bin_edges = case method do
      :equal_width ->
        width = (max_val - min_val) / n_bins
        0..n_bins |> Enum.map(fn i -> min_val + i * width end)
      :equal_frequency ->
        sorted_data = Enum.sort(data_list)
        quantiles = 0..n_bins |> Enum.map(fn i ->
          idx = round(i * length(sorted_data) / n_bins) |> min(length(sorted_data) - 1)
          Enum.at(sorted_data, idx)
        end)
        quantiles
    end

    # Count data points in each bin
    counts = 0..(n_bins-1)
    |> Enum.map(fn i ->
      left_edge = Enum.at(bin_edges, i)
      right_edge = Enum.at(bin_edges, i + 1)

      Enum.count(data_list, fn x ->
        if i == n_bins - 1 do
          x >= left_edge && x <= right_edge  # Include right edge for last bin
        else
          x >= left_edge && x < right_edge
        end
      end)
    end)

    total_count = length(data_list)
    proportions = Enum.map(counts, fn count -> count / total_count end)

    %{
      proportions: Nx.tensor(proportions),
      bin_edges: Nx.tensor(bin_edges),
      counts: Nx.tensor(counts)
    }
  end

  defp compute_rolling_psi(reference, observations, window_size, threshold) do
    obs_list = Nx.to_list(observations)
    n_points = length(obs_list)

    psi_series = (window_size-1)..(n_points-1)
    |> Enum.map(fn end_idx ->
      start_idx = end_idx - window_size + 1
      window_data = Enum.slice(obs_list, start_idx, window_size)

      # Average distributions in window
      avg_distribution = window_data
      |> Enum.reduce(fn dist, acc ->
        Enum.zip(dist, acc) |> Enum.map(fn {d, a} -> d + a end)
      end)
      |> Enum.map(fn sum -> sum / window_size end)
      |> Nx.tensor()

      case psi(reference, avg_distribution) do
        {:ok, psi_result} -> psi_result.psi
        {:error, _} -> 0.0
      end
    end)

    drift_alerts = psi_series
    |> Enum.with_index()
    |> Enum.filter(fn {psi_score, _} -> psi_score >= threshold end)
    |> Enum.map(fn {psi_score, idx} ->
      %{timestamp: idx + window_size, psi_score: psi_score, alert: :drift_detected}
    end)

    timestamps = (window_size-1)..(n_points-1) |> Enum.to_list()

    %{
      psi_series: Nx.tensor(psi_series),
      timestamps: timestamps,
      drift_alerts: drift_alerts
    }
  end

end
