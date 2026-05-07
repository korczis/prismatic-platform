# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Entropy estimation algorithms — mathematical structure (sample/approximate/permutation entropy) intrinsically nests by formula.
defmodule PrismaticBifurcation.Numerical.Entropy do
  @moduledoc """
  Entropy measures for chaos detection and complexity analysis in dynamical systems.

  Provides comprehensive entropy estimation algorithms essential for characterizing
  chaotic behavior, detecting bifurcation transitions, and quantifying system complexity.

  ## Mathematical Background

  ### Information-Theoretic Entropy

  Entropy quantifies the unpredictability or randomness in a system. In dynamical
  systems analysis, entropy measures help distinguish between:
  - **Periodic behavior**: Low entropy, highly predictable patterns
  - **Chaotic behavior**: Moderate to high entropy, sensitive to initial conditions
  - **Random behavior**: Maximum entropy, completely unpredictable

  ### Sample Entropy (SampEn)

  Sample Entropy measures the probability that similar patterns of length m remain
  similar at length m+1. Introduced by Richman & Moorman (2000) to address bias
  issues in Approximate Entropy.

  Formula: SampEn(m, r, N) = -ln(A/B)

  where:
  - A = number of template matches for dimension m+1
  - B = number of template matches for dimension m
  - m = embedding dimension
  - r = tolerance radius (typically 0.1-0.25 * std)

  Properties:
  - Lower values indicate more self-similarity (regularity)
  - Higher values indicate more complexity/randomness
  - Independent of data length N (unlike ApEn)
  - Range: [0, infinity) where 0 = perfect regularity

  ### Approximate Entropy (ApEn)

  Approximate Entropy (Pincus, 1991) quantifies the irregularity of a time series.
  Unlike SampEn, it includes self-matches in the count.

  Formula: ApEn(m, r, N) = Phi^m(r) - Phi^{m+1}(r)

  where Phi^m(r) = (1/N-m+1) * sum(ln(C_i^m(r)))
  and C_i^m(r) = count of patterns within distance r / (N-m+1)

  Properties:
  - Biased for short data (includes self-matches)
  - More consistent for very short signals
  - Values depend on m, r, and N

  ### Permutation Entropy (PE)

  Permutation Entropy (Bandt & Pompe, 2002) analyzes the order patterns in a time
  series. It is robust to noise and computationally efficient.

  Algorithm:
  1. Embed signal in dimension m (order patterns of length m)
  2. Map each pattern to its ordinal ranking (permutation)
  3. Compute Shannon entropy of permutation distribution

  Formula: PE = -sum(p_i * ln(p_i)) / ln(m!)

  Properties:
  - Range: [0, 1] when normalized
  - 0 = completely deterministic (single permutation)
  - 1 = completely random (uniform permutation distribution)
  - Robust to measurement noise
  - Only considers ordinal structure, not magnitudes

  ### Spectral Entropy

  Spectral Entropy measures the uniformity of the power spectral density.
  Based on the normalized Shannon entropy of the power spectrum.

  Formula: SE = -sum(P_i * ln(P_i)) / ln(N)

  where P_i = power at frequency i / total power

  Properties:
  - Range: [0, 1] when normalized
  - 0 = single dominant frequency (periodic signal)
  - 1 = flat spectrum (white noise)
  - Characterizes frequency complexity

  ### Kolmogorov-Sinai Entropy

  The Kolmogorov-Sinai (KS) entropy measures the rate of information production
  in a dynamical system. It relates to the sum of positive Lyapunov exponents
  (Pesin's theorem for smooth systems).

  Estimation via correlation dimension:
  K_2 = lim_{r->0} lim_{m->inf} (1/tau) * ln(C_m(r) / C_{m+1}(r))

  Properties:
  - K = 0 for periodic motion
  - K > 0 for chaotic motion (positive = chaotic)
  - K = infinity for random processes
  - Finite positive K indicates deterministic chaos

  ## Applications in Bifurcation Analysis

  | Application | Entropy Type | Interpretation |
  |-------------|--------------|----------------|
  | Chaos detection | SampEn, ApEn | Sharp increase at chaos transition |
  | Periodicity test | PE | Low PE indicates periodic windows |
  | Noise filtering | Spectral | Distinguish signal from noise |
  | Attractor dimension | KS Entropy | Relates to Lyapunov spectrum |
  | Regime change | Transfer Entropy | Causal information flow |

  ## Signal Types and Expected Entropy Values

  | Signal Type | SampEn | PE | Spectral |
  |-------------|--------|-----|----------|
  | Constant | 0 | 0 | 0 |
  | Periodic (sine) | ~0.1-0.3 | 0.4-0.6 | ~0 |
  | Chaotic (Lorenz) | ~0.5-1.5 | 0.7-0.9 | 0.5-0.8 |
  | White noise | ~2.0+ | ~1.0 | ~1.0 |

  ## References

  - Richman, J.S., Moorman, J.R. (2000). "Physiological time-series analysis
    using approximate entropy and sample entropy"
  - Pincus, S.M. (1991). "Approximate entropy as a measure of system complexity"
  - Bandt, C., Pompe, B. (2002). "Permutation entropy: A natural complexity
    measure for time series"
  - Rosso, O.A. et al. (2007). "Distinguishing noise from chaos"

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.Entropy
      iex> # Periodic signal has low entropy
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, pe} = Entropy.permutation_entropy(periodic, 3)
      iex> pe < 0.8
      true

      iex> alias PrismaticBifurcation.Numerical.Entropy
      iex> # Random signal has high entropy
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> random = for _ <- 1..100, do: :rand.uniform()
      iex> {:ok, pe} = Entropy.permutation_entropy(random, 3)
      iex> pe > 0.9
      true

  """

  alias PrismaticBifurcation.Numerical.{FFT, Statistics}

  @type signal :: [float()]
  @type result :: {:ok, float()} | {:error, atom()}
  @type result_map :: {:ok, map()} | {:error, atom()}

  @epsilon 1.0e-10

  # ============================================================================
  # Sample Entropy
  # ============================================================================

  @doc """
  Compute Sample Entropy (SampEn) of a time series.

  Sample Entropy measures the probability that similar patterns remain similar
  when the pattern length increases by one. Lower values indicate more regularity,
  higher values indicate more randomness/complexity.

  ## Parameters

  - `signal` - Time series data (list of floats)
  - `m` - Embedding dimension (pattern length), typically 2
  - `r` - Tolerance radius for similarity matching

  ## Options

  - `:distance` - Distance metric: `:chebyshev` (default) or `:euclidean`

  ## Returns

  `{:ok, sample_entropy}` or `{:error, reason}`

  ## Mathematical Details

  SampEn = -ln(A/B) where:
  - A = number of template matches of length m+1
  - B = number of template matches of length m
  - Templates are compared using Chebyshev distance (max component difference)

  ## Examples

      iex> # Constant signal has very low SampEn (high regularity)
      iex> constant = List.duplicate(1.0, 50)
      iex> {:ok, se} = PrismaticBifurcation.Numerical.Entropy.sample_entropy(constant, 2, 0.2)
      iex> se < 0.5
      true

      iex> # Periodic signal has low SampEn
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, se} = PrismaticBifurcation.Numerical.Entropy.sample_entropy(periodic, 2, 0.2)
      iex> se < 1.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Entropy.sample_entropy([1.0, 2.0], 2, 0.2)
      {:error, :insufficient_data}

      iex> # Invalid parameters
      iex> PrismaticBifurcation.Numerical.Entropy.sample_entropy([1.0, 2.0, 3.0, 4.0, 5.0], 0, 0.2)
      {:error, :invalid_dimension}

  """
  @spec sample_entropy(signal(), pos_integer(), float(), keyword()) :: result()
  def sample_entropy(signal, m, r, opts \\ []) when is_list(signal) and is_integer(m) and is_float(r) do
    n = length(signal)
    distance_fn = get_distance_function(Keyword.get(opts, :distance, :chebyshev))

    cond do
      n < m + 2 ->
        {:error, :insufficient_data}

      m < 1 ->
        {:error, :invalid_dimension}

      r <= 0 ->
        {:error, :invalid_tolerance}

      true ->
        # Create template vectors of length m and m+1
        templates_m = create_templates(signal, m, n)
        templates_m1 = create_templates(signal, m + 1, n)

        # Count matches (excluding self-matches)
        count_b = count_template_matches(templates_m, r, distance_fn, false)
        count_a = count_template_matches(templates_m1, r, distance_fn, false)

        cond do
          count_b == 0 ->
            {:error, :zero_template_count}

          count_a == 0 ->
            # A = 0 means infinite entropy (completely unpredictable at m+1)
            {:ok, :infinity}

          true ->
            sampen = -:math.log(count_a / count_b)
            {:ok, sampen}
        end
    end
  end

  # ============================================================================
  # Approximate Entropy
  # ============================================================================

  @doc """
  Compute Approximate Entropy (ApEn) of a time series.

  Approximate Entropy quantifies the irregularity/unpredictability of a time series.
  Unlike Sample Entropy, it includes self-matches in the count, which introduces
  a bias that makes values depend on data length.

  ## Parameters

  - `signal` - Time series data (list of floats)
  - `m` - Embedding dimension (pattern length), typically 2
  - `r` - Tolerance radius for similarity matching

  ## Returns

  `{:ok, approximate_entropy}` or `{:error, reason}`

  ## Mathematical Details

  ApEn(m, r, N) = Phi^m(r) - Phi^{m+1}(r)

  where Phi^m(r) = (1/(N-m+1)) * sum(ln(C_i^m(r)))
  and C_i^m(r) = (count of matching templates) / (N-m+1)

  ## Examples

      iex> # Periodic signal
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, ae} = PrismaticBifurcation.Numerical.Entropy.approximate_entropy(periodic, 2, 0.2)
      iex> is_float(ae)
      true

      iex> # ApEn is non-negative
      iex> signal = for i <- 1..50, do: :math.sin(i / 5.0)
      iex> {:ok, ae} = PrismaticBifurcation.Numerical.Entropy.approximate_entropy(signal, 2, 0.3)
      iex> ae >= 0.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Entropy.approximate_entropy([1.0], 2, 0.2)
      {:error, :insufficient_data}

  """
  @spec approximate_entropy(signal(), pos_integer(), float()) :: result()
  def approximate_entropy(signal, m, r) when is_list(signal) and is_integer(m) and is_float(r) do
    n = length(signal)

    cond do
      n < m + 2 ->
        {:error, :insufficient_data}

      m < 1 ->
        {:error, :invalid_dimension}

      r <= 0 ->
        {:error, :invalid_tolerance}

      true ->
        # Compute Phi^m(r)
        phi_m = compute_phi(signal, m, r, n)

        # Compute Phi^{m+1}(r)
        phi_m1 = compute_phi(signal, m + 1, r, n)

        # ApEn = Phi^m - Phi^{m+1}
        apen = phi_m - phi_m1
        {:ok, max(0.0, apen)}
    end
  end

  @spec compute_phi(signal(), pos_integer(), float(), pos_integer()) :: float()
  defp compute_phi(signal, m, r, n) do
    templates = create_templates(signal, m, n)
    num_templates = length(templates)

    if num_templates == 0 do
      0.0
    else
      # For each template, compute C_i^m(r) including self-matches
      sum_log_c = templates
        |> Enum.map(fn template_i ->
          count = count_matches_for_template(template_i, templates, r, &chebyshev_distance/2)
          c_i = count / num_templates
          # Avoid log(0)
          :math.log(max(c_i, @epsilon))
        end)
        |> Enum.sum()

      sum_log_c / num_templates
    end
  end

  # ============================================================================
  # Permutation Entropy
  # ============================================================================

  @doc """
  Compute Permutation Entropy (PE) of a time series.

  Permutation Entropy analyzes the ordinal patterns (ranks) in a time series,
  providing a robust measure of complexity that is invariant to nonlinear
  monotonic transformations and resistant to noise.

  ## Parameters

  - `signal` - Time series data (list of floats)
  - `m` - Embedding dimension (order pattern length), typically 3-7

  ## Options

  - `:normalize` - Whether to normalize to [0, 1] range (default: true)
  - `:delay` - Embedding delay, tau (default: 1)

  ## Returns

  `{:ok, permutation_entropy}` or `{:error, reason}`

  ## Mathematical Details

  1. Create overlapping windows of length m
  2. For each window, compute the ordinal ranking (permutation)
  3. Count the frequency of each permutation pattern
  4. Compute Shannon entropy: H = -sum(p_i * log(p_i))
  5. Normalize by log(m!) to get range [0, 1]

  ## Examples

      iex> # Monotonically increasing has single permutation (PE = 0)
      iex> monotonic = Enum.map(1..50, &(&1 * 1.0))
      iex> {:ok, pe} = PrismaticBifurcation.Numerical.Entropy.permutation_entropy(monotonic, 3)
      iex> pe < 0.1
      true

      iex> # Periodic signal has moderate PE
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, pe} = PrismaticBifurcation.Numerical.Entropy.permutation_entropy(periodic, 3)
      iex> pe > 0.3 and pe < 0.9
      true

      iex> # Insufficient data for given dimension
      iex> PrismaticBifurcation.Numerical.Entropy.permutation_entropy([1.0, 2.0], 5)
      {:error, :insufficient_data}

      iex> # Invalid dimension
      iex> PrismaticBifurcation.Numerical.Entropy.permutation_entropy([1.0, 2.0, 3.0], 1)
      {:error, :invalid_dimension}

  """
  @spec permutation_entropy(signal(), pos_integer(), keyword()) :: result()
  def permutation_entropy(signal, m, opts \\ []) when is_list(signal) and is_integer(m) do
    n = length(signal)
    normalize = Keyword.get(opts, :normalize, true)
    delay = Keyword.get(opts, :delay, 1)

    cond do
      m < 2 ->
        {:error, :invalid_dimension}

      n < m + (m - 1) * (delay - 1) ->
        {:error, :insufficient_data}

      true ->
        # Extract permutation patterns
        permutations = extract_permutations(signal, m, delay, n)

        if Enum.empty?(permutations) do
          {:error, :no_patterns}
        else
          # Count permutation frequencies
          frequencies = Enum.frequencies(permutations)
          total = Enum.sum(Map.values(frequencies))

          # Compute Shannon entropy
          entropy = frequencies
            |> Map.values()
            |> Enum.map(fn count ->
              p = count / total
              -p * :math.log(p)
            end)
            |> Enum.sum()

          # Normalize by log(m!) if requested
          result = if normalize do
            max_entropy = :math.log(factorial(m))
            if max_entropy > @epsilon do
              entropy / max_entropy
            else
              0.0
            end
          else
            entropy
          end

          {:ok, result}
        end
    end
  end

  @spec extract_permutations(signal(), pos_integer(), pos_integer(), pos_integer()) :: [[integer()]]
  defp extract_permutations(signal, m, delay, n) do
    signal_list = signal
    max_start = n - 1 - (m - 1) * delay

    for start <- 0..max_start do
      # Extract delayed values
      values = for i <- 0..(m - 1), do: Enum.at(signal_list, start + i * delay)

      # Compute ordinal pattern (ranking)
      values
      |> Enum.with_index()
      |> Enum.sort_by(fn {val, _idx} -> val end)
      |> Enum.map(fn {_val, idx} -> idx end)
    end
  end

  @spec factorial(non_neg_integer()) :: pos_integer()
  defp factorial(0), do: 1
  defp factorial(n) when n > 0, do: n * factorial(n - 1)

  # ============================================================================
  # Spectral Entropy
  # ============================================================================

  @doc """
  Compute Spectral Entropy of a time series.

  Spectral Entropy measures the uniformity of the power spectral density.
  A flat spectrum (white noise) has maximum entropy, while a spectrum with
  a single dominant frequency (periodic signal) has minimum entropy.

  ## Parameters

  - `signal` - Time series data (list of floats)

  ## Options

  - `:normalize` - Whether to normalize to [0, 1] range (default: true)
  - `:window` - Window function: `:hanning`, `:hamming`, `:blackman`, `:rectangular` (default: :hanning)

  ## Returns

  `{:ok, spectral_entropy}` or `{:error, reason}`

  ## Mathematical Details

  1. Compute power spectral density using FFT
  2. Normalize PSD to form a probability distribution: P_i = psd_i / sum(psd)
  3. Compute Shannon entropy: SE = -sum(P_i * log(P_i))
  4. Normalize by log(N/2) for [0, 1] range

  ## Examples

      iex> # Pure sinusoid has low spectral entropy
      iex> sine = for i <- 1..64, do: :math.sin(2 * :math.pi * i / 8)
      iex> {:ok, se} = PrismaticBifurcation.Numerical.Entropy.spectral_entropy(sine)
      iex> se < 0.5
      true

      iex> # White noise has high spectral entropy
      iex> :rand.seed(:exsss, {42, 43, 44})
      iex> noise = for _ <- 1..64, do: :rand.normal()
      iex> {:ok, se} = PrismaticBifurcation.Numerical.Entropy.spectral_entropy(noise)
      iex> se > 0.7
      true

      iex> # Empty signal
      iex> PrismaticBifurcation.Numerical.Entropy.spectral_entropy([])
      {:error, :insufficient_data}

  """
  @spec spectral_entropy(signal(), keyword()) :: result()
  def spectral_entropy(signal, opts \\ []) when is_list(signal) do
    n = length(signal)
    normalize = Keyword.get(opts, :normalize, true)
    window = Keyword.get(opts, :window, :hanning)

    cond do
      n < 4 ->
        {:error, :insufficient_data}

      true ->
        # Apply window function
        windowed = FFT.apply_window(signal, window, n)

        # Compute power spectrum
        case FFT.power_spectrum(windowed) do
          {:ok, psd} ->
            # Use only positive frequencies (first half)
            half_n = div(length(psd), 2)
            psd_positive = Enum.take(psd, half_n)

            # Normalize to probability distribution
            total_power = Enum.sum(psd_positive)

            if total_power < @epsilon do
              {:error, :zero_power}
            else
              # Compute normalized PSD
              prob = Enum.map(psd_positive, fn p -> p / total_power end)

              # Shannon entropy
              entropy = prob
                |> Enum.filter(fn p -> p > @epsilon end)
                |> Enum.map(fn p -> -p * :math.log(p) end)
                |> Enum.sum()

              # Normalize
              result = if normalize and half_n > 1 do
                max_entropy = :math.log(half_n)
                entropy / max_entropy
              else
                entropy
              end

              {:ok, min(1.0, max(0.0, result))}
            end

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  # ============================================================================
  # Kolmogorov Entropy (K2 Entropy)
  # ============================================================================

  @doc """
  Estimate Kolmogorov-Sinai (K2) entropy from a time series.

  K2 entropy measures the rate of information production in a dynamical system.
  It is estimated using the correlation sum method based on Grassberger-Procaccia.

  ## Parameters

  - `signal` - Time series data (list of floats)

  ## Options

  - `:m_range` - Range of embedding dimensions to use (default: 2..8)
  - `:r` - Tolerance radius, or :auto for automatic selection (default: :auto)
  - `:tau` - Embedding delay (default: 1)

  ## Returns

  `{:ok, k2_entropy}` or `{:error, reason}`

  K2 > 0 indicates chaotic dynamics, K2 = 0 indicates periodic motion.

  ## Mathematical Details

  K2 = lim_{r->0} lim_{m->inf} (1/tau) * ln(C_m(r) / C_{m+1}(r))

  where C_m(r) is the correlation sum at embedding dimension m.

  ## Examples

      iex> # Periodic signal should have low K2
      iex> periodic = for i <- 1..200, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, k2} = PrismaticBifurcation.Numerical.Entropy.kolmogorov_entropy(periodic)
      iex> k2 < 0.5
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Entropy.kolmogorov_entropy([1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec kolmogorov_entropy(signal(), keyword()) :: result()
  def kolmogorov_entropy(signal, opts \\ []) when is_list(signal) do
    n = length(signal)
    m_range = Keyword.get(opts, :m_range, 2..8)
    tau = Keyword.get(opts, :tau, 1)
    r_opt = Keyword.get(opts, :r, :auto)

    max_m = Enum.max(m_range)
    min_required = max_m * tau + max_m

    cond do
      n < min_required ->
        {:error, :insufficient_data}

      true ->
        # Determine tolerance radius
        r = case r_opt do
          :auto ->
            std = Statistics.std_dev(signal)
            0.2 * std
          val when is_float(val) -> val
        end

        if r <= 0 do
          {:error, :invalid_tolerance}
        else
          # Compute correlation sums for each embedding dimension
          correlation_sums = for m <- m_range do
            embedded = embed_signal(signal, m, tau, n)
            c_m = correlation_sum(embedded, r)
            {m, c_m}
          end

          # Estimate K2 from the slope of log(C_m) vs m
          valid_sums = Enum.filter(correlation_sums, fn {_m, c} -> c > @epsilon end)

          if length(valid_sums) < 2 do
            {:error, :insufficient_correlation_data}
          else
            # Compute K2 estimates from consecutive dimensions
            k2_estimates = valid_sums
              |> Enum.chunk_every(2, 1, :discard)
              |> Enum.map(fn [{_m1, c1}, {_m2, c2}] ->
                if c2 > @epsilon do
                  (1.0 / tau) * :math.log(c1 / c2)
                else
                  0.0
                end
              end)
              |> Enum.filter(&(&1 >= 0))

            if Enum.empty?(k2_estimates) do
              {:ok, 0.0}
            else
              # Return median of estimates for robustness
              k2 = Statistics.median(k2_estimates)
              {:ok, k2}
            end
          end
        end
    end
  end

  @spec embed_signal(signal(), pos_integer(), pos_integer(), pos_integer()) :: [[float()]]
  defp embed_signal(signal, m, tau, n) do
    signal_list = signal
    max_start = n - 1 - (m - 1) * tau

    for start <- 0..max_start do
      for i <- 0..(m - 1), do: Enum.at(signal_list, start + i * tau)
    end
  end

  @spec correlation_sum([[float()]], float()) :: float()
  defp correlation_sum(embedded, r) do
    n = length(embedded)

    if n < 2 do
      0.0
    else
      # Count pairs within distance r (using Chebyshev distance)
      count = 0..(n - 2)
        |> Enum.reduce(0, fn i, acc ->
          vec_i = Enum.at(embedded, i)
          inner_count = (i + 1)..(n - 1)
            |> Enum.count(fn j ->
              vec_j = Enum.at(embedded, j)
              chebyshev_distance(vec_i, vec_j) < r
            end)
          acc + inner_count
        end)

      # Normalize by number of pairs
      2.0 * count / (n * (n - 1))
    end
  end

  # ============================================================================
  # Conditional Entropy
  # ============================================================================

  @doc """
  Compute the conditional entropy H(X|Y) of signal X given signal Y.

  Conditional entropy measures the remaining uncertainty in X after observing Y.
  Uses histogram-based probability estimation.

  ## Parameters

  - `signal_x` - First time series
  - `signal_y` - Second time series (same length as signal_x)

  ## Options

  - `:bins` - Number of histogram bins (default: auto-selected)

  ## Returns

  `{:ok, conditional_entropy}` or `{:error, reason}`

  ## Mathematical Details

  H(X|Y) = H(X,Y) - H(Y)

  where H(X,Y) is the joint entropy and H(Y) is the marginal entropy of Y.

  ## Examples

      iex> # Independent signals have H(X|Y) approx H(X)
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> x = for _ <- 1..100, do: :rand.uniform()
      iex> y = for _ <- 1..100, do: :rand.uniform()
      iex> {:ok, ce} = PrismaticBifurcation.Numerical.Entropy.conditional_entropy(x, y)
      iex> ce > 0.0
      true

      iex> # Identical signals have H(X|Y) = 0
      iex> data = for _ <- 1..100, do: :rand.uniform()
      iex> {:ok, ce} = PrismaticBifurcation.Numerical.Entropy.conditional_entropy(data, data)
      iex> ce < 0.1
      true

      iex> # Length mismatch
      iex> PrismaticBifurcation.Numerical.Entropy.conditional_entropy([1.0, 2.0], [1.0])
      {:error, :length_mismatch}

  """
  @spec conditional_entropy(signal(), signal(), keyword()) :: result()
  def conditional_entropy(signal_x, signal_y, opts \\ [])
      when is_list(signal_x) and is_list(signal_y) do
    n = length(signal_x)

    cond do
      n != length(signal_y) ->
        {:error, :length_mismatch}

      n < 4 ->
        {:error, :insufficient_data}

      true ->
        bins = Keyword.get(opts, :bins, auto_bins(n))

        # Compute marginal entropy of Y
        h_y = histogram_entropy(signal_y, bins)

        # Compute joint entropy H(X, Y)
        h_xy = joint_histogram_entropy(signal_x, signal_y, bins)

        # H(X|Y) = H(X,Y) - H(Y)
        conditional = max(0.0, h_xy - h_y)
        {:ok, conditional}
    end
  end

  # ============================================================================
  # Mutual Information
  # ============================================================================

  @doc """
  Compute the mutual information I(X;Y) between two time series.

  Mutual information quantifies the amount of information shared between
  two signals. I(X;Y) = 0 indicates independence.

  ## Parameters

  - `signal_x` - First time series
  - `signal_y` - Second time series (same length as signal_x)

  ## Options

  - `:bins` - Number of histogram bins (default: auto-selected)
  - `:normalize` - Normalize to [0, 1] range (default: false)

  ## Returns

  `{:ok, mutual_information}` or `{:error, reason}`

  ## Mathematical Details

  I(X;Y) = H(X) + H(Y) - H(X,Y)

  Also equals: I(X;Y) = H(X) - H(X|Y) = H(Y) - H(Y|X)

  ## Examples

      iex> # Independent signals have low MI
      iex> :rand.seed(:exsss, {10, 20, 30})
      iex> x = for _ <- 1..100, do: :rand.uniform()
      iex> :rand.seed(:exsss, {40, 50, 60})
      iex> y = for _ <- 1..100, do: :rand.uniform()
      iex> {:ok, mi} = PrismaticBifurcation.Numerical.Entropy.mutual_information(x, y)
      iex> mi >= 0.0
      true

      iex> # Identical signals have maximum MI
      iex> data = for i <- 1..100, do: :math.sin(i / 10.0)
      iex> {:ok, mi} = PrismaticBifurcation.Numerical.Entropy.mutual_information(data, data)
      iex> mi > 0.0
      true

      iex> # Normalized MI for identical signals is 1.0
      iex> data = for i <- 1..100, do: :math.sin(i / 10.0)
      iex> {:ok, nmi} = PrismaticBifurcation.Numerical.Entropy.mutual_information(data, data, normalize: true)
      iex> nmi > 0.9
      true

      iex> # Length mismatch
      iex> PrismaticBifurcation.Numerical.Entropy.mutual_information([1.0], [1.0, 2.0])
      {:error, :length_mismatch}

  """
  @spec mutual_information(signal(), signal(), keyword()) :: result()
  def mutual_information(signal_x, signal_y, opts \\ [])
      when is_list(signal_x) and is_list(signal_y) do
    n = length(signal_x)
    normalize = Keyword.get(opts, :normalize, false)

    cond do
      n != length(signal_y) ->
        {:error, :length_mismatch}

      n < 4 ->
        {:error, :insufficient_data}

      true ->
        bins = Keyword.get(opts, :bins, auto_bins(n))

        # Compute marginal entropies
        h_x = histogram_entropy(signal_x, bins)
        h_y = histogram_entropy(signal_y, bins)

        # Compute joint entropy
        h_xy = joint_histogram_entropy(signal_x, signal_y, bins)

        # I(X;Y) = H(X) + H(Y) - H(X,Y)
        mi = max(0.0, h_x + h_y - h_xy)

        result = if normalize do
          # Normalized MI: NMI = 2 * I(X;Y) / (H(X) + H(Y))
          denom = h_x + h_y
          if denom > @epsilon do
            min(1.0, 2.0 * mi / denom)
          else
            0.0
          end
        else
          mi
        end

        {:ok, result}
    end
  end

  # ============================================================================
  # Transfer Entropy
  # ============================================================================

  @doc """
  Compute the transfer entropy from signal Y to signal X.

  Transfer entropy measures the directed information flow from Y to X,
  quantifying how much Y contributes to predicting X beyond X's own past.

  ## Parameters

  - `signal_x` - Target time series (information sink)
  - `signal_y` - Source time series (information source)

  ## Options

  - `:k` - History length for X (default: 1)
  - `:l` - History length for Y (default: 1)
  - `:delay` - Prediction delay (default: 1)
  - `:bins` - Number of histogram bins (default: auto-selected)

  ## Returns

  `{:ok, transfer_entropy}` or `{:error, reason}`

  ## Mathematical Details

  T_{Y->X} = H(X_t | X_{t-k}^{t-1}) - H(X_t | X_{t-k}^{t-1}, Y_{t-l}^{t-1})

  This measures the reduction in uncertainty about X_t when we know Y's past,
  beyond what X's own past tells us.

  ## Examples

      iex> # Coupled signals should show transfer entropy
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> y = for _ <- 1..100, do: :rand.uniform()
      iex> x = Enum.with_index(y) |> Enum.map(fn {v, i} -> if i > 0, do: v + Enum.at(y, i - 1), else: v end)
      iex> {:ok, te} = PrismaticBifurcation.Numerical.Entropy.transfer_entropy(x, y)
      iex> te >= 0.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Entropy.transfer_entropy([1.0, 2.0], [1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec transfer_entropy(signal(), signal(), keyword()) :: result()
  def transfer_entropy(signal_x, signal_y, opts \\ [])
      when is_list(signal_x) and is_list(signal_y) do
    n = length(signal_x)
    k = Keyword.get(opts, :k, 1)
    l = Keyword.get(opts, :l, 1)
    delay = Keyword.get(opts, :delay, 1)

    required_length = max(k, l) + delay + 1

    cond do
      n != length(signal_y) ->
        {:error, :length_mismatch}

      n < required_length + 2 ->
        {:error, :insufficient_data}

      k < 1 or l < 1 ->
        {:error, :invalid_history_length}

      true ->
        bins = Keyword.get(opts, :bins, auto_bins(n))

        # Create state vectors
        # X_t, X_{t-1}...X_{t-k}, Y_{t-1}...Y_{t-l}
        start_idx = max(k, l)
        end_idx = n - delay - 1

        if end_idx <= start_idx do
          {:error, :insufficient_data}
        else
          # Build vectors for joint entropy computation
          vectors = for t <- start_idx..end_idx do
            x_t = Enum.at(signal_x, t + delay)
            x_past = for i <- 1..k, do: Enum.at(signal_x, t - i + 1)
            y_past = for i <- 1..l, do: Enum.at(signal_y, t - i + 1)
            {x_t, x_past, y_past}
          end

          # Discretize all values
          all_x = Enum.map(vectors, fn {x_t, _, _} -> x_t end)
          all_x_past = Enum.flat_map(vectors, fn {_, x_p, _} -> x_p end)
          all_y_past = Enum.flat_map(vectors, fn {_, _, y_p} -> y_p end)

          x_edges = compute_bin_edges(all_x ++ all_x_past, bins)
          y_edges = compute_bin_edges(all_y_past, bins)

          # Compute required entropies
          # H(X_t, X_past, Y_past)
          xyz_codes = Enum.map(vectors, fn {x_t, x_past, y_past} ->
            x_t_bin = bin_value(x_t, x_edges)
            x_past_bins = Enum.map(x_past, &bin_value(&1, x_edges))
            y_past_bins = Enum.map(y_past, &bin_value(&1, y_edges))
            {x_t_bin, x_past_bins, y_past_bins}
          end)
          h_xyz = code_entropy(xyz_codes)

          # H(X_past, Y_past)
          xy_past_codes = Enum.map(vectors, fn {_, x_past, y_past} ->
            x_past_bins = Enum.map(x_past, &bin_value(&1, x_edges))
            y_past_bins = Enum.map(y_past, &bin_value(&1, y_edges))
            {x_past_bins, y_past_bins}
          end)
          h_xy_past = code_entropy(xy_past_codes)

          # H(X_t, X_past)
          xx_codes = Enum.map(vectors, fn {x_t, x_past, _} ->
            x_t_bin = bin_value(x_t, x_edges)
            x_past_bins = Enum.map(x_past, &bin_value(&1, x_edges))
            {x_t_bin, x_past_bins}
          end)
          h_xx = code_entropy(xx_codes)

          # H(X_past)
          x_past_codes = Enum.map(vectors, fn {_, x_past, _} ->
            Enum.map(x_past, &bin_value(&1, x_edges))
          end)
          h_x_past = code_entropy(x_past_codes)

          # T_{Y->X} = H(X_t, X_past) + H(X_past, Y_past) - H(X_past) - H(X_t, X_past, Y_past)
          te = h_xx + h_xy_past - h_x_past - h_xyz
          {:ok, max(0.0, te)}
        end
    end
  end

  # ============================================================================
  # Multi-Scale Entropy
  # ============================================================================

  @doc """
  Compute Multi-Scale Entropy (MSE) of a time series.

  MSE applies Sample Entropy at multiple time scales to characterize complexity
  across different temporal resolutions. Useful for distinguishing healthy
  biological signals from pathological ones.

  ## Parameters

  - `signal` - Time series data

  ## Options

  - `:scales` - List of scale factors (default: 1..10)
  - `:m` - Embedding dimension for SampEn (default: 2)
  - `:r` - Tolerance radius for SampEn (default: 0.2 * std)

  ## Returns

  `{:ok, %{scales: [...], entropies: [...]}}` or `{:error, reason}`

  ## Examples

      iex> periodic = for i <- 1..500, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, mse} = PrismaticBifurcation.Numerical.Entropy.multiscale_entropy(periodic, scales: 1..5)
      iex> length(mse.scales) == 5
      true

      iex> PrismaticBifurcation.Numerical.Entropy.multiscale_entropy([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec multiscale_entropy(signal(), keyword()) :: result_map()
  def multiscale_entropy(signal, opts \\ []) when is_list(signal) do
    n = length(signal)
    scales = Keyword.get(opts, :scales, 1..10) |> Enum.to_list()
    m = Keyword.get(opts, :m, 2)
    r_opt = Keyword.get(opts, :r, :auto)

    max_scale = Enum.max(scales)
    min_required = (m + 2) * max_scale

    cond do
      n < min_required ->
        {:error, :insufficient_data}

      true ->
        # Compute tolerance
        std = Statistics.std_dev(signal)
        r = case r_opt do
          :auto -> 0.2 * std
          val when is_float(val) -> val
        end

        if r <= 0 do
          {:error, :invalid_tolerance}
        else
          # Compute SampEn at each scale
          results = Enum.map(scales, fn scale ->
            coarse_grained = coarse_grain(signal, scale, n)

            case sample_entropy(coarse_grained, m, r) do
              {:ok, se} when is_float(se) -> {scale, se}
              {:ok, :infinity} -> {scale, nil}
              {:error, _} -> {scale, nil}
            end
          end)

          valid_results = Enum.filter(results, fn {_, se} -> se != nil end)

          if Enum.empty?(valid_results) do
            {:error, :no_valid_scales}
          else
            {scale_list, entropy_list} = Enum.unzip(valid_results)
            {:ok, %{scales: scale_list, entropies: entropy_list}}
          end
        end
    end
  end

  @spec coarse_grain(signal(), pos_integer(), pos_integer()) :: signal()
  defp coarse_grain(signal, scale, n) do
    num_points = div(n, scale)
    signal_list = signal

    for i <- 0..(num_points - 1) do
      segment = for j <- 0..(scale - 1), do: Enum.at(signal_list, i * scale + j)
      Enum.sum(segment) / scale
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec create_templates(signal(), pos_integer(), pos_integer()) :: [[float()]]
  defp create_templates(signal, m, n) do
    signal_list = signal
    num_templates = n - m

    if num_templates <= 0 do
      []
    else
      for i <- 0..(num_templates - 1) do
        for j <- 0..(m - 1), do: Enum.at(signal_list, i + j)
      end
    end
  end

  @spec count_template_matches([[float()]], float(), function(), boolean()) :: non_neg_integer()
  defp count_template_matches(templates, r, distance_fn, include_self) do
    n = length(templates)

    if n < 2 do
      0
    else
      # Count all pairs within distance r
      pairs = if include_self do
        for i <- 0..(n - 1), j <- 0..(n - 1), i != j or include_self, do: {i, j}
      else
        for i <- 0..(n - 2), j <- (i + 1)..(n - 1), do: {i, j}
      end

      Enum.count(pairs, fn {i, j} ->
        t_i = Enum.at(templates, i)
        t_j = Enum.at(templates, j)
        distance_fn.(t_i, t_j) < r
      end)
    end
  end

  @spec count_matches_for_template([float()], [[float()]], float(), function()) :: non_neg_integer()
  defp count_matches_for_template(template, all_templates, r, distance_fn) do
    Enum.count(all_templates, fn other ->
      distance_fn.(template, other) <= r
    end)
  end

  @spec chebyshev_distance([float()], [float()]) :: float()
  defp chebyshev_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> abs(a - b) end)
    |> Enum.max(fn -> 0.0 end)
  end

  @spec euclidean_distance([float()], [float()]) :: float()
  defp euclidean_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  @spec get_distance_function(atom()) :: function()
  defp get_distance_function(:chebyshev), do: &chebyshev_distance/2
  defp get_distance_function(:euclidean), do: &euclidean_distance/2
  defp get_distance_function(_), do: &chebyshev_distance/2

  @spec histogram_entropy(signal(), pos_integer()) :: float()
  defp histogram_entropy(signal, bins) do
    edges = compute_bin_edges(signal, bins)
    bin_counts = Enum.map(signal, &bin_value(&1, edges))
    frequencies = Enum.frequencies(bin_counts)
    total = length(signal)

    frequencies
    |> Map.values()
    |> Enum.map(fn count ->
      p = count / total
      if p > @epsilon, do: -p * :math.log(p), else: 0.0
    end)
    |> Enum.sum()
  end

  @spec joint_histogram_entropy(signal(), signal(), pos_integer()) :: float()
  defp joint_histogram_entropy(signal_x, signal_y, bins) do
    edges_x = compute_bin_edges(signal_x, bins)
    edges_y = compute_bin_edges(signal_y, bins)

    joint_codes = Enum.zip(signal_x, signal_y)
      |> Enum.map(fn {x, y} ->
        {bin_value(x, edges_x), bin_value(y, edges_y)}
      end)

    code_entropy(joint_codes)
  end

  @spec code_entropy([any()]) :: float()
  defp code_entropy(codes) do
    frequencies = Enum.frequencies(codes)
    total = length(codes)

    frequencies
    |> Map.values()
    |> Enum.map(fn count ->
      p = count / total
      if p > @epsilon, do: -p * :math.log(p), else: 0.0
    end)
    |> Enum.sum()
  end

  @spec compute_bin_edges(signal(), pos_integer()) :: [float()]
  defp compute_bin_edges(signal, bins) do
    min_val = Enum.min(signal)
    max_val = Enum.max(signal)
    range = max(max_val - min_val, @epsilon)
    step = range / bins

    for i <- 0..bins, do: min_val + i * step
  end

  @spec bin_value(float(), [float()]) :: non_neg_integer()
  defp bin_value(value, edges) do
    # Find which bin the value falls into
    bins = length(edges) - 1

    result = edges
      |> Enum.with_index()
      |> Enum.find_value(bins, fn {edge, idx} ->
        if idx < bins and value < edge, do: max(0, idx - 1)
      end)

    # Ensure we return the last bin for values at or above max
    min(result || bins - 1, bins - 1)
  end

  @spec auto_bins(pos_integer()) :: pos_integer()
  defp auto_bins(n) do
    # Sturges' formula for bin count
    max(2, round(:math.log2(n) + 1))
  end
end
