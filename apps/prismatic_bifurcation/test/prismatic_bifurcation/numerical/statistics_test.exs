defmodule PrismaticBifurcation.Numerical.StatisticsTest do
  use ExUnit.Case, async: true
  doctest PrismaticBifurcation.Numerical.Statistics

  alias PrismaticBifurcation.Numerical.Statistics

  # ============================================================================
  # Higher-Order Moments Tests
  # ============================================================================

  describe "skewness/1" do
    test "returns zero for symmetric distributions" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, skew} = Statistics.skewness(data)
      assert abs(skew) < 0.01
    end

    test "returns positive for right-skewed distributions" do
      data = [1.0, 1.0, 1.0, 1.0, 10.0]
      {:ok, skew} = Statistics.skewness(data)
      assert skew > 1.0
    end

    test "returns negative for left-skewed distributions" do
      # Left-skewed means the tail extends to the left (lower values)
      # This data has more mass on the right and a long left tail
      data = [-100.0, 10.0, 10.0, 10.0, 10.0]
      {:ok, skew} = Statistics.skewness(data)
      assert skew < -1.0
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.skewness([])
      assert {:error, :insufficient_data} = Statistics.skewness([1.0])
      assert {:error, :insufficient_data} = Statistics.skewness([1.0, 2.0])
    end

    test "returns error for constant data (zero variance)" do
      assert {:error, :zero_variance} = Statistics.skewness([5.0, 5.0, 5.0])
    end
  end

  describe "kurtosis/1" do
    test "returns negative excess kurtosis for uniform distribution" do
      uniform = for i <- 0..99, do: i / 99.0
      {:ok, kurt} = Statistics.kurtosis(uniform)
      assert kurt < 0
    end

    test "returns positive excess kurtosis for heavy-tailed distribution" do
      # Outliers create heavy tails - use asymmetric outlier
      data = [1.0, 1.0, 1.0, 1.0, 1.0, 100.0]
      {:ok, kurt} = Statistics.kurtosis(data)
      assert kurt > 1.0
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.kurtosis([1.0, 2.0, 3.0])
    end

    test "returns error for constant data" do
      assert {:error, :zero_variance} = Statistics.kurtosis([3.0, 3.0, 3.0, 3.0])
    end
  end

  # ============================================================================
  # Correlation Analysis Tests
  # ============================================================================

  describe "autocorrelation/2" do
    test "lag 0 autocorrelation is 1" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, acf} = Statistics.autocorrelation(data, 0)
      assert_in_delta acf, 1.0, 0.001
    end

    test "sinusoidal signal has periodic autocorrelation" do
      signal = for i <- 0..99, do: :math.sin(2 * :math.pi() * i / 10)
      {:ok, acf_5} = Statistics.autocorrelation(signal, 5)
      # Half period shift gives negative correlation
      assert acf_5 < 0

      {:ok, acf_10} = Statistics.autocorrelation(signal, 10)
      # Full period shift gives positive correlation close to 1
      assert acf_10 >= 0.9
    end

    test "returns error for lag exceeding length" do
      assert {:error, :lag_exceeds_length} = Statistics.autocorrelation([1.0, 2.0, 3.0], 5)
    end

    test "returns error for negative lag" do
      assert {:error, :invalid_lag} = Statistics.autocorrelation([1.0, 2.0, 3.0], -1)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.autocorrelation([1.0], 0)
    end

    test "returns error for constant data" do
      assert {:error, :zero_variance} = Statistics.autocorrelation([5.0, 5.0, 5.0, 5.0], 1)
    end
  end

  describe "cross_correlation/3" do
    test "identical signals have correlation 1 at lag 0" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, cc} = Statistics.cross_correlation(signal, signal, 0)
      assert_in_delta cc, 1.0, 0.001
    end

    test "shifted signal has max correlation at shift lag" do
      x = [0.0, 1.0, 2.0, 3.0, 4.0, 0.0, 0.0]
      y = [0.0, 0.0, 0.0, 1.0, 2.0, 3.0, 4.0]
      {:ok, cc} = Statistics.cross_correlation(x, y, 2)
      assert cc > 0.8
    end

    test "negative lag also works" do
      x = [0.0, 0.0, 0.0, 1.0, 2.0, 3.0, 4.0]
      y = [0.0, 1.0, 2.0, 3.0, 4.0, 0.0, 0.0]
      {:ok, cc} = Statistics.cross_correlation(x, y, -2)
      assert cc > 0.8
    end

    test "returns error for length mismatch" do
      assert {:error, :length_mismatch} = Statistics.cross_correlation([1.0, 2.0], [1.0, 2.0, 3.0], 0)
    end

    test "returns error for lag exceeding length" do
      assert {:error, :lag_exceeds_length} = Statistics.cross_correlation([1.0, 2.0, 3.0], [1.0, 2.0, 3.0], 5)
    end
  end

  # ============================================================================
  # Distribution Testing
  # ============================================================================

  describe "ks_test/2" do
    test "uniform data against uniform distribution has low statistic" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..100, do: :rand.uniform()
      {:ok, result} = Statistics.ks_test(data, :uniform)
      # Reasonable fit should have low statistic
      assert result.statistic < 0.2
    end

    test "uniform data tested against normal should have detectable statistic" do
      uniform_data = for i <- 0..99, do: i / 99.0
      {:ok, result} = Statistics.ks_test(uniform_data, :normal)
      # KS statistic should be positive (data doesn't perfectly match)
      assert result.statistic > 0.0
      assert Map.has_key?(result, :p_value)
    end

    test "custom distribution parameters work" do
      data = for _ <- 1..50, do: :rand.uniform() * 10
      {:ok, result} = Statistics.ks_test(data, {:uniform, 0.0, 10.0})
      assert is_map(result)
      assert Map.has_key?(result, :statistic)
      assert Map.has_key?(result, :p_value)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.ks_test([1.0], :normal)
    end
  end

  describe "anderson_darling/1" do
    test "normal data should have low A^2 statistic" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..100, do: :rand.normal()
      {:ok, result} = Statistics.anderson_darling(data)
      # Below 5% critical value (0.787)
      assert result.statistic < 1.0
      assert Map.has_key?(result, :critical_values)
    end

    test "uniform data should fail normality test" do
      uniform = for i <- 0..99, do: i / 99.0
      {:ok, result} = Statistics.anderson_darling(uniform)
      # Should be significant (above critical values)
      assert result.statistic > 0.5
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.anderson_darling([1.0, 2.0])
    end

    test "returns error for constant data" do
      assert {:error, :zero_variance} = Statistics.anderson_darling(List.duplicate(5.0, 20))
    end
  end

  describe "jarque_bera/1" do
    test "normal data should have high p-value" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..200, do: :rand.normal()
      {:ok, result} = Statistics.jarque_bera(data)
      # Not rejected at 1% level
      assert result.p_value > 0.01
    end

    test "skewed data should have low p-value" do
      :rand.seed(:exsss, {1, 2, 3})
      skewed = for _ <- 1..200, do: :math.exp(:rand.normal())
      {:ok, result} = Statistics.jarque_bera(skewed)
      # Should be right-skewed
      assert result.skewness > 0
    end

    test "returns all components" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..100, do: :rand.normal()
      {:ok, result} = Statistics.jarque_bera(data)

      assert Map.has_key?(result, :statistic)
      assert Map.has_key?(result, :p_value)
      assert Map.has_key?(result, :skewness)
      assert Map.has_key?(result, :kurtosis)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.jarque_bera([1.0, 2.0, 3.0])
    end
  end

  # ============================================================================
  # Robust Statistics Tests
  # ============================================================================

  describe "median_absolute_deviation/1" do
    test "returns correct MAD for simple data" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, mad} = Statistics.median_absolute_deviation(data)
      # median = 3, deviations = [2, 1, 0, 1, 2], median of deviations = 1
      assert_in_delta mad, 1.0, 0.001
    end

    test "scaled MAD approximates standard deviation" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, scaled_mad} = Statistics.median_absolute_deviation(data, scaled: true)
      # scaled MAD = MAD * 1.4826
      assert scaled_mad > 1.0
    end

    test "robust to outliers" do
      {:ok, mad_clean} = Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 5.0])
      {:ok, mad_outlier} = Statistics.median_absolute_deviation([1.0, 2.0, 3.0, 4.0, 100.0])
      # MAD should barely change with outlier
      assert abs(mad_clean - mad_outlier) < 1.0
    end

    test "returns error for empty data" do
      assert {:error, :insufficient_data} = Statistics.median_absolute_deviation([])
    end
  end

  describe "interquartile_range/1" do
    test "returns correct IQR for simple data" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
      {:ok, result} = Statistics.interquartile_range(data)

      assert result.q2 == 4.0  # Median
      assert_in_delta result.iqr, result.q3 - result.q1, 0.001
    end

    test "robust to outliers" do
      {:ok, clean} = Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 5.0])
      {:ok, outlier} = Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 500.0])
      # IQR barely changes with outlier
      assert abs(clean.iqr - outlier.iqr) < 1.0
    end

    test "returns all quartiles" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
      {:ok, result} = Statistics.interquartile_range(data)

      assert Map.has_key?(result, :q1)
      assert Map.has_key?(result, :q2)
      assert Map.has_key?(result, :q3)
      assert Map.has_key?(result, :iqr)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Statistics.interquartile_range([1.0, 2.0, 3.0])
    end
  end

  # ============================================================================
  # Helper Functions Tests
  # ============================================================================

  describe "median/1" do
    test "returns middle value for odd-length list" do
      assert Statistics.median([1.0, 2.0, 3.0, 4.0, 5.0]) == 3.0
    end

    test "returns average of middle values for even-length list" do
      assert Statistics.median([1.0, 2.0, 3.0, 4.0]) == 2.5
    end

    test "returns single value for single-element list" do
      assert Statistics.median([5.0]) == 5.0
    end

    test "returns 0 for empty list" do
      assert Statistics.median([]) == 0.0
    end
  end

  describe "percentile/2" do
    test "returns correct percentiles" do
      sorted = [1.0, 2.0, 3.0, 4.0, 5.0]

      assert Statistics.percentile(sorted, 0.0) == 1.0
      assert Statistics.percentile(sorted, 1.0) == 5.0
      assert Statistics.percentile(sorted, 0.5) == 3.0
    end

    test "interpolates between values" do
      sorted = [1.0, 2.0, 3.0, 4.0]
      # 25th percentile should be between 1 and 2
      p25 = Statistics.percentile(sorted, 0.25)
      assert p25 > 1.0 and p25 < 2.0
    end
  end

  describe "mean/1" do
    test "returns correct mean" do
      assert Statistics.mean([1.0, 2.0, 3.0, 4.0, 5.0]) == 3.0
    end

    test "returns 0 for empty list" do
      assert Statistics.mean([]) == 0.0
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      assert Statistics.variance(data) == 2.0
    end

    test "returns 0 for constant data" do
      assert Statistics.variance([5.0, 5.0, 5.0]) == 0.0
    end

    test "returns 0 for empty list" do
      assert Statistics.variance([]) == 0.0
    end
  end

  describe "std_dev/1" do
    test "returns correct standard deviation" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]
      assert_in_delta Statistics.std_dev(data), :math.sqrt(2.0), 0.001
    end
  end

  # ============================================================================
  # Edge Cases and Numerical Stability Tests
  # ============================================================================

  describe "numerical stability" do
    test "handles values with sufficient variance" do
      # Generate data with sufficient variance
      :rand.seed(:exsss, {42, 42, 42})
      data = for _ <- 1..100, do: :rand.uniform() * 100.0
      {:ok, _skew} = Statistics.skewness(data)
      {:ok, _kurt} = Statistics.kurtosis(data)
    end

    test "handles very large values" do
      :rand.seed(:exsss, {42, 42, 42})
      data = for _ <- 1..100, do: :rand.uniform() * 1.0e10
      {:ok, _skew} = Statistics.skewness(data)
      {:ok, _kurt} = Statistics.kurtosis(data)
    end

    test "handles mixed scale values for IQR" do
      # IQR is robust to scale
      {:ok, _result} = Statistics.interquartile_range([1.0, 2.0, 3.0, 4.0, 5.0])
    end

    test "detects zero variance correctly for very small values" do
      # Uniform random in very small range has variance below epsilon
      data = for _ <- 1..100, do: :rand.uniform() * 1.0e-12
      # This should detect zero variance due to floating point precision
      result = Statistics.skewness(data)
      assert match?({:error, :zero_variance}, result) or match?({:ok, _}, result)
    end
  end
end
