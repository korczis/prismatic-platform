defmodule AppAiDriftWeb.Utils.MultipleComparisons do
  @moduledoc """
  Statistical multiple comparison correction methods for controlling
  family-wise error rate (FWER) in drift detection.

  Critical for enterprise AI Drift systems to maintain specified FPR
  when running multiple statistical tests simultaneously.
  """

  @doc """
  Holm-Bonferroni step-down procedure for multiple comparison correction.

  More powerful than Bonferroni correction while maintaining strong FWER control.

  ## Algorithm:
  1. Sort p-values ascending: p_(1) ≤ p_(2) ≤ ... ≤ p_(m)
  2. For i = 1, 2, ..., m: compare p_(i) ≤ α/(m - i + 1)
  3. Reject first k hypotheses where p_(k) passes but p_(k+1) fails
  4. If any passes → overall significant

  ## Parameters:
  - `p_values`: List of {algorithm_name, p_value} tuples
  - `alpha`: Family-wise significance level (default: 0.05)

  ## Returns:
  - `%{overall_significant: boolean, adjusted_results: adjusted_results}`

  ## Examples:
      iex> p_vals = [{:ks_test, 0.01}, {:anderson_darling, 0.08}, {:cramer_von_mises, 0.02}]
      iex> AppAiDriftWeb.Utils.MultipleComparisons.holm_bonferroni(p_vals, 0.05)
      %{
        overall_significant: true,
        adjusted_results: [
          %{algorithm: :ks_test, p_value: 0.01, p_value_adjusted: 0.01, threshold: 0.016666666666666666, significant: true},
          %{algorithm: :cramer_von_mises, p_value: 0.02, p_value_adjusted: 0.02, threshold: 0.025, significant: true},
          %{algorithm: :anderson_darling, p_value: 0.08, p_value_adjusted: 0.08, threshold: 0.05, significant: false}
        ]
      }
  """
  @spec holm_bonferroni([{atom(), number()}], number()) :: %{
          overall_significant: boolean(),
          adjusted_results: [
            %{
              algorithm: atom(),
              p_value: number(),
              p_value_adjusted: number(),
              threshold: number(),
              significant: boolean()
            }
          ]
        }
  def holm_bonferroni(p_values, alpha \\ 0.05) when is_list(p_values) and is_number(alpha) do
    # Filter and validate p-values
    valid_p_values =
      p_values
      |> Enum.filter(fn {_alg, p_val} -> is_number(p_val) and p_val >= 0.0 and p_val <= 1.0 end)

    m = length(valid_p_values)

    if m == 0 do
      # No valid p-values
      %{overall_significant: false, adjusted_results: []}
    else
      # Sort p-values ascending with their algorithm names
      sorted_p_values = Enum.sort_by(valid_p_values, fn {_alg, p_val} -> p_val end)

      # Apply Holm-Bonferroni step-down procedure
      adjusted_results =
        sorted_p_values
        |> Enum.with_index(1)
        |> Enum.map(fn {{algorithm, p_value}, i} ->
          # Holm threshold for i-th smallest p-value: α/(m - i + 1)
          threshold = alpha / (m - i + 1)
          significant = p_value <= threshold

          %{
            algorithm: algorithm,
            p_value: p_value,
            # In Holm, adjusted p-value equals raw p-value
            p_value_adjusted: p_value,
            threshold: threshold,
            significant: significant
          }
        end)

      # Apply step-down logic: once first non-significant found, all subsequent are non-significant
      final_results = apply_step_down_logic(adjusted_results)

      # Overall significance: true if ANY hypothesis is rejected AFTER step-down
      overall_significant = Enum.any?(final_results, fn result -> result.significant end)

      %{overall_significant: overall_significant, adjusted_results: final_results}
    end
  end

  # Apply Holm step-down logic: once first hypothesis fails to reject,
  # all subsequent hypotheses (with larger p-values) also fail to reject.
  defp apply_step_down_logic(sorted_results) do
    # Find first non-significant result
    first_non_sig_index =
      Enum.find_index(sorted_results, fn result -> not result.significant end)

    case first_non_sig_index do
      nil ->
        # All tests are significant
        sorted_results

      index ->
        # Mark all tests from index onwards as non-significant
        sorted_results
        |> Enum.with_index()
        |> Enum.map(fn {result, i} ->
          if i >= index do
            %{result | significant: false}
          else
            result
          end
        end)
    end
  end

  @doc """
  Simple Bonferroni correction for comparison.
  More conservative than Holm-Bonferroni.

  Adjusted p-value = min(1.0, p_value * m)
  Significant if adjusted p-value ≤ α
  """
  @spec bonferroni([{atom(), number()}], number()) :: %{
          overall_significant: boolean(),
          adjusted_results: [
            %{
              algorithm: atom(),
              p_value: number(),
              p_value_adjusted: number(),
              threshold: number(),
              significant: boolean()
            }
          ]
        }
  def bonferroni(p_values, alpha \\ 0.05) when is_list(p_values) and is_number(alpha) do
    # Filter valid p-values
    valid_p_values =
      p_values
      |> Enum.filter(fn {_alg, p_val} -> is_number(p_val) and p_val >= 0.0 and p_val <= 1.0 end)

    m = length(valid_p_values)

    if m == 0 do
      %{overall_significant: false, adjusted_results: []}
    else
      adjusted_results =
        Enum.map(valid_p_values, fn {algorithm, p_value} ->
          # Bonferroni adjusted p-value
          p_value_adjusted = min(1.0, p_value * m)
          significant = p_value_adjusted <= alpha

          %{
            algorithm: algorithm,
            p_value: p_value,
            p_value_adjusted: p_value_adjusted,
            # Common threshold for all tests
            threshold: alpha,
            significant: significant
          }
        end)

      overall_significant = Enum.any?(adjusted_results, fn result -> result.significant end)

      %{overall_significant: overall_significant, adjusted_results: adjusted_results}
    end
  end

  @doc """
  Profile-driven multiple comparison correction.

  ## Profiles:
  - `:balanced` - Holm-Bonferroni with α = 0.05 (enterprise default)
  - `:strict` - Holm-Bonferroni with α = 0.01 (high precision)
  - `:lenient` - Bonferroni with α = 0.1 (higher sensitivity)
  """
  @spec correct_by_profile([{atom(), number()}], atom()) :: %{
          overall_significant: boolean(),
          adjusted_results: list(),
          profile: atom(),
          alpha: number(),
          method: atom()
        }
  def correct_by_profile(p_values, profile \\ :balanced)

  def correct_by_profile(p_values, :balanced) do
    result = holm_bonferroni(p_values, 0.05)
    Map.merge(result, %{profile: :balanced, alpha: 0.05, method: :holm_bonferroni})
  end

  def correct_by_profile(p_values, :strict) do
    result = holm_bonferroni(p_values, 0.01)
    Map.merge(result, %{profile: :strict, alpha: 0.01, method: :holm_bonferroni})
  end

  def correct_by_profile(p_values, :lenient) do
    result = bonferroni(p_values, 0.1)
    Map.merge(result, %{profile: :lenient, alpha: 0.1, method: :bonferroni})
  end

  # Fallback to balanced for unknown profiles
  def correct_by_profile(p_values, _unknown_profile) do
    correct_by_profile(p_values, :balanced)
  end
end
