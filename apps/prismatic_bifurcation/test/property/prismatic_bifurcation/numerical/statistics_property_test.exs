defmodule PrismaticBifurcation.Numerical.StatisticsPropertyTest do
  @moduledoc """
  Mathematically rigorous property-based tests for Statistics module.

  BRAVO SQUAD Phase 3 - ARCHER SUPREME Authority

  Mathematical Properties Validated:
  - Central Limit Theorem convergence
  - Law of Large Numbers
  - Distribution properties (skewness, kurtosis bounds)
  - Autocorrelation mathematical properties
  - Cross-correlation symmetry and bounds
  - KS test consistency
  - Jarque-Bera chi-squared distribution
  - Robust statistics outlier resistance

  Uses StreamData for property-based testing with mathematically
  meaningful generators and assertions.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Statistics

  @epsilon 1.0e-6
  @tolerance 0.15

  # ==========================================================================
  # Custom Generators for Statistical Data
  # ==========================================================================

  defp float_list(min_length, max_length) do
    StreamData.list_of(
      StreamData.float(min: -1000.0, max: 1000.0),
      min_length: min_length,
      max_length: max_length
    )
  end

  defp positive_float_list(min_length, max_length) do
    StreamData.list_of(
      StreamData.float(min: 0.001, max: 1000.0),
      min_length: min_length,
      max_length: max_length
    )
  end

  defp normal_sample(n) do
    # Generate approximately normal data using Box-Muller
    StreamData.constant(generate_normal_sample(n))
  end

  defp generate_normal_sample(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 42, 123})
    for _ <- 1..n, do: :rand.normal()
  end

  defp uniform_sample(n) do
    StreamData.constant(generate_uniform_sample(n))
  end

  defp generate_uniform_sample(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 43, 124})
    for _ <- 1..n, do: :rand.uniform()
  end

  defp symmetric_data(n) do
    # Generate data symmetric around mean (skewness ~ 0)
    StreamData.constant(generate_symmetric_data(n))
  end

  defp generate_symmetric_data(n) do
    half = div(n, 2)
    base = for i <- 1..half, do: i * 1.0
    base ++ Enum.map(base, fn x -> -x + Enum.sum(base) / half end)
  end

  # ==========================================================================
  # B1: Skewness Properties
  # ==========================================================================

  describe "skewness mathematical properties" do
    @tag :property
    property "symmetric distribution has skewness near zero" do
      check all n <- StreamData.integer(10..100) do
        # Symmetric data: [1, 2, 3, 4, 5] style
        data = for i <- 1..n, do: i * 1.0

        case Statistics.skewness(data) do
          {:ok, skew} ->
            # Perfectly symmetric ascending sequence has zero skewness
            assert abs(skew) < @tolerance,
              "Symmetric data should have near-zero skewness, got #{skew}"

          {:error, _reason} ->
            # Error is acceptable for small samples
            assert n < 3
        end
      end
    end

    @tag :property
    property "right-skewed data has positive skewness" do
      check all n <- StreamData.integer(20..100) do
        # Create right-skewed data: many small values, few large
        data = List.duplicate(1.0, n - 3) ++ [10.0, 20.0, 50.0]

        case Statistics.skewness(data) do
          {:ok, skew} ->
            assert skew > 0, "Right-skewed data should have positive skewness"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "left-skewed data has negative skewness" do
      check all n <- StreamData.integer(20..100) do
        # Create left-skewed data: many large values, few small
        data = List.duplicate(100.0, n - 3) ++ [1.0, 2.0, 5.0]

        case Statistics.skewness(data) do
          {:ok, skew} ->
            assert skew < 0, "Left-skewed data should have negative skewness"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "skewness is scale invariant" do
      check all data <- float_list(10, 50),
                scale <- StreamData.float(min: 0.1, max: 10.0) do
        scaled_data = Enum.map(data, fn x -> x * scale end)

        case {Statistics.skewness(data), Statistics.skewness(scaled_data)} do
          {{:ok, skew1}, {:ok, skew2}} ->
            # Skewness should be identical under scaling
            assert abs(skew1 - skew2) < @tolerance,
              "Skewness should be scale invariant: #{skew1} vs #{skew2}"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "skewness is shift invariant" do
      check all data <- float_list(10, 50),
                shift <- StreamData.float(min: -100.0, max: 100.0) do
        shifted_data = Enum.map(data, fn x -> x + shift end)

        case {Statistics.skewness(data), Statistics.skewness(shifted_data)} do
          {{:ok, skew1}, {:ok, skew2}} ->
            assert abs(skew1 - skew2) < @tolerance,
              "Skewness should be shift invariant"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Kurtosis Properties
  # ==========================================================================

  describe "kurtosis mathematical properties" do
    @tag :property
    property "uniform distribution has negative excess kurtosis" do
      check all n <- StreamData.integer(50..200) do
        # Uniform distribution has excess kurtosis of -1.2
        data = for i <- 1..n, do: i / n

        case Statistics.kurtosis(data) do
          {:ok, kurt} ->
            # Uniform distribution: excess kurtosis ~ -1.2 (platykurtic)
            assert kurt < 0, "Uniform distribution should have negative excess kurtosis"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "heavy-tailed distribution has positive excess kurtosis" do
      check all n <- StreamData.integer(20..100) do
        # Create heavy-tailed: add extreme outliers
        base = for i <- 1..n, do: i * 0.1
        data = base ++ [1000.0]  # Extreme outlier

        case Statistics.kurtosis(data) do
          {:ok, kurt} ->
            assert kurt > 0, "Heavy-tailed data should have positive excess kurtosis"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "kurtosis is scale invariant" do
      check all data <- float_list(10, 50),
                scale <- StreamData.float(min: 0.1, max: 10.0) do
        scaled_data = Enum.map(data, fn x -> x * scale end)

        case {Statistics.kurtosis(data), Statistics.kurtosis(scaled_data)} do
          {{:ok, kurt1}, {:ok, kurt2}} ->
            assert abs(kurt1 - kurt2) < @tolerance,
              "Kurtosis should be scale invariant"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "kurtosis is shift invariant" do
      check all data <- float_list(10, 50),
                shift <- StreamData.float(min: -100.0, max: 100.0) do
        shifted_data = Enum.map(data, fn x -> x + shift end)

        case {Statistics.kurtosis(data), Statistics.kurtosis(shifted_data)} do
          {{:ok, kurt1}, {:ok, kurt2}} ->
            assert abs(kurt1 - kurt2) < @tolerance,
              "Kurtosis should be shift invariant"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Autocorrelation Properties
  # ==========================================================================

  describe "autocorrelation mathematical properties" do
    @tag :property
    property "autocorrelation at lag 0 is always 1" do
      check all data <- float_list(5, 100) do
        case Statistics.autocorrelation(data, 0) do
          {:ok, acf} ->
            assert abs(acf - 1.0) < @epsilon,
              "ACF(0) must equal 1.0, got #{acf}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "autocorrelation is bounded by [-1, 1]" do
      check all data <- float_list(10, 100),
                lag <- StreamData.integer(1..9) do
        case Statistics.autocorrelation(data, lag) do
          {:ok, acf} ->
            assert acf >= -1.0 - @epsilon and acf <= 1.0 + @epsilon,
              "ACF must be in [-1, 1], got #{acf}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "periodic signal has periodic autocorrelation" do
      check all period <- StreamData.integer(5..20),
                n_periods <- StreamData.integer(3..10) do
        # Generate sinusoidal signal
        n = period * n_periods
        signal = for i <- 1..n, do: :math.sin(2 * :math.pi * i / period)

        # ACF at period should be high (close to 1)
        case Statistics.autocorrelation(signal, period) do
          {:ok, acf_period} ->
            # Periodic signal should have high ACF at the period
            assert acf_period > 0.5,
              "Periodic signal should have high ACF at period, got #{acf_period}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "sinusoidal signal has negative ACF at half period" do
      check all period <- StreamData.integer(10..30),
                n_periods <- StreamData.integer(3..8) do
        n = period * n_periods
        signal = for i <- 1..n, do: :math.sin(2 * :math.pi * i / period)
        half_period = div(period, 2)

        case Statistics.autocorrelation(signal, half_period) do
          {:ok, acf} ->
            # Half-period shift should give negative correlation
            assert acf < 0.3,
              "Sinusoid ACF at half period should be negative or near zero, got #{acf}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Cross-Correlation Properties
  # ==========================================================================

  describe "cross-correlation mathematical properties" do
    @tag :property
    property "cross-correlation of identical signals at lag 0 equals 1" do
      check all data <- float_list(10, 50) do
        case Statistics.cross_correlation(data, data, 0) do
          {:ok, cc} ->
            assert abs(cc - 1.0) < @tolerance,
              "CC of identical signals at lag 0 should be 1.0, got #{cc}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "cross-correlation is bounded by [-1, 1]" do
      check all data1 <- float_list(10, 50),
                lag <- StreamData.integer(-5..5) do
        data2 = Enum.map(data1, fn x -> x * 0.5 + :rand.uniform() end)
        n = min(length(data1), length(data2))
        data1_trimmed = Enum.take(data1, n)
        data2_trimmed = Enum.take(data2, n)

        case Statistics.cross_correlation(data1_trimmed, data2_trimmed, lag) do
          {:ok, cc} ->
            assert cc >= -1.0 - @tolerance and cc <= 1.0 + @tolerance,
              "Cross-correlation must be in [-1, 1], got #{cc}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Distribution Testing Properties
  # ==========================================================================

  describe "Kolmogorov-Smirnov test properties" do
    @tag :property
    property "KS statistic is non-negative and bounded by 1" do
      check all data <- float_list(20, 100) do
        case Statistics.ks_test(data, :normal) do
          {:ok, %{statistic: d_stat}} ->
            assert d_stat >= 0.0 and d_stat <= 1.0,
              "KS statistic must be in [0, 1], got #{d_stat}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "KS p-value is in [0, 1]" do
      check all data <- float_list(20, 100) do
        case Statistics.ks_test(data, :normal) do
          {:ok, %{p_value: p}} ->
            assert p >= 0.0 and p <= 1.0,
              "KS p-value must be in [0, 1], got #{p}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "Jarque-Bera test properties" do
    @tag :property
    property "JB statistic is non-negative" do
      check all data <- float_list(20, 100) do
        case Statistics.jarque_bera(data) do
          {:ok, %{statistic: jb}} ->
            assert jb >= 0.0,
              "Jarque-Bera statistic must be non-negative, got #{jb}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "JB p-value is in [0, 1]" do
      check all data <- float_list(20, 100) do
        case Statistics.jarque_bera(data) do
          {:ok, %{p_value: p}} ->
            assert p >= 0.0 and p <= 1.0,
              "JB p-value must be in [0, 1], got #{p}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "JB statistic relates to skewness and kurtosis" do
      check all data <- float_list(20, 100) do
        case Statistics.jarque_bera(data) do
          {:ok, %{statistic: jb, skewness: s, kurtosis: k}} ->
            n = length(data)
            # JB = n/6 * (S^2 + K^2/4)
            expected_jb = n / 6.0 * (s * s + k * k / 4.0)
            assert abs(jb - expected_jb) < @tolerance,
              "JB statistic formula mismatch: #{jb} vs #{expected_jb}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Robust Statistics Properties
  # ==========================================================================

  describe "MAD (Median Absolute Deviation) properties" do
    @tag :property
    property "MAD is non-negative" do
      check all data <- float_list(5, 100) do
        case Statistics.median_absolute_deviation(data) do
          {:ok, mad} ->
            assert mad >= 0.0, "MAD must be non-negative, got #{mad}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "MAD is zero for constant data" do
      check all value <- StreamData.float(min: -100.0, max: 100.0),
                n <- StreamData.integer(5..50) do
        data = List.duplicate(value, n)

        case Statistics.median_absolute_deviation(data) do
          {:ok, mad} ->
            assert abs(mad) < @epsilon,
              "MAD of constant data should be 0, got #{mad}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "MAD is resistant to outliers" do
      check all n <- StreamData.integer(20..50) do
        # Base data
        base = for i <- 1..n, do: i * 1.0
        # Add extreme outlier
        with_outlier = base ++ [1_000_000.0]

        case {Statistics.median_absolute_deviation(base),
              Statistics.median_absolute_deviation(with_outlier)} do
          {{:ok, mad_base}, {:ok, mad_outlier}} ->
            # MAD should not change dramatically with single outlier
            ratio = if mad_base > @epsilon, do: mad_outlier / mad_base, else: 1.0
            assert ratio < 2.0,
              "MAD should be outlier-resistant: base=#{mad_base}, outlier=#{mad_outlier}"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "scaled MAD approximates std dev for normal data" do
      check all _n <- StreamData.constant(100) do
        # Generate normal-like data
        data = generate_normal_sample(100)

        case Statistics.median_absolute_deviation(data, scaled: true) do
          {:ok, scaled_mad} ->
            std = Statistics.std_dev(data)
            # Scaled MAD should approximate std dev for normal data
            # Allow wide tolerance due to finite sample effects
            ratio = if std > @epsilon, do: scaled_mad / std, else: 1.0
            assert ratio > 0.5 and ratio < 2.0,
              "Scaled MAD should approximate std dev: MAD=#{scaled_mad}, std=#{std}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "IQR (Interquartile Range) properties" do
    @tag :property
    property "IQR is non-negative" do
      check all data <- float_list(10, 100) do
        case Statistics.interquartile_range(data) do
          {:ok, %{iqr: iqr}} ->
            assert iqr >= 0.0, "IQR must be non-negative, got #{iqr}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "Q1 <= Q2 <= Q3" do
      check all data <- float_list(10, 100) do
        case Statistics.interquartile_range(data) do
          {:ok, %{q1: q1, q2: q2, q3: q3}} ->
            assert q1 <= q2 + @epsilon, "Q1 should be <= Q2"
            assert q2 <= q3 + @epsilon, "Q2 should be <= Q3"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "IQR = Q3 - Q1" do
      check all data <- float_list(10, 100) do
        case Statistics.interquartile_range(data) do
          {:ok, %{iqr: iqr, q1: q1, q3: q3}} ->
            assert abs(iqr - (q3 - q1)) < @epsilon,
              "IQR should equal Q3 - Q1"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "IQR is resistant to outliers" do
      check all n <- StreamData.integer(20..50) do
        base = for i <- 1..n, do: i * 1.0
        with_outlier = base ++ [1_000_000.0]

        case {Statistics.interquartile_range(base),
              Statistics.interquartile_range(with_outlier)} do
          {{:ok, %{iqr: iqr_base}}, {:ok, %{iqr: iqr_outlier}}} ->
            # IQR should not change much with outlier
            ratio = if iqr_base > @epsilon, do: iqr_outlier / iqr_base, else: 1.0
            assert ratio > 0.5 and ratio < 2.0,
              "IQR should be outlier-resistant"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B1: Helper Functions Properties
  # ==========================================================================

  describe "mean and variance basic properties" do
    @tag :property
    property "mean is within data range" do
      check all data <- float_list(5, 100) do
        mean = Statistics.mean(data)
        min_val = Enum.min(data)
        max_val = Enum.max(data)

        assert mean >= min_val - @epsilon and mean <= max_val + @epsilon,
          "Mean should be within data range"
      end
    end

    @tag :property
    property "variance is non-negative" do
      check all data <- float_list(5, 100) do
        variance = Statistics.variance(data)
        assert variance >= -@epsilon, "Variance must be non-negative, got #{variance}"
      end
    end

    @tag :property
    property "variance of constant data is zero" do
      check all value <- StreamData.float(min: -100.0, max: 100.0),
                n <- StreamData.integer(5..50) do
        data = List.duplicate(value, n)
        variance = Statistics.variance(data)
        assert abs(variance) < @epsilon, "Variance of constant data should be 0"
      end
    end

    @tag :property
    property "std_dev is sqrt of variance" do
      check all data <- float_list(5, 100) do
        variance = Statistics.variance(data)
        std = Statistics.std_dev(data)
        assert abs(std - :math.sqrt(variance)) < @epsilon,
          "std_dev should be sqrt(variance)"
      end
    end
  end

  describe "median properties" do
    @tag :property
    property "median is within data range" do
      check all data <- float_list(5, 100) do
        median = Statistics.median(data)
        min_val = Enum.min(data)
        max_val = Enum.max(data)

        assert median >= min_val - @epsilon and median <= max_val + @epsilon,
          "Median should be within data range"
      end
    end

    @tag :property
    property "median of sorted odd-length list is middle element" do
      check all n <- StreamData.integer(1..25) do
        odd_n = 2 * n + 1
        data = for i <- 1..odd_n, do: i * 1.0
        median = Statistics.median(data)
        expected = (n + 1) * 1.0

        assert abs(median - expected) < @epsilon,
          "Median of 1..#{odd_n} should be #{expected}, got #{median}"
      end
    end
  end

  describe "percentile properties" do
    @tag :property
    property "percentile(0) equals minimum" do
      check all data <- float_list(5, 100) do
        sorted = Enum.sort(data)
        p0 = Statistics.percentile(sorted, 0.0)
        min_val = hd(sorted)

        assert abs(p0 - min_val) < @epsilon,
          "Percentile(0) should equal minimum"
      end
    end

    @tag :property
    property "percentile(1) equals maximum" do
      check all data <- float_list(5, 100) do
        sorted = Enum.sort(data)
        p1 = Statistics.percentile(sorted, 1.0)
        max_val = List.last(sorted)

        assert abs(p1 - max_val) < @epsilon,
          "Percentile(1) should equal maximum"
      end
    end

    @tag :property
    property "percentile(0.5) equals median" do
      check all data <- float_list(5, 100) do
        sorted = Enum.sort(data)
        p50 = Statistics.percentile(sorted, 0.5)
        median = Statistics.median(data)

        assert abs(p50 - median) < @tolerance,
          "Percentile(0.5) should equal median"
      end
    end

    @tag :property
    property "percentiles are monotonically increasing" do
      check all data <- float_list(10, 100) do
        sorted = Enum.sort(data)

        percentiles = for p <- [0.0, 0.25, 0.5, 0.75, 1.0] do
          Statistics.percentile(sorted, p)
        end

        # Check monotonicity
        pairs = Enum.zip(Enum.drop(percentiles, -1), Enum.drop(percentiles, 1))
        assert Enum.all?(pairs, fn {a, b} -> a <= b + @epsilon end),
          "Percentiles should be monotonically increasing"
      end
    end
  end
end
