defmodule AppAiDrift.Statistics.CramerVonMises do
  @moduledoc """
  Implements the Cramér-von Mises statistical test for detecting distribution drift.

  The Cramér-von Mises test is a nonparametric test that compares the empirical
  distribution function of a sample with a reference distribution. It's particularly
  effective for detecting changes in the overall shape of distributions.

  ## Mathematical Foundation

  The test statistic is:
  ω² = n ∫ [Fn(x) - F0(x)]² dF0(x)

  Where:
  - n is the sample size
  - Fn(x) is the empirical CDF of the sample
  - F0(x) is the reference CDF

  ## Usage

      iex> baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> current = [1.5, 2.5, 3.5, 4.5, 5.5]
      iex> {:ok, result} = AppAiDrift.Statistics.CramerVonMises.test(baseline, current)
      iex> result.drift_detected
      false

  Authority: ALPHA Squad Statistical Engine
  Priority: P0 CRITICAL
  """

  require Logger

  @type test_result :: %{
          statistic: float(),
          critical_value: float(),
          p_value: float(),
          drift_detected: boolean(),
          confidence_level: float(),
          sample_size_baseline: non_neg_integer(),
          sample_size_current: non_neg_integer()
        }

  @type options :: [
          significance_level: float(),
          method: :two_sample | :one_sample
        ]

  @doc """
  Performs the Cramér-von Mises test between baseline and current distributions.

  ## Options
    - `:significance_level` - Alpha level for hypothesis testing (default: 0.05)
    - `:method` - Test method: `:two_sample` or `:one_sample` (default: `:two_sample`)

  ## Returns
    - `{:ok, test_result}` - Test completed successfully
    - `{:error, reason}` - Test failed due to invalid input
  """
  @spec test(list(number()), list(number()), options()) ::
          {:ok, test_result()} | {:error, String.t()}
  def test(baseline, current, opts \\ []) do
    with :ok <- validate_inputs(baseline, current),
         significance_level <- Keyword.get(opts, :significance_level, 0.05),
         method <- Keyword.get(opts, :method, :two_sample) do
      case method do
        :two_sample -> two_sample_test(baseline, current, significance_level)
        :one_sample -> one_sample_test(baseline, current, significance_level)
        _ -> {:error, "Invalid method: #{inspect(method)}"}
      end
    end
  end

  @doc """
  Calculates the Cramér-von Mises statistic for two samples.

  This is the core computation that measures the squared distance between
  two empirical distribution functions.
  """
  @spec calculate_statistic(list(number()), list(number())) :: float()
  def calculate_statistic(sample1, sample2) do
    n1 = length(sample1)
    n2 = length(sample2)
    n = n1 + n2

    # Sort both samples
    sorted1 = Enum.sort(sample1)
    sorted2 = Enum.sort(sample2)

    # Use simplified two-sample Cramér-von Mises statistic
    # Based on empirical distribution functions
    combined = Enum.uniq(sorted1 ++ sorted2) |> Enum.sort()

    # Calculate the test statistic using EDFs
    u =
      combined
      |> Enum.map(fn x ->
        f1_x = empirical_cdf(x, sorted1)
        f2_x = empirical_cdf(x, sorted2)
        (f1_x - f2_x) * (f1_x - f2_x)
      end)
      |> Enum.sum()

    # Also check at points just before each value
    u_before =
      combined
      |> Enum.map(fn x ->
        f1_x = empirical_cdf_before(x, sorted1)
        f2_x = empirical_cdf_before(x, sorted2)
        (f1_x - f2_x) * (f1_x - f2_x)
      end)
      |> Enum.sum()

    # Take maximum to capture the worst case
    max_u = max(u, u_before)

    # Scale by sample sizes (Anderson 1962 formula)
    w2 = n1 * n2 / (n * n) * max_u

    # Return the W^2 statistic
    w2
  end

  defp empirical_cdf_before(x, sorted_sample) do
    count = Enum.count(sorted_sample, &(&1 < x))
    count / length(sorted_sample)
  end

  @doc """
  Estimates the p-value using asymptotic distribution approximation.

  For large samples, the test statistic follows a known distribution
  that can be approximated.
  """
  @spec estimate_p_value(float(), non_neg_integer(), non_neg_integer()) :: float()
  def estimate_p_value(statistic, n1, n2) do
    # Based on the asymptotic distribution of the Cramér-von Mises statistic
    # Anderson and Darling (1952), modified by Pettitt (1976)

    # Transform to standard form
    n = n1 + n2
    t = statistic * n

    # Use the asymptotic approximation
    # P(T > t) ≈ exp(-t) for large t
    # For small t, use series expansion

    cond do
      t < 0.01 ->
        1.0

      t < 0.1 ->
        # Series expansion for small values
        1.0 - t / 6.0 * (1.0 - t / 20.0 * (1.0 - t / 42.0))

      t < 1.0 ->
        # Intermediate range - use polynomial approximation
        a0 = 1.146
        a1 = -0.426
        a2 = 0.0765
        p = a0 * :math.exp(-t) + a1 * :math.exp(-2 * t) + a2 * :math.exp(-3 * t)
        max(0.0, min(1.0, p))

      t < 10.0 ->
        # Large values - exponential approximation
        :math.exp(-t * (1.0 + 0.16 / t))

      true ->
        # Very large values
        0.0
    end
  end

  @doc """
  Determines the critical value for the given significance level.

  Critical values are based on the asymptotic distribution of the test statistic.
  """
  @spec critical_value(float(), non_neg_integer(), non_neg_integer()) :: float()
  def critical_value(alpha, n1, n2) do
    # Critical values for the two-sample Cramér-von Mises test
    # Based on Anderson (1962) and Burr (1963)

    # Asymptotic critical values
    base_critical =
      case alpha do
        0.001 -> 1.168
        0.01 -> 0.743
        0.025 -> 0.565
        0.05 -> 0.461
        0.10 -> 0.347
        0.15 -> 0.290
        0.20 -> 0.249
        # Default to 0.05 level
        _ -> 0.461
      end

    # Apply finite sample correction
    n = n1 + n2

    if n < 20 do
      # Small sample correction
      correction = 1.0 + 1.0 / n
      base_critical * correction
    else
      # Standard critical value for large samples
      base_critical
    end
  end

  # Private functions

  defp two_sample_test(baseline, current, significance_level) do
    n1 = length(baseline)
    n2 = length(current)

    statistic = calculate_statistic(baseline, current)
    critical = critical_value(significance_level, n1, n2)
    p_value = estimate_p_value(statistic, n1, n2)

    result = %{
      statistic: statistic,
      critical_value: critical,
      p_value: p_value,
      drift_detected: statistic > critical,
      confidence_level: 1.0 - significance_level,
      sample_size_baseline: n1,
      sample_size_current: n2
    }

    Logger.info("""
    Cramér-von Mises Test Results:
      Statistic: #{Float.round(statistic, 4)}
      Critical Value: #{Float.round(critical, 4)}
      P-value: #{Float.round(p_value, 4)}
      Drift Detected: #{result.drift_detected}
    """)

    {:ok, result}
  end

  defp one_sample_test(baseline, current, significance_level) do
    # For one-sample test, we compare current against baseline as reference
    n = length(current)

    # Create empirical CDF from baseline as reference
    statistic = calculate_one_sample_statistic(baseline, current)
    critical = critical_value(significance_level, n, n)
    p_value = estimate_p_value(statistic, n, n)

    result = %{
      statistic: statistic,
      critical_value: critical,
      p_value: p_value,
      drift_detected: statistic > critical,
      confidence_level: 1.0 - significance_level,
      sample_size_baseline: length(baseline),
      sample_size_current: n
    }

    {:ok, result}
  end

  defp calculate_one_sample_statistic(reference, sample) do
    sorted_ref = Enum.sort(reference)
    sorted_sample = Enum.sort(sample)
    n = length(sample)

    sorted_sample
    |> Enum.with_index(1)
    |> Enum.reduce(0.0, fn {x, i}, acc ->
      f_ref = empirical_cdf(x, sorted_ref)
      f_sample = i / n
      diff = f_sample - f_ref
      acc + diff * diff
    end)
    |> Kernel./(n)
  end

  defp empirical_cdf(x, sorted_sample) do
    count = Enum.count(sorted_sample, &(&1 <= x))
    count / length(sorted_sample)
  end

  defp validate_inputs(baseline, current) do
    cond do
      !is_list(baseline) or !is_list(current) ->
        {:error, "Inputs must be lists"}

      Enum.empty?(baseline) or Enum.empty?(current) ->
        {:error, "Samples cannot be empty"}

      length(baseline) < 5 or length(current) < 5 ->
        {:error, "Sample size too small (minimum 5)"}

      not Enum.all?(baseline ++ current, &is_number/1) ->
        {:error, "All sample values must be numbers"}

      true ->
        :ok
    end
  end
end
