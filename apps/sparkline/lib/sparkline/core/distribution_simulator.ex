# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Sparkline.Core.DistributionSimulator do
  @moduledoc """
  Monte Carlo Distribution Simulator for Early Engagement Prediction

  Implements deterministic Monte Carlo simulation for predicting content
  engagement distribution in the first 24 hours after posting.

  Features:
  - Deterministic random number generation (same seed → same results)
  - N=1000 simulation iterations (configurable)
  - Exponential decay modeling for engagement timeline
  - Platform-specific amplification factors
  - Viral threshold detection
  - P50, P75, P90 percentile calculations

  Performance target: < 100ms per analysis
  """

  require Logger

  @default_iterations 1000
  @viral_threshold_multiplier 10
  @performance_budget_ms 100

  # Platform amplification factors
  @platform_amplifiers %{
    # High viral potential
    "tiktok" => 1.5,
    # Strong visual engagement
    "instagram" => 1.3,
    # Real-time engagement
    "x" => 1.2,
    # Real-time engagement
    "twitter" => 1.2,
    # Professional, slower spread
    "linkedin" => 0.8,
    # Note: threads is canonicalized to facebook, keeping for backward compatibility
    "threads" => 0.9,
    # Facebook/Threads: moderate to declining organic reach
    "facebook" => 0.9
  }

  # Audience type modifiers
  @audience_modifiers %{
    # Higher engagement
    "creative" => 1.3,
    # Baseline
    "general" => 1.0,
    # More selective engagement
    "professional" => 0.85,
    # Niche audience
    "technical" => 0.75
  }

  # Content goal impact on engagement curves
  @goal_curves %{
    # Quick peak, fast decay
    "engagement" => :steep,
    # Gradual build, slower decay
    "awareness" => :sustained,
    # Slow build, long tail
    "education" => :gradual,
    # Moderate peak, focused audience
    "conversion" => :targeted
  }

  @doc """
  Run Monte Carlo simulation for engagement distribution.

  ## Parameters
  - confidence_score: LITE engine confidence (0.0-1.0)
  - platform: Target platform string
  - deterministic_seed: Seed for reproducible results
  - options: Optional parameters
    - iterations: Number of simulation runs (default: 1000)
    - target_audience: Audience type (default: "general")
    - content_goal: Content goal (default: "engagement")

  ## Returns
  Map with distribution statistics and predictions.
  """
  @spec simulate(float(), String.t(), integer(), keyword()) :: map()
  def simulate(confidence_score, platform, deterministic_seed, options \\ []) do
    start_time = System.monotonic_time(:millisecond)

    # Extract options with defaults
    iterations = Keyword.get(options, :iterations, @default_iterations)
    target_audience = Keyword.get(options, :target_audience, "general")
    content_goal = Keyword.get(options, :content_goal, "engagement")

    # Ensure we have a valid seed (default to hash of current time if nil)
    valid_seed = deterministic_seed || :erlang.phash2({System.monotonic_time(), self()})

    # Initialize deterministic RNG
    :rand.seed(:exsss, {valid_seed, valid_seed, valid_seed})

    # Run parallel simulations for performance
    # Ensure chunk_size is at least 1
    chunk_size = max(1, div(iterations, System.schedulers_online()))

    samples =
      1..iterations
      |> Enum.chunk_every(chunk_size)
      |> Task.async_stream(
        fn chunk ->
          # Each task needs its own RNG state
          :rand.seed(
            :exsss,
            {deterministic_seed + Enum.at(chunk, 0), deterministic_seed, deterministic_seed}
          )

          Enum.map(chunk, fn _i ->
            simulate_single_engagement(
              confidence_score,
              platform,
              target_audience,
              content_goal
            )
          end)
        end,
        max_concurrency: System.schedulers_online(),
        timeout: 5000
      )
      |> Enum.flat_map(fn {:ok, results} -> results end)

    # Calculate statistics
    sorted_samples = Enum.sort(samples)
    percentiles = calculate_percentiles(sorted_samples)

    # Model hourly engagement with exponential decay
    hourly_engagement =
      model_hourly_engagement(
        percentiles.p50,
        platform,
        content_goal
      )

    # Calculate early metrics
    early_metrics = calculate_early_metrics(hourly_engagement)

    # Detect viral probability
    viral_prob = calculate_viral_probability(samples, confidence_score)

    # Find peak window
    peak_window = find_peak_performance_window(hourly_engagement)

    # Generate reach forecast
    reach_forecast =
      generate_reach_forecast(
        percentiles,
        hourly_engagement,
        platform
      )

    # Check performance budget
    processing_time = System.monotonic_time(:millisecond) - start_time

    if processing_time > @performance_budget_ms do
      Logger.warning("Distribution simulation exceeded budget: #{processing_time}ms")
    end

    %{
      iterations_run: iterations,
      processing_time_ms: processing_time,
      convergence_achieved: check_convergence(samples),
      viral_probability: viral_prob,
      engagement_distribution: percentiles,
      early_hours_performance: early_metrics,
      peak_performance_window: peak_window,
      reach_forecast: reach_forecast,
      confidence_factors: %{
        base_confidence: confidence_score,
        platform_amplifier: Map.get(@platform_amplifiers, platform, 1.0),
        audience_modifier: Map.get(@audience_modifiers, target_audience, 1.0)
      }
    }
  end

  # Simulate a single engagement outcome
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_single_engagement(confidence, platform, audience, goal) do
    # Base engagement from confidence score
    # Scale to realistic engagement numbers
    base = confidence * 1000

    # Apply platform amplification
    platform_factor = Map.get(@platform_amplifiers, platform, 1.0)

    # Apply audience modifier
    audience_factor = Map.get(@audience_modifiers, audience, 1.0)

    # Add controlled randomness (log-normal distribution for realistic engagement)
    # Using Box-Muller transform for normal distribution, then exp for log-normal
    u1 = :rand.uniform()
    u2 = :rand.uniform()
    normal = :math.sqrt(-2 * :math.log(u1)) * :math.cos(2 * :math.pi() * u2)

    # Log-normal parameters tuned for realistic engagement distribution
    # Mean of underlying normal
    mu = 0.0
    # Std dev of underlying normal (controls spread)
    sigma = 0.5

    random_factor = :math.exp(mu + sigma * normal)

    # Goal-based adjustment
    goal_factor =
      case Map.get(@goal_curves, goal, :steep) do
        # Higher peak engagement
        :steep -> 1.2
        # Balanced engagement
        :sustained -> 1.0
        # Lower initial, longer tail
        :gradual -> 0.9
        # Focused audience
        :targeted -> 0.95
      end

    # Calculate final engagement
    engagement = base * platform_factor * audience_factor * goal_factor * random_factor

    # Apply realistic bounds (min 10, max 1M engagements)
    engagement |> max(10.0) |> min(1_000_000.0)
  end

  # Calculate distribution percentiles
  defp calculate_percentiles(sorted_samples) do
    len = Enum.count(sorted_samples)

    get_percentile = fn p ->
      idx = round(len * p)
      Enum.at(sorted_samples, max(0, idx - 1))
    end

    %{
      p10: get_percentile.(0.10),
      p25: get_percentile.(0.25),
      p50: get_percentile.(0.50),
      p75: get_percentile.(0.75),
      p90: get_percentile.(0.90)
    }
  end

  # Model hourly engagement with exponential decay
  defp model_hourly_engagement(median_engagement, platform, goal) do
    # Decay parameters based on platform
    {alpha, beta} =
      case platform do
        # Sharp peak, fast decay
        "tiktok" -> {2.0, 0.15}
        # High peak, moderate decay
        "instagram" -> {1.8, 0.12}
        # Moderate peak, slower decay
        p when p in ["x", "twitter"] -> {1.5, 0.10}
        # Lower peak, slow decay
        "linkedin" -> {1.2, 0.08}
        # Default
        _ -> {1.5, 0.10}
      end

    # Adjust for content goal
    {alpha, beta} =
      case Map.get(@goal_curves, goal, :steep) do
        # Faster rise and fall
        :steep -> {alpha * 1.2, beta * 1.3}
        # Slower decay
        :sustained -> {alpha * 0.9, beta * 0.8}
        # Very gradual
        :gradual -> {alpha * 0.7, beta * 0.6}
        # No change
        :targeted -> {alpha, beta}
      end

    # Generate 24-hour engagement curve using modified exponential decay
    for hour <- 0..23 do
      if hour == 0 do
        # First hour gets initial spike
        median_engagement * alpha
      else
        # Exponential decay with platform-specific parameters
        median_engagement * alpha * :math.exp(-beta * hour)
      end
    end
  end

  # Calculate early hours (0-6h) performance metrics
  defp calculate_early_metrics(hourly_engagement) do
    early_hours = Enum.take(hourly_engagement, 6)

    %{
      hour_0_1: Enum.at(early_hours, 0, 0),
      hour_1_2: Enum.at(early_hours, 1, 0),
      hour_2_3: Enum.at(early_hours, 2, 0),
      hour_3_4: Enum.at(early_hours, 3, 0),
      hour_4_5: Enum.at(early_hours, 4, 0),
      hour_5_6: Enum.at(early_hours, 5, 0),
      cumulative_6h: Enum.sum(early_hours),
      percentage_of_24h: calculate_early_percentage(early_hours, hourly_engagement)
    }
  end

  defp calculate_early_percentage(early_hours, all_hours) do
    early_sum = Enum.sum(early_hours)
    total_sum = Enum.sum(all_hours)

    if total_sum > 0 do
      Float.round(early_sum / total_sum * 100, 1)
    else
      0.0
    end
  end

  # Calculate probability of viral spread
  defp calculate_viral_probability(samples, base_confidence) do
    if Enum.empty?(samples) do
      0.0
    else
      # Calculate mean and viral threshold
      sample_count = Enum.count(samples)
      mean = Enum.sum(samples) / sample_count
      viral_threshold = mean * @viral_threshold_multiplier

      # Count samples exceeding viral threshold
      viral_count = Enum.count(samples, &(&1 > viral_threshold))
      raw_probability = viral_count / sample_count

      # Adjust by base confidence (viral content needs good base quality)
      adjusted_probability = raw_probability * (0.5 + base_confidence * 0.5)

      # Add minimum baseline - all content has some viral potential
      # Use confidence as a factor for baseline (higher confidence = higher baseline)
      baseline = 0.02 + base_confidence * 0.03

      # Take the maximum of calculated probability and baseline
      viral_prob = max(adjusted_probability, baseline)

      # Cap at realistic maximum (very rare for >50% viral probability)
      min(viral_prob, 0.5)
    end
  end

  # Find the optimal 3-hour posting window
  defp find_peak_performance_window(hourly_engagement) do
    # Find best consecutive 3-hour window
    windows =
      for start_hour <- 0..21 do
        window_engagement =
          hourly_engagement
          |> Enum.slice(start_hour, 3)
          |> Enum.sum()

        {start_hour, window_engagement}
      end

    {best_start, best_engagement} = Enum.max_by(windows, fn {_, engagement} -> engagement end)

    %{
      start_hour: best_start,
      end_hour: best_start + 2,
      expected_engagement: Float.round(best_engagement, 1),
      percentage_of_daily: calculate_window_percentage(best_engagement, hourly_engagement)
    }
  end

  defp calculate_window_percentage(window_sum, all_hours) do
    total = Enum.sum(all_hours)

    if total > 0 do
      Float.round(window_sum / total * 100, 1)
    else
      0.0
    end
  end

  # Generate reach forecast over multiple time horizons
  defp generate_reach_forecast(percentiles, hourly_engagement, platform) do
    # Calculate cumulative reach
    hour_24_total = Enum.sum(hourly_engagement)

    # Platform-specific decay factors for multi-day reach
    decay_factor =
      case platform do
        # Algorithm can revive content
        "tiktok" -> 0.3
        # Stories + feed longevity
        "instagram" -> 0.2
        # Very short lifespan
        p when p in ["x", "twitter"] -> 0.1
        # Professional content has legs
        "linkedin" -> 0.4
        _ -> 0.2
      end

    %{
      hour_1: Enum.at(hourly_engagement, 0, 0),
      hour_6: Enum.sum(Enum.take(hourly_engagement, 6)),
      hour_24: hour_24_total,
      day_3: hour_24_total * (1 + decay_factor * 2),
      day_7: hour_24_total * (1 + decay_factor * 3),
      day_30: hour_24_total * (1 + decay_factor * 4),
      percentile_ranges: %{
        p50_24h: percentiles.p50,
        p75_24h: percentiles.p75,
        p90_24h: percentiles.p90
      }
    }
  end

  # Check if simulation has converged (coefficient of variation < threshold)
  defp check_convergence(samples) do
    sample_count = Enum.count(samples)

    cond do
      sample_count < 100 ->
        false

      true ->
        mean = Enum.sum(samples) / sample_count

        if mean == 0 do
          false
        else
          variance =
            samples
            |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
            |> Enum.sum()
            |> Kernel./(sample_count)

          std_dev = :math.sqrt(variance)
          coefficient_of_variation = std_dev / mean

          # Converged if CV < 0.1 (10% relative standard deviation)
          coefficient_of_variation < 0.1
        end
    end
  end

  @doc """
  Validate input parameters.
  """
  def validate_params(confidence, platform, seed, options) do
    with :ok <- validate_confidence(confidence),
         :ok <- validate_platform(platform),
         :ok <- validate_seed(seed),
         :ok <- validate_options(options) do
      :ok
    end
  end

  defp validate_confidence(confidence)
       when is_float(confidence) and confidence >= 0.0 and confidence <= 1.0, do: :ok

  defp validate_confidence(_), do: {:error, "Confidence must be float between 0.0 and 1.0"}

  defp validate_platform(platform)
       # threads is kept for backward compatibility but canonicalized to facebook
       when platform in ["x", "twitter", "linkedin", "instagram", "tiktok", "threads", "facebook"],
       do: :ok

  defp validate_platform(_), do: {:error, "Invalid platform"}

  defp validate_seed(seed) when is_integer(seed) and seed >= 0, do: :ok
  defp validate_seed(_), do: {:error, "Seed must be non-negative integer"}

  defp validate_options(options) when is_list(options) do
    Enum.reduce_while(options, :ok, fn
      {:iterations, n}, :ok when is_integer(n) and n >= 100 and n <= 10_000 ->
        {:cont, :ok}

      {:target_audience, a}, :ok when a in ["general", "professional", "technical", "creative"] ->
        {:cont, :ok}

      {:content_goal, g}, :ok when g in ["engagement", "education", "conversion", "awareness"] ->
        {:cont, :ok}

      {key, _}, :ok when key in [:iterations, :target_audience, :content_goal] ->
        {:halt, {:error, "Invalid value for option: #{key}"}}

      {key, _}, :ok ->
        {:halt, {:error, "Unknown option: #{key}"}}
    end)
  end

  defp validate_options(_), do: {:error, "Options must be a keyword list"}
end
