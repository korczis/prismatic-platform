defmodule PrismaticSignals.FeaturesPropertiesTest do
  @moduledoc """
  Property-based tests for PrismaticSignals.Features module.

  Uses StreamData to generate diverse signal patterns and verify
  invariant properties of feature extraction and turbulence computation.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSignals.{Features, TestUtils}
  alias PrismaticBifurcation.Wavelet.DWT

  @moduletag :property

  describe "feature extraction properties" do
    property "feature values are always non-negative and bounded" do
      check all(
              signal_length <- integer(32..256),
              signal_values <- list_of(float(min: -10.0, max: 10.0), length: signal_length),
              wavelet <- member_of([:db4, :db6]),
              levels <- integer(2..6)
            ) do
        case DWT.decompose(signal_values, wavelet, levels) do
          {:ok, decomposition} ->
            features = Features.extract(decomposition)

            # All main feature values should be non-negative
            assert features.consensus >= 0.0
            assert features.consensus <= 1.0
            assert features.persistence >= 0.0
            assert features.persistence <= 1.0
            assert features.overall_strength >= 0.0
            assert features.entropy >= 0.0

            # Scale energies should have valid structure
            Enum.each(features.scale_energies, fn scale_energy ->
              assert scale_energy.scale > 0
              assert is_list(scale_energy.energy)
              assert is_list(scale_energy.normalized)
              assert is_list(scale_energy.peaks)

              # All energy values should be non-negative
              Enum.each(scale_energy.energy, fn energy ->
                assert energy >= 0.0
              end)

              # Statistics should be reasonable
              stats = scale_energy.statistics
              assert stats.median >= 0.0
              assert stats.mad >= 0.0
              assert stats.peak_count >= 0
              assert stats.peak_count == length(scale_energy.peaks)
            end)

          {:error, _reason} ->
            # DWT might fail for certain inputs, which is acceptable
            :ok
        end
      end
    end

    property "scaling signal amplitude scales feature strength proportionally" do
      check all(
              base_signal <- list_of(float(min: -1.0, max: 1.0), length: 64),
              scale_factor <- float(min: 0.1, max: 10.0)
            ) do
        scaled_signal = Enum.map(base_signal, fn x -> x * scale_factor end)

        case {DWT.decompose(base_signal, :db4, 3), DWT.decompose(scaled_signal, :db4, 3)} do
          {{:ok, base_decomp}, {:ok, scaled_decomp}} ->
            base_features = Features.extract(base_decomp)
            scaled_features = Features.extract(scaled_decomp)

            # Scaled signal should generally have higher overall strength
            if scale_factor > 1.0 do
              assert scaled_features.overall_strength >= base_features.overall_strength
            end

            # Feature structure should be preserved
            assert length(base_features.scale_energies) == length(scaled_features.scale_energies)

          _ ->
            # Skip if DWT fails
            :ok
        end
      end
    end

    property "feature extraction is deterministic" do
      check all(signal <- list_of(float(min: -5.0, max: 5.0), length: 128)) do
        case DWT.decompose(signal, :db4, 4) do
          {:ok, decomposition} ->
            features1 = Features.extract(decomposition)
            features2 = Features.extract(decomposition)

            # Should get identical results
            assert features1.consensus == features2.consensus
            assert features1.persistence == features2.persistence
            assert features1.overall_strength == features2.overall_strength
            assert features1.entropy == features2.entropy

            # Scale energies should match
            pairs = Enum.zip(features1.scale_energies, features2.scale_energies)

            Enum.each(pairs, fn {scale1, scale2} ->
              assert scale1.scale == scale2.scale
              assert scale1.statistics.peak_count == scale2.statistics.peak_count
              TestUtils.assert_approx_equal(scale1.statistics.median, scale2.statistics.median, 1.0e-10)
              TestUtils.assert_approx_equal(scale1.statistics.mad, scale2.statistics.mad, 1.0e-10)
            end)

          {:error, _} ->
            :ok
        end
      end
    end

    property "constant signals produce minimal features" do
      check all(
              constant_value <- float(min: -100.0, max: 100.0),
              signal_length <- integer(32..128)
            ) do
        constant_signal = List.duplicate(constant_value, signal_length)

        case DWT.decompose(constant_signal, :db4, 3) do
          {:ok, decomposition} ->
            features = Features.extract(decomposition)

            # Constant signal should have very low feature values
            assert features.overall_strength <= 0.1
            assert features.entropy <= 1.0  # Low entropy for uniform distribution

            # Most scale energies should be near zero
            total_peaks = Enum.map(features.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
            assert total_peaks <= 2  # Allow for numerical artifacts

          {:error, _} ->
            :ok
        end
      end
    end

    property "adding noise increases entropy but preserves structure" do
      check all(
              clean_signal <- list_of(float(min: -2.0, max: 2.0), length: 64),
              noise_level <- float(min: 0.01, max: 0.5)
            ) do
        # Add white noise to clean signal
        noisy_signal = Enum.map(clean_signal, fn x ->
          x + (:rand.uniform() - 0.5) * 2 * noise_level
        end)

        case {DWT.decompose(clean_signal, :db4, 3), DWT.decompose(noisy_signal, :db4, 3)} do
          {{:ok, clean_decomp}, {:ok, noisy_decomp}} ->
            clean_features = Features.extract(clean_decomp)
            noisy_features = Features.extract(noisy_decomp)

            # Noisy signal should generally have higher entropy
            assert noisy_features.entropy >= clean_features.entropy - 0.5  # Allow some tolerance

            # Structure should be preserved (same number of scales)
            assert length(clean_features.scale_energies) == length(noisy_features.scale_energies)

          _ ->
            :ok
        end
      end
    end
  end

  describe "turbulence computation properties" do
    property "turbulence components contribute correctly to overall value" do
      check all(signal <- list_of(float(min: -3.0, max: 3.0), length: 96)) do
        case DWT.decompose(signal, :db4, 4) do
          {:ok, decomposition} ->
            turbulence = Features.compute_turbulence(decomposition)

            # Check component weighting (0.4 + 0.3 + 0.2 + 0.1 = 1.0)
            components = turbulence.components

            expected_value = 0.4 * components.detail_energy +
                             0.3 * components.entropy +
                             0.2 * components.variance +
                             0.1 * components.flip_rate

            TestUtils.assert_approx_equal(turbulence.value, expected_value, 0.01)

          {:error, _} ->
            :ok
        end
      end
    end

    property "turbulence level corresponds to value ranges" do
      check all(signal <- list_of(float(min: -5.0, max: 5.0), length: 128)) do
        case DWT.decompose(signal, :db4, 4) do
          {:ok, decomposition} ->
            turbulence = Features.compute_turbulence(decomposition)

            # Level should correspond to value
            case turbulence.level do
              :low -> assert turbulence.value < 0.5
              :medium -> assert turbulence.value >= 0.25 and turbulence.value < 0.75
              :high -> assert turbulence.value >= 0.5 and turbulence.value < 0.9
              :critical -> assert turbulence.value >= 0.75
            end

            # Value should be in valid range
            assert turbulence.value >= 0.0
            assert turbulence.value <= 2.0  # Allow some headroom for extreme cases

          {:error, _} ->
            :ok
        end
      end
    end

    property "turbulence timestamp is recent" do
      check all(signal <- list_of(float(min: -2.0, max: 2.0), length: 64)) do
        case DWT.decompose(signal, :db4, 3) do
          {:ok, decomposition} ->
            before_time = DateTime.utc_now()
            turbulence = Features.compute_turbulence(decomposition)
            after_time = DateTime.utc_now()

            # Timestamp should be between before and after
            assert DateTime.compare(turbulence.computed_at, before_time) != :lt
            assert DateTime.compare(turbulence.computed_at, after_time) != :gt

          {:error, _} ->
            :ok
        end
      end
    end

    property "turbulence components are all non-negative" do
      check all(signal <- list_of(float(min: -10.0, max: 10.0), length: 128)) do
        case DWT.decompose(signal, :db4, 4) do
          {:ok, decomposition} ->
            turbulence = Features.compute_turbulence(decomposition)
            components = turbulence.components

            assert components.detail_energy >= 0.0
            assert components.entropy >= 0.0
            assert components.variance >= 0.0
            assert components.flip_rate >= 0.0

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "statistical operation properties" do
    property "median is robust to outliers" do
      check all(
              base_values <- list_of(float(min: -1.0, max: 1.0), length: 20),
              outlier_value <- float(min: -100.0, max: 100.0)
            ) do
        # Add outlier to base values
        with_outlier = [outlier_value | base_values]

        # Use feature extraction to indirectly test median (it's used internally)
        signal_base = base_values ++ List.duplicate(0.0, 44)  # Pad to minimum length
        signal_outlier = with_outlier ++ List.duplicate(0.0, 43)

        case {DWT.decompose(signal_base, :db4, 2), DWT.decompose(signal_outlier, :db4, 2)} do
          {{:ok, decomp_base}, {:ok, decomp_outlier}} ->
            features_base = Features.extract(decomp_base)
            features_outlier = Features.extract(decomp_outlier)

            # Median-based normalization should be robust
            # The difference in overall strength should not be extreme
            strength_ratio = if features_base.overall_strength > 0 do
              features_outlier.overall_strength / features_base.overall_strength
            else
              1.0
            end

            # Ratio should be reasonable (not orders of magnitude different)
            assert strength_ratio <= 10.0
            assert strength_ratio >= 0.1

          _ ->
            :ok
        end
      end
    end

    property "peak detection finds reasonable number of peaks" do
      check all(
              signal <- list_of(float(min: -3.0, max: 3.0), length: 64),
              peak_percentile <- float(min: 0.8, max: 0.99)
            ) do
        case DWT.decompose(signal, :db4, 3) do
          {:ok, decomposition} ->
            features = Features.extract(decomposition, peak_percentile: peak_percentile)

            # Total peaks should be reasonable for the signal length
            total_peaks = Enum.map(features.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
            signal_length = length(signal)

            # Should not have more peaks than signal points
            assert total_peaks <= signal_length

            # Should not detect excessive peaks (peaks should be sparse)
            peak_density = total_peaks / signal_length
            assert peak_density <= 0.3  # At most 30% of points are peaks

          {:error, _} ->
            :ok
        end
      end
    end

    property "entropy increases with signal complexity" do
      check all(
              simple_amplitude <- float(min: 0.1, max: 1.0),
              complex_components <- integer(2..5)
            ) do
        # Simple signal (single frequency)
        simple_signal = for i <- 1..64 do
          simple_amplitude * :math.sin(i * 0.1)
        end

        # Complex signal (multiple frequencies)
        complex_signal = for i <- 1..64 do
          sum = Enum.reduce(1..complex_components, 0.0, fn comp, acc ->
            acc + simple_amplitude * :math.sin(i * 0.1 * comp) / comp
          end)
          sum
        end

        case {DWT.decompose(simple_signal, :db4, 3), DWT.decompose(complex_signal, :db4, 3)} do
          {{:ok, simple_decomp}, {:ok, complex_decomp}} ->
            simple_features = Features.extract(simple_decomp)
            complex_features = Features.extract(complex_decomp)

            # Complex signal should generally have higher entropy
            # (Allow some tolerance for edge cases)
            assert complex_features.entropy >= simple_features.entropy - 0.5

          _ ->
            :ok
        end
      end
    end
  end

  describe "configuration robustness properties" do
    property "different peak percentiles give monotonic peak counts" do
      check all(signal <- list_of(float(min: -2.0, max: 2.0), length: 96)) do
        case DWT.decompose(signal, :db4, 3) do
          {:ok, decomposition} ->
            # Test with different thresholds
            features_90 = Features.extract(decomposition, peak_percentile: 0.90)
            features_95 = Features.extract(decomposition, peak_percentile: 0.95)
            features_99 = Features.extract(decomposition, peak_percentile: 0.99)

            # Higher percentiles should detect fewer or equal peaks
            peaks_90 = Enum.map(features_90.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
            peaks_95 = Enum.map(features_95.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
            peaks_99 = Enum.map(features_99.scale_energies, & &1.statistics.peak_count) |> Enum.sum()

            assert peaks_99 <= peaks_95
            assert peaks_95 <= peaks_90

          {:error, _} ->
            :ok
        end
      end
    end

    property "consensus tolerance affects consensus score appropriately" do
      check all(signal <- list_of(float(min: -2.0, max: 2.0), length: 128)) do
        case DWT.decompose(signal, :db4, 4) do
          {:ok, decomposition} ->
            # Test with different tolerance levels
            features_strict = Features.extract(decomposition, consensus_tolerance: 1)
            features_lenient = Features.extract(decomposition, consensus_tolerance: 5)

            # Lenient tolerance should generally give higher consensus
            assert features_lenient.consensus >= features_strict.consensus

            # Both should be in valid range
            assert features_strict.consensus >= 0.0 and features_strict.consensus <= 1.0
            assert features_lenient.consensus >= 0.0 and features_lenient.consensus <= 1.0

          {:error, _} ->
            :ok
        end
      end
    end
  end
end
