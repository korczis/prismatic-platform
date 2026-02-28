defmodule PrismaticAlgorithms.Integrity do
  @moduledoc """
  Decision stability and integrity analysis algorithms.

  Provides methods to analyze the stability of model decisions near thresholds,
  quantify decision margins, and detect potential instabilities in predictions.

  ## Mathematical Foundation

  Decision stability measures how robust a decision is to small perturbations.
  A decision with score s and threshold T has:

  - Margin: d = s - T (signed distance to threshold)
  - Stability: S = sigmoid(|d| / scale) measuring decision robustness

  Stability of 1.0 indicates extremely confident decision (far from threshold),
  while stability near 0.0 indicates precarious decision (at threshold edge).

  ## Design Principles

  - All outputs bounded to [0, 1] for stability scores
  - Deterministic computations with no randomness
  - Handles edge cases (exact threshold, extreme values)
  - Supports both single and batch predictions
  """

  alias PrismaticAlgorithms.Core.Validate

  @default_stability_scale 0.1
  @default_sensitivity_epsilon 1.0e-5

  @typedoc "Stability analysis result"
  @type stability_result :: %{
          stability: number(),
          margin: number(),
          side: :above | :below | :at_threshold,
          confidence_band: {number(), number()}
        }

  @typedoc "Batch stability analysis result"
  @type batch_stability_result :: %{
          mean_stability: number(),
          min_stability: number(),
          max_stability: number(),
          unstable_fraction: number(),
          stability_distribution: Nx.t()
        }

  @doc """
  Compute threshold stability score for a prediction score.

  The stability score measures how robust the decision is to small changes,
  using a sigmoid-based transformation of the margin.

  ## Parameters

  - `score` - Model prediction score (number or tensor)
  - `threshold` - Decision threshold

  ## Options

  - `:scale` - Scaling factor for sigmoid (default: 0.1)
    Smaller scale = sharper transition around threshold

  ## Returns

  `{:ok, stability}` where stability is in [0, 1]

  - 0.0 = at threshold (maximum uncertainty)
  - 0.5 = moderate distance from threshold
  - 1.0 = far from threshold (high certainty)

  ## Examples

      # Score far above threshold - high stability
      {:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.9, 0.5)
      # stability ~= 0.98

      # Score at threshold - low stability
      {:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.5, 0.5)
      # stability ~= 0.0

      # Score slightly above threshold
      {:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.55, 0.5)
      # stability ~= 0.38

  ## Mathematical Details

  Stability is computed as:

      S = 1 - exp(-|score - threshold| / scale)

  This provides:
  - S = 0 when score = threshold
  - S approaches 1 as |score - threshold| increases
  - Smooth, differentiable transition
  - Scale parameter controls sharpness

  """
  @spec threshold_stability(number() | Nx.t(), number(), keyword()) ::
          {:ok, number() | Nx.t()} | {:error, String.t()}
  def threshold_stability(score, threshold, opts \\ [])

  def threshold_stability(score, threshold, opts) when is_number(score) and is_number(threshold) do
    scale = Keyword.get(opts, :scale, @default_stability_scale)

    with {:ok, _} <- Validate.number_range(scale, 1.0e-12, 1000.0) do
      margin = abs(score - threshold)
      stability = 1.0 - :math.exp(-margin / scale)

      # Clamp to [0, 1] for numerical safety
      {:ok, max(0.0, min(1.0, stability))}
    end
  end

  def threshold_stability(score, threshold, opts) when is_number(threshold) do
    with {:ok, score_tensor} <- Validate.tensor(score),
         {:ok, score_tensor} <- Validate.tensor_finite(score_tensor) do
      scale = Keyword.get(opts, :scale, @default_stability_scale)

      with {:ok, _} <- Validate.number_range(scale, 1.0e-12, 1000.0) do
        try do
          margin = Nx.abs(Nx.subtract(score_tensor, threshold))
          stability = Nx.subtract(1.0, Nx.exp(Nx.negate(Nx.divide(margin, scale))))

          # Clamp to [0, 1]
          stability = Nx.max(stability, 0.0) |> Nx.min(1.0)
          {:ok, stability}
        rescue
          e -> {:error, "Stability computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute signed margin (distance) to threshold.

  The margin indicates both how far from the threshold and which side.

  ## Parameters

  - `score` - Model prediction score
  - `threshold` - Decision threshold

  ## Returns

  `{:ok, margin}` where:
  - margin > 0: score is above threshold
  - margin < 0: score is below threshold
  - margin = 0: score equals threshold

  ## Examples

      {:ok, margin} = PrismaticAlgorithms.Integrity.margin_to_threshold(0.7, 0.5)
      # margin = 0.2

      {:ok, margin} = PrismaticAlgorithms.Integrity.margin_to_threshold(0.3, 0.5)
      # margin = -0.2

  """
  @spec margin_to_threshold(number() | Nx.t(), number()) ::
          {:ok, number() | Nx.t()} | {:error, String.t()}
  def margin_to_threshold(score, threshold) when is_number(score) and is_number(threshold) do
    {:ok, score - threshold}
  end

  def margin_to_threshold(score, threshold) when is_number(threshold) do
    with {:ok, score_tensor} <- Validate.tensor(score),
         {:ok, score_tensor} <- Validate.tensor_finite(score_tensor) do
      try do
        margin = Nx.subtract(score_tensor, threshold)
        {:ok, margin}
      rescue
        e -> {:error, "Margin computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute comprehensive stability analysis for a score.

  Provides detailed stability information including margin, stability score,
  decision side, and confidence band.

  ## Parameters

  - `score` - Model prediction score
  - `threshold` - Decision threshold

  ## Options

  - `:scale` - Stability scale parameter (default: 0.1)
  - `:confidence_width` - Width for confidence band (default: 0.05)

  ## Returns

  `{:ok, stability_result()}` with full analysis details

  ## Examples

      {:ok, result} = PrismaticAlgorithms.Integrity.analyze_stability(0.65, 0.5)
      # %{
      #   stability: 0.78,
      #   margin: 0.15,
      #   side: :above,
      #   confidence_band: {0.60, 0.70}
      # }

  """
  @spec analyze_stability(number(), number(), keyword()) ::
          {:ok, stability_result()} | {:error, String.t()}
  def analyze_stability(score, threshold, opts \\ [])
      when is_number(score) and is_number(threshold) do
    scale = Keyword.get(opts, :scale, @default_stability_scale)
    confidence_width = Keyword.get(opts, :confidence_width, 0.05)

    with {:ok, stability} <- threshold_stability(score, threshold, scale: scale),
         {:ok, margin} <- margin_to_threshold(score, threshold) do
      side =
        cond do
          abs(margin) < @default_sensitivity_epsilon -> :at_threshold
          margin > 0 -> :above
          true -> :below
        end

      confidence_band = {score - confidence_width, score + confidence_width}

      {:ok,
       %{
         stability: stability,
         margin: margin,
         side: side,
         confidence_band: confidence_band
       }}
    end
  end

  @doc """
  Compute batch stability statistics for multiple predictions.

  Analyzes a batch of predictions to identify potential stability issues
  across the dataset.

  ## Parameters

  - `scores` - Tensor of prediction scores [n_samples]
  - `threshold` - Decision threshold

  ## Options

  - `:scale` - Stability scale parameter (default: 0.1)
  - `:unstable_threshold` - Stability below this is considered unstable (default: 0.3)

  ## Returns

  `{:ok, batch_stability_result()}` with aggregate statistics

  ## Examples

      scores = Nx.tensor([0.9, 0.8, 0.55, 0.51, 0.3, 0.1])
      {:ok, result} = PrismaticAlgorithms.Integrity.batch_stability_analysis(scores, 0.5)
      # %{
      #   mean_stability: 0.72,
      #   min_stability: 0.08,
      #   max_stability: 0.98,
      #   unstable_fraction: 0.33,
      #   stability_distribution: #Nx.Tensor<...>
      # }

  """
  @spec batch_stability_analysis(Nx.t(), number(), keyword()) ::
          {:ok, batch_stability_result()} | {:error, String.t()}
  def batch_stability_analysis(scores, threshold, opts \\ []) when is_number(threshold) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      scale = Keyword.get(opts, :scale, @default_stability_scale)
      unstable_threshold = Keyword.get(opts, :unstable_threshold, 0.3)

      with {:ok, _} <- Validate.number_range(unstable_threshold, 0.0, 1.0) do
        try do
          {:ok, stability_scores} = threshold_stability(scores, threshold, scale: scale)

          n_samples = Nx.axis_size(scores, 0)
          mean_stability = Nx.mean(stability_scores) |> Nx.to_number()
          min_stability = Nx.reduce_min(stability_scores) |> Nx.to_number()
          max_stability = Nx.reduce_max(stability_scores) |> Nx.to_number()

          # Count unstable predictions
          unstable_mask = Nx.less(stability_scores, unstable_threshold)
          unstable_count = Nx.sum(unstable_mask) |> Nx.to_number()
          unstable_fraction = unstable_count / n_samples

          {:ok,
           %{
             mean_stability: mean_stability,
             min_stability: min_stability,
             max_stability: max_stability,
             unstable_fraction: unstable_fraction,
             stability_distribution: stability_scores
           }}
        rescue
          e -> {:error, "Batch stability analysis failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute decision flip probability under Gaussian noise.

  Estimates the probability that adding Gaussian noise to the score
  would flip the decision (cross the threshold).

  ## Parameters

  - `score` - Model prediction score
  - `threshold` - Decision threshold
  - `noise_std` - Standard deviation of assumed noise

  ## Returns

  `{:ok, flip_probability}` in [0, 1]

  ## Examples

      # Score close to threshold with moderate noise
      {:ok, flip_prob} = PrismaticAlgorithms.Integrity.decision_flip_probability(0.52, 0.5, 0.05)
      # flip_prob ~= 0.34

      # Score far from threshold
      {:ok, flip_prob} = PrismaticAlgorithms.Integrity.decision_flip_probability(0.9, 0.5, 0.05)
      # flip_prob ~= 0.0

  ## Mathematical Details

  Under Gaussian noise with standard deviation sigma, the flip probability is:

      P(flip) = Phi((threshold - score) / sigma)  if score > threshold
      P(flip) = 1 - Phi((threshold - score) / sigma)  if score <= threshold

  where Phi is the standard normal CDF.

  """
  @spec decision_flip_probability(number(), number(), number()) ::
          {:ok, number()} | {:error, String.t()}
  def decision_flip_probability(score, threshold, noise_std)
      when is_number(score) and is_number(threshold) and is_number(noise_std) do
    with {:ok, _} <- Validate.number_range(noise_std, 1.0e-12, 1000.0) do
      # Compute z-score for threshold relative to score
      z = (threshold - score) / noise_std

      # Standard normal CDF approximation (error function based)
      # Phi(z) = 0.5 * (1 + erf(z / sqrt(2)))
      phi_z = 0.5 * (1.0 + erf(z / :math.sqrt(2.0)))

      # Flip probability depends on which side of threshold we're on
      flip_prob =
        if score > threshold do
          phi_z
        else
          1.0 - phi_z
        end

      {:ok, max(0.0, min(1.0, flip_prob))}
    end
  end

  @doc """
  Compute sensitivity of stability to threshold changes.

  Measures how much the stability score changes when the threshold shifts,
  identifying predictions that are highly sensitive to threshold tuning.

  ## Parameters

  - `score` - Model prediction score
  - `threshold` - Current decision threshold
  - `delta` - Threshold shift to analyze (default: 0.01)

  ## Returns

  `{:ok, sensitivity}` where sensitivity is the rate of stability change

  """
  @spec threshold_sensitivity(number(), number(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def threshold_sensitivity(score, threshold, opts \\ [])
      when is_number(score) and is_number(threshold) do
    delta = Keyword.get(opts, :delta, 0.01)
    scale = Keyword.get(opts, :scale, @default_stability_scale)

    with {:ok, _} <- Validate.number_range(delta, 1.0e-10, 1.0) do
      with {:ok, stability_base} <- threshold_stability(score, threshold, scale: scale),
           {:ok, stability_shifted} <- threshold_stability(score, threshold + delta, scale: scale) do
        sensitivity = abs(stability_shifted - stability_base) / delta
        {:ok, sensitivity}
      end
    end
  end

  @doc """
  Identify the most unstable predictions in a batch.

  Returns indices of predictions with stability below the threshold,
  sorted by stability (most unstable first).

  ## Parameters

  - `scores` - Tensor of prediction scores [n_samples]
  - `threshold` - Decision threshold

  ## Options

  - `:scale` - Stability scale parameter (default: 0.1)
  - `:stability_cutoff` - Stability threshold for "unstable" (default: 0.5)
  - `:max_results` - Maximum number of indices to return (default: all)

  ## Returns

  `{:ok, %{indices: [...], stability_scores: [...]}}`

  """
  @spec find_unstable_predictions(Nx.t(), number(), keyword()) ::
          {:ok, %{indices: [non_neg_integer()], stability_scores: [number()]}} | {:error, String.t()}
  def find_unstable_predictions(scores, threshold, opts \\ []) when is_number(threshold) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      scale = Keyword.get(opts, :scale, @default_stability_scale)
      stability_cutoff = Keyword.get(opts, :stability_cutoff, 0.5)
      max_results = Keyword.get(opts, :max_results, nil)

      with {:ok, stability_scores} <- threshold_stability(scores, threshold, scale: scale) do
        try do
          stability_list = Nx.to_list(stability_scores)

          # Find unstable predictions with their indices
          unstable =
            stability_list
            |> Enum.with_index()
            |> Enum.filter(fn {stability, _idx} -> stability < stability_cutoff end)
            |> Enum.sort_by(fn {stability, _idx} -> stability end)

          # Apply max_results limit
          unstable =
            if max_results do
              Enum.take(unstable, max_results)
            else
              unstable
            end

          indices = Enum.map(unstable, fn {_s, idx} -> idx end)
          stabilities = Enum.map(unstable, fn {s, _idx} -> s end)

          {:ok, %{indices: indices, stability_scores: stabilities}}
        rescue
          e -> {:error, "Finding unstable predictions failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute stability curve across threshold range.

  Generates stability scores for a fixed score across a range of thresholds,
  useful for understanding threshold sensitivity.

  ## Parameters

  - `score` - Model prediction score
  - `threshold_range` - Tuple {min_threshold, max_threshold}
  - `n_points` - Number of points in the curve (default: 100)

  ## Returns

  `{:ok, %{thresholds: Nx.t(), stabilities: Nx.t()}}`

  """
  @spec stability_curve(number(), {number(), number()}, keyword()) ::
          {:ok, %{thresholds: Nx.t(), stabilities: Nx.t()}} | {:error, String.t()}
  def stability_curve(score, {min_threshold, max_threshold}, opts \\ [])
      when is_number(score) and is_number(min_threshold) and is_number(max_threshold) do
    if min_threshold >= max_threshold do
      {:error, "min_threshold must be less than max_threshold"}
    else
      n_points = Keyword.get(opts, :n_points, 100)
      scale = Keyword.get(opts, :scale, @default_stability_scale)

      with {:ok, n_points} <- Validate.positive_integer(n_points) do
        try do
          # Generate threshold range
          step = (max_threshold - min_threshold) / (n_points - 1)

          thresholds =
            Enum.map(0..(n_points - 1), fn i -> min_threshold + i * step end)

          stabilities =
            Enum.map(thresholds, fn t ->
              {:ok, s} = threshold_stability(score, t, scale: scale)
              s
            end)

          {:ok,
           %{
             thresholds: Nx.tensor(thresholds),
             stabilities: Nx.tensor(stabilities)
           }}
        rescue
          e -> {:error, "Stability curve computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  # Error function approximation for normal CDF computation
  # Uses Horner's method for polynomial approximation
  defp erf(x) when x < 0, do: -erf(-x)

  defp erf(x) do
    # Constants for approximation
    a1 = 0.254829592
    a2 = -0.284496736
    a3 = 1.421413741
    a4 = -1.453152027
    a5 = 1.061405429
    p = 0.3275911

    t = 1.0 / (1.0 + p * x)
    t2 = t * t
    t3 = t2 * t
    t4 = t3 * t
    t5 = t4 * t

    1.0 - (a1 * t + a2 * t2 + a3 * t3 + a4 * t4 + a5 * t5) * :math.exp(-x * x)
  end
end
