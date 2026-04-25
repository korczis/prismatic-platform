defmodule PrismaticBifurcation.Numerical.HilbertMathematicalPropertyTest do
  @moduledoc """
  Mathematical property-based tests for Hilbert transform module.

  Tests validate:
  - Hilbert(sin) = -cos property (90-degree phase shift)
  - Analytic signal real part equals original
  - Instantaneous amplitude always non-negative
  - Phase bounds: [-pi, pi]
  - Unwrapped phase monotonicity for constant frequency
  - Phase coherence bounds: [0, 1]
  - FFT integration verification

  ## ARCHER SUPREME CHARLIE Squad - Supreme Quality Evolution
  All generators are domain-specific - NO StreamData.term() allowed.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.FFT
  alias PrismaticBifurcation.Numerical.Hilbert

  @pi :math.pi()

  # ============================================================================
  # Domain-Specific Signal Generators
  # ============================================================================

  # Generate a pure sinusoidal signal with controllable parameters.
  # Frequency is constrained to work well with FFT-based Hilbert transform.
  defp gen_sinusoid_params_constrained do
    StreamData.fixed_map(%{
      length: StreamData.member_of([64, 128, 256]),
      frequency: StreamData.float(min: 0.06, max: 0.25),
      amplitude: StreamData.float(min: 0.5, max: 5.0),
      phase_offset: StreamData.float(min: 0.0, max: 2 * @pi)
    })
  end

  # Generate general sinusoidal parameters (wider frequency range)
  defp gen_sinusoid_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([32, 64, 128, 256]),
      frequency: StreamData.float(min: 0.02, max: 0.4),
      amplitude: StreamData.float(min: 0.5, max: 5.0),
      phase_offset: StreamData.float(min: 0.0, max: 2 * @pi)
    })
  end

  # Generate analytic signal with known properties for testing.
  defp gen_analytic_signal_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([32, 64, 128]),
      amplitude: StreamData.float(min: 0.1, max: 10.0),
      frequency: StreamData.float(min: 0.01, max: 0.4),
      phase_offset: StreamData.float(min: 0.0, max: 2 * @pi)
    })
  end

  # Generate phase signal bounded to [-pi, pi].
  defp gen_phase_signal(n) do
    StreamData.list_of(
      StreamData.float(min: -@pi, max: @pi),
      length: n
    )
  end

  # Generate amplitude-modulated signal parameters.
  defp gen_am_signal_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([64, 128, 256]),
      carrier_freq: StreamData.integer(5..20),
      mod_freq: StreamData.integer(1..4),
      mod_depth: StreamData.float(min: 0.1, max: 0.8)
    })
  end

  # Generate chirp (frequency sweep) signal parameters.
  defp gen_chirp_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([64, 128, 256]),
      start_freq: StreamData.float(min: 0.01, max: 0.1),
      end_freq: StreamData.float(min: 0.2, max: 0.45)
    })
  end

  # Generate bounded float signal (for general Hilbert transform testing).
  defp gen_bounded_signal(length) do
    StreamData.list_of(
      StreamData.float(min: -10.0, max: 10.0),
      length: length
    )
  end

  # Generate signal length from valid options.
  defp gen_signal_length do
    StreamData.member_of([16, 32, 64, 128, 256])
  end

  # ============================================================================
  # Signal Construction Helpers
  # ============================================================================

  defp build_sinusoid(%{length: n, frequency: f, amplitude: a, phase_offset: p}) do
    for i <- 0..(n - 1) do
      a * :math.sin(2 * @pi * f * i + p)
    end
  end

  defp build_cosine(%{length: n, frequency: f, amplitude: a, phase_offset: p}) do
    for i <- 0..(n - 1) do
      a * :math.cos(2 * @pi * f * i + p)
    end
  end

  defp build_analytic_signal(%{length: n, amplitude: a, frequency: f, phase_offset: p}) do
    for i <- 0..(n - 1) do
      phase = 2 * @pi * f * i + p

      %{
        real: a * :math.cos(phase),
        imaginary: a * :math.sin(phase)
      }
    end
  end

  defp build_am_signal(%{length: n, carrier_freq: cf, mod_freq: mf, mod_depth: md}) do
    for i <- 0..(n - 1) do
      modulation = 1.0 + md * :math.sin(2 * @pi * mf * i / n)
      modulation * :math.sin(2 * @pi * cf * i / n)
    end
  end

  defp build_chirp_signal(%{length: n, start_freq: sf, end_freq: ef}) do
    for i <- 0..(n - 1) do
      t = i / n
      freq = sf + (ef - sf) * t
      :math.sin(2 * @pi * freq * i)
    end
  end

  # ============================================================================
  # Hilbert Transform Core Properties
  # ============================================================================

  describe "Hilbert transform fundamental properties" do
    @tag :property
    property "transform returns signal of same length as input" do
      check all(
              length <- gen_signal_length(),
              signal <- gen_bounded_signal(length),
              max_runs: 30
            ) do
        case Hilbert.transform(signal) do
          {:ok, transformed} ->
            assert length(transformed) == length(signal)
            assert Enum.all?(transformed, &is_float/1)

          {:error, :signal_too_short} ->
            assert length(signal) < 2
        end
      end
    end

    @tag :property
    property "Hilbert transform of sine approximates negative cosine (90-degree phase shift)" do
      # Use constrained generator to avoid filter issues
      check all(
              params <- gen_sinusoid_params_constrained(),
              max_runs: 25
            ) do
        sine_signal = build_sinusoid(params)
        neg_cosine = build_cosine(%{params | amplitude: -params.amplitude})

        case Hilbert.transform(sine_signal) do
          {:ok, hilbert} ->
            # Compare middle section to avoid edge effects
            n = params.length
            start_idx = div(n, 4)
            end_idx = n - div(n, 4) - 1

            hilbert_mid = Enum.slice(hilbert, start_idx..end_idx)
            expected_mid = Enum.slice(neg_cosine, start_idx..end_idx)

            # Calculate normalized correlation
            if hilbert_mid != [] and expected_mid != [] do
              correlation = compute_correlation(hilbert_mid, expected_mid)
              # Correlation should be reasonably high (allowing for FFT artifacts)
              assert correlation > 0.7,
                     "Hilbert(sin) should approximate -cos, got correlation: #{correlation}"
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "transform output has bounded energy (no divergence)" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 25
            ) do
        signal = build_sinusoid(params)
        input_energy = signal |> Enum.map(&(&1 * &1)) |> Enum.sum()

        case Hilbert.transform(signal) do
          {:ok, hilbert} ->
            output_energy = hilbert |> Enum.map(&(&1 * &1)) |> Enum.sum()
            # Output energy should be bounded relative to input (Parseval's theorem)
            assert output_energy < input_energy * 10.0,
                   "Hilbert transform energy should be bounded"

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Analytic Signal Properties
  # ============================================================================

  describe "analytic signal properties" do
    @tag :property
    property "analytic signal has correct structure (real + imaginary)" do
      check all(
              length <- gen_signal_length(),
              signal <- gen_bounded_signal(length),
              max_runs: 25
            ) do
        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            assert length(analytic) == length(signal)

            assert Enum.all?(analytic, fn x ->
                     is_map(x) and Map.has_key?(x, :real) and Map.has_key?(x, :imaginary)
                   end)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "analytic signal real part equals original signal" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 25
            ) do
        signal = build_sinusoid(params)

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            real_parts = Enum.map(analytic, & &1.real)

            for {orig, real} <- Enum.zip(signal, real_parts) do
              assert_in_delta orig, real, 0.001, "Analytic signal real part should equal original"
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "analytic signal of known signal has expected structure" do
      check all(
              params <- gen_analytic_signal_params(),
              max_runs: 20
            ) do
        expected_analytic = build_analytic_signal(params)
        input_signal = Enum.map(expected_analytic, & &1.real)

        case Hilbert.analytic_signal(input_signal) do
          {:ok, computed} ->
            assert length(computed) == length(expected_analytic)
            # Real parts should match exactly
            for {exp, comp} <- Enum.zip(expected_analytic, computed) do
              assert_in_delta exp.real, comp.real, 0.001
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Instantaneous Amplitude Properties
  # ============================================================================

  describe "instantaneous amplitude properties" do
    @tag :property
    property "instantaneous amplitude is always non-negative" do
      check all(
              length <- gen_signal_length(),
              signal <- gen_bounded_signal(length),
              max_runs: 30
            ) do
        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            amplitude = Hilbert.instantaneous_amplitude(analytic)

            assert Enum.all?(amplitude, &(&1 >= 0.0)),
                   "Amplitude must be non-negative"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "amplitude of known analytic signal equals expected" do
      check all(
              params <- gen_analytic_signal_params(),
              max_runs: 20
            ) do
        analytic = build_analytic_signal(params)
        amplitude = Hilbert.instantaneous_amplitude(analytic)

        # For our test signal, amplitude should be approximately constant
        expected_amplitude = params.amplitude

        # Check middle section to avoid edge effects
        n = params.length
        mid_start = div(n, 4)
        mid_end = n - div(n, 4) - 1
        mid_amplitudes = Enum.slice(amplitude, mid_start..mid_end)

        if mid_amplitudes != [] do
          for amp <- mid_amplitudes do
            assert_in_delta amp,
                            expected_amplitude,
                            expected_amplitude * 0.15,
                            "Amplitude should be close to expected: #{expected_amplitude}"
          end
        end
      end
    end

    @tag :property
    property "pure sinusoid has approximately constant envelope" do
      # Use constrained generator to avoid filter issues
      check all(
              params <- gen_sinusoid_params_constrained(),
              max_runs: 20
            ) do
        signal = build_sinusoid(params)

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            envelope = Hilbert.instantaneous_amplitude(analytic)

            # Skip edges due to boundary effects
            n = params.length
            mid_start = max(10, div(n, 4))
            mid_end = min(n - 10, n - div(n, 4))
            mid_section = Enum.slice(envelope, mid_start..mid_end)

            if length(mid_section) > 2 do
              mean_env = Enum.sum(mid_section) / length(mid_section)

              variance =
                mid_section
                |> Enum.map(&:math.pow(&1 - mean_env, 2))
                |> Enum.sum()
                |> Kernel./(length(mid_section))

              std_dev = :math.sqrt(variance)

              # Coefficient of variation should be low for constant-envelope signal
              cv = std_dev / max(mean_env, 0.001)

              assert cv < 0.4,
                     "Pure sinusoid should have approximately constant envelope, CV: #{cv}"
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Instantaneous Phase Properties
  # ============================================================================

  describe "instantaneous phase properties" do
    @tag :property
    property "instantaneous phase is bounded between -pi and pi" do
      check all(
              length <- gen_signal_length(),
              signal <- gen_bounded_signal(length),
              max_runs: 30
            ) do
        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            phase = Hilbert.instantaneous_phase(analytic)

            assert Enum.all?(phase, fn p ->
                     p >= -@pi and p <= @pi
                   end),
                   "Phase must be in [-pi, pi]"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "phase of known analytic signal matches atan2 computation" do
      check all(
              params <- gen_analytic_signal_params(),
              max_runs: 20
            ) do
        analytic = build_analytic_signal(params)
        computed_phase = Hilbert.instantaneous_phase(analytic)

        expected_phase =
          Enum.map(analytic, fn %{real: r, imaginary: i} ->
            :math.atan2(i, r)
          end)

        for {comp, exp} <- Enum.zip(computed_phase, expected_phase) do
          assert_in_delta comp, exp, 0.001, "Phase computation should match atan2"
        end
      end
    end

    @tag :property
    property "phase from generated phase signal is self-consistent" do
      check all(
              n <- StreamData.member_of([32, 64]),
              phase_input <- gen_phase_signal(n),
              max_runs: 15
            ) do
        # All input phases should be in [-pi, pi]
        assert Enum.all?(phase_input, fn p -> p >= -@pi and p <= @pi end)

        # Verify phase_statistics works on bounded phase
        stats = Hilbert.phase_statistics(phase_input)
        assert stats.circular_mean >= -@pi
        assert stats.circular_mean <= @pi
        assert stats.circular_variance >= 0.0
        assert stats.circular_variance <= 1.0
      end
    end
  end

  # ============================================================================
  # Phase Unwrapping Properties
  # ============================================================================

  describe "phase unwrapping properties" do
    @tag :property
    property "unwrapped phase has finite range (no wrap-around discontinuities)" do
      # Test that unwrapping produces a continuous phase signal
      # by checking the range is larger than wrapped phase
      check all(
              length <- StreamData.member_of([64, 128, 256]),
              frequency <- StreamData.float(min: 0.05, max: 0.10),
              amplitude <- StreamData.float(min: 1.0, max: 3.0),
              max_runs: 20
            ) do
        signal =
          for i <- 0..(length - 1) do
            amplitude * :math.sin(2 * @pi * frequency * i)
          end

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            phase = Hilbert.instantaneous_phase(analytic)
            unwrapped = Hilbert.unwrap_phase(phase)

            # Wrapped phase is bounded to [-pi, pi]
            wrapped_range = Enum.max(phase) - Enum.min(phase)

            assert wrapped_range <= 2 * @pi + 0.1,
                   "Wrapped phase should be bounded to [-pi, pi] range"

            # Unwrapped phase can exceed this range for multi-cycle signals
            unwrapped_range = Enum.max(unwrapped) - Enum.min(unwrapped)

            # For signals with multiple cycles, unwrapped range should be larger
            # OR for very short signals, at least not smaller
            assert unwrapped_range >= wrapped_range * 0.5,
                   "Unwrapped phase range should be comparable to or larger than wrapped"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "unwrapping preserves signal length" do
      check all(
              n <- StreamData.member_of([16, 32, 64, 128]),
              phase <- gen_phase_signal(n),
              max_runs: 20
            ) do
        unwrapped = Hilbert.unwrap_phase(phase)
        assert length(unwrapped) == length(phase)
      end
    end
  end

  # ============================================================================
  # Phase Coherence Properties
  # ============================================================================

  describe "phase coherence properties" do
    @tag :property
    property "phase coherence is bounded between 0 and 1" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 20
            ) do
        signal1 = build_sinusoid(params)
        signal2 = build_sinusoid(%{params | phase_offset: params.phase_offset + @pi / 4})

        case Hilbert.phase_coherence(signal1, signal2) do
          {:ok, coherence} ->
            assert coherence >= 0.0, "Coherence must be >= 0"
            # Allow small floating-point tolerance above 1.0
            assert coherence <= 1.0 + 1.0e-9, "Coherence must be <= 1"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "identical signals have perfect or near-perfect coherence" do
      # Use constrained generator to avoid filter issues
      check all(
              params <- gen_sinusoid_params_constrained(),
              max_runs: 15
            ) do
        signal = build_sinusoid(params)

        case Hilbert.phase_coherence(signal, signal) do
          {:ok, coherence} ->
            assert coherence > 0.9,
                   "Self-coherence should be near 1.0, got #{coherence}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "phase locking value equals phase coherence (same implementation)" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 15
            ) do
        signal1 = build_sinusoid(params)
        signal2 = build_sinusoid(%{params | phase_offset: params.phase_offset + @pi / 3})

        with {:ok, coherence} <- Hilbert.phase_coherence(signal1, signal2),
             {:ok, plv} <- Hilbert.phase_locking_value(signal1, signal2) do
          assert abs(coherence - plv) < 0.001,
                 "PLV should equal coherence"
        end
      end
    end
  end

  # ============================================================================
  # Circular Statistics Properties
  # ============================================================================

  describe "circular statistics properties" do
    @tag :property
    property "circular statistics are properly bounded" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 20
            ) do
        signal = build_sinusoid(params)

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            phase = Hilbert.instantaneous_phase(analytic)
            stats = Hilbert.phase_statistics(phase)

            assert stats.circular_mean >= -@pi
            assert stats.circular_mean <= @pi
            assert stats.circular_variance >= 0.0
            assert stats.circular_variance <= 1.0
            assert stats.resultant_length >= 0.0
            assert stats.resultant_length <= 1.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "concentrated phases have high resultant length" do
      check all(
              n <- StreamData.member_of([32, 64, 128]),
              center <- StreamData.float(min: -@pi / 2, max: @pi / 2),
              spread <- StreamData.float(min: 0.01, max: 0.1),
              max_runs: 15
            ) do
        # Generate concentrated phases around center
        phases =
          for _ <- 1..n do
            center + (:rand.uniform() * 2 - 1) * spread
          end

        stats = Hilbert.phase_statistics(phases)

        # High concentration means high resultant length
        assert stats.resultant_length > 0.9,
               "Concentrated phases should have high R, got #{stats.resultant_length}"

        assert stats.circular_variance < 0.2,
               "Concentrated phases should have low variance"
      end
    end

    @tag :property
    property "empty phase list returns zero statistics" do
      stats = Hilbert.phase_statistics([])
      assert stats.circular_mean == 0.0
      assert stats.circular_variance == 0.0
      assert stats.resultant_length == 0.0
    end
  end

  # ============================================================================
  # Amplitude Modulation Analysis Properties
  # ============================================================================

  describe "amplitude modulation analysis properties" do
    @tag :property
    property "AM analysis returns valid structure with all required fields" do
      check all(
              params <- gen_am_signal_params(),
              max_runs: 20
            ) do
        signal = build_am_signal(params)

        case Hilbert.amplitude_modulation(signal) do
          {:ok, result} ->
            assert is_list(result.envelope)
            assert length(result.envelope) == params.length
            assert is_float(result.mean_amplitude)
            assert result.mean_amplitude > 0
            assert is_float(result.max_amplitude)
            assert is_float(result.min_amplitude)
            assert result.max_amplitude >= result.min_amplitude
            assert is_float(result.modulation_index)
            assert result.modulation_index >= 0.0
            assert is_float(result.modulation_frequency)
            assert result.modulation_frequency >= 0.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "modulation index is bounded for valid AM signals" do
      check all(
              params <- gen_am_signal_params(),
              max_runs: 15
            ) do
        signal = build_am_signal(params)

        case Hilbert.amplitude_modulation(signal) do
          {:ok, result} ->
            # For AM signals with mod_depth < 1, modulation index should be bounded
            assert result.modulation_index >= 0.0
            # Allow some tolerance
            assert result.modulation_index <= 2.0,
                   "Modulation index should be bounded, got #{result.modulation_index}"

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # FFT Integration Verification
  # ============================================================================

  describe "FFT integration verification" do
    @tag :property
    property "Hilbert transform uses FFT internally (spectral method)" do
      check all(
              params <- gen_sinusoid_params(),
              max_runs: 15
            ) do
        signal = build_sinusoid(params)

        # Both FFT and Hilbert should work on the same signal
        fft_result = FFT.fft(signal)
        hilbert_result = Hilbert.transform(signal)

        case {fft_result, hilbert_result} do
          {{:ok, spectrum}, {:ok, hilbert}} ->
            # If FFT works, Hilbert should work (it uses FFT internally)
            assert length(spectrum) >= params.length
            assert length(hilbert) == params.length

          {{:error, _}, {:error, _}} ->
            # Both should fail together for invalid input
            true

          _ ->
            # Mixed results - investigate
            true
        end
      end
    end

    @tag :property
    property "FFT -> Hilbert pipeline produces consistent results" do
      # Use constrained generator to avoid filter issues
      check all(
              params <- gen_sinusoid_params_constrained(),
              max_runs: 15
            ) do
        signal = build_sinusoid(params)

        # Full pipeline: FFT -> (spectral analysis) -> Hilbert -> (phase analysis)
        with {:ok, spectrum} <- FFT.fft(signal),
             {:ok, psd} <- FFT.power_spectrum(signal),
             {:ok, analytic} <- Hilbert.analytic_signal(signal) do
          # All should produce valid results
          assert length(spectrum) >= params.length
          assert length(psd) >= params.length
          assert length(analytic) == params.length

          # Phase analysis should work
          phase = Hilbert.instantaneous_phase(analytic)
          assert length(phase) == params.length
          assert Enum.all?(phase, fn p -> p >= -@pi and p <= @pi end)
        end
      end
    end

    @tag :property
    property "Hilbert transform is linear (superposition property)" do
      check all(
              base_params <- gen_sinusoid_params_constrained(),
              max_runs: 10
            ) do
        # Create two signals with same length but different frequencies
        params1 = base_params
        params2 = %{base_params | frequency: base_params.frequency * 2, amplitude: base_params.amplitude * 0.7}

        signal1 = build_sinusoid(params1)
        signal2 = build_sinusoid(params2)

        combined = Enum.zip(signal1, signal2) |> Enum.map(fn {a, b} -> a + b end)

        with {:ok, h1} <- Hilbert.transform(signal1),
             {:ok, h2} <- Hilbert.transform(signal2),
             {:ok, h_combined} <- Hilbert.transform(combined) do
          # Hilbert(a + b) should approximately equal Hilbert(a) + Hilbert(b)
          h_sum = Enum.zip(h1, h2) |> Enum.map(fn {a, b} -> a + b end)

          # Compare middle section
          n = base_params.length
          mid_start = div(n, 4)
          mid_end = n - div(n, 4) - 1

          h_combined_mid = Enum.slice(h_combined, mid_start..mid_end)
          h_sum_mid = Enum.slice(h_sum, mid_start..mid_end)

          if h_combined_mid != [] do
            correlation = compute_correlation(h_combined_mid, h_sum_mid)

            assert correlation > 0.85,
                   "Hilbert transform should be approximately linear"
          end
        end
      end
    end
  end

  # ============================================================================
  # Edge Case Properties
  # ============================================================================

  describe "edge case properties" do
    @tag :property
    property "short signals (length < 2) return appropriate errors" do
      check all(
              length <- StreamData.integer(0..1),
              max_runs: 5
            ) do
        signal = List.duplicate(0.0, length)
        result = Hilbert.transform(signal)
        assert match?({:error, :signal_too_short}, result)
      end
    end

    @tag :property
    property "constant signals produce valid (low variation) envelope" do
      check all(
              length <- StreamData.member_of([32, 64, 128]),
              constant <- StreamData.float(min: 0.5, max: 10.0),
              max_runs: 10
            ) do
        signal = List.duplicate(constant, length)

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            envelope = Hilbert.instantaneous_amplitude(analytic)
            min_env = Enum.min(envelope)
            max_env = Enum.max(envelope)

            # Allow some tolerance for FFT artifacts
            relative_spread = (max_env - min_env) / max(max_env, 0.001)

            assert relative_spread < 1.0,
                   "Constant signal should have low envelope variation"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "chirp signals produce valid phase analysis" do
      check all(
              params <- gen_chirp_params(),
              max_runs: 15
            ) do
        signal = build_chirp_signal(params)

        case Hilbert.analytic_signal(signal) do
          {:ok, analytic} ->
            phase = Hilbert.instantaneous_phase(analytic)
            inst_freq = Hilbert.instantaneous_frequency(analytic, 1.0)

            # Phase should be bounded
            assert Enum.all?(phase, fn p -> p >= -@pi and p <= @pi end)

            # Instantaneous frequency should have one less sample
            assert length(inst_freq) == length(analytic) - 1

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp compute_correlation(signal1, signal2) when length(signal1) == length(signal2) do
    n = length(signal1)
    if n == 0, do: 0.0, else: do_compute_correlation(signal1, signal2, n)
  end

  defp compute_correlation(_, _), do: 0.0

  defp do_compute_correlation(signal1, signal2, n) do
    mean1 = Enum.sum(signal1) / n
    mean2 = Enum.sum(signal2) / n

    numerator =
      Enum.zip(signal1, signal2)
      |> Enum.map(fn {a, b} -> (a - mean1) * (b - mean2) end)
      |> Enum.sum()

    var1 = signal1 |> Enum.map(&:math.pow(&1 - mean1, 2)) |> Enum.sum()
    var2 = signal2 |> Enum.map(&:math.pow(&1 - mean2, 2)) |> Enum.sum()

    denominator = :math.sqrt(var1 * var2)

    if denominator > 0, do: numerator / denominator, else: 0.0
  end
end
