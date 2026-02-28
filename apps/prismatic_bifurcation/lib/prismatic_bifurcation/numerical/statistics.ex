defmodule PrismaticBifurcation.Numerical.Statistics do
  @moduledoc """
  Comprehensive statistical analysis module for bifurcation detection and signal analysis.

  Provides higher-order moments, correlation analysis, distribution testing, and robust
  statistics essential for characterizing dynamical systems and detecting regime changes.

  ## Mathematical Background

  ### Higher-Order Moments
  - **Skewness**: Measures asymmetry of a distribution. Positive skewness indicates
    a right tail, negative indicates a left tail. Formula: E[(X-mu)^3] / sigma^3
  - **Kurtosis**: Measures tail heaviness relative to normal distribution.
    Excess kurtosis = E[(X-mu)^4] / sigma^4 - 3 (normal distribution has excess kurtosis of 0)

  ### Correlation Analysis
  - **Autocorrelation**: Measures correlation of a signal with its lagged version.
    Important for detecting periodicity and memory effects in time series.
  - **Cross-correlation**: Measures similarity between two signals as a function of lag.
    Used for finding time delays between related signals.

  ### Distribution Testing
  - **Kolmogorov-Smirnov Test**: Compares empirical CDF to theoretical CDF.
    Non-parametric test for distribution fit.
  - **Anderson-Darling Test**: Emphasizes tails more than KS test.
    More powerful for detecting deviations in distribution tails.
  - **Jarque-Bera Test**: Tests normality using skewness and kurtosis.
    Under null hypothesis of normality, test statistic follows chi-squared(2).

  ### Robust Statistics
  - **MAD (Median Absolute Deviation)**: Robust scale estimator, resistant to outliers.
    MAD = median(|X_i - median(X)|)
  - **IQR (Interquartile Range)**: Difference between 75th and 25th percentiles.
    Contains middle 50% of data, robust to outliers.

  ## Applications in Bifurcation Analysis

  - Skewness/kurtosis changes can indicate approaching bifurcation points
  - Autocorrelation decay rate reflects system memory and stability
  - Distribution tests verify assumptions in statistical models
  - Robust statistics handle noisy real-world measurements

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.Statistics
      iex> data = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> {:ok, skew} = Statistics.skewness(data)
      iex> abs(skew) < 0.01  # Symmetric distribution
      true

      iex> alias PrismaticBifurcation.Numerical.Statistics
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..100, do: :rand.normal()
      iex> {:ok, _jb} = Statistics.jarque_bera(data)
      iex> true
      true

  """

  @type signal :: [float()]
  @type result :: {:ok, float()} | {:error, atom()}

  @epsilon 1.0e-10
  @sqrt_2 1.4142135623730951

  # ============================================================================
  # Higher-Order Moments
  # ============================================================================

  @doc """
  Calculate the skewness (third standardized moment) of a dataset.

  Skewness measures the asymmetry of a probability distribution:
  - Skewness = 0: Symmetric distribution
  - Skewness > 0: Right-skewed (positive skew), longer right tail
  - Skewness < 0: Left-skewed (negative skew), longer left tail

  Formula: E[(X - mu)^3] / sigma^3

  ## Parameters

  - `data` - List of numerical values

  ## Returns

  `{:ok, skewness}` or `{:error, reason}`

  ## Examples

      iex> # Symmetric distribution has zero skewness
      iex> {:ok, skew} = PrismaticBifurcation.Numerical.Statistics.skewness([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> abs(skew) < 0.01
      true

      iex> # Right-skewed distribution (long right tail)
      iex> {:ok, skew} = PrismaticBifurcation.Numerical.Statistics.skewness([1.0, 1.0, 1.0, 1.0, 10.0])
      iex> skew > 1.0
      true

      iex> # Empty or insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.skewness([])
      {:error, :insufficient_data}

      iex> PrismaticBifurcation.Numerical.Statistics.skewness([1.0, 2.0])
      {:error, :insufficient_data}

      iex> # Constant data has undefined skewness (zero variance)
      iex> PrismaticBifurcation.Numerical.Statistics.skewness([5.0, 5.0, 5.0])
      {:error, :zero_variance}

  """
  @spec skewness(signal()) :: result()
  def skewness(data) when is_list(data) do
    n = length(data)

    cond do
      n < 3 ->
        {:error, :insufficient_data}

      true ->
        mean = Enum.sum(data) / n

        # Calculate variance
        variance = data
          |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
          |> Enum.sum()
          |> Kernel./(n)

        if variance < @epsilon do
          {:error, :zero_variance}
        else
          std_dev = :math.sqrt(variance)

          # Calculate third central moment
          third_moment = data
            |> Enum.map(fn x -> :math.pow(x - mean, 3) end)
            |> Enum.sum()
            |> Kernel./(n)

          skew = third_moment / :math.pow(std_dev, 3)
          {:ok, skew}
        end
    end
  end

  @doc """
  Calculate the excess kurtosis (fourth standardized moment minus 3) of a dataset.

  Kurtosis measures the "tailedness" of a distribution:
  - Excess kurtosis = 0: Mesokurtic (normal distribution-like tails)
  - Excess kurtosis > 0: Leptokurtic (heavy tails, sharp peak)
  - Excess kurtosis < 0: Platykurtic (light tails, flat peak)

  Formula: E[(X - mu)^4] / sigma^4 - 3

  The -3 adjustment makes the normal distribution have excess kurtosis of 0.

  ## Parameters

  - `data` - List of numerical values

  ## Returns

  `{:ok, excess_kurtosis}` or `{:error, reason}`

  ## Examples

      iex> # Uniform distribution has negative excess kurtosis
      iex> uniform = for i <- 0..99, do: i / 99.0
      iex> {:ok, kurt} = PrismaticBifurcation.Numerical.Statistics.kurtosis(uniform)
      iex> kurt < 0
      true

      iex> # Heavy-tailed distribution has positive excess kurtosis
      iex> {:ok, kurt} = PrismaticBifurcation.Numerical.Statistics.kurtosis([1.0, 1.0, 1.0, 1.0, 1.0, 100.0])
      iex> kurt > 1.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.kurtosis([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

      iex> # Constant data
      iex> PrismaticBifurcation.Numerical.Statistics.kurtosis([3.0, 3.0, 3.0, 3.0])
      {:error, :zero_variance}

  """
  @spec kurtosis(signal()) :: result()
  def kurtosis(data) when is_list(data) do
    n = length(data)

    cond do
      n < 4 ->
        {:error, :insufficient_data}

      true ->
        mean = Enum.sum(data) / n

        # Calculate variance
        variance = data
          |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
          |> Enum.sum()
          |> Kernel./(n)

        if variance < @epsilon do
          {:error, :zero_variance}
        else
          # Calculate fourth central moment
          fourth_moment = data
            |> Enum.map(fn x -> :math.pow(x - mean, 4) end)
            |> Enum.sum()
            |> Kernel./(n)

          # Excess kurtosis = kurtosis - 3
          kurt = fourth_moment / :math.pow(variance, 2) - 3.0
          {:ok, kurt}
        end
    end
  end

  # ============================================================================
  # Correlation Analysis
  # ============================================================================

  @doc """
  Calculate the autocorrelation function (ACF) at a specific lag.

  Autocorrelation measures the correlation between a signal and a lagged
  version of itself. Values range from -1 to 1:
  - ACF(0) = 1 (signal is perfectly correlated with itself)
  - ACF approaching 0 quickly indicates low memory/independence
  - Slow decay indicates long-range dependence

  Formula: sum((x_i - mean)(x_{i+lag} - mean)) / sum((x_i - mean)^2)

  ## Parameters

  - `signal` - Time series data
  - `lag` - Number of time steps to shift (must be non-negative)

  ## Returns

  `{:ok, correlation}` or `{:error, reason}`

  ## Examples

      iex> # Lag 0 autocorrelation is always 1
      iex> {:ok, acf} = PrismaticBifurcation.Numerical.Statistics.autocorrelation([1.0, 2.0, 3.0, 4.0, 5.0], 0)
      iex> abs(acf - 1.0) < 0.001
      true

      iex> # Sinusoidal signal has periodic autocorrelation
      iex> signal = for i <- 0..99, do: :math.sin(2 * :math.pi() * i / 10)
      iex> {:ok, acf_5} = PrismaticBifurcation.Numerical.Statistics.autocorrelation(signal, 5)
      iex> acf_5 < 0  # Half period shift gives negative correlation
      true

      iex> # Lag larger than signal length
      iex> PrismaticBifurcation.Numerical.Statistics.autocorrelation([1.0, 2.0, 3.0], 5)
      {:error, :lag_exceeds_length}

      iex> # Negative lag
      iex> PrismaticBifurcation.Numerical.Statistics.autocorrelation([1.0, 2.0, 3.0], -1)
      {:error, :invalid_lag}

  """
  @spec autocorrelation(signal(), non_neg_integer()) :: result()
  def autocorrelation(signal, lag) when is_list(signal) and is_integer(lag) do
    n = length(signal)

    cond do
      lag < 0 ->
        {:error, :invalid_lag}

      n < 2 ->
        {:error, :insufficient_data}

      lag >= n ->
        {:error, :lag_exceeds_length}

      lag == 0 ->
        {:ok, 1.0}

      true ->
        mean = Enum.sum(signal) / n

        # Compute variance (denominator)
        variance = signal
          |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
          |> Enum.sum()

        if variance < @epsilon do
          {:error, :zero_variance}
        else
          # Compute covariance at lag (numerator)
          signal_list = signal
          covariance = 0..(n - lag - 1)
            |> Enum.map(fn i ->
              x_i = Enum.at(signal_list, i) - mean
              x_lag = Enum.at(signal_list, i + lag) - mean
              x_i * x_lag
            end)
            |> Enum.sum()

          acf = covariance / variance
          {:ok, acf}
        end
    end
  end

  @doc """
  Calculate the cross-correlation between two signals at a specific lag.

  Cross-correlation measures the similarity between two signals as one
  is shifted relative to the other. Useful for:
  - Finding time delays between related signals
  - Template matching
  - System identification

  Formula: sum((x_i - mean_x)(y_{i+lag} - mean_y)) / (n * std_x * std_y)

  ## Parameters

  - `signal_x` - First time series
  - `signal_y` - Second time series
  - `lag` - Time shift to apply to signal_y (can be negative)

  ## Returns

  `{:ok, correlation}` or `{:error, reason}`

  ## Examples

      iex> # Identical signals have max correlation at lag 0
      iex> signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> {:ok, cc} = PrismaticBifurcation.Numerical.Statistics.cross_correlation(signal, signal, 0)
      iex> abs(cc - 1.0) < 0.001
      true

      iex> # Shifted signal has max correlation at the shift lag
      iex> x = [0.0, 1.0, 2.0, 3.0, 4.0, 0.0, 0.0]
      iex> y = [0.0, 0.0, 0.0, 1.0, 2.0, 3.0, 4.0]
      iex> {:ok, cc} = PrismaticBifurcation.Numerical.Statistics.cross_correlation(x, y, 2)
      iex> cc > 0.8
      true

      iex> # Different length signals
      iex> PrismaticBifurcation.Numerical.Statistics.cross_correlation([1.0, 2.0], [1.0, 2.0, 3.0], 0)
      {:error, :length_mismatch}

      iex> # Lag too large
      iex> PrismaticBifurcation.Numerical.Statistics.cross_correlation([1.0, 2.0, 3.0], [1.0, 2.0, 3.0], 5)
      {:error, :lag_exceeds_length}

  """
  @spec cross_correlation(signal(), signal(), integer()) :: result()
  def cross_correlation(signal_x, signal_y, lag) when is_list(signal_x) and is_list(signal_y) and is_integer(lag) do
    n_x = length(signal_x)
    n_y = length(signal_y)

    cond do
      n_x != n_y ->
        {:error, :length_mismatch}

      n_x < 2 ->
        {:error, :insufficient_data}

      abs(lag) >= n_x ->
        {:error, :lag_exceeds_length}

      true ->
        mean_x = Enum.sum(signal_x) / n_x
        mean_y = Enum.sum(signal_y) / n_y

        # Standard deviations
        std_x = signal_x
          |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end)
          |> Enum.sum()
          |> Kernel./(n_x)
          |> :math.sqrt()

        std_y = signal_y
          |> Enum.map(fn y -> :math.pow(y - mean_y, 2) end)
          |> Enum.sum()
          |> Kernel./(n_y)
          |> :math.sqrt()

        if std_x < @epsilon or std_y < @epsilon do
          {:error, :zero_variance}
        else
          # Compute cross-correlation
          # For positive lag: x[i] correlates with y[i+lag]
          # For negative lag: x[i-lag] correlates with y[i]
          {start_x, start_y, count} =
            if lag >= 0 do
              {0, lag, n_x - lag}
            else
              {-lag, 0, n_x + lag}
            end

          x_list = signal_x
          y_list = signal_y

          covariance = 0..(count - 1)
            |> Enum.map(fn i ->
              x_val = Enum.at(x_list, start_x + i) - mean_x
              y_val = Enum.at(y_list, start_y + i) - mean_y
              x_val * y_val
            end)
            |> Enum.sum()

          cc = covariance / (count * std_x * std_y)
          {:ok, cc}
        end
    end
  end

  # ============================================================================
  # Distribution Testing
  # ============================================================================

  @doc """
  Perform the Kolmogorov-Smirnov test comparing empirical data to a theoretical distribution.

  The KS test computes the maximum absolute difference between the empirical
  cumulative distribution function (ECDF) and the theoretical CDF.

  KS statistic: D_n = max|F_n(x) - F(x)|

  ## Parameters

  - `data` - Sample data
  - `distribution` - Theoretical distribution, one of:
    - `:normal` - Standard normal N(0,1)
    - `:uniform` - Uniform U(0,1)
    - `{:normal, mean, std}` - Normal with specified parameters
    - `{:uniform, min, max}` - Uniform with specified range

  ## Returns

  `{:ok, %{statistic: D, p_value: p}}` or `{:error, reason}`

  The p-value is approximate, computed using the asymptotic distribution.

  ## Examples

      iex> # Standard normal data should pass normality test
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..100, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.ks_test(data, :normal)
      iex> result.statistic < 0.2  # Reasonable fit
      true

      iex> # Uniform data tested against normal should have detectable statistic
      iex> uniform_data = for i <- 0..99, do: i / 99.0
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.ks_test(uniform_data, :normal)
      iex> result.statistic > 0.0
      true

      iex> # Custom distribution parameters
      iex> data = for _ <- 1..50, do: :rand.uniform()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.ks_test(data, {:uniform, 0.0, 1.0})
      iex> is_map(result)
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.ks_test([1.0], :normal)
      {:error, :insufficient_data}

  """
  @spec ks_test(signal(), atom() | tuple()) :: {:ok, map()} | {:error, atom()}
  def ks_test(data, distribution) when is_list(data) do
    n = length(data)

    if n < 2 do
      {:error, :insufficient_data}
    else
      sorted = Enum.sort(data)
      cdf_func = get_cdf_function(distribution, data)

      # Compute KS statistic
      d_plus = sorted
        |> Enum.with_index(1)
        |> Enum.map(fn {x, i} ->
          empirical = i / n
          theoretical = cdf_func.(x)
          empirical - theoretical
        end)
        |> Enum.max()

      d_minus = sorted
        |> Enum.with_index(0)
        |> Enum.map(fn {x, i} ->
          empirical = i / n
          theoretical = cdf_func.(x)
          theoretical - empirical
        end)
        |> Enum.max()

      d_stat = max(d_plus, d_minus)
      d_stat = max(0.0, d_stat)

      # Approximate p-value using asymptotic distribution
      # P(D_n > d) approximately = 2 * sum_{k=1}^{inf} (-1)^{k-1} * exp(-2*k^2*n*d^2)
      sqrt_n = :math.sqrt(n)
      lambda = (sqrt_n + 0.12 + 0.11 / sqrt_n) * d_stat

      p_value = ks_p_value(lambda)

      {:ok, %{statistic: d_stat, p_value: p_value}}
    end
  end

  @spec get_cdf_function(atom() | tuple(), signal()) :: (float() -> float())
  defp get_cdf_function(:normal, data) do
    n = length(data)
    mean = Enum.sum(data) / n
    variance = data
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(n)
    std = :math.sqrt(max(variance, @epsilon))

    fn x -> normal_cdf((x - mean) / std) end
  end

  defp get_cdf_function({:normal, mean, std}, _data) do
    fn x -> normal_cdf((x - mean) / std) end
  end

  defp get_cdf_function(:uniform, data) do
    min_val = Enum.min(data)
    max_val = Enum.max(data)
    range = max(max_val - min_val, @epsilon)

    fn x ->
      cond do
        x < min_val -> 0.0
        x > max_val -> 1.0
        true -> (x - min_val) / range
      end
    end
  end

  defp get_cdf_function({:uniform, min_val, max_val}, _data) do
    range = max(max_val - min_val, @epsilon)

    fn x ->
      cond do
        x < min_val -> 0.0
        x > max_val -> 1.0
        true -> (x - min_val) / range
      end
    end
  end

  @spec normal_cdf(float()) :: float()
  defp normal_cdf(z) do
    # Approximation of standard normal CDF using error function
    0.5 * (1.0 + erf(z / @sqrt_2))
  end

  @spec erf(float()) :: float()
  defp erf(x) do
    # Horner form approximation of error function
    # Abramowitz and Stegun approximation 7.1.26
    sign = if x >= 0, do: 1, else: -1
    x = abs(x)

    a1 = 0.254829592
    a2 = -0.284496736
    a3 = 1.421413741
    a4 = -1.453152027
    a5 = 1.061405429
    p = 0.3275911

    t = 1.0 / (1.0 + p * x)
    y = 1.0 - (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * :math.exp(-x * x)

    sign * y
  end

  @spec ks_p_value(float()) :: float()
  defp ks_p_value(lambda) do
    # Approximation of KS distribution survival function
    if lambda < 0.001 do
      1.0
    else
      sum = 1..100
        |> Enum.reduce(0.0, fn k, acc ->
          term = :math.pow(-1, k - 1) * :math.exp(-2.0 * k * k * lambda * lambda)
          acc + term
        end)

      p = 2.0 * sum
      max(0.0, min(1.0, p))
    end
  end

  @doc """
  Perform the Anderson-Darling test for normality.

  The Anderson-Darling test is a modification of the KS test that gives more
  weight to the tails of the distribution, making it more sensitive to
  deviations from normality in the tails.

  A^2 statistic: -n - sum_{i=1}^{n} [(2i-1)/n * (ln(F(Y_i)) + ln(1-F(Y_{n+1-i})))]

  ## Parameters

  - `data` - Sample data

  ## Returns

  `{:ok, %{statistic: A2, critical_values: map}}` or `{:error, reason}`

  Critical values are provided for significance levels 0.15, 0.10, 0.05, 0.025, 0.01.

  ## Examples

      iex> # Normal data should have low A^2 statistic
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..100, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.anderson_darling(data)
      iex> result.statistic < 1.0  # Below 5% critical value
      true

      iex> # Uniform data should fail normality test
      iex> uniform = for i <- 0..99, do: i / 99.0
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.anderson_darling(uniform)
      iex> result.statistic > 0.5  # Should be significant
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.anderson_darling([1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec anderson_darling(signal()) :: {:ok, map()} | {:error, atom()}
  def anderson_darling(data) when is_list(data) do
    n = length(data)

    if n < 8 do
      {:error, :insufficient_data}
    else
      # Standardize data
      mean = Enum.sum(data) / n
      variance = data
        |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
        |> Enum.sum()
        |> Kernel./(n)

      if variance < @epsilon do
        {:error, :zero_variance}
      else
        std = :math.sqrt(variance)
        standardized = Enum.map(data, fn x -> (x - mean) / std end)
        sorted = Enum.sort(standardized)

        # Compute A^2 statistic
        sum_term = sorted
          |> Enum.with_index(1)
          |> Enum.map(fn {y_i, i} ->
            # F(Y_i) = CDF of standard normal
            f_yi = normal_cdf(y_i)
            # Y_{n+1-i}
            y_complement = Enum.at(sorted, n - i)
            f_complement = normal_cdf(y_complement)

            # Clamp to avoid log(0)
            f_yi = max(f_yi, @epsilon)
            f_complement = max(f_complement, @epsilon)
            one_minus_f = max(1.0 - f_complement, @epsilon)

            (2 * i - 1) * (:math.log(f_yi) + :math.log(one_minus_f))
          end)
          |> Enum.sum()

        a2 = -n - sum_term / n

        # Apply small sample correction
        a2_corrected = a2 * (1.0 + 0.75 / n + 2.25 / (n * n))

        # Critical values for normality test
        critical_values = %{
          "0.15" => 0.576,
          "0.10" => 0.656,
          "0.05" => 0.787,
          "0.025" => 0.918,
          "0.01" => 1.092
        }

        {:ok, %{statistic: a2_corrected, critical_values: critical_values}}
      end
    end
  end

  @doc """
  Perform the Jarque-Bera test for normality.

  The Jarque-Bera test uses skewness and kurtosis to test if a sample
  came from a normal distribution. Under the null hypothesis of normality,
  the test statistic follows a chi-squared distribution with 2 degrees of freedom.

  JB = n/6 * (S^2 + (K^2)/4)

  where S is skewness and K is excess kurtosis.

  ## Parameters

  - `data` - Sample data

  ## Returns

  `{:ok, %{statistic: JB, p_value: p, skewness: S, kurtosis: K}}` or `{:error, reason}`

  ## Examples

      iex> # Normal data should have low JB statistic
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..200, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.jarque_bera(data)
      iex> result.p_value > 0.01  # Not rejected at 1% level
      true

      iex> # Skewed data should fail
      iex> skewed = for _ <- 1..200, do: :math.exp(:rand.normal())
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.jarque_bera(skewed)
      iex> result.skewness > 0  # Right-skewed
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.jarque_bera([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec jarque_bera(signal()) :: {:ok, map()} | {:error, atom()}
  def jarque_bera(data) when is_list(data) do
    n = length(data)

    if n < 8 do
      {:error, :insufficient_data}
    else
      with {:ok, s} <- skewness(data),
           {:ok, k} <- kurtosis(data) do
        # JB statistic
        jb = n / 6.0 * (s * s + k * k / 4.0)

        # P-value from chi-squared(2) distribution
        p_value = chi_squared_survival(jb, 2)

        {:ok, %{statistic: jb, p_value: p_value, skewness: s, kurtosis: k}}
      end
    end
  end

  @spec chi_squared_survival(float(), pos_integer()) :: float()
  defp chi_squared_survival(x, df) when df == 2 do
    # For df=2, chi-squared survival function is simply exp(-x/2)
    :math.exp(-x / 2.0)
  end

  defp chi_squared_survival(x, df) do
    # General approximation using incomplete gamma function
    # P(X > x) = 1 - gamma(df/2, x/2) / Gamma(df/2)
    # Using Wilson-Hilferty approximation for larger df
    z = :math.pow(x / df, 1/3) - (1 - 2 / (9 * df))
    z = z / :math.sqrt(2 / (9 * df))
    1.0 - normal_cdf(z)
  end

  # ============================================================================
  # Robust Statistics
  # ============================================================================

  @doc """
  Calculate the Median Absolute Deviation (MAD) of a dataset.

  MAD is a robust measure of statistical dispersion, less sensitive to
  outliers than standard deviation.

  MAD = median(|X_i - median(X)|)

  The scaled MAD (MAD * 1.4826) is a consistent estimator of standard
  deviation for normal distributions.

  ## Parameters

  - `data` - List of numerical values
  - `opts` - Options:
    - `:scaled` - If true, returns MAD * 1.4826 (default: false)

  ## Returns

  `{:ok, mad}` or `{:error, reason}`

  ## Examples

      iex> {:ok, mad} = PrismaticBifurcation.Numerical.Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> abs(mad - 1.0) < 0.001
      true

      iex> # Scaled MAD estimates standard deviation
      iex> {:ok, scaled_mad} = PrismaticBifurcation.Numerical.Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 5.0], scaled: true)
      iex> scaled_mad > 1.0
      true

      iex> # Robust to outliers
      iex> {:ok, mad_clean} = PrismaticBifurcation.Numerical.Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> {:ok, mad_outlier} = PrismaticBifurcation.Numerical.Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 100.0])
      iex> abs(mad_clean - mad_outlier) < 1.0  # MAD barely changes with outlier
      true

      iex> # Empty data
      iex> PrismaticBifurcation.Numerical.Statistics.median_absolute_deviation([])
      {:error, :insufficient_data}

  """
  @spec median_absolute_deviation(signal(), keyword()) :: result()
  def median_absolute_deviation(data, opts \\ []) when is_list(data) do
    n = length(data)

    if n == 0 do
      {:error, :insufficient_data}
    else
      med = median(data)

      # Compute absolute deviations from median
      abs_deviations = Enum.map(data, fn x -> abs(x - med) end)

      mad = median(abs_deviations)

      scaled = Keyword.get(opts, :scaled, false)
      result = if scaled, do: mad * 1.4826, else: mad

      {:ok, result}
    end
  end

  @doc """
  Calculate the Interquartile Range (IQR) of a dataset.

  IQR is the difference between the 75th percentile (Q3) and 25th percentile (Q1),
  representing the middle 50% of the data. It's a robust measure of spread.

  IQR = Q3 - Q1

  ## Parameters

  - `data` - List of numerical values

  ## Returns

  `{:ok, %{iqr: float, q1: float, q2: float, q3: float}}` or `{:error, reason}`

  ## Examples

      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0])
      iex> result.iqr
      3.0

      iex> {:ok, result} = PrismaticBifurcation.Numerical.Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0])
      iex> result.q2 == 4.0  # Median
      true

      iex> # Robust to outliers
      iex> {:ok, clean} = PrismaticBifurcation.Numerical.Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> {:ok, outlier} = PrismaticBifurcation.Numerical.Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 500.0])
      iex> abs(clean.iqr - outlier.iqr) < 1.0  # IQR barely changes
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.Statistics.interquartile_range([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec interquartile_range(signal()) :: {:ok, map()} | {:error, atom()}
  def interquartile_range(data) when is_list(data) do
    n = length(data)

    if n < 4 do
      {:error, :insufficient_data}
    else
      sorted = Enum.sort(data)

      q1 = percentile(sorted, 0.25)
      q2 = percentile(sorted, 0.50)
      q3 = percentile(sorted, 0.75)

      {:ok, %{iqr: q3 - q1, q1: q1, q2: q2, q3: q3}}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @doc """
  Calculate the median of a dataset.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Statistics.median([1.0, 2.0, 3.0, 4.0, 5.0])
      3.0

      iex> PrismaticBifurcation.Numerical.Statistics.median([1.0, 2.0, 3.0, 4.0])
      2.5

      iex> PrismaticBifurcation.Numerical.Statistics.median([5.0])
      5.0

  """
  @spec median(signal()) :: float()
  def median([]), do: 0.0
  def median(data) do
    sorted = Enum.sort(data)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 1 do
      Enum.at(sorted, mid)
    else
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    end
  end

  @doc """
  Calculate a specific percentile of sorted data using linear interpolation.

  ## Examples

      iex> sorted = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> PrismaticBifurcation.Numerical.Statistics.percentile(sorted, 0.5)
      3.0

      iex> sorted = [1.0, 2.0, 3.0, 4.0]
      iex> PrismaticBifurcation.Numerical.Statistics.percentile(sorted, 0.25)
      1.75

  """
  @spec percentile(signal(), float()) :: float()
  def percentile(sorted_data, p) when p >= 0.0 and p <= 1.0 do
    n = length(sorted_data)

    if n == 0 do
      0.0
    else
      # Linear interpolation method
      rank = p * (n - 1)
      lower_idx = trunc(rank)
      upper_idx = min(lower_idx + 1, n - 1)
      fraction = rank - lower_idx

      lower_val = Enum.at(sorted_data, lower_idx)
      upper_val = Enum.at(sorted_data, upper_idx)

      lower_val + fraction * (upper_val - lower_val)
    end
  end

  @doc """
  Calculate the mean of a dataset.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Statistics.mean([1.0, 2.0, 3.0, 4.0, 5.0])
      3.0

      iex> PrismaticBifurcation.Numerical.Statistics.mean([])
      0.0

  """
  @spec mean(signal()) :: float()
  def mean([]), do: 0.0
  def mean(data) do
    Enum.sum(data) / length(data)
  end

  @doc """
  Calculate the variance of a dataset.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Statistics.variance([1.0, 2.0, 3.0, 4.0, 5.0])
      2.0

      iex> PrismaticBifurcation.Numerical.Statistics.variance([5.0, 5.0, 5.0])
      0.0

  """
  @spec variance(signal()) :: float()
  def variance([]), do: 0.0
  def variance(data) do
    n = length(data)
    m = mean(data)

    data
    |> Enum.map(fn x -> :math.pow(x - m, 2) end)
    |> Enum.sum()
    |> Kernel./(n)
  end

  @doc """
  Calculate the standard deviation of a dataset.

  ## Examples

      iex> std = PrismaticBifurcation.Numerical.Statistics.std_dev([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> abs(std - :math.sqrt(2.0)) < 0.001
      true

  """
  @spec std_dev(signal()) :: float()
  def std_dev(data) do
    :math.sqrt(variance(data))
  end
end
