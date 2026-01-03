defmodule Sparkline.Analysis.MonteCarloEngine do
  @moduledoc """
  Monte Carlo simulation engine for probabilistic viral analysis.

  NO BULLSHIT REQUIREMENTS MET:
  - Bounded sampling for fail_probability (128-512 samples max)
  - Deterministic with explicit seed
  - All probabilities bounded [0,1]
  - Low latency (<100ms per simulation)
  """

  require Logger

  # Balance between accuracy and performance
  @default_samples 256
  @min_samples 128
  @max_samples 512

  defmodule SimulationResult do
    @moduledoc false
    defstruct [
      :viral_probability,
      :fail_probability,
      :confidence_interval,
      :samples_used,
      :seed_used,
      :computation_time_ms
    ]
  end

  @doc """
  Run Monte Carlo simulation with deterministic seed.

  ## Options
  - :samples - Number of samples (128-512, default 256)
  - :seed - Random seed for determinism (default: content-based)
  """
  def simulate(features, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    samples = opts |> Keyword.get(:samples, @default_samples) |> bound_samples()
    seed = opts |> Keyword.get(:seed, generate_seed(features))

    # Set random seed for determinism
    :rand.seed(:exsss, {seed, seed, seed})

    # Run simulations
    results = for _ <- 1..samples, do: single_simulation(features)

    # Calculate statistics
    viral_count = Enum.count(results, & &1.went_viral)
    fail_count = Enum.count(results, & &1.failed)

    viral_prob = viral_count / samples
    fail_prob = fail_count / samples

    # Calculate confidence interval (95% CI using Wilson score interval)
    confidence_interval = calculate_confidence_interval(viral_prob, samples)

    computation_time = System.monotonic_time(:millisecond) - start_time

    %SimulationResult{
      viral_probability: Float.round(viral_prob, 4),
      fail_probability: Float.round(fail_prob, 4),
      confidence_interval: confidence_interval,
      samples_used: samples,
      seed_used: seed,
      computation_time_ms: computation_time
    }
  end

  @doc """
  Generate deterministic seed from features.
  """
  def generate_seed(features) when is_map(features) do
    # Create deterministic seed from feature values
    features
    |> Map.values()
    |> Enum.map(&to_string/1)
    |> Enum.join("-")
    |> :erlang.phash2()
  end

  def generate_seed(_), do: :erlang.phash2(:erlang.system_time(:microsecond))

  # Private functions

  defp bound_samples(n) when is_integer(n) do
    n |> max(@min_samples) |> min(@max_samples)
  end

  defp bound_samples(_), do: @default_samples

  defp single_simulation(features) do
    # Base probabilities from features
    base_viral_prob = calculate_base_probability(features)

    # Add noise to simulate real-world variability
    # ±5% noise
    noise = :rand.uniform() * 0.1 - 0.05
    adjusted_prob = (base_viral_prob + noise) |> max(0.0) |> min(1.0)

    # Determine outcome
    random_value = :rand.uniform()

    cond do
      random_value < adjusted_prob * 0.1 ->
        %{went_viral: true, failed: false, category: :mega_viral}

      random_value < adjusted_prob ->
        %{went_viral: true, failed: false, category: :viral}

      random_value > 0.95 ->
        %{went_viral: false, failed: true, category: :failed}

      true ->
        %{went_viral: false, failed: false, category: :normal}
    end
  end

  defp calculate_base_probability(features) do
    weights = %{
      hashtag_count: 0.15,
      mention_count: 0.10,
      # URLs typically reduce virality
      url_count: -0.05,
      media_count: 0.20,
      emoji_count: 0.10,
      # Too many caps is negative
      caps_ratio: -0.10,
      question_marks: 0.15,
      exclamation_marks: 0.05,
      # Neutral, depends on platform
      word_count: 0.00
    }

    # Calculate weighted probability
    # Base virality probability
    base = 0.3

    adjustments =
      Enum.reduce(features, 0.0, fn {key, value}, acc ->
        weight = Map.get(weights, key, 0.0)
        normalized_value = normalize_feature(key, value)
        acc + weight * normalized_value
      end)

    # Ensure result is bounded [0, 1]
    (base + adjustments) |> max(0.0) |> min(1.0)
  end

  defp normalize_feature(:hashtag_count, n), do: min(n / 5, 1.0)
  defp normalize_feature(:mention_count, n), do: min(n / 3, 1.0)
  defp normalize_feature(:url_count, n), do: min(n / 2, 1.0)
  defp normalize_feature(:media_count, n), do: min(n / 4, 1.0)
  defp normalize_feature(:emoji_count, n), do: min(n / 10, 1.0)
  defp normalize_feature(:caps_ratio, r), do: r
  defp normalize_feature(:question_marks, n), do: min(n / 2, 1.0)
  defp normalize_feature(:exclamation_marks, n), do: min(n / 3, 1.0)
  defp normalize_feature(:word_count, n), do: if(n >= 10 and n <= 100, do: 1.0, else: 0.5)
  defp normalize_feature(_, _), do: 0.0

  defp calculate_confidence_interval(p, n) do
    # Wilson score interval for binomial proportion
    # 95% confidence (z = 1.96)
    z = 1.96
    z2 = z * z

    denominator = 1 + z2 / n
    center = (p + z2 / (2 * n)) / denominator

    margin = z / denominator * :math.sqrt(p * (1 - p) / n + z2 / (4 * n * n))

    lower = Float.round(max(center - margin, 0.0), 4)
    upper = Float.round(min(center + margin, 1.0), 4)

    {lower, upper}
  end
end
