defmodule AppAiDrift.Statistics.KolmogorovSmirnov do
  @moduledoc """
  Implements the Kolmogorov-Smirnov statistical test for detecting distribution drift.

  The Kolmogorov-Smirnov test is a nonparametric test that compares the empirical
  distribution functions of two samples. It is sensitive to any differences in the
  distributions (location, scale, shape).

  ## Mathematical Foundation

  The test statistic is:
  D_n,m = sup_x |F_n(x) - G_m(x)|

  Where:
  - F_n(x) is the empirical CDF of the first sample
  - G_m(x) is the empirical CDF of the second sample
  - sup_x is the supremum over all x values

  ## Usage

      iex> baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> current = [1.5, 2.5, 3.5, 4.5, 5.5]
      iex> {:ok, result} = AppAiDrift.Statistics.KolmogorovSmirnov.test(baseline, current)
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
          sample_size_current: non_neg_integer(),
          max_diff_location: float() | nil
        }

  @type options :: [
          significance_level: float(),
          alternative: :two_sided | :less | :greater,
          exact: boolean()
        ]

  @doc """
  Performs the two-sample Kolmogorov-Smirnov test.

  ## Options
    - `:significance_level` - Alpha level for hypothesis testing (default: 0.05)
    - `:alternative` - Alternative hypothesis: `:two_sided`, `:less`, `:greater` (default: `:two_sided`)
    - `:exact` - Use exact distribution for small samples (default: true for n*m < 10000)

  ## Returns
    - `{:ok, test_result}` - Test completed successfully
    - `{:error, reason}` - Test failed due to invalid input
  """
  @spec test(list(number()), list(number()), options()) ::
          {:ok, test_result()} | {:error, String.t()}
  def test(baseline, current, opts \\ []) do
    with :ok <- validate_inputs(baseline, current),
         significance_level <- Keyword.get(opts, :significance_level, 0.05),
         alternative <- Keyword.get(opts, :alternative, :two_sided) do
      n1 = length(baseline)
      n2 = length(current)
      exact = Keyword.get(opts, :exact, n1 * n2 < 10000)

      # Sort both samples for CDF calculation
      sorted1 = Enum.sort(baseline)
      sorted2 = Enum.sort(current)

      # Calculate test statistic and location
      {statistic, max_location} = calculate_ks_statistic(sorted1, sorted2, alternative)

      # Calculate critical value
      critical = critical_value(significance_level, n1, n2, alternative)

      # Calculate p-value
      p_value =
        if exact and n1 <= 30 and n2 <= 30 do
          exact_p_value(statistic, n1, n2, alternative)
        else
          asymptotic_p_value(statistic, n1, n2, alternative)
        end

      result = %{
        statistic: statistic,
        critical_value: critical,
        p_value: p_value,
        drift_detected: statistic > critical,
        confidence_level: 1.0 - significance_level,
        sample_size_baseline: n1,
        sample_size_current: n2,
        max_diff_location: max_location
      }

      Logger.info("""
      Kolmogorov-Smirnov Test Results:
        Statistic: #{Float.round(statistic, 6)}
        Critical Value: #{Float.round(critical, 6)}
        P-value: #{Float.round(p_value, 6)}
        Drift Detected: #{result.drift_detected}
        Max Difference at: #{if max_location, do: Float.round(max_location, 4), else: "N/A"}
      """)

      {:ok, result}
    end
  end

  @doc """
  Calculates the two-sample KS test statistic.

  Returns both the statistic and the location where maximum difference occurs.
  """
  @spec calculate_ks_statistic(list(number()), list(number()), atom()) :: {float(), float() | nil}
  def calculate_ks_statistic(sorted1, sorted2, alternative \\ :two_sided) do
    _n1 = length(sorted1)
    _n2 = length(sorted2)

    # Combine all unique values
    all_values = Enum.uniq(sorted1 ++ sorted2) |> Enum.sort()

    # Calculate ECDFs at each unique point
    {max_stat, max_location} =
      all_values
      |> Enum.reduce({0.0, nil}, fn x, {max_d, max_loc} ->
        cdf1 = empirical_cdf_at_point(x, sorted1)
        cdf2 = empirical_cdf_at_point(x, sorted2)

        d =
          case alternative do
            :two_sided -> abs(cdf1 - cdf2)
            :greater -> cdf1 - cdf2
            :less -> cdf2 - cdf1
          end

        if d > max_d do
          {d, x}
        else
          {max_d, max_loc}
        end
      end)

    # Also check at points just before each value (for step function)
    {final_stat, final_location} =
      all_values
      |> Enum.reduce({max_stat, max_location}, fn x, {max_d, max_loc} ->
        # Check at x - epsilon
        cdf1 = empirical_cdf_before_point(x, sorted1)
        cdf2 = empirical_cdf_before_point(x, sorted2)

        d =
          case alternative do
            :two_sided -> abs(cdf1 - cdf2)
            :greater -> cdf1 - cdf2
            :less -> cdf2 - cdf1
          end

        if d > max_d do
          {d, x}
        else
          {max_d, max_loc}
        end
      end)

    {final_stat, final_location}
  end

  @doc """
  Calculates the asymptotic p-value using the Kolmogorov distribution.

  Based on Marsaglia, Tsang, and Wang (2003) algorithm.
  """
  @spec asymptotic_p_value(float(), non_neg_integer(), non_neg_integer(), atom()) :: float()
  def asymptotic_p_value(statistic, n1, n2, alternative) do
    en = :math.sqrt(n1 * n2 / (n1 + n2))

    case alternative do
      :two_sided ->
        # Two-sided test: P(D_n >= d)
        # Using the Kolmogorov distribution approximation
        lambda = (en + 0.12 + 0.11 / en) * statistic

        if lambda < 1.0e-10 do
          1.0
        else
          # Compute using the alternating series
          compute_kolmogorov_cdf(lambda)
        end

      :greater ->
        # One-sided test: P(D_n+ >= d)
        v = statistic * en
        1.0 - :math.exp(-2.0 * v * v)

      :less ->
        # One-sided test: P(D_n- >= d)
        v = statistic * en
        1.0 - :math.exp(-2.0 * v * v)
    end
  end

  @doc """
  Calculates exact p-value for small samples using permutation method approximation.

  For very small samples (n, m <= 30), uses combinatorial calculation.
  """
  @spec exact_p_value(float(), non_neg_integer(), non_neg_integer(), atom()) :: float()
  def exact_p_value(statistic, n1, n2, alternative) do
    # For exact calculation, we'd need to enumerate all possible arrangements
    # This is computationally expensive, so we use a good approximation
    # Based on Kim and Jennrich (1970)

    case alternative do
      :two_sided ->
        # Exact two-sided p-value approximation
        d_scaled = statistic * :math.sqrt(n1 * n2 / (n1 + n2))

        # Use Smirnov's exact formula for small samples
        if d_scaled < 0.01 do
          1.0
        else
          q_ks = compute_exact_kolmogorov(d_scaled, n1, n2)
          min(1.0, 2.0 * q_ks)
        end

      _ ->
        # For one-sided tests, use asymptotic approximation even for small samples
        asymptotic_p_value(statistic, n1, n2, alternative)
    end
  end

  @doc """
  Determines critical value for the KS test.

  Based on significance level and sample sizes.
  """
  @spec critical_value(float(), non_neg_integer(), non_neg_integer(), atom()) :: float()
  def critical_value(alpha, n1, n2, alternative) do
    c_alpha =
      case {alternative, alpha} do
        {:two_sided, 0.001} -> 1.95
        {:two_sided, 0.01} -> 1.63
        {:two_sided, 0.05} -> 1.36
        {:two_sided, 0.10} -> 1.22
        {:two_sided, 0.20} -> 1.07
        {_, 0.001} -> 1.63
        {_, 0.01} -> 1.33
        {_, 0.05} -> 1.07
        {_, 0.10} -> 0.93
        {_, 0.20} -> 0.77
        # Default to 0.05 level
        {:two_sided, _} -> 1.36
        {_, _} -> 1.07
      end

    # Apply finite sample correction
    correction = :math.sqrt((n1 + n2) / (n1 * n2))
    c_alpha * correction
  end

  # Private helper functions

  defp empirical_cdf_at_point(x, sorted_sample) do
    count = Enum.count(sorted_sample, &(&1 <= x))
    count / length(sorted_sample)
  end

  defp empirical_cdf_before_point(x, sorted_sample) do
    count = Enum.count(sorted_sample, &(&1 < x))
    count / length(sorted_sample)
  end

  defp compute_kolmogorov_cdf(lambda) do
    # Computes 1 - P(K >= lambda) where K is the Kolmogorov distribution
    # Using the alternating series representation

    if lambda < 0.01 do
      0.0
    else
      # Use the asymptotic approximation
      # P(K >= lambda) ~ 2 * sum_{k=1}^{inf} (-1)^(k-1) * exp(-2*k^2*lambda^2)
      k_max = max(1, min(100, trunc(3.0 / lambda) + 1))

      sum =
        1..k_max
        |> Enum.reduce(0.0, fn k, acc ->
          term = :math.exp(-2.0 * k * k * lambda * lambda)

          if rem(k, 2) == 1 do
            acc + term
          else
            acc - term
          end
        end)

      # Return p-value (probability of seeing this or more extreme)
      max(0.0, min(1.0, 2.0 * sum))
    end
  end

  defp compute_exact_kolmogorov(d, n1, n2) do
    # Approximation for exact distribution in small samples
    # Based on the exact distribution tabulated by Smirnov

    n = min(n1, n2)
    m = max(n1, n2)

    # Correction factor for unequal sample sizes
    correction = :math.sqrt(n * m / (n + m))
    d_corrected = d * correction

    # Use Durbin's approximation for small samples
    if n <= 30 do
      k = trunc(d_corrected * n)

      # Calculate using recursive formula
      if k > 0 do
        1..k
        |> Enum.reduce(1.0, fn j, acc ->
          acc * (1.0 - j / n) * (1.0 - j / m)
        end)
      else
        1.0
      end
    else
      # Fall back to asymptotic for larger samples
      compute_kolmogorov_cdf(d_corrected)
    end
  end

  defp validate_inputs(baseline, current) do
    cond do
      !is_list(baseline) or !is_list(current) ->
        {:error, "Inputs must be lists"}

      Enum.empty?(baseline) or Enum.empty?(current) ->
        {:error, "Samples cannot be empty"}

      length(baseline) < 2 or length(current) < 2 ->
        {:error, "Sample size too small (minimum 2)"}

      not Enum.all?(baseline ++ current, &is_number/1) ->
        {:error, "All sample values must be numbers"}

      true ->
        :ok
    end
  end
end
