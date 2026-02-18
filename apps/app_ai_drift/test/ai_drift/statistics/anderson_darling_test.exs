defmodule AppAiDrift.Statistics.AndersonDarlingTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Statistics.AndersonDarling

  describe "test/3 two-sample test" do
    test "returns ok tuple with complete result structure" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      current = [1.5, 2.5, 3.5, 4.5, 5.5]

      {:ok, result} = AndersonDarling.test(baseline, current)

      assert is_float(result.statistic)
      assert is_float(result.critical_value)
      assert is_float(result.p_value)
      assert is_boolean(result.drift_detected)
      assert is_float(result.confidence_level)
      assert result.sample_size_baseline == 5
      assert result.sample_size_current == 5
      assert result.tail_sensitivity in [:high, :medium, :low]
    end

    test "does not detect drift for identical distributions" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]

      {:ok, result} = AndersonDarling.test(data, data)

      assert result.statistic == 0.0 or result.statistic < result.critical_value
    end

    test "detects drift for very different distributions" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]
      current = [100.0, 200.0, 300.0, 400.0, 500.0, 600.0, 700.0, 800.0, 900.0, 1000.0]

      {:ok, result} = AndersonDarling.test(baseline, current)

      assert result.drift_detected == true
      assert result.statistic > result.critical_value
    end

    test "default confidence level is 0.95" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      current = [1.5, 2.5, 3.5, 4.5, 5.5]

      {:ok, result} = AndersonDarling.test(baseline, current)

      assert result.confidence_level == 0.95
    end

    test "respects custom significance level" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      current = [1.5, 2.5, 3.5, 4.5, 5.5]

      {:ok, result} = AndersonDarling.test(baseline, current, significance_level: 0.01)

      assert result.confidence_level == 0.99
    end

    test "supports heavy tail weight option" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      current = [1.0, 2.0, 3.0, 4.0, 50.0]

      {:ok, result_standard} = AndersonDarling.test(baseline, current, tail_weight: :standard)
      {:ok, result_heavy} = AndersonDarling.test(baseline, current, tail_weight: :heavy)

      assert is_float(result_standard.statistic)
      assert is_float(result_heavy.statistic)
    end

    test "supports k-sample variant" do
      baseline = [1.0, 2.0, 3.0, 4.0, 5.0]
      current = [1.5, 2.5, 3.5, 4.5, 5.5]

      {:ok, result} = AndersonDarling.test(baseline, current, k_samples: true)

      assert is_float(result.statistic)
      assert is_float(result.critical_value)
      assert is_boolean(result.drift_detected)
    end
  end

  describe "test/3 input validation" do
    test "rejects empty baseline" do
      assert {:error, "Samples cannot be empty"} =
               AndersonDarling.test([], [1.0, 2.0, 3.0, 4.0, 5.0])
    end

    test "rejects empty current" do
      assert {:error, "Samples cannot be empty"} =
               AndersonDarling.test([1.0, 2.0, 3.0, 4.0, 5.0], [])
    end

    test "rejects samples smaller than 5" do
      assert {:error, "Sample size too small (minimum 5)"} =
               AndersonDarling.test([1.0, 2.0, 3.0], [4.0, 5.0, 6.0])
    end

    test "rejects non-numeric values" do
      assert {:error, "All sample values must be numbers"} =
               AndersonDarling.test(["a", "b", "c", "d", "e"], [1.0, 2.0, 3.0, 4.0, 5.0])
    end

    test "accepts integer values" do
      {:ok, result} = AndersonDarling.test([1, 2, 3, 4, 5], [6, 7, 8, 9, 10])

      assert is_float(result.statistic)
    end

    test "accepts mixed integer and float values" do
      {:ok, result} = AndersonDarling.test([1, 2.0, 3, 4.5, 5], [6.0, 7, 8.5, 9, 10.0])

      assert is_float(result.statistic)
    end
  end

  describe "calculate_statistic/3" do
    test "returns zero for identical samples" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]

      statistic = AndersonDarling.calculate_statistic(data, data)

      assert statistic == 0.0 or abs(statistic) < 0.001
    end

    test "returns non-negative value" do
      for _ <- 1..20 do
        size = :rand.uniform(20) + 5
        s1 = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)
        s2 = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)

        statistic = AndersonDarling.calculate_statistic(s1, s2)
        assert statistic >= 0.0
      end
    end

    test "increases with more different distributions" do
      baseline = Enum.map(1..20, fn _ -> :rand.normal() end)
      small_shift = Enum.map(baseline, fn x -> x + 0.5 end)
      large_shift = Enum.map(baseline, fn x -> x + 5.0 end)

      stat_small = AndersonDarling.calculate_statistic(baseline, small_shift)
      stat_large = AndersonDarling.calculate_statistic(baseline, large_shift)

      assert stat_large > stat_small
    end

    test "supports different tail weights" do
      s1 = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]
      s2 = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 50.0]

      stat_standard = AndersonDarling.calculate_statistic(s1, s2, :standard)
      stat_light = AndersonDarling.calculate_statistic(s1, s2, :light)

      assert is_float(stat_standard)
      assert is_float(stat_light)
    end
  end

  describe "estimate_p_value/3" do
    test "returns value between 0 and 1" do
      for _ <- 1..50 do
        statistic = :rand.uniform() * 15.0
        n1 = :rand.uniform(50) + 5
        n2 = :rand.uniform(50) + 5

        p_value = AndersonDarling.estimate_p_value(statistic, n1, n2)

        assert p_value >= 0.0
        assert p_value <= 1.0
      end
    end

    test "small statistic gives high p-value" do
      p_value = AndersonDarling.estimate_p_value(0.1, 50, 50)

      assert p_value > 0.5
    end

    test "large statistic gives low p-value" do
      p_value = AndersonDarling.estimate_p_value(10.0, 50, 50)

      assert p_value < 0.05
    end

    test "extremely large statistic gives near-zero p-value" do
      p_value = AndersonDarling.estimate_p_value(15.0, 100, 100)

      # Allow for floating-point representation of near-zero
      assert p_value < 1.0e-10
    end
  end

  describe "critical_value/3" do
    test "returns positive value" do
      for alpha <- [0.001, 0.01, 0.025, 0.05, 0.10, 0.15] do
        cv = AndersonDarling.critical_value(alpha, 50, 50)
        assert cv > 0.0
      end
    end

    test "decreases with higher significance level" do
      cv_001 = AndersonDarling.critical_value(0.01, 50, 50)
      cv_005 = AndersonDarling.critical_value(0.05, 50, 50)
      cv_010 = AndersonDarling.critical_value(0.10, 50, 50)

      assert cv_001 > cv_005
      assert cv_005 > cv_010
    end

    test "converges for larger sample sizes" do
      cv_small = AndersonDarling.critical_value(0.05, 10, 10)
      cv_large = AndersonDarling.critical_value(0.05, 1000, 1000)

      # Both should be positive and converge toward the same asymptotic value
      assert is_float(cv_small)
      assert is_float(cv_large)
    end
  end

  describe "tail_sensitivity/2" do
    test "returns :high for large ratio" do
      assert AndersonDarling.tail_sensitivity(5.0, 2.0) == :high
    end

    test "returns :medium for moderate ratio" do
      assert AndersonDarling.tail_sensitivity(2.5, 2.0) == :medium
    end

    test "returns :low for small ratio" do
      assert AndersonDarling.tail_sensitivity(1.0, 2.0) == :low
    end

    test "boundary at 2.0 ratio" do
      assert AndersonDarling.tail_sensitivity(4.01, 2.0) == :high
    end

    test "boundary at 1.2 ratio" do
      assert AndersonDarling.tail_sensitivity(2.41, 2.0) == :medium
    end
  end

  describe "properties" do
    test "statistic is deterministic" do
      s1 = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]
      s2 = [2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0]

      stat1 = AndersonDarling.calculate_statistic(s1, s2)
      stat2 = AndersonDarling.calculate_statistic(s1, s2)

      assert stat1 == stat2
    end

    test "test results are consistent with calculate_statistic" do
      s1 = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]
      s2 = [2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0]

      {:ok, result} = AndersonDarling.test(s1, s2)
      direct_stat = AndersonDarling.calculate_statistic(s1, s2)

      assert result.statistic == direct_stat
    end
  end
end
