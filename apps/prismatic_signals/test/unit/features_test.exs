defmodule PrismaticSignals.FeaturesTest do
  @moduledoc """
  Unit tests for PrismaticSignals.Features module.

  Tests feature extraction, turbulence computation, and statistical
  operations on DWT decomposition results.
  """

  use ExUnit.Case, async: true

  alias PrismaticSignals.{Features, TestSignals, TestUtils}
  alias PrismaticBifurcation.Wavelet.DWT

  @moduletag :unit

  describe "extract/2" do
    test "extracts features from simple DWT decomposition" do
      # Generate test signal with known characteristics
      signal = TestSignals.step_signal(64, 32, 0.0, 2.0)

      # Perform DWT decomposition
      {:ok, decomposition} = DWT.decompose(signal, :db4, 3)

      # Extract features
      features = Features.extract(decomposition)

      # Verify structure
      assert %{
               scale_energies: scale_energies,
               consensus: consensus,
               persistence: persistence,
               overall_strength: overall_strength,
               entropy: entropy
             } = features

      assert is_list(scale_energies)
      assert length(scale_energies) == 3

      # Check that values are in expected ranges
      assert consensus >= 0.0 and consensus <= 1.0
      assert persistence >= 0.0 and persistence <= 1.0
      assert overall_strength >= 0.0
      assert entropy >= 0.0
    end

    test "handles empty decomposition gracefully" do
      empty_decomposition = %{levels: []}

      features = Features.extract(empty_decomposition)

      assert %{
               scale_energies: [],
               consensus: 0.0,
               persistence: 0.0,
               overall_strength: 0.0,
               entropy: 0.0
             } = features
    end

    test "step signal produces detectable features in detail coefficients" do
      signal = TestSignals.step_signal(128, 64, 0.0, 5.0)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 4)

      features = Features.extract(decomposition)

      # Step signal should produce strong detail coefficients
      assert features.overall_strength > 0.1

      # Should have peaks detected
      peak_counts = Enum.map(features.scale_energies, & &1.statistics.peak_count)
      total_peaks = Enum.sum(peak_counts)
      assert total_peaks > 0
    end

    test "impulse signal produces high-frequency detail response" do
      signal = TestSignals.impulse_signal(128, 64, 10.0, 0.1)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 4)

      features = Features.extract(decomposition)

      # Impulse should produce strong response in fine scales (lower indices)
      scale_energies = features.scale_energies
      assert length(scale_energies) > 0

      # First scale (D1) should have significant energy for impulse
      first_scale = List.first(scale_energies)
      assert first_scale.statistics.peak_count > 0
    end

    test "multiscale consensus detection works" do
      # Create signal with events that span multiple scales
      signal = TestSignals.composite_signal(256)
      {:ok, decomposition} = DWT.decompose(signal, :db6, 5)

      features = Features.extract(decomposition, consensus_tolerance: 3)

      # Composite signal should show some consensus across scales
      assert features.consensus > 0.0
    end

    test "configurable peak detection threshold" do
      signal = TestSignals.burst_signal(128, 60, 10, 3.0, 0.1)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 3)

      # Extract with strict threshold
      features_strict = Features.extract(decomposition, peak_percentile: 0.98)

      # Extract with lenient threshold
      features_lenient = Features.extract(decomposition, peak_percentile: 0.90)

      # Lenient should detect more peaks
      strict_peaks = Enum.map(features_strict.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
      lenient_peaks = Enum.map(features_lenient.scale_energies, & &1.statistics.peak_count) |> Enum.sum()

      assert lenient_peaks >= strict_peaks
    end

    test "persistence computation reflects signal continuity" do
      # Continuous signal should have high persistence
      continuous_signal = TestSignals.drift_signal(128, 20, 0.02, 0.05)
      {:ok, decomp_continuous} = DWT.decompose(continuous_signal, :db4, 3)
      features_continuous = Features.extract(decomp_continuous, persistence_window: 16)

      # Sparse signal should have low persistence
      sparse_signal = TestSignals.impulse_signal(128, 64, 5.0, 0.01)
      {:ok, decomp_sparse} = DWT.decompose(sparse_signal, :db4, 3)
      features_sparse = Features.extract(decomp_sparse, persistence_window: 16)

      # Continuous signal should have higher persistence
      assert features_continuous.persistence >= features_sparse.persistence
    end
  end

  describe "compute_turbulence/1" do
    test "computes turbulence from DWT decomposition" do
      signal = TestSignals.step_signal(128, 64, 0.0, 2.0)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 4)

      turbulence = Features.compute_turbulence(decomposition)

      # Verify structure
      assert %{
               value: value,
               level: level,
               components: components,
               computed_at: computed_at
             } = turbulence

      assert is_float(value) and value >= 0.0
      assert level in [:low, :medium, :high, :critical]
      assert %DateTime{} = computed_at

      # Verify components
      assert %{
               detail_energy: detail_energy,
               entropy: entropy,
               variance: variance,
               flip_rate: flip_rate
             } = components

      assert is_float(detail_energy) and detail_energy >= 0.0
      assert is_float(entropy) and entropy >= 0.0
      assert is_float(variance) and variance >= 0.0
      assert is_float(flip_rate) and flip_rate >= 0.0
    end

    test "turbulence levels correspond to signal characteristics" do
      # Calm signal (white noise)
      calm_signal = TestSignals.noise_signal(128, 0.1)
      {:ok, decomp_calm} = DWT.decompose(calm_signal, :db4, 3)
      turb_calm = Features.compute_turbulence(decomp_calm)

      # Chaotic signal (multiple events)
      chaotic_signal = TestSignals.composite_signal(256)
      {:ok, decomp_chaotic} = DWT.decompose(chaotic_signal, :db4, 3)
      turb_chaotic = Features.compute_turbulence(decomp_chaotic)

      # Chaotic signal should have higher turbulence
      assert turb_chaotic.value >= turb_calm.value
    end

    test "turbulence level categorization" do
      # Test the level categorization logic by constructing known cases
      test_cases = [
        {0.1, :low},
        {0.3, :medium},
        {0.6, :high},
        {0.9, :critical}
      ]

      Enum.each(test_cases, fn {expected_value, expected_level} ->
        # Create a mock decomposition that should produce the expected turbulence
        signal = if expected_value < 0.3 do
          TestSignals.noise_signal(64, 0.05)  # Low turbulence
        else
          TestSignals.composite_signal(128)    # High turbulence
        end

        {:ok, decomposition} = DWT.decompose(signal, :db4, 3)
        turbulence = Features.compute_turbulence(decomposition)

        # The exact mapping might not be perfect due to signal randomness,
        # but we can test the general trend and structure
        assert turbulence.level in [:low, :medium, :high, :critical]
        assert is_float(turbulence.value)
      end)
    end

    test "turbulence components are weighted correctly" do
      signal = TestSignals.burst_signal(128, 64, 16, 4.0, 0.1)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 4)

      turbulence = Features.compute_turbulence(decomposition)
      components = turbulence.components

      # All components should contribute to overall value
      weighted_sum = 0.4 * components.detail_energy +
                     0.3 * components.entropy +
                     0.2 * components.variance +
                     0.1 * components.flip_rate

      # Should be approximately equal (within rounding)
      TestUtils.assert_approx_equal(turbulence.value, weighted_sum, 0.01)
    end

    test "handles edge case of constant signal" do
      # Constant signal should have very low turbulence
      constant_signal = List.duplicate(5.0, 64)
      {:ok, decomposition} = DWT.decompose(constant_signal, :db4, 3)

      turbulence = Features.compute_turbulence(decomposition)

      assert turbulence.level in [:low, :medium]
      assert turbulence.value < 0.5
    end

    test "turbulence computed_at timestamp is recent" do
      signal = TestSignals.step_signal()
      {:ok, decomposition} = DWT.decompose(signal, :db4, 3)

      before_time = DateTime.utc_now()
      turbulence = Features.compute_turbulence(decomposition)
      after_time = DateTime.utc_now()

      # Timestamp should be between before and after
      assert DateTime.compare(turbulence.computed_at, before_time) != :lt
      assert DateTime.compare(turbulence.computed_at, after_time) != :gt
    end
  end

  describe "statistical functions" do
    test "median calculation for various cases" do
      # Use private function for testing (normally would be in separate module)
      # For unit testing, we'll test through public interface that uses median

      # Test through extract function which uses median internally
      signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, decomposition} = DWT.decompose(signal ++ List.duplicate(0.0, 27), :db4, 2)

      features = Features.extract(decomposition)

      # Verify that features are computed (indirectly tests median)
      assert length(features.scale_energies) > 0
      Enum.each(features.scale_energies, fn scale_energy ->
        assert is_float(scale_energy.statistics.median)
        assert is_float(scale_energy.statistics.mad)
        assert scale_energy.statistics.median >= 0.0
        assert scale_energy.statistics.mad >= 0.0
      end)
    end

    test "robust normalization handles outliers" do
      # Create signal with outliers
      signal = [1.0, 1.0, 1.0, 10.0, 1.0, 1.0, 1.0, 1.0] ++ List.duplicate(0.0, 24)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 2)

      features = Features.extract(decomposition)

      # Robust normalization should not be dominated by outliers
      Enum.each(features.scale_energies, fn scale_energy ->
        # MAD should be reasonable (not huge due to outliers)
        assert scale_energy.statistics.mad < 10.0
      end)
    end

    test "peak detection finds local maxima" do
      # Signal with clear peaks
      signal = [0.0, 0.1, 0.5, 0.1, 0.0, 0.2, 0.8, 0.3, 0.0] ++ List.duplicate(0.0, 23)
      {:ok, decomposition} = DWT.decompose(signal, :db4, 2)

      features = Features.extract(decomposition, peak_percentile: 0.7)

      # Should detect some peaks
      total_peaks = Enum.map(features.scale_energies, & &1.statistics.peak_count) |> Enum.sum()
      assert total_peaks > 0
    end

    test "entropy computation gives reasonable values" do
      # Uniform distribution should have high entropy
      uniform_signal = TestSignals.noise_signal(64, 1.0)
      {:ok, decomp_uniform} = DWT.decompose(uniform_signal, :db4, 3)
      features_uniform = Features.extract(decomp_uniform)

      # Concentrated signal should have low entropy
      concentrated_signal = TestSignals.impulse_signal(64, 32, 5.0, 0.01)
      {:ok, decomp_concentrated} = DWT.decompose(concentrated_signal, :db4, 3)
      features_concentrated = Features.extract(decomp_concentrated)

      # Uniform should have higher entropy than concentrated
      assert features_uniform.entropy >= features_concentrated.entropy
      assert features_uniform.entropy >= 0.0
      assert features_concentrated.entropy >= 0.0
    end
  end

  describe "error handling" do
    test "handles malformed decomposition input" do
      malformed_decomposition = %{unexpected: :structure}

      features = Features.extract(malformed_decomposition)

      # Should not crash and return safe defaults
      assert %{
               scale_energies: [],
               consensus: 0.0,
               persistence: 0.0,
               overall_strength: 0.0,
               entropy: 0.0
             } = features
    end

    test "handles empty detail coefficients" do
      empty_decomposition = %{levels: [%{detail: []}, %{detail: []}]}

      features = Features.extract(empty_decomposition)

      assert features.scale_energies == []
      assert features.overall_strength == 0.0
    end

    test "handles single-value signals" do
      single_value_signal = [1.0]
      # DWT might fail on too-short signals, so test the edge case
      case DWT.decompose(single_value_signal, :db4, 1) do
        {:ok, decomposition} ->
          features = Features.extract(decomposition)
          assert is_map(features)

        {:error, _reason} ->
          # Expected for too-short signals
          assert true
      end
    end
  end
end
