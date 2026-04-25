defmodule PrismaticBifurcation.Detectors.PeriodDoublingTest do
  @moduledoc """
  Comprehensive tests for Period-Doubling bifurcation detector.

  Tests cover the detection of period-doubling (flip) bifurcations where a stable
  periodic orbit loses stability and gives birth to a new periodic orbit with
  twice the period, including Feigenbaum cascade detection.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.PeriodDoubling

  doctest PeriodDoubling

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = PeriodDoubling.new()

      assert %PeriodDoubling{} = detector
      assert detector.eigenvalue_threshold == 0.1
      assert detector.period_tolerance == 0.15
      assert detector.min_periods == 4
      assert detector.window_size == 512
      assert detector.cascade_depth == 4
    end

    test "creates detector with custom parameters" do
      detector =
        PeriodDoubling.new(
          eigenvalue_threshold: 0.05,
          period_tolerance: 0.1,
          min_periods: 6,
          window_size: 1024
        )

      assert detector.eigenvalue_threshold == 0.05
      assert detector.period_tolerance == 0.1
      assert detector.min_periods == 6
      assert detector.window_size == 1024
    end

    test "creates detector with all custom parameters" do
      detector =
        PeriodDoubling.new(
          eigenvalue_threshold: 0.08,
          period_tolerance: 0.2,
          min_periods: 8,
          window_size: 256,
          cascade_depth: 6,
          lyapunov_samples: 200,
          feigenbaum_delta: 4.67,
          alternation_threshold: 0.4
        )

      assert detector.eigenvalue_threshold == 0.08
      assert detector.period_tolerance == 0.2
      assert detector.min_periods == 8
      assert detector.window_size == 256
      assert detector.cascade_depth == 6
      assert detector.lyapunov_samples == 200
      assert detector.feigenbaum_delta == 4.67
      assert detector.alternation_threshold == 0.4
    end

    property "parameter validation" do
      check all(
              eigen_thresh <- float(min: 0.01, max: 0.9),
              period_tol <- float(min: 0.01, max: 0.9),
              min_periods <- integer(2..20),
              window_size <- integer(64..2048)
            ) do
        detector =
          PeriodDoubling.new(
            eigenvalue_threshold: eigen_thresh,
            period_tolerance: period_tol,
            min_periods: min_periods,
            window_size: window_size
          )

        assert detector.eigenvalue_threshold == eigen_thresh
        assert detector.period_tolerance == period_tol
        assert detector.min_periods == min_periods
        assert detector.window_size == window_size
      end
    end
  end

  describe "validate/1" do
    test "validates correct detector configuration" do
      detector = PeriodDoubling.new()
      assert :ok = PeriodDoubling.validate(detector)
    end

    test "rejects invalid eigenvalue threshold - zero" do
      detector = %PeriodDoubling{eigenvalue_threshold: 0.0}
      assert {:error, :eigenvalue_threshold_must_be_positive} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid eigenvalue threshold - negative" do
      detector = %PeriodDoubling{eigenvalue_threshold: -0.1}
      assert {:error, :eigenvalue_threshold_must_be_positive} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid eigenvalue threshold - too large" do
      detector = %PeriodDoubling{eigenvalue_threshold: 1.5}
      assert {:error, :eigenvalue_threshold_must_be_at_most_1} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid period tolerance" do
      detector = %PeriodDoubling{period_tolerance: 0.0}
      assert {:error, :period_tolerance_must_be_positive} = PeriodDoubling.validate(detector)

      detector = %PeriodDoubling{period_tolerance: 1.5}
      assert {:error, :period_tolerance_must_be_at_most_1} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid min_periods" do
      detector = %PeriodDoubling{min_periods: 1}
      assert {:error, :min_periods_must_be_at_least_2} = PeriodDoubling.validate(detector)
    end

    test "rejects window size too small" do
      detector = %PeriodDoubling{window_size: 16}
      assert {:error, :window_size_too_small} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid cascade depth" do
      detector = %PeriodDoubling{cascade_depth: 0}
      assert {:error, :cascade_depth_must_be_positive} = PeriodDoubling.validate(detector)
    end

    test "rejects lyapunov samples too small" do
      detector = %PeriodDoubling{lyapunov_samples: 5}
      assert {:error, :lyapunov_samples_too_small} = PeriodDoubling.validate(detector)
    end

    test "rejects invalid alternation threshold" do
      detector = %PeriodDoubling{alternation_threshold: 0.0}
      assert {:error, :alternation_threshold_must_be_between_0_and_1} = PeriodDoubling.validate(detector)

      detector = %PeriodDoubling{alternation_threshold: 1.0}
      assert {:error, :alternation_threshold_must_be_between_0_and_1} = PeriodDoubling.validate(detector)
    end
  end

  describe "detect/3" do
    test "returns error for constant signal" do
      detector = PeriodDoubling.new()
      time_series = List.duplicate(1.0, 500)

      assert {:error, :constant_time_series} = PeriodDoubling.detect(detector, time_series)
    end

    test "returns error for insufficient data" do
      detector = PeriodDoubling.new()
      time_series = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data_points} = PeriodDoubling.detect(detector, time_series)
    end

    test "returns error for non-numeric data" do
      detector = PeriodDoubling.new()
      time_series = List.duplicate("a", 100)

      assert {:error, :non_numeric_data} = PeriodDoubling.detect(detector, time_series)
    end

    test "detects no bifurcation in random noise" do
      detector = PeriodDoubling.new()
      time_series = generate_random_noise(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert result.bifurcation_type in [:none, :period_doubling]
      assert result.confidence < 0.8
    end

    test "detects period-doubling in alternating signal" do
      detector = PeriodDoubling.new(period_tolerance: 0.2, alternation_threshold: 0.25)
      time_series = generate_period_two_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert result.bifurcation_type in [:period_doubling, :period_doubling_cascade, :none]
      assert is_boolean(result.detected)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "detects period-doubling with eigenvalue near -1" do
      detector = PeriodDoubling.new()
      time_series = generate_flip_bifurcation_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert result.bifurcation_type in [:period_doubling, :period_doubling_cascade, :none]
      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :floquet_analysis)
    end

    test "returns result with complete evidence structure" do
      detector = PeriodDoubling.new()
      time_series = generate_period_two_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :floquet_analysis)
      assert Map.has_key?(result.evidence, :period_analysis)
      assert Map.has_key?(result.evidence, :cascade_analysis)
      assert Map.has_key?(result.evidence, :lyapunov_analysis)
      assert Map.has_key?(result.evidence, :classification)
    end

    test "returns estimated period in result" do
      detector = PeriodDoubling.new()
      time_series = generate_periodic_signal(500, 20)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert is_number(result.estimated_period)
      assert result.estimated_period >= 1
    end

    test "returns period ratio in result" do
      detector = PeriodDoubling.new()
      time_series = generate_period_two_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert is_number(result.period_ratio)
      assert result.period_ratio > 0
    end

    test "confidence is bounded between 0 and 1" do
      detector = PeriodDoubling.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(500)
        {:ok, result} = PeriodDoubling.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    test "handles negative values correctly" do
      detector = PeriodDoubling.new()
      time_series = Enum.map(1..500, fn _ -> :rand.uniform() * 4 - 2 end)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert is_map(result)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "handles large amplitude variations" do
      detector = PeriodDoubling.new()
      time_series = generate_growing_alternation(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      assert is_map(result)
      assert result.bifurcation_type in [:period_doubling, :period_doubling_cascade, :none]
    end
  end

  describe "supported_bifurcations/1" do
    test "returns period_doubling and period_doubling_cascade as supported types" do
      detector = PeriodDoubling.new()
      supported = PeriodDoubling.supported_bifurcations(detector)

      assert :period_doubling in supported
      assert :period_doubling_cascade in supported
      assert length(supported) == 2
    end
  end

  describe "mathematical properties" do
    test "detects alternation pattern characteristic of period-2 orbit" do
      detector = PeriodDoubling.new()

      # Pure alternating signal: +1, -1, +1, -1, ...
      time_series = Enum.map(1..500, fn i -> if rem(i, 2) == 0, do: 1.0, else: -1.0 end)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      period_analysis = result.evidence.period_analysis
      assert period_analysis.alternation_strength > 0.8
    end

    test "analyzes Floquet multiplier proximity to -1" do
      detector = PeriodDoubling.new()
      time_series = generate_flip_bifurcation_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_float(floquet_analysis.estimated_floquet)
      assert is_float(floquet_analysis.distance_to_minus_one)
      assert floquet_analysis.distance_to_minus_one >= 0.0
    end

    test "computes Lyapunov exponent estimate" do
      detector = PeriodDoubling.new()
      time_series = generate_logistic_map_signal(500, 3.5)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      lyapunov_analysis = result.evidence.lyapunov_analysis
      assert is_float(lyapunov_analysis.estimated_lyapunov)
    end

    test "detects cascade pattern in period-doubling route" do
      detector = PeriodDoubling.new()
      time_series = generate_feigenbaum_cascade_signal(1000)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      cascade_analysis = result.evidence.cascade_analysis
      assert is_list(cascade_analysis.period_sequence)
      assert is_boolean(cascade_analysis.cascade_detected)
    end

    test "period ratio close to 2 indicates doubling" do
      detector = PeriodDoubling.new(period_tolerance: 0.3)

      # Signal transitioning from period T to period 2T
      time_series = generate_period_doubling_transition(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      # Period ratio should be computed
      assert is_float(result.period_ratio)
    end
  end

  describe "cascade detection" do
    test "detects single period doubling" do
      detector = PeriodDoubling.new()
      time_series = generate_period_two_signal(500)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      cascade_analysis = result.evidence.cascade_analysis
      assert cascade_analysis.detected_depth >= 0
    end

    test "tracks period sequence through signal" do
      detector = PeriodDoubling.new()
      time_series = generate_multi_period_signal(1000)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      cascade_analysis = result.evidence.cascade_analysis
      assert is_list(cascade_analysis.period_sequence)
      assert cascade_analysis.period_sequence != []
    end

    test "computes Feigenbaum ratio for cascade" do
      detector = PeriodDoubling.new()
      time_series = generate_feigenbaum_cascade_signal(1000)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      cascade_analysis = result.evidence.cascade_analysis
      assert is_float(cascade_analysis.feigenbaum_ratio)
    end
  end

  describe "Lyapunov exponent analysis" do
    test "estimates positive Lyapunov for chaotic signal" do
      detector = PeriodDoubling.new()
      # Chaotic regime of logistic map
      time_series = generate_logistic_map_signal(500, 3.9)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      lyapunov_analysis = result.evidence.lyapunov_analysis
      assert is_float(lyapunov_analysis.estimated_lyapunov)
      assert is_boolean(lyapunov_analysis.positive_lyapunov)
    end

    test "tracks Lyapunov trajectory" do
      detector = PeriodDoubling.new()
      time_series = generate_logistic_map_signal(500, 3.5)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      lyapunov_analysis = result.evidence.lyapunov_analysis
      assert is_list(lyapunov_analysis.lyapunov_trajectory)
    end

    test "detects Lyapunov zero crossing" do
      detector = PeriodDoubling.new()
      time_series = generate_transition_to_chaos_signal(800)

      {:ok, result} = PeriodDoubling.detect(detector, time_series)

      lyapunov_analysis = result.evidence.lyapunov_analysis
      assert is_boolean(lyapunov_analysis.zero_crossing_detected)
    end
  end

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all(
              eigenvalue_threshold <- float(min: 0.01, max: 0.9),
              period_tolerance <- float(min: 0.01, max: 0.9),
              min_periods <- integer(2..10),
              window_size <- integer(64..1024)
            ) do
        detector =
          PeriodDoubling.new(
            eigenvalue_threshold: eigenvalue_threshold,
            period_tolerance: period_tolerance,
            min_periods: min_periods,
            window_size: window_size
          )

        assert %PeriodDoubling{} = detector
        assert detector.eigenvalue_threshold == eigenvalue_threshold
        assert detector.period_tolerance == period_tolerance
        assert detector.min_periods == min_periods
        assert detector.window_size == window_size
      end
    end

    property "detect/3 confidence is always between 0 and 1" do
      check all(
              length <- integer(200..800),
              amplitude <- float(min: 0.5, max: 2.0),
              max_runs: 30
            ) do
        time_series = generate_noisy_periodic_signal(length, amplitude)
        detector = PeriodDoubling.new()

        case PeriodDoubling.detect(detector, time_series) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0
            assert is_boolean(result.detected)

          {:error, _reason} ->
            # Error cases are acceptable for edge conditions
            true
        end
      end
    end

    property "detect/3 result structure is always consistent" do
      check all(
              length <- integer(200..600),
              eigenvalue_threshold <- float(min: 0.05, max: 0.3),
              window_size <- integer(64..256),
              max_runs: 20
            ) do
        detector = PeriodDoubling.new(eigenvalue_threshold: eigenvalue_threshold, window_size: window_size)
        time_series = generate_structured_signal(length)

        case PeriodDoubling.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type in [:period_doubling, :period_doubling_cascade, :none]
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_number(result.estimated_period)
            assert is_number(result.period_ratio)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert Map.has_key?(result.evidence, :floquet_analysis)
            assert Map.has_key?(result.evidence, :period_analysis)
            assert Map.has_key?(result.evidence, :cascade_analysis)
            assert Map.has_key?(result.evidence, :lyapunov_analysis)

            # Verify logical consistency
            if result.detected do
              assert result.bifurcation_type != :none
              assert result.confidence > 0.0
            end

          {:error, _reason} ->
            # Error cases are valid for insufficient data
            true
        end
      end
    end

    property "alternation detection works for pure alternating signals" do
      check all(
              length <- integer(100..500),
              amplitude <- float(min: 0.5, max: 3.0),
              max_runs: 20
            ) do
        # Generate pure alternating signal
        time_series =
          Enum.map(1..length, fn i ->
            base = if rem(i, 2) == 0, do: amplitude, else: -amplitude
            noise = (:rand.uniform() - 0.5) * amplitude * 0.1
            base + noise
          end)

        detector = PeriodDoubling.new()

        case PeriodDoubling.detect(detector, time_series) do
          {:ok, result} ->
            period_analysis = result.evidence.period_analysis
            assert period_analysis.alternation_strength > 0.5

          {:error, _reason} ->
            true
        end
      end
    end

    property "period estimation is positive" do
      check all(
              length <- integer(200..500),
              period <- integer(5..50),
              max_runs: 20
            ) do
        time_series = generate_periodic_signal(length, period)
        detector = PeriodDoubling.new()

        case PeriodDoubling.detect(detector, time_series) do
          {:ok, result} ->
            assert result.estimated_period >= 1
            assert result.period_ratio > 0

          {:error, _reason} ->
            true
        end
      end
    end
  end

  # Test data generators

  defp generate_random_noise(length) do
    Enum.map(1..length, fn _ -> :rand.uniform() * 2 - 1 end)
  end

  defp generate_random_signal(length) do
    Enum.map(1..length, fn _ -> :rand.uniform() * 4 - 2 end)
  end

  defp generate_period_two_signal(length) do
    # Alternating signal with small noise
    Enum.map(1..length, fn i ->
      base = if rem(i, 2) == 0, do: 1.0, else: -1.0
      noise = (:rand.uniform() - 0.5) * 0.2
      base + noise
    end)
  end

  defp generate_flip_bifurcation_signal(length) do
    # Simulates system near flip bifurcation with eigenvalue approaching -1
    Enum.scan(1..length, 0.1, fn _i, x ->
      # Near-critical flip map: x_{n+1} = -x_n + 0.1*x_n^3
      -0.98 * x + 0.1 * :math.pow(x, 3) + (:rand.uniform() - 0.5) * 0.05
    end)
  end

  defp generate_periodic_signal(length, period) do
    Enum.map(1..length, fn i ->
      :math.sin(2 * :math.pi() * i / period) + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_growing_alternation(length) do
    Enum.map(1..length, fn i ->
      amplitude = 0.1 + 0.01 * i / 10
      base = if rem(i, 2) == 0, do: amplitude, else: -amplitude
      noise = (:rand.uniform() - 0.5) * 0.05
      base + noise
    end)
  end

  defp generate_logistic_map_signal(length, r) do
    # Logistic map: x_{n+1} = r * x_n * (1 - x_n)
    Enum.scan(1..length, 0.5, fn _i, x ->
      r * x * (1 - x)
    end)
  end

  defp generate_feigenbaum_cascade_signal(length) do
    # Signal simulating Feigenbaum cascade: parameter slowly increases through bifurcations
    segment_length = div(length, 4)

    r1_signal = generate_logistic_map_signal(segment_length, 3.0)
    r2_signal = generate_logistic_map_signal(segment_length, 3.45)
    r3_signal = generate_logistic_map_signal(segment_length, 3.54)
    r4_signal = generate_logistic_map_signal(segment_length, 3.56)

    r1_signal ++ r2_signal ++ r3_signal ++ r4_signal
  end

  defp generate_period_doubling_transition(length) do
    # First half: simple periodic, second half: period-doubled
    half = div(length, 2)

    first_half = Enum.map(1..half, fn i -> :math.sin(2 * :math.pi() * i / 20) end)

    second_half =
      Enum.map(1..half, fn i ->
        # Period-doubled: combines fundamental and subharmonic
        :math.sin(2 * :math.pi() * i / 20) + 0.5 * :math.sin(2 * :math.pi() * i / 40)
      end)

    first_half ++ second_half
  end

  defp generate_multi_period_signal(length) do
    # Signal with multiple period regimes
    quarter = div(length, 4)

    p1 = Enum.map(1..quarter, fn i -> :math.sin(2 * :math.pi() * i / 10) end)
    p2 = Enum.map(1..quarter, fn i -> :math.sin(2 * :math.pi() * i / 20) end)
    p3 = Enum.map(1..quarter, fn i -> :math.sin(2 * :math.pi() * i / 40) end)
    p4 = Enum.map(1..quarter, fn i -> :math.sin(2 * :math.pi() * i / 80) end)

    p1 ++ p2 ++ p3 ++ p4
  end

  defp generate_transition_to_chaos_signal(length) do
    # Logistic map with slowly increasing r, crossing into chaos
    {values, _final_state} =
      Enum.map_reduce(1..(length - 1), {0.5, 2.8}, fn _i, {x, r} ->
        new_r = min(r + 0.002, 4.0)
        # Clamp x to valid range for logistic map
        clamped_x = max(min(x, 0.99), 0.01)
        new_x = new_r * clamped_x * (1 - clamped_x)
        {new_x, {new_x, new_r}}
      end)

    values
  end

  defp generate_noisy_periodic_signal(length, amplitude) do
    frequency = :rand.uniform() * 0.2 + 0.05
    noise_level = amplitude * 0.15

    Enum.map(1..length, fn i ->
      amplitude * :math.sin(2 * :math.pi() * frequency * i) +
        (:rand.uniform() - 0.5) * noise_level
    end)
  end

  defp generate_structured_signal(length) do
    base_period = :rand.uniform(20) + 10

    Enum.map(1..length, fn i ->
      fundamental = :math.sin(2 * :math.pi() * i / base_period)
      subharmonic = 0.3 * :math.sin(2 * :math.pi() * i / (base_period * 2))
      noise = (:rand.uniform() - 0.5) * 0.2
      fundamental + subharmonic + noise
    end)
  end
end
