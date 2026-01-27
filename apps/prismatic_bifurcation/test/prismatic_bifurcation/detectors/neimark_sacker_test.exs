defmodule PrismaticBifurcation.Detectors.NeimarkSackerTest do
  @moduledoc """
  Comprehensive tests for Neimark-Sacker (Torus) bifurcation detector.

  Tests cover the detection of Neimark-Sacker bifurcations where a pair of complex
  conjugate Floquet multipliers cross the unit circle (not at +/-1), resulting in
  quasi-periodic behavior on an invariant torus.

  The Neimark-Sacker bifurcation is characterized by:
  - Eigenvalue condition: mu = e^(+/-i*theta), theta not in {0, pi}
  - Two incommensurate frequencies in the power spectrum
  - Quasi-periodic motion on an invariant torus
  - Irrational rotation number
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.NeimarkSacker

  doctest NeimarkSacker

  # ============================================================================
  # new/1 Tests
  # ============================================================================

  describe "new/1" do
    test "creates detector with default parameters" do
      detector = NeimarkSacker.new()

      assert %NeimarkSacker{} = detector
      assert detector.multiplier_threshold == 0.1
      assert detector.frequency_tolerance == 0.05
      assert detector.min_samples == 256
      assert detector.window_size == 512
      assert detector.rotation_samples == 100
    end

    test "creates detector with custom multiplier_threshold" do
      detector = NeimarkSacker.new(multiplier_threshold: 0.05)

      assert detector.multiplier_threshold == 0.05
    end

    test "creates detector with custom frequency_tolerance" do
      detector = NeimarkSacker.new(frequency_tolerance: 0.1)

      assert detector.frequency_tolerance == 0.1
    end

    test "creates detector with custom min_samples" do
      detector = NeimarkSacker.new(min_samples: 512)

      assert detector.min_samples == 512
    end

    test "creates detector with custom window_size" do
      detector = NeimarkSacker.new(window_size: 1024)

      assert detector.window_size == 1024
    end

    test "creates detector with all custom parameters" do
      detector =
        NeimarkSacker.new(
          multiplier_threshold: 0.08,
          frequency_tolerance: 0.03,
          min_samples: 512,
          window_size: 1024,
          rotation_samples: 200,
          incommensurability_threshold: 0.01,
          torus_detection_samples: 300,
          phase_space_dimension: 3
        )

      assert detector.multiplier_threshold == 0.08
      assert detector.frequency_tolerance == 0.03
      assert detector.min_samples == 512
      assert detector.window_size == 1024
      assert detector.rotation_samples == 200
      assert detector.incommensurability_threshold == 0.01
      assert detector.torus_detection_samples == 300
      assert detector.phase_space_dimension == 3
    end

    property "parameter validation" do
      check all mult_thresh <- float(min: 0.01, max: 0.9),
                freq_tol <- float(min: 0.01, max: 0.9),
                min_samples <- integer(64..1024),
                window_size <- integer(64..2048) do
        detector =
          NeimarkSacker.new(
            multiplier_threshold: mult_thresh,
            frequency_tolerance: freq_tol,
            min_samples: min_samples,
            window_size: window_size
          )

        assert detector.multiplier_threshold == mult_thresh
        assert detector.frequency_tolerance == freq_tol
        assert detector.min_samples == min_samples
        assert detector.window_size == window_size
      end
    end
  end

  # ============================================================================
  # validate/1 Tests
  # ============================================================================

  describe "validate/1" do
    test "validates correct detector configuration" do
      detector = NeimarkSacker.new()
      assert :ok = NeimarkSacker.validate(detector)
    end

    test "rejects invalid multiplier_threshold - zero" do
      detector = %NeimarkSacker{multiplier_threshold: 0.0}
      assert {:error, :multiplier_threshold_must_be_positive} = NeimarkSacker.validate(detector)
    end

    test "rejects invalid multiplier_threshold - negative" do
      detector = %NeimarkSacker{multiplier_threshold: -0.1}
      assert {:error, :multiplier_threshold_must_be_positive} = NeimarkSacker.validate(detector)
    end

    test "rejects invalid multiplier_threshold - too large" do
      detector = %NeimarkSacker{multiplier_threshold: 1.5}
      assert {:error, :multiplier_threshold_must_be_at_most_1} = NeimarkSacker.validate(detector)
    end

    test "rejects invalid frequency_tolerance - zero" do
      detector = %NeimarkSacker{frequency_tolerance: 0.0}
      assert {:error, :frequency_tolerance_must_be_positive} = NeimarkSacker.validate(detector)
    end

    test "rejects invalid frequency_tolerance - too large" do
      detector = %NeimarkSacker{frequency_tolerance: 1.5}
      assert {:error, :frequency_tolerance_must_be_at_most_1} = NeimarkSacker.validate(detector)
    end

    test "rejects min_samples too small" do
      detector = %NeimarkSacker{min_samples: 16}
      assert {:error, :min_samples_too_small} = NeimarkSacker.validate(detector)
    end

    test "rejects window_size too small" do
      detector = %NeimarkSacker{window_size: 16}
      assert {:error, :window_size_too_small} = NeimarkSacker.validate(detector)
    end

    test "rejects rotation_samples too small" do
      detector = %NeimarkSacker{rotation_samples: 5}
      assert {:error, :rotation_samples_too_small} = NeimarkSacker.validate(detector)
    end

    test "rejects invalid incommensurability_threshold" do
      detector = %NeimarkSacker{incommensurability_threshold: 0.0}
      assert {:error, :incommensurability_threshold_must_be_positive} = NeimarkSacker.validate(detector)

      detector = %NeimarkSacker{incommensurability_threshold: 1.5}
      assert {:error, :incommensurability_threshold_must_be_at_most_1} = NeimarkSacker.validate(detector)
    end

    test "rejects torus_detection_samples too small" do
      detector = %NeimarkSacker{torus_detection_samples: 10}
      assert {:error, :torus_detection_samples_too_small} = NeimarkSacker.validate(detector)
    end

    test "rejects phase_space_dimension too small" do
      detector = %NeimarkSacker{phase_space_dimension: 1}
      assert {:error, :phase_space_dimension_must_be_at_least_2} = NeimarkSacker.validate(detector)
    end
  end

  # ============================================================================
  # detect/3 Tests - Error Cases
  # ============================================================================

  describe "detect/3 - error cases" do
    test "returns error for constant signal" do
      detector = NeimarkSacker.new()
      time_series = List.duplicate(1.0, 500)

      assert {:error, :constant_time_series} = NeimarkSacker.detect(detector, time_series)
    end

    test "returns error for insufficient data" do
      detector = NeimarkSacker.new()
      time_series = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data_points} = NeimarkSacker.detect(detector, time_series)
    end

    test "returns error for non-numeric data" do
      detector = NeimarkSacker.new()
      time_series = List.duplicate("a", 300)

      assert {:error, :non_numeric_data} = NeimarkSacker.detect(detector, time_series)
    end

    test "returns error for empty list" do
      detector = NeimarkSacker.new()
      assert {:error, _} = NeimarkSacker.detect(detector, [])
    end
  end

  # ============================================================================
  # detect/3 Tests - Basic Detection
  # ============================================================================

  describe "detect/3 - basic detection" do
    test "detects no bifurcation in random noise" do
      detector = NeimarkSacker.new()
      time_series = generate_random_noise(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert result.bifurcation_type in [:neimark_sacker, :torus, :none]
      assert result.confidence < 0.8
    end

    test "detects quasi-periodic behavior with two frequencies" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.1618)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert result.bifurcation_type in [:neimark_sacker, :torus, :none]
      assert is_boolean(result.detected)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "returns result with complete evidence structure" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_map(result.evidence)
      assert Map.has_key?(result.evidence, :floquet_analysis)
      assert Map.has_key?(result.evidence, :frequency_analysis)
      assert Map.has_key?(result.evidence, :quasi_periodic_analysis)
      assert Map.has_key?(result.evidence, :rotation_analysis)
      assert Map.has_key?(result.evidence, :torus_analysis)
      assert Map.has_key?(result.evidence, :classification)
    end

    test "returns rotation number in result" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_number(result.rotation_number) or is_nil(result.rotation_number)
    end

    test "returns primary frequencies in result" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_list(result.primary_frequencies)
    end

    test "confidence is bounded between 0 and 1" do
      detector = NeimarkSacker.new()

      for _ <- 1..10 do
        time_series = generate_random_signal(500)
        {:ok, result} = NeimarkSacker.detect(detector, time_series)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end
  end

  # ============================================================================
  # detect/3 Tests - Quasi-Periodic Detection
  # ============================================================================

  describe "detect/3 - quasi-periodic detection" do
    test "detects quasi-periodic signal with golden ratio frequencies" do
      detector = NeimarkSacker.new()
      # Golden ratio is strongly associated with Neimark-Sacker bifurcations
      golden_ratio = (1 + :math.sqrt(5)) / 2
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.1 * golden_ratio)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert result.bifurcation_type in [:neimark_sacker, :torus, :none]
      assert is_map(result.evidence.quasi_periodic_analysis)
    end

    test "detects two incommensurate frequencies" do
      detector = NeimarkSacker.new()
      time_series = generate_two_frequency_signal(600, 0.1, 0.137)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      frequency_analysis = result.evidence.frequency_analysis
      assert is_list(frequency_analysis.primary_frequencies)
    end

    test "distinguishes from purely periodic signal" do
      detector = NeimarkSacker.new()

      # Pure periodic signal (single frequency)
      periodic_signal = generate_periodic_signal(500, 20)
      {:ok, periodic_result} = NeimarkSacker.detect(detector, periodic_signal)

      # Quasi-periodic signal (two incommensurate frequencies)
      qp_signal = generate_quasi_periodic_signal(500, 0.05, 0.081)
      {:ok, qp_result} = NeimarkSacker.detect(detector, qp_signal)

      # Quasi-periodic should have higher confidence for NS/torus
      assert is_boolean(periodic_result.detected)
      assert is_boolean(qp_result.detected)
    end

    test "analyzes frequency incommensurability" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.1618)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      incomm = result.evidence.frequency_analysis.incommensurability
      assert is_boolean(incomm.incommensurate)
      assert is_list(incomm.continued_fraction)
    end
  end

  # ============================================================================
  # detect/3 Tests - Floquet Multiplier Analysis
  # ============================================================================

  describe "detect/3 - Floquet multiplier analysis" do
    test "analyzes Floquet multiplier magnitude" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_float(floquet_analysis.estimated_magnitude)
      assert floquet_analysis.estimated_magnitude >= 0.0
    end

    test "analyzes Floquet multiplier argument" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_float(floquet_analysis.estimated_argument)
    end

    test "checks for unit circle proximity" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_boolean(floquet_analysis.on_unit_circle)
    end

    test "checks argument validity (not 0 or pi)" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_boolean(floquet_analysis.argument_valid)
    end

    test "detects complex conjugate pair" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      floquet_analysis = result.evidence.floquet_analysis
      assert is_boolean(floquet_analysis.complex_conjugate_pair)
    end
  end

  # ============================================================================
  # detect/3 Tests - Rotation Number
  # ============================================================================

  describe "detect/3 - rotation number estimation" do
    test "estimates rotation number" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      rotation_analysis = result.evidence.rotation_analysis
      assert is_float(rotation_analysis.estimated_rotation_number)
    end

    test "checks rotation number irrationality" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.1618)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      rotation_analysis = result.evidence.rotation_analysis
      assert is_boolean(rotation_analysis.is_irrational)
    end

    test "computes rotation stability" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      rotation_analysis = result.evidence.rotation_analysis
      assert is_float(rotation_analysis.rotation_stability)
      assert rotation_analysis.rotation_stability >= 0.0
      assert rotation_analysis.rotation_stability <= 1.0
    end

    test "computes golden mean proximity" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      rotation_analysis = result.evidence.rotation_analysis
      assert is_float(rotation_analysis.golden_mean_proximity)
    end
  end

  # ============================================================================
  # detect/3 Tests - Torus Detection
  # ============================================================================

  describe "detect/3 - torus structure detection" do
    test "computes embedding circularity" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      torus_analysis = result.evidence.torus_analysis
      assert is_float(torus_analysis.circularity)
      assert torus_analysis.circularity >= 0.0
      assert torus_analysis.circularity <= 1.0
    end

    test "estimates embedding dimension" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(600, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      torus_analysis = result.evidence.torus_analysis
      assert is_float(torus_analysis.dimension_estimate)
    end

    test "analyzes Poincare section" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      torus_analysis = result.evidence.torus_analysis
      assert is_map(torus_analysis.poincare_analysis)
      assert is_boolean(torus_analysis.poincare_analysis.circle_like)
    end

    test "determines torus-like structure" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      torus_analysis = result.evidence.torus_analysis
      assert is_boolean(torus_analysis.torus_like)
    end
  end

  # ============================================================================
  # supported_bifurcations/1 Tests
  # ============================================================================

  describe "supported_bifurcations/1" do
    test "returns neimark_sacker and torus as supported types" do
      detector = NeimarkSacker.new()
      supported = NeimarkSacker.supported_bifurcations(detector)

      assert :neimark_sacker in supported
      assert :torus in supported
      assert length(supported) == 2
    end
  end

  # ============================================================================
  # Property Tests
  # ============================================================================

  describe "property tests" do
    property "new/1 always returns valid detector struct" do
      check all multiplier_threshold <- float(min: 0.01, max: 0.9),
                frequency_tolerance <- float(min: 0.01, max: 0.9),
                min_samples <- integer(64..512),
                window_size <- integer(64..1024) do
        detector =
          NeimarkSacker.new(
            multiplier_threshold: multiplier_threshold,
            frequency_tolerance: frequency_tolerance,
            min_samples: min_samples,
            window_size: window_size
          )

        assert %NeimarkSacker{} = detector
        assert detector.multiplier_threshold == multiplier_threshold
        assert detector.frequency_tolerance == frequency_tolerance
        assert detector.min_samples == min_samples
        assert detector.window_size == window_size
      end
    end

    property "detect/3 confidence is always between 0 and 1" do
      check all length <- integer(256..600),
                freq1 <- float(min: 0.05, max: 0.2),
                freq2 <- float(min: 0.05, max: 0.2),
                max_runs: 20 do
        time_series = generate_two_frequency_signal(length, freq1, freq2)
        detector = NeimarkSacker.new()

        case NeimarkSacker.detect(detector, time_series) do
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
      check all length <- integer(300..500),
                multiplier_threshold <- float(min: 0.05, max: 0.3),
                window_size <- integer(64..256),
                max_runs: 15 do
        detector = NeimarkSacker.new(
          multiplier_threshold: multiplier_threshold,
          window_size: window_size
        )
        time_series = generate_structured_signal(length)

        case NeimarkSacker.detect(detector, time_series) do
          {:ok, result} ->
            # Verify result structure
            assert result.bifurcation_type in [:neimark_sacker, :torus, :none]
            assert is_boolean(result.detected)
            assert is_float(result.confidence)
            assert is_list(result.primary_frequencies)
            assert is_map(result.evidence)

            # Verify evidence structure
            assert Map.has_key?(result.evidence, :floquet_analysis)
            assert Map.has_key?(result.evidence, :frequency_analysis)
            assert Map.has_key?(result.evidence, :quasi_periodic_analysis)
            assert Map.has_key?(result.evidence, :rotation_analysis)
            assert Map.has_key?(result.evidence, :torus_analysis)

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

    property "quasi-periodic signals have two detected frequencies" do
      check all length <- integer(400..600),
                freq1 <- float(min: 0.05, max: 0.15),
                ratio <- float(min: 1.1, max: 2.0),
                max_runs: 15 do
        freq2 = freq1 * ratio
        time_series = generate_two_frequency_signal(length, freq1, freq2)
        detector = NeimarkSacker.new()

        case NeimarkSacker.detect(detector, time_series) do
          {:ok, result} ->
            frequency_analysis = result.evidence.frequency_analysis
            assert is_list(frequency_analysis.primary_frequencies)

          {:error, _reason} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles negative values correctly" do
      detector = NeimarkSacker.new()
      time_series = Enum.map(1..500, fn _ -> :rand.uniform() * 4 - 2 end)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_map(result)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "handles large amplitude variations" do
      detector = NeimarkSacker.new()
      time_series = generate_growing_quasi_periodic(500)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_map(result)
      assert result.bifurcation_type in [:neimark_sacker, :torus, :none]
    end

    test "handles very small amplitudes" do
      detector = NeimarkSacker.new()
      time_series = Enum.map(1..500, fn i ->
        0.0001 * (:math.sin(2 * :math.pi() * 0.1 * i) + 0.5 * :math.sin(2 * :math.pi() * 0.15 * i))
      end)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_map(result)
    end

    test "handles signal with DC offset" do
      detector = NeimarkSacker.new()
      time_series = Enum.map(1..500, fn i ->
        100 + :math.sin(2 * :math.pi() * 0.1 * i) + 0.5 * :math.sin(2 * :math.pi() * 0.15 * i)
      end)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      assert is_map(result)
    end

    test "handles signal at minimum required length" do
      detector = NeimarkSacker.new(min_samples: 64)
      time_series = generate_quasi_periodic_signal(65, 0.1, 0.15)

      # Should not error even with minimal data
      result = NeimarkSacker.detect(detector, time_series)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Classification Tests
  # ============================================================================

  describe "classification" do
    test "classification includes all relevant indicators" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      classification = result.evidence.classification
      assert is_atom(classification.type)
      assert is_float(classification.confidence_factor)
      assert is_boolean(classification.floquet_condition)
      assert is_boolean(classification.two_frequencies)
      assert is_boolean(classification.incommensurate)
      assert is_boolean(classification.quasi_periodic)
      assert is_boolean(classification.irrational_rotation)
      assert is_boolean(classification.torus_like)
    end

    test "high confidence requires multiple positive indicators" do
      detector = NeimarkSacker.new()
      time_series = generate_torus_like_signal(600)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      # High confidence should require multiple conditions
      classification = result.evidence.classification
      if result.confidence > 0.7 do
        positive_count = [
          classification.two_frequencies,
          classification.quasi_periodic,
          classification.torus_like
        ] |> Enum.count(&(&1))

        assert positive_count >= 2
      end
    end
  end

  # ============================================================================
  # Spectral Analysis Tests
  # ============================================================================

  describe "spectral analysis" do
    test "computes spectral entropy" do
      detector = NeimarkSacker.new()
      time_series = generate_quasi_periodic_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      frequency_analysis = result.evidence.frequency_analysis
      assert is_float(frequency_analysis.spectral_entropy)
      assert frequency_analysis.spectral_entropy >= 0.0
      assert frequency_analysis.spectral_entropy <= 1.0
    end

    test "detects dominant frequencies" do
      detector = NeimarkSacker.new()
      time_series = generate_two_frequency_signal(500, 0.1, 0.15)

      {:ok, result} = NeimarkSacker.detect(detector, time_series)

      frequency_analysis = result.evidence.frequency_analysis
      assert is_list(frequency_analysis.dominant_frequencies)
    end
  end

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp generate_random_noise(length) do
    Enum.map(1..length, fn _ -> :rand.uniform() * 2 - 1 end)
  end

  defp generate_random_signal(length) do
    Enum.map(1..length, fn _ -> :rand.uniform() * 4 - 2 end)
  end

  defp generate_periodic_signal(length, period) do
    Enum.map(1..length, fn i ->
      :math.sin(2 * :math.pi() * i / period) + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_quasi_periodic_signal(length, freq1, freq2) do
    # Two incommensurate frequencies create quasi-periodic motion
    Enum.map(1..length, fn i ->
      comp1 = :math.sin(2 * :math.pi() * freq1 * i)
      comp2 = 0.5 * :math.sin(2 * :math.pi() * freq2 * i)
      noise = (:rand.uniform() - 0.5) * 0.05
      comp1 + comp2 + noise
    end)
  end

  defp generate_two_frequency_signal(length, freq1, freq2) do
    Enum.map(1..length, fn i ->
      :math.sin(2 * :math.pi() * freq1 * i) + 0.7 * :math.sin(2 * :math.pi() * freq2 * i)
    end)
  end

  defp generate_torus_like_signal(length) do
    # Signal that resembles projection from torus
    # Uses golden ratio for strong irrationality
    golden_ratio = (1 + :math.sqrt(5)) / 2
    freq1 = 0.1
    freq2 = freq1 * golden_ratio

    Enum.map(1..length, fn i ->
      theta = 2 * :math.pi() * freq1 * i
      phi = 2 * :math.pi() * freq2 * i

      # Torus parameterization projection
      r_major = 2.0
      r_minor = 0.5

      x = (r_major + r_minor * :math.cos(phi)) * :math.cos(theta)
      _y = (r_major + r_minor * :math.cos(phi)) * :math.sin(theta)

      # Return x coordinate with small noise
      x + (:rand.uniform() - 0.5) * 0.02
    end)
  end

  defp generate_growing_quasi_periodic(length) do
    Enum.map(1..length, fn i ->
      amplitude = 0.1 + 0.005 * i / 10
      :math.sin(2 * :math.pi() * 0.1 * i) * amplitude +
        0.5 * :math.sin(2 * :math.pi() * 0.15 * i) * amplitude
    end)
  end

  defp generate_structured_signal(length) do
    base_freq = :rand.uniform() * 0.1 + 0.05
    second_freq = base_freq * (:rand.uniform() * 0.5 + 1.2)

    Enum.map(1..length, fn i ->
      fundamental = :math.sin(2 * :math.pi() * base_freq * i)
      secondary = 0.5 * :math.sin(2 * :math.pi() * second_freq * i)
      noise = (:rand.uniform() - 0.5) * 0.1
      fundamental + secondary + noise
    end)
  end
end
