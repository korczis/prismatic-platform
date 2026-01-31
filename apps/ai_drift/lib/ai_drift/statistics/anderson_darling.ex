defmodule AiDrift.Statistics.AndersonDarling do
  @moduledoc """
  Implements the Anderson-Darling statistical test for detecting distribution drift.

  The Anderson-Darling test is a modification of the Kolmogorov-Smirnov test that
  gives more weight to the tails of the distribution. This makes it particularly
  effective for detecting drift in extreme values.

  ## Mathematical Foundation

  The test statistic is:
  A² = -n - S

  Where:
  S = Σ(2i - 1)/n * [ln(F(Yi)) + ln(1 - F(Yn+1-i))]

  ## Usage

      iex> baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> current = [1.5, 2.5, 3.5, 4.5, 5.5]
      iex> {:ok, result} = AiDrift.Statistics.AndersonDarling.test(baseline, current)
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
          tail_sensitivity: :high | :medium | :low
        }

  @type options :: [
          significance_level: float(),
          tail_weight: :standard | :heavy | :light,
          k_samples: boolean()
        ]

  @doc """
  Performs the Anderson-Darling test between baseline and current distributions.

  ## Options
    - `:significance_level` - Alpha level for hypothesis testing (default: 0.05)
    - `:tail_weight` - Emphasis on distribution tails (default: :standard)
    - `:k_samples` - Use k-sample variant for multiple comparisons (default: false)

  ## Returns
    - `{:ok, test_result}` - Test completed successfully
    - `{:error, reason}` - Test failed due to invalid input
  """
  @spec test(list(number()), list(number()), options()) ::
          {:ok, test_result()} | {:error, String.t()}
  def test(baseline, current, opts \\ []) do
    with :ok <- validate_inputs(baseline, current),
         significance_level <- Keyword.get(opts, :significance_level, 0.05),
         tail_weight <- Keyword.get(opts, :tail_weight, :standard),
         k_samples <- Keyword.get(opts, :k_samples, false) do
      if k_samples do
        k_sample_test(baseline, current, significance_level, tail_weight)
      else
        two_sample_test(baseline, current, significance_level, tail_weight)
      end
    end
  end

  @doc """
  Calculates the Anderson-Darling statistic for two samples.

  This statistic emphasizes differences in the tails of distributions,
  making it sensitive to outlier drift.
  """
  @spec calculate_statistic(list(number()), list(number()), atom()) :: float()
  def calculate_statistic(sample1, sample2, tail_weight \\ :standard) do
    n1 = length(sample1)
    n2 = length(sample2)
    n = n1 + n2

    # Sort and combine samples
    sorted1 = Enum.sort(sample1)
    sorted2 = Enum.sort(sample2)
    combined = Enum.sort(sorted1 ++ sorted2)

    # Calculate weighted differences
    {sum, _} =
      combined
      |> Enum.with_index(1)
      |> Enum.reduce({0.0, 0}, fn {x, i}, {acc, _} ->
        f1 = empirical_cdf(x, sorted1)
        f2 = empirical_cdf(x, sorted2)

        # Weight based on position in distribution
        weight = calculate_weight(i, n, tail_weight)

        # Anderson-Darling weighted difference
        diff = (f1 - f2) * (f1 - f2)
        weighted_diff = diff * weight

        {acc + weighted_diff, i}
      end)

    # Scale by sample sizes
    a_squared = n1 * n2 / n * sum

    # Apply finite sample correction
    correct_finite_sample(a_squared, n1, n2)
  end

  @doc """
  Estimates the p-value using the Anderson-Darling distribution.

  Uses asymptotic approximation for large samples and interpolation
  for small to medium samples.
  """
  @spec estimate_p_value(float(), non_neg_integer(), non_neg_integer()) :: float()
  def estimate_p_value(statistic, n1, n2) do
    n = min(n1, n2)

    # Adjust statistic for sample size
    adjusted = statistic * (1 + 0.75 / n + 2.25 / (n * n))

    cond do
      adjusted < 0.2 ->
        1.0 - :math.exp(-13.436 + 101.14 * adjusted - 223.73 * adjusted * adjusted)

      adjusted < 0.34 ->
        1.0 - :math.exp(-8.318 + 42.796 * adjusted - 59.938 * adjusted * adjusted)

      adjusted < 0.6 ->
        :math.exp(0.9177 - 4.279 * adjusted - 1.38 * adjusted * adjusted)

      adjusted < 13.0 ->
        :math.exp(1.2937 - 5.709 * adjusted + 0.0186 * adjusted * adjusted)

      true ->
        # Extremely significant
        0.0
    end
  end

  @doc """
  Determines critical values for the Anderson-Darling test.

  Critical values depend on significance level and sample sizes.
  """
  @spec critical_value(float(), non_neg_integer(), non_neg_integer()) :: float()
  def critical_value(alpha, n1, n2) do
    n = min(n1, n2)

    # Base critical values for infinite sample size
    base_critical =
      case alpha do
        0.001 -> 8.674
        0.01 -> 6.269
        0.025 -> 5.024
        0.05 -> 3.857
        0.10 -> 2.732
        0.15 -> 2.193
        # Default to 0.05
        _ -> 3.857
      end

    # Finite sample correction
    correction = 1.0 + 0.75 / n + 2.25 / (n * n)
    base_critical / correction
  end

  @doc """
  Calculates tail sensitivity for drift detection.

  Higher sensitivity means the test is more responsive to changes in
  distribution tails (outliers).
  """
  @spec tail_sensitivity(float(), float()) :: :high | :medium | :low
  def tail_sensitivity(statistic, critical_value) do
    ratio = statistic / critical_value

    cond do
      ratio > 2.0 -> :high
      ratio > 1.2 -> :medium
      true -> :low
    end
  end

  # Private functions

  defp two_sample_test(baseline, current, significance_level, tail_weight) do
    n1 = length(baseline)
    n2 = length(current)

    statistic = calculate_statistic(baseline, current, tail_weight)
    critical = critical_value(significance_level, n1, n2)
    p_value = estimate_p_value(statistic, n1, n2)
    sensitivity = tail_sensitivity(statistic, critical)

    result = %{
      statistic: statistic,
      critical_value: critical,
      p_value: p_value,
      drift_detected: statistic > critical,
      confidence_level: 1.0 - significance_level,
      sample_size_baseline: n1,
      sample_size_current: n2,
      tail_sensitivity: sensitivity
    }

    Logger.info("""
    Anderson-Darling Test Results:
      Statistic: #{Float.round(statistic, 4)}
      Critical Value: #{Float.round(critical, 4)}
      P-value: #{Float.round(p_value, 4)}
      Drift Detected: #{result.drift_detected}
      Tail Sensitivity: #{sensitivity}
    """)

    {:ok, result}
  end

  defp k_sample_test(baseline, current, significance_level, tail_weight) do
    # K-sample variant for multiple group comparisons
    n1 = length(baseline)
    n2 = length(current)

    # Calculate k-sample statistic
    statistic = calculate_k_sample_statistic([baseline, current], tail_weight)

    # Adjust critical value for k-samples
    critical = critical_value(significance_level, n1, n2) * 1.15
    p_value = estimate_p_value(statistic, n1, n2)
    sensitivity = tail_sensitivity(statistic, critical)

    result = %{
      statistic: statistic,
      critical_value: critical,
      p_value: p_value,
      drift_detected: statistic > critical,
      confidence_level: 1.0 - significance_level,
      sample_size_baseline: n1,
      sample_size_current: n2,
      tail_sensitivity: sensitivity
    }

    {:ok, result}
  end

  defp calculate_k_sample_statistic(samples, tail_weight) do
    # Combine all samples
    all_data = List.flatten(samples)
    sorted_all = Enum.sort(all_data)
    n = length(all_data)
    k = length(samples)

    # Calculate ranks
    ranks = calculate_ranks(sorted_all)

    # Compute test statistic
    samples
    |> Enum.with_index()
    |> Enum.reduce(0.0, fn {sample, _j}, acc ->
      nj = length(sample)
      sorted_sample = Enum.sort(sample)

      sum_stat =
        sorted_sample
        |> Enum.with_index(1)
        |> Enum.reduce(0.0, fn {x, i}, inner_acc ->
          rank = Map.get(ranks, x, 0)
          weight = calculate_weight(rank, n, tail_weight)

          inner_acc + weight * :math.pow(rank - i * n / nj, 2)
        end)

      acc + sum_stat / nj
    end)
    |> Kernel.*(k - 1)
    |> Kernel./(n)
  end

  defp calculate_weight(position, total, weight_type) do
    relative_pos = position / total

    case weight_type do
      :heavy ->
        # More weight on tails
        1.0 / (relative_pos * (1.0 - relative_pos) + 0.01)

      :light ->
        # Less weight on tails
        1.0

      :standard ->
        # Standard Anderson-Darling weighting
        1.0 / max(0.01, relative_pos * (1.0 - relative_pos))
    end
  end

  defp empirical_cdf(x, sorted_sample) do
    count = Enum.count(sorted_sample, &(&1 <= x))
    count / length(sorted_sample)
  end

  defp calculate_ranks(sorted_data) do
    sorted_data
    |> Enum.with_index(1)
    |> Enum.reduce(%{}, fn {value, rank}, acc ->
      Map.put(acc, value, rank)
    end)
  end

  defp correct_finite_sample(statistic, n1, n2) do
    # Finite sample correction factor
    n = min(n1, n2)
    correction = 1.0 - 0.75 / n - 2.25 / (n * n)

    statistic * correction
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
