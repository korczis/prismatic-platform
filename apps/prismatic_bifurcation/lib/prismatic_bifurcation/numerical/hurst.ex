defmodule PrismaticBifurcation.Numerical.Hurst do
  @moduledoc """
  Hurst Exponent estimation for long-term memory and self-similarity analysis.

  Provides multiple methods for estimating the Hurst exponent (H), a key measure
  of long-range dependence and fractality in time series data.

  ## Mathematical Background

  ### Hurst Exponent Theory

  The Hurst exponent (H) was developed by Harold Edwin Hurst (1951) while studying
  the long-term storage capacity of reservoirs on the Nile River. It quantifies the
  relative tendency of a time series to either regress to the mean or cluster in
  a direction.

  ### Interpretation

  | H Value | Behavior | Description |
  |---------|----------|-------------|
  | H = 0.5 | Random walk | No long-term memory, uncorrelated increments |
  | H > 0.5 | Persistent | Trending behavior, positive autocorrelation |
  | H < 0.5 | Anti-persistent | Mean-reverting, negative autocorrelation |
  | H = 1.0 | Perfect persistence | Strongly trending, long memory |
  | H = 0.0 | Perfect anti-persistence | Strong mean reversion |

  ### Applications

  - **Financial Markets**: Detecting trends vs mean-reversion in asset prices
  - **Network Traffic**: Analyzing self-similar patterns in data flows
  - **Hydrology**: Long-range dependence in river flows and rainfall
  - **Geophysics**: Fractal analysis of geological formations
  - **Biomedical**: Heart rate variability and neural activity
  - **Bifurcation Analysis**: Early warning signals of regime changes

  ## Estimation Methods

  ### 1. Rescaled Range (R/S) Analysis

  Classical method developed by Hurst. For a time series of length n:
  1. Calculate mean and standard deviation
  2. Create cumulative deviations from mean
  3. Compute range R = max(cumulative) - min(cumulative)
  4. Compute rescaled range R/S = R / std_dev
  5. H is estimated from: E[R/S] ~ n^H

  ### 2. Detrended Fluctuation Analysis (DFA)

  Uses the DFA exponent (alpha) to estimate H:
  - For stationary signals (0.5 < alpha < 1): H = alpha
  - For non-stationary signals (alpha > 1): H = alpha - 1

  ### 3. Aggregated Variance Method

  Based on the scaling of variance with aggregation level:
  - Aggregate series into blocks of size m
  - Compute variance of block means
  - Var(m) ~ m^(2H-2) for large m
  - H is estimated from log-log regression

  ## Relationship to Other Measures

  - **DFA Exponent (alpha)**: H = alpha (stationary) or H = alpha - 1 (non-stationary)
  - **Fractal Dimension (D)**: D = 2 - H (for self-affine processes)
  - **Spectral Exponent (beta)**: beta = 2H + 1 (power spectrum ~ f^(-beta))

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.Hurst
      iex> # White noise should have H approximately 0.5
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> white_noise = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, h} = Hurst.estimate(white_noise, method: :rs)
      iex> h > 0.3 and h < 0.7
      true

      iex> alias PrismaticBifurcation.Numerical.Hurst
      iex> # Classify behavior based on H
      iex> Hurst.classify_behavior(0.7)
      :persistent

  ## References

  - Hurst, H.E. (1951). "Long-term storage capacity of reservoirs."
    Transactions of the American Society of Civil Engineers, 116, 770-808.
  - Mandelbrot, B.B., Wallis, J.R. (1969). "Some long-run properties of
    geophysical records." Water Resources Research, 5(2), 321-340.
  - Peng, C.K., et al. (1994). "Mosaic organization of DNA nucleotides."
    Physical Review E, 49(2), 1685.

  """

  alias PrismaticBifurcation.Numerical.DFA
  alias PrismaticBifurcation.Numerical.Statistics

  @type signal :: [float()]
  @type result :: {:ok, float()} | {:error, atom()}
  @type interval :: {:ok, {float(), float()}} | {:error, atom()}

  @epsilon 1.0e-10
  @default_min_block 8
  @default_num_blocks 15

  # ============================================================================
  # Main Estimation Functions
  # ============================================================================

  @doc """
  Estimate the Hurst exponent using a specified method or composite estimation.

  This is the primary entry point for Hurst exponent estimation. By default,
  it uses the R/S method, but can use DFA or variance methods, or compute
  a weighted composite of multiple methods.

  ## Parameters

  - `data` - Time series data (list of floats)
  - `opts` - Options:
    - `:method` - Estimation method: `:rs`, `:dfa`, `:variance`, `:composite` (default: `:rs`)
    - `:min_block` - Minimum block size for R/S analysis (default: 8)
    - `:num_blocks` - Number of block sizes to use (default: 15)
    - `:dfa_opts` - Options to pass to DFA method

  ## Returns

  `{:ok, hurst_exponent}` where H is between 0 and 1, or `{:error, reason}`

  ## Examples

      iex> # White noise (H approximately 0.5)
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.estimate(data)
      iex> h > 0.3 and h < 0.7
      true

      iex> # Using DFA method
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.estimate(data, method: :dfa)
      iex> h > 0.3 and h < 0.7
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Hurst.estimate([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

      iex> # Constant data
      iex> PrismaticBifurcation.Numerical.Hurst.estimate(List.duplicate(5.0, 100))
      {:error, :zero_variance}

  """
  @spec estimate(signal(), keyword()) :: result()
  def estimate(data, opts \\ []) when is_list(data) do
    method = Keyword.get(opts, :method, :rs)

    case method do
      :rs -> rs_method(data, opts)
      :dfa -> dfa_method(data, opts)
      :variance -> variance_method(data, opts)
      :composite -> composite_estimate(data, opts)
      _ -> {:error, :invalid_method}
    end
  end

  @doc """
  Estimate Hurst exponent using Rescaled Range (R/S) analysis.

  The classical method developed by Hurst. Computes the R/S statistic
  for multiple block sizes and estimates H from the scaling relationship.

  ## Algorithm

  For each block size n:
  1. Divide series into non-overlapping blocks of size n
  2. For each block:
     a. Compute mean and standard deviation
     b. Create cumulative deviations from mean
     c. Compute Range = max(cumulative) - min(cumulative)
     d. Compute R/S = Range / std_dev
  3. Average R/S across all blocks
  4. Estimate H from log(R/S) ~ H * log(n)

  ## Parameters

  - `data` - Time series data
  - `opts` - Options:
    - `:min_block` - Minimum block size (default: 8)
    - `:num_blocks` - Number of block sizes (default: 15)

  ## Returns

  `{:ok, hurst_exponent}` or `{:error, reason}`

  ## Examples

      iex> # White noise should have H approximately 0.5
      iex> :rand.seed(:exsss, {42, 42, 42})
      iex> data = for _ <- 1..1024, do: :rand.normal()
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.rs_method(data)
      iex> h > 0.35 and h < 0.65
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Hurst.rs_method([1.0, 2.0])
      {:error, :insufficient_data}

      iex> # Constant data
      iex> PrismaticBifurcation.Numerical.Hurst.rs_method(List.duplicate(1.0, 100))
      {:error, :zero_variance}

  """
  @spec rs_method(signal(), keyword()) :: result()
  def rs_method(data, opts \\ []) when is_list(data) do
    n = length(data)
    min_block = Keyword.get(opts, :min_block, @default_min_block)
    num_blocks = Keyword.get(opts, :num_blocks, @default_num_blocks)

    cond do
      n < 32 ->
        {:error, :insufficient_data}

      min_block < 4 ->
        {:error, :invalid_block_size}

      true ->
        # Check for zero variance
        variance = Statistics.variance(data)
        if variance < @epsilon do
          {:error, :zero_variance}
        else
          # Generate block sizes (logarithmically spaced)
          max_block = div(n, 2)
          block_sizes = generate_block_sizes(min_block, max_block, num_blocks)

          # Compute R/S for each block size
          rs_values = block_sizes
            |> Enum.map(fn block_size ->
              {block_size, compute_rs_for_block_size(data, block_size)}
            end)
            |> Enum.filter(fn {_size, rs} -> rs > @epsilon end)

          if length(rs_values) < 3 do
            {:error, :insufficient_valid_blocks}
          else
            # Linear regression on log-log scale
            log_pairs = Enum.map(rs_values, fn {block_size, rs} ->
              {:math.log(block_size), :math.log(rs)}
            end)

            compute_slope(log_pairs)
          end
        end
    end
  end

  @doc """
  Estimate Hurst exponent using Detrended Fluctuation Analysis.

  Leverages the DFA module to compute the scaling exponent alpha,
  then converts to Hurst exponent based on the stationarity of the signal.

  ## Conversion

  - For stationary signals (0.5 < alpha <= 1.0): H = alpha
  - For non-stationary signals (alpha > 1.0): H = alpha - 1

  ## Parameters

  - `data` - Time series data
  - `opts` - Options passed to DFA analysis

  ## Returns

  `{:ok, hurst_exponent}` or `{:error, reason}`

  ## Examples

      iex> # White noise
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.dfa_method(data)
      iex> h > 0.3 and h < 0.7
      true

      iex> # Brownian motion (integrated white noise)
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> white = for _ <- 1..512, do: :rand.normal()
      iex> brownian = Enum.scan(white, 0.0, &(&1 + &2))
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.dfa_method(brownian)
      iex> h > 0.3 and h < 0.7
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Hurst.dfa_method([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec dfa_method(signal(), keyword()) :: result()
  def dfa_method(data, opts \\ []) when is_list(data) do
    dfa_opts = Keyword.get(opts, :dfa_opts, [])

    case DFA.dfa_exponent(data, dfa_opts) do
      {:ok, alpha} ->
        # Convert DFA exponent to Hurst exponent
        # For alpha < 0.5 (anti-persistent): H = alpha (direct mapping)
        # For 0.5 <= alpha <= 1.0 (stationary): H = alpha
        # For alpha > 1.0 (non-stationary): H = alpha - 1
        h = cond do
          alpha < 0.5 -> alpha
          alpha >= 0.5 and alpha <= 1.0 -> alpha
          alpha > 1.0 -> alpha - 1.0
        end
        # Clamp to valid range [0, 1]
        {:ok, max(0.0, min(1.0, h))}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Estimate Hurst exponent using the Aggregated Variance method.

  Based on the scaling property that for a self-similar process,
  the variance of aggregated series scales as: Var(m) ~ m^(2H-2)

  ## Algorithm

  1. Aggregate series into blocks of size m
  2. Compute variance of block means for each m
  3. Estimate 2H-2 from log-log regression of Var vs m
  4. Solve for H

  ## Parameters

  - `data` - Time series data
  - `opts` - Options:
    - `:min_block` - Minimum aggregation level (default: 8)
    - `:num_blocks` - Number of aggregation levels (default: 15)

  ## Returns

  `{:ok, hurst_exponent}` or `{:error, reason}`

  ## Examples

      iex> # White noise
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..1024, do: :rand.normal()
      iex> {:ok, h} = PrismaticBifurcation.Numerical.Hurst.variance_method(data)
      iex> h > 0.2 and h < 0.8
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Hurst.variance_method([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec variance_method(signal(), keyword()) :: result()
  def variance_method(data, opts \\ []) when is_list(data) do
    n = length(data)
    min_block = Keyword.get(opts, :min_block, @default_min_block)
    num_blocks = Keyword.get(opts, :num_blocks, @default_num_blocks)

    cond do
      n < 64 ->
        {:error, :insufficient_data}

      min_block < 2 ->
        {:error, :invalid_block_size}

      true ->
        variance = Statistics.variance(data)
        if variance < @epsilon do
          {:error, :zero_variance}
        else
          # Generate aggregation levels
          max_block = div(n, 4)
          block_sizes = generate_block_sizes(min_block, max_block, num_blocks)

          # Compute aggregated variance for each level
          var_values = block_sizes
            |> Enum.map(fn m ->
              agg_var = compute_aggregated_variance(data, m)
              {m, agg_var}
            end)
            |> Enum.filter(fn {_m, var} -> var > @epsilon end)

          if length(var_values) < 3 do
            {:error, :insufficient_valid_blocks}
          else
            # Linear regression: log(Var) = (2H-2) * log(m) + const
            log_pairs = Enum.map(var_values, fn {m, var} ->
              {:math.log(m), :math.log(var)}
            end)

            case compute_slope(log_pairs) do
              {:ok, slope} ->
                # slope = 2H - 2, so H = (slope + 2) / 2
                h = (slope + 2.0) / 2.0
                # Clamp to valid range
                h_clamped = max(0.0, min(1.0, h))
                {:ok, h_clamped}

              {:error, reason} ->
                {:error, reason}
            end
          end
        end
    end
  end

  @doc """
  Compute the rescaled range (R/S) statistic for a specific block size.

  The R/S statistic measures the ratio of the range of cumulative deviations
  to the standard deviation.

  ## Parameters

  - `data` - Time series data
  - `block_size` - Size of blocks to analyze

  ## Returns

  `{:ok, rs_statistic}` or `{:error, reason}`

  ## Examples

      iex> data = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
      iex> {:ok, rs} = PrismaticBifurcation.Numerical.Hurst.rescaled_range(data, 4)
      iex> rs > 0
      true

      iex> PrismaticBifurcation.Numerical.Hurst.rescaled_range([1.0, 2.0], 4)
      {:error, :block_exceeds_length}

      iex> PrismaticBifurcation.Numerical.Hurst.rescaled_range(List.duplicate(5.0, 10), 5)
      {:error, :zero_variance}

  """
  @spec rescaled_range(signal(), pos_integer()) :: result()
  def rescaled_range(data, block_size) when is_list(data) and is_integer(block_size) do
    n = length(data)

    cond do
      block_size > n ->
        {:error, :block_exceeds_length}

      block_size < 2 ->
        {:error, :invalid_block_size}

      true ->
        rs = compute_rs_for_block_size(data, block_size)
        if rs < @epsilon do
          {:error, :zero_variance}
        else
          {:ok, rs}
        end
    end
  end

  @doc """
  Classify the type of behavior based on Hurst exponent value.

  ## Parameters

  - `h` - Hurst exponent value

  ## Returns

  Atom indicating behavior classification

  ## Examples

      iex> PrismaticBifurcation.Numerical.Hurst.classify_behavior(0.5)
      :random_walk

      iex> PrismaticBifurcation.Numerical.Hurst.classify_behavior(0.7)
      :persistent

      iex> PrismaticBifurcation.Numerical.Hurst.classify_behavior(0.3)
      :anti_persistent

      iex> PrismaticBifurcation.Numerical.Hurst.classify_behavior(0.9)
      :strongly_persistent

      iex> PrismaticBifurcation.Numerical.Hurst.classify_behavior(0.1)
      :strongly_anti_persistent

  """
  @spec classify_behavior(float()) :: atom()
  def classify_behavior(h) when is_float(h) or is_integer(h) do
    h = h * 1.0  # Ensure float

    cond do
      h < 0.2 -> :strongly_anti_persistent
      h >= 0.2 and h < 0.4 -> :anti_persistent
      h >= 0.4 and h < 0.6 -> :random_walk
      h >= 0.6 and h < 0.8 -> :persistent
      h >= 0.8 -> :strongly_persistent
    end
  end

  @doc """
  Compute a confidence interval for the Hurst exponent estimate.

  Uses the asymptotic distribution of the R/S statistic to estimate
  confidence bounds for H.

  ## Parameters

  - `h` - Estimated Hurst exponent
  - `n` - Sample size used in estimation
  - `confidence` - Confidence level (default: 0.95)

  ## Returns

  `{:ok, {lower_bound, upper_bound}}` or `{:error, reason}`

  ## Examples

      iex> {:ok, {lower, upper}} = PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 256, 0.95)
      iex> lower < 0.5 and upper > 0.5
      true

      iex> # Higher confidence = wider interval
      iex> {:ok, {l1, u1}} = PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 256, 0.90)
      iex> {:ok, {l2, u2}} = PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 256, 0.99)
      iex> (u2 - l2) > (u1 - l1)
      true

      iex> # Larger sample = narrower interval
      iex> {:ok, {l1, u1}} = PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 100, 0.95)
      iex> {:ok, {l2, u2}} = PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 1000, 0.95)
      iex> (u1 - l1) > (u2 - l2)
      true

      iex> PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 5, 0.95)
      {:error, :insufficient_sample_size}

      iex> PrismaticBifurcation.Numerical.Hurst.confidence_interval(0.5, 100, 1.5)
      {:error, :invalid_confidence_level}

  """
  @spec confidence_interval(float(), pos_integer(), float()) :: interval()
  def confidence_interval(h, n, confidence \\ 0.95)
      when (is_float(h) or is_integer(h)) and is_integer(n) do
    cond do
      n < 10 ->
        {:error, :insufficient_sample_size}

      confidence <= 0.0 or confidence >= 1.0 ->
        {:error, :invalid_confidence_level}

      true ->
        # Standard error approximation for Hurst exponent
        # Based on asymptotic theory: SE(H) ~ 1 / sqrt(n)
        # The constant depends on the method, using empirical value ~0.5
        se = 0.5 / :math.sqrt(n)

        # Z-score for confidence level
        z = z_score_for_confidence(confidence)

        lower = max(0.0, h - z * se)
        upper = min(1.0, h + z * se)

        {:ok, {lower, upper}}
    end
  end

  @doc """
  Perform full Hurst analysis returning detailed results.

  Computes the Hurst exponent using multiple methods and returns
  comprehensive analysis results.

  ## Parameters

  - `data` - Time series data
  - `opts` - Options for the analysis

  ## Returns

  `{:ok, %{h_rs: float, h_dfa: float, h_variance: float, h_composite: float, ...}}`
  or `{:error, reason}`

  ## Examples

      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Hurst.analyze(data)
      iex> Map.has_key?(result, :h_composite) and Map.has_key?(result, :classification)
      true

      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Hurst.analyze(data)
      iex> result.classification in [:random_walk, :persistent, :anti_persistent, :strongly_persistent, :strongly_anti_persistent]
      true

  """
  @spec analyze(signal(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze(data, opts \\ []) when is_list(data) do
    n = length(data)

    if n < 64 do
      {:error, :insufficient_data}
    else
      # Compute using all methods
      rs_result = rs_method(data, opts)
      dfa_result = dfa_method(data, opts)
      variance_result = variance_method(data, opts)

      # Extract successful estimates
      estimates = []
        |> maybe_add_estimate(rs_result, :rs)
        |> maybe_add_estimate(dfa_result, :dfa)
        |> maybe_add_estimate(variance_result, :variance)

      if Enum.empty?(estimates) do
        {:error, :all_methods_failed}
      else
        # Compute weighted composite
        h_composite = compute_weighted_mean(estimates)
        classification = classify_behavior(h_composite)

        # Confidence interval
        {:ok, {ci_lower, ci_upper}} = confidence_interval(h_composite, n, 0.95)

        result = %{
          h_rs: extract_value(rs_result),
          h_dfa: extract_value(dfa_result),
          h_variance: extract_value(variance_result),
          h_composite: h_composite,
          classification: classification,
          confidence_interval_95: {ci_lower, ci_upper},
          sample_size: n,
          methods_successful: Enum.map(estimates, fn {method, _} -> method end)
        }

        {:ok, result}
      end
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec composite_estimate(signal(), keyword()) :: result()
  defp composite_estimate(data, opts) do
    case analyze(data, opts) do
      {:ok, result} -> {:ok, result.h_composite}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec generate_block_sizes(pos_integer(), pos_integer(), pos_integer()) :: [pos_integer()]
  defp generate_block_sizes(min_block, max_block, num_blocks) do
    if max_block <= min_block do
      [min_block]
    else
      log_min = :math.log(min_block)
      log_max = :math.log(max_block)
      step = (log_max - log_min) / max(num_blocks - 1, 1)

      0..(num_blocks - 1)
      |> Enum.map(fn i -> trunc(:math.exp(log_min + i * step)) end)
      |> Enum.uniq()
      |> Enum.filter(fn w -> w >= min_block and w <= max_block end)
    end
  end

  @spec compute_rs_for_block_size(signal(), pos_integer()) :: float()
  defp compute_rs_for_block_size(data, block_size) do
    n = length(data)
    num_blocks = div(n, block_size)

    if num_blocks == 0 do
      0.0
    else
      # Process each block
      rs_values = 0..(num_blocks - 1)
        |> Enum.map(fn k ->
          start_idx = k * block_size
          block = Enum.slice(data, start_idx, block_size)
          compute_single_rs(block)
        end)
        |> Enum.filter(&(&1 > @epsilon))

      if Enum.empty?(rs_values) do
        0.0
      else
        # Return mean R/S
        Enum.sum(rs_values) / length(rs_values)
      end
    end
  end

  @spec compute_single_rs(signal()) :: float()
  defp compute_single_rs(block) do
    n = length(block)

    if n < 2 do
      0.0
    else
      mean = Statistics.mean(block)
      std_dev = Statistics.std_dev(block)

      if std_dev < @epsilon do
        0.0
      else
        # Cumulative deviations from mean
        cumulative = block
          |> Enum.map(fn x -> x - mean end)
          |> Enum.scan(0.0, &(&1 + &2))

        # Range of cumulative sum
        {min_val, max_val} = Enum.min_max(cumulative)
        range = max_val - min_val

        # Rescaled range
        range / std_dev
      end
    end
  end

  @spec compute_aggregated_variance(signal(), pos_integer()) :: float()
  defp compute_aggregated_variance(data, m) do
    n = length(data)
    num_blocks = div(n, m)

    if num_blocks < 2 do
      0.0
    else
      # Compute block means
      block_means = 0..(num_blocks - 1)
        |> Enum.map(fn k ->
          start_idx = k * m
          block = Enum.slice(data, start_idx, m)
          Statistics.mean(block)
        end)

      # Variance of block means
      Statistics.variance(block_means)
    end
  end

  @spec compute_slope([{float(), float()}]) :: result()
  defp compute_slope(log_pairs) when length(log_pairs) < 2 do
    {:error, :insufficient_data}
  end

  defp compute_slope(log_pairs) do
    # Linear regression: y = slope * x + intercept
    n = length(log_pairs)
    {x_vals, y_vals} = Enum.unzip(log_pairs)

    sum_x = Enum.sum(x_vals)
    sum_y = Enum.sum(y_vals)
    sum_xy = x_vals |> Enum.zip(y_vals) |> Enum.map(fn {x, y} -> x * y end) |> Enum.sum()
    sum_x2 = x_vals |> Enum.map(fn x -> x * x end) |> Enum.sum()

    denominator = n * sum_x2 - sum_x * sum_x

    if abs(denominator) < @epsilon do
      {:error, :singular_matrix}
    else
      slope = (n * sum_xy - sum_x * sum_y) / denominator
      {:ok, slope}
    end
  end

  @spec z_score_for_confidence(float()) :: float()
  defp z_score_for_confidence(confidence) do
    # Approximate z-scores for common confidence levels
    # Using inverse normal CDF approximation
    alpha = (1.0 - confidence) / 2.0

    cond do
      confidence >= 0.99 -> 2.576
      confidence >= 0.975 -> 2.241
      confidence >= 0.95 -> 1.96
      confidence >= 0.90 -> 1.645
      confidence >= 0.80 -> 1.282
      true -> inverse_normal_cdf(1.0 - alpha)
    end
  end

  @spec inverse_normal_cdf(float()) :: float()
  defp inverse_normal_cdf(p) do
    # Rational approximation (Abramowitz and Stegun 26.2.23)
    if p <= 0.5 do
      -inverse_normal_cdf_tail(p)
    else
      inverse_normal_cdf_tail(1.0 - p)
    end
  end

  @spec inverse_normal_cdf_tail(float()) :: float()
  defp inverse_normal_cdf_tail(p) when p < @epsilon do
    5.0  # Practical upper bound
  end

  defp inverse_normal_cdf_tail(p) do
    t = :math.sqrt(-2.0 * :math.log(p))

    # Coefficients for rational approximation
    c0 = 2.515517
    c1 = 0.802853
    c2 = 0.010328
    d1 = 1.432788
    d2 = 0.189269
    d3 = 0.001308

    numerator = c0 + c1 * t + c2 * t * t
    denominator = 1.0 + d1 * t + d2 * t * t + d3 * t * t * t

    t - numerator / denominator
  end

  @spec maybe_add_estimate([{atom(), float()}], result(), atom()) :: [{atom(), float()}]
  defp maybe_add_estimate(estimates, {:ok, value}, method) do
    [{method, value} | estimates]
  end

  defp maybe_add_estimate(estimates, {:error, _}, _method) do
    estimates
  end

  @spec compute_weighted_mean([{atom(), float()}]) :: float()
  defp compute_weighted_mean(estimates) do
    # Equal weighting for now, could be refined based on method reliability
    values = Enum.map(estimates, fn {_method, value} -> value end)
    Enum.sum(values) / length(values)
  end

  @spec extract_value(result()) :: float() | nil
  defp extract_value({:ok, value}), do: value
  defp extract_value({:error, _}), do: nil
end
