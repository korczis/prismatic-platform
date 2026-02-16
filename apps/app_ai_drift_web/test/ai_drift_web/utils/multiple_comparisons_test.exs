defmodule AppAiDriftWeb.Utils.MultipleComparisonsTest do
  use ExUnit.Case, async: true

  alias AppAiDriftWeb.Utils.MultipleComparisons

  doctest MultipleComparisons

  describe "holm_bonferroni/2" do
    test "correctly controls FWER with balanced alpha=0.05" do
      # Test case where individual p-values < 0.05 but should not be significant
      # after Holm-Bonferroni correction to control FPR
      p_values = [
        # Raw: significant, Adjusted threshold: 0.05/3 = 0.0167 -> NOT significant
        {:ks_test, 0.035},
        # Raw: significant, Adjusted threshold: 0.05/2 = 0.025  -> NOT significant
        {:anderson_darling, 0.048},
        # Raw: significant, Adjusted threshold: 0.05/1 = 0.05   -> significant
        {:cramer_von_mises, 0.042}
      ]

      result = MultipleComparisons.holm_bonferroni(p_values, 0.05)

      # All p-values should be rejected because first fails its threshold (step-down rule)
      assert result.overall_significant == false
      assert length(result.adjusted_results) == 3

      # Sorted by p-value: 0.035, 0.042, 0.048
      [first, second, third] = result.adjusted_results

      # First (smallest p-value): should NOT be significant (0.035 > 0.0167)
      assert first.algorithm == :ks_test
      assert first.p_value == 0.035
      # α/(3-1+1) = 0.05/3
      assert abs(first.threshold - 0.0167) < 0.0001
      # 0.035 > 0.0167
      assert first.significant == false

      # Second: should NOT be significant (step-down rule)
      assert second.algorithm == :cramer_von_mises
      assert second.p_value == 0.042
      # α/(3-2+1) = 0.05/2
      assert abs(second.threshold - 0.025) < 0.0001
      # Step-down: all after first failure
      assert second.significant == false

      # Third: should NOT be significant (step-down rule)
      assert third.algorithm == :anderson_darling
      assert third.p_value == 0.048
      # α/(3-3+1) = 0.05/1
      assert third.threshold == 0.05
      # Step-down: all after first failure
      assert third.significant == false
    end

    test "rejects all hypotheses when all pass step-down thresholds" do
      p_values = [
        # 0.01 <= 0.0167 ✓
        {:ks_test, 0.01},
        # 0.02 <= 0.025  ✓
        {:anderson_darling, 0.02},
        # 0.03 <= 0.05   ✓
        {:cramer_von_mises, 0.03}
      ]

      result = MultipleComparisons.holm_bonferroni(p_values, 0.05)

      assert result.overall_significant == true
      assert Enum.all?(result.adjusted_results, fn r -> r.significant end)
    end

    test "fails all when first (smallest) p-value fails threshold" do
      p_values = [
        # When sorted, this will be the largest p-value
        {:ks_test, 0.02},
        # This will be middle
        {:anderson_darling, 0.025},
        # This will be smallest: 0.018 > 0.0167 -> fails first test
        {:cramer_von_mises, 0.018}
      ]

      result = MultipleComparisons.holm_bonferroni(p_values, 0.05)

      # Should be false because smallest p-value (0.018) > threshold (0.0167)
      assert result.overall_significant == false
      assert Enum.all?(result.adjusted_results, fn r -> not r.significant end)
    end

    test "handles empty p-values gracefully" do
      result = MultipleComparisons.holm_bonferroni([], 0.05)

      assert result.overall_significant == false
      assert result.adjusted_results == []
    end

    test "filters invalid p-values" do
      p_values = [
        {:ks_test, 0.01},
        # Invalid: negative
        {:anderson_darling, -0.5},
        # Invalid: > 1
        {:cramer_von_mises, 1.5},
        # Invalid: not numeric
        {:psi, "not_a_number"}
      ]

      result = MultipleComparisons.holm_bonferroni(p_values, 0.05)

      # Only ks_test should remain
      assert length(result.adjusted_results) == 1
      assert List.first(result.adjusted_results).algorithm == :ks_test
    end
  end

  describe "correct_by_profile/2" do
    test "balanced profile uses Holm-Bonferroni with α=0.05" do
      p_values = [{:ks_test, 0.03}, {:anderson_darling, 0.04}]

      result = MultipleComparisons.correct_by_profile(p_values, :balanced)

      assert result.profile == :balanced
      assert result.alpha == 0.05
      assert result.method == :holm_bonferroni
    end

    test "strict profile uses Holm-Bonferroni with α=0.01" do
      p_values = [{:ks_test, 0.03}, {:anderson_darling, 0.04}]

      result = MultipleComparisons.correct_by_profile(p_values, :strict)

      assert result.profile == :strict
      assert result.alpha == 0.01
      assert result.method == :holm_bonferroni
      # With stricter alpha, these p-values should not be significant
      assert result.overall_significant == false
    end

    test "lenient profile uses Bonferroni with α=0.1" do
      p_values = [{:ks_test, 0.08}, {:anderson_darling, 0.09}]

      result = MultipleComparisons.correct_by_profile(p_values, :lenient)

      assert result.profile == :lenient
      assert result.alpha == 0.1
      assert result.method == :bonferroni
    end

    test "unknown profile defaults to balanced" do
      p_values = [{:ks_test, 0.03}]

      result = MultipleComparisons.correct_by_profile(p_values, :unknown_profile)

      assert result.profile == :balanced
      assert result.alpha == 0.05
      assert result.method == :holm_bonferroni
    end
  end

  describe "bonferroni/2" do
    test "applies conservative Bonferroni correction" do
      p_values = [
        # Adjusted: 0.03 * 2 = 0.06 > 0.05 -> NOT significant
        {:ks_test, 0.03},
        # Adjusted: 0.02 * 2 = 0.04 <= 0.05 -> significant
        {:anderson_darling, 0.02}
      ]

      result = MultipleComparisons.bonferroni(p_values, 0.05)

      assert result.overall_significant == true

      # Find results by algorithm
      ks_result = Enum.find(result.adjusted_results, fn r -> r.algorithm == :ks_test end)
      ad_result = Enum.find(result.adjusted_results, fn r -> r.algorithm == :anderson_darling end)

      assert ks_result.p_value_adjusted == 0.06
      assert ks_result.significant == false

      assert ad_result.p_value_adjusted == 0.04
      assert ad_result.significant == true
    end

    test "caps adjusted p-values at 1.0" do
      # 0.8 * 1 = 0.8, no capping needed
      p_values = [{:ks_test, 0.8}]

      result = MultipleComparisons.bonferroni(p_values, 0.05)
      adjusted_result = List.first(result.adjusted_results)

      assert adjusted_result.p_value_adjusted == 0.8

      # Test capping
      # 0.6*2=1.2 -> capped to 1.0
      p_values_high = [{:ks_test, 0.6}, {:anderson_darling, 0.7}]

      result_capped = MultipleComparisons.bonferroni(p_values_high, 0.05)
      high_result = Enum.find(result_capped.adjusted_results, fn r -> r.algorithm == :ks_test end)

      # Capped
      assert high_result.p_value_adjusted == 1.0
    end
  end

  describe "real-world false positive scenarios" do
    test "prevents false positives from multiple testing - enterprise validation" do
      # Simulated NO_DRIFT case where individual tests might show weak significance
      # but should NOT trigger overall drift detection after multiple comparison correction

      # Raw p-values that individually might trigger false positives
      p_values = [
        # Raw: just under 0.05 -> would be "significant"
        {:ks_test, 0.045},
        # Raw: under 0.05 -> would be "significant"
        {:anderson_darling, 0.038},
        # Raw: over 0.05 -> not significant
        {:cramer_von_mises, 0.055}
      ]

      # Under old broken system: would detect drift because p_values[0] < 0.05 OR p_values[1] < 0.05
      # Under fixed system with BALANCED profile: should NOT detect drift due to FWER control

      result = MultipleComparisons.correct_by_profile(p_values, :balanced)

      # This is the KEY TEST: prevents false positive that would occur with naive p < α testing
      assert result.overall_significant == false,
             "FWER control should prevent false positive when raw p-values < 0.05 but correction fails"

      # Verify thresholds are correctly applied
      sorted_results = Enum.sort_by(result.adjusted_results, & &1.p_value)

      [first, second, third] = sorted_results

      # Holm-Bonferroni step-down thresholds:
      # p_(1) = 0.038 vs α/3 = 0.0167 -> 0.038 > 0.0167 -> FAIL (stops here)
      assert first.p_value == 0.038
      assert abs(first.threshold - 0.0167) < 0.0001
      assert first.significant == false

      # All subsequent tests automatically fail due to step-down
      assert second.significant == false
      assert third.significant == false
    end

    test "maintains power for true positives - enterprise validation" do
      # Strong drift signals should still be detected even with correction
      p_values = [
        # Very strong signal
        {:ks_test, 0.001},
        # Strong signal
        {:anderson_darling, 0.005},
        # Weak signal
        {:cramer_von_mises, 0.08}
      ]

      result = MultipleComparisons.correct_by_profile(p_values, :balanced)

      # Should detect drift due to strong signals passing Holm-Bonferroni
      assert result.overall_significant == true

      # Verify step-down logic
      sorted_results = Enum.sort_by(result.adjusted_results, & &1.p_value)
      [first, second, third] = sorted_results

      # First: 0.001 vs 0.0167 -> pass ✓
      assert first.significant == true
      # Second: 0.005 vs 0.025 -> pass ✓
      assert second.significant == true
      # Third: 0.08 vs 0.05 -> fail ✗
      assert third.significant == false
    end
  end
end
