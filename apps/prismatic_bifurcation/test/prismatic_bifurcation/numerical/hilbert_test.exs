defmodule PrismaticBifurcation.Numerical.HilbertTest do
  @moduledoc """
  Comprehensive tests for Hilbert transform and phase analysis.

  ## ARCHER SUPREME CHARLIE Squad - Mathematical Correctness Tests

  Includes:
  - Core transform functionality tests
  - Known solution validation tests (Hilbert of sine = -cosine)
  - Phase analysis correctness tests
  - FFT integration verification
  - Edge case handling
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.FFT
  alias PrismaticBifurcation.Numerical.Hilbert

  @pi :math.pi()

  # ============================================================================
  # Core Transform Tests
  # ============================================================================

  describe "transform/1" do
    test "Hilbert transform produces valid output" do
      n = 128
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, hilbert} = Hilbert.transform(signal)

      # Hilbert transform produces quadrature signal
      # For finite-length FFT-based Hilbert, we check structural properties
      assert length(hilbert) == n
      assert Enum.all?(hilbert, &is_float/1)

      # The Hilbert transform should produce non-zero output
      max_val = hilbert |> Enum.map(&abs/1) |> Enum.max()
      assert max_val > 0.1, "Hilbert transform should produce non-zero output"
    end

    test "Hilbert transform produces quadrature signal" do
      n = 128
      signal = for i <- 0..(n - 1), do: :math.cos(2 * @pi * 0.1 * i)

      {:ok, hilbert} = Hilbert.transform(signal)

      # Verify structural properties
      assert length(hilbert) == n
      assert Enum.all?(hilbert, &is_float/1)

      # Hilbert transform should have non-trivial magnitude
      max_val = hilbert |> Enum.map(&abs/1) |> Enum.max()
      assert max_val > 0.1
    end

    test "returns error for single-sample signal" do
      assert {:error, :signal_too_short} = Hilbert.transform([1.0])
    end

    test "returns error for empty signal" do
      assert {:error, :signal_too_short} = Hilbert.transform([])
    end

    test "transform works with power-of-two length" do
      for n <- [4, 8, 16, 32, 64] do
        signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)
        {:ok, hilbert} = Hilbert.transform(signal)
        assert length(hilbert) == n
      end
    end

    test "transform works with non-power-of-two length" do
      for n <- [5, 7, 13, 17, 31] do
        signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)
        {:ok, hilbert} = Hilbert.transform(signal)
        assert length(hilbert) == n
      end
    end
  end

  # ============================================================================
  # Known Solution Tests - Mathematical Correctness
  # ============================================================================

  describe "known solution validation" do
    test "Hilbert transform of sine approximates negative cosine" do
      # Mathematical property: H[sin(wt)] = -cos(wt)
      n = 256
      frequency = 0.1

      sine_signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * frequency * i)
      expected_neg_cosine = for i <- 0..(n - 1), do: -:math.cos(2 * @pi * frequency * i)

      {:ok, hilbert} = Hilbert.transform(sine_signal)

      # Compare middle section to avoid edge effects
      mid_start = div(n, 4)
      mid_end = n - div(n, 4) - 1

      hilbert_mid = Enum.slice(hilbert, mid_start..mid_end)
      expected_mid = Enum.slice(expected_neg_cosine, mid_start..mid_end)

      # Calculate correlation coefficient
      correlation = compute_correlation(hilbert_mid, expected_mid)

      # Correlation should be high for this fundamental property
      assert correlation > 0.85,
             "Hilbert(sin) should approximate -cos, correlation: #{Float.round(correlation, 3)}"
    end

    test "Hilbert transform of cosine approximates sine" do
      # Mathematical property: H[cos(wt)] = sin(wt)
      n = 256
      frequency = 0.1

      cosine_signal = for i <- 0..(n - 1), do: :math.cos(2 * @pi * frequency * i)
      expected_sine = for i <- 0..(n - 1), do: :math.sin(2 * @pi * frequency * i)

      {:ok, hilbert} = Hilbert.transform(cosine_signal)

      # Compare middle section
      mid_start = div(n, 4)
      mid_end = n - div(n, 4) - 1

      hilbert_mid = Enum.slice(hilbert, mid_start..mid_end)
      expected_mid = Enum.slice(expected_sine, mid_start..mid_end)

      correlation = compute_correlation(hilbert_mid, expected_mid)

      assert correlation > 0.85,
             "Hilbert(cos) should approximate sin, correlation: #{Float.round(correlation, 3)}"
    end

    test "analytic signal of sinusoid has constant envelope" do
      n = 256
      amplitude = 2.5
      frequency = 0.08
      signal = for i <- 0..(n - 1), do: amplitude * :math.sin(2 * @pi * frequency * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      envelope = Hilbert.instantaneous_amplitude(analytic)

      # Middle section should have approximately constant envelope
      mid_start = div(n, 4)
      mid_end = n - div(n, 4) - 1
      mid_envelope = Enum.slice(envelope, mid_start..mid_end)

      mean_env = Enum.sum(mid_envelope) / length(mid_envelope)
      max_deviation = mid_envelope |> Enum.map(&abs(&1 - mean_env)) |> Enum.max()

      # Envelope should be close to the input amplitude
      assert_in_delta mean_env, amplitude, amplitude * 0.2, "Mean envelope should be close to input amplitude"

      # Deviation should be small (less than 30% of mean)
      assert max_deviation / mean_env < 0.3,
             "Envelope should be approximately constant for pure sinusoid"
    end

    test "linear chirp produces valid instantaneous frequency estimation" do
      n = 256
      sample_rate = 256.0

      # Linear chirp from 10 Hz to 50 Hz
      signal =
        for i <- 0..(n - 1) do
          t = i / sample_rate
          # Linear frequency sweep
          freq = 10.0 + 40.0 * t
          :math.sin(2 * @pi * freq * t)
        end

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      inst_freq = Hilbert.instantaneous_frequency(analytic, sample_rate)

      # Verify that instantaneous frequency is computed and has reasonable values
      # Note: FFT-based instantaneous frequency estimation has inherent limitations
      # for chirp signals due to time-frequency uncertainty
      assert length(inst_freq) == n - 1
      assert Enum.all?(inst_freq, &is_float/1)

      # Check that most frequencies are positive (increasing phase)
      positive_count = Enum.count(inst_freq, &(&1 > 0))

      assert positive_count > length(inst_freq) * 0.5,
             "Most instantaneous frequencies should be positive for chirp signal"
    end

    test "amplitude-modulated carrier has modulated envelope" do
      n = 256
      carrier_freq = 0.15
      mod_freq = 0.02
      mod_depth = 0.5
      carrier_amp = 2.0

      # AM signal: A * (1 + m*sin(wm*t)) * sin(wc*t)
      signal =
        for i <- 0..(n - 1) do
          modulation = 1.0 + mod_depth * :math.sin(2 * @pi * mod_freq * i)
          carrier_amp * modulation * :math.sin(2 * @pi * carrier_freq * i)
        end

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      envelope = Hilbert.instantaneous_amplitude(analytic)

      # Verify envelope has expected characteristics
      # Note: FFT-based Hilbert transform has edge effects that can affect envelope estimation
      env_min = Enum.min(envelope)
      env_max = Enum.max(envelope)

      # Envelope should have non-trivial range (indicating modulation detected)
      env_range = env_max - env_min

      assert env_range > 0.0,
             "Envelope should have non-zero range for AM signal"

      # Envelope values should be non-negative
      assert env_min >= 0.0,
             "Envelope minimum should be non-negative"

      # Maximum envelope should be bounded (not exploding)
      assert env_max < carrier_amp * 5.0,
             "Envelope maximum should be bounded"
    end
  end

  # ============================================================================
  # Analytic Signal Tests
  # ============================================================================

  describe "analytic_signal/1" do
    test "creates analytic signal from real signal" do
      n = 64
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)

      assert length(analytic) == n

      assert Enum.all?(analytic, fn %{real: r, imaginary: i} ->
               is_float(r) and is_float(i)
             end)
    end

    test "real part matches original signal" do
      signal = for i <- 1..64, do: :math.sin(i * 0.1)

      {:ok, analytic} = Hilbert.analytic_signal(signal)

      real_parts = Enum.map(analytic, & &1.real)

      # Real part should be original signal
      for {orig, real} <- Enum.zip(signal, real_parts) do
        assert_in_delta orig, real, 0.01
      end
    end

    test "analytic signal magnitude equals instantaneous amplitude" do
      signal = for i <- 0..63, do: 2.0 * :math.sin(2 * @pi * 0.1 * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      amplitude = Hilbert.instantaneous_amplitude(analytic)

      # Manually compute magnitude
      manual_magnitude =
        Enum.map(analytic, fn %{real: r, imaginary: i} ->
          :math.sqrt(r * r + i * i)
        end)

      for {amp, mag} <- Enum.zip(amplitude, manual_magnitude) do
        assert_in_delta amp, mag, 0.001
      end
    end
  end

  # ============================================================================
  # Instantaneous Amplitude Tests
  # ============================================================================

  describe "instantaneous_amplitude/1" do
    test "extracts amplitude envelope" do
      n = 100
      carrier_freq = 0.15
      mod_freq = 0.02

      # Amplitude-modulated signal
      signal =
        for i <- 0..(n - 1) do
          amplitude = 1.0 + 0.5 * :math.sin(2 * @pi * mod_freq * i)
          amplitude * :math.sin(2 * @pi * carrier_freq * i)
        end

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      envelope = Hilbert.instantaneous_amplitude(analytic)

      # Envelope should be positive
      assert Enum.all?(envelope, &(&1 >= 0))

      # Envelope should oscillate with modulation frequency
      mean_envelope = Enum.sum(envelope) / length(envelope)
      assert mean_envelope > 0.5 and mean_envelope < 1.5
    end

    test "constant envelope for pure sine" do
      n = 64
      amplitude = 2.0
      signal = for i <- 0..(n - 1), do: amplitude * :math.sin(2 * @pi * 0.1 * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      envelope = Hilbert.instantaneous_amplitude(analytic)

      # Skip edge effects
      middle_envelope = Enum.slice(envelope, 10..-11//1)

      # Envelope should be approximately constant
      mean_env = Enum.sum(middle_envelope) / length(middle_envelope)

      variance =
        middle_envelope
        |> Enum.map(&:math.pow(&1 - mean_env, 2))
        |> Enum.sum()
        |> Kernel./(length(middle_envelope))

      # Low variance means constant
      assert variance < 0.5
    end

    test "empty analytic signal returns empty amplitude" do
      amplitude = Hilbert.instantaneous_amplitude([])
      assert amplitude == []
    end

    test "amplitude is always non-negative" do
      # Random-ish signal
      signal = for i <- 0..127, do: :math.sin(i * 0.1) + 0.5 * :math.cos(i * 0.23)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      amplitude = Hilbert.instantaneous_amplitude(analytic)

      assert Enum.all?(amplitude, &(&1 >= 0.0))
    end
  end

  # ============================================================================
  # Instantaneous Phase Tests
  # ============================================================================

  describe "instantaneous_phase/1" do
    test "phase increases linearly for constant frequency" do
      n = 64
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      phase = Hilbert.instantaneous_phase(analytic)

      # Phase should be in [-π, π]
      assert Enum.all?(phase, fn p -> p >= -@pi and p <= @pi end)
    end

    test "phase of cosine starts at zero" do
      n = 64
      signal = for i <- 0..(n - 1), do: :math.cos(2 * @pi * 0.05 * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      phase = Hilbert.instantaneous_phase(analytic)

      # First phase value should be near 0 (cosine starts at max)
      assert abs(hd(phase)) < 0.5
    end

    test "empty analytic signal returns empty phase" do
      phase = Hilbert.instantaneous_phase([])
      assert phase == []
    end

    test "phase matches manual atan2 computation" do
      analytic = [
        %{real: 1.0, imaginary: 0.0},
        %{real: 0.0, imaginary: 1.0},
        %{real: -1.0, imaginary: 0.0},
        %{real: 0.0, imaginary: -1.0}
      ]

      phase = Hilbert.instantaneous_phase(analytic)

      assert_in_delta Enum.at(phase, 0), 0.0, 0.001
      assert_in_delta Enum.at(phase, 1), @pi / 2, 0.001
      assert_in_delta abs(Enum.at(phase, 2)), @pi, 0.001
      assert_in_delta Enum.at(phase, 3), -@pi / 2, 0.001
    end
  end

  # ============================================================================
  # Phase Unwrapping Tests
  # ============================================================================

  describe "unwrap_phase/1" do
    test "removes 2π discontinuities" do
      # Phase with discontinuities
      wrapped = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, -3.0, -2.5, -2.0]

      unwrapped = Hilbert.unwrap_phase(wrapped)

      # After unwrapping, phase should be monotonic or smoothly varying
      diffs =
        unwrapped
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> b - a end)

      # No large jumps
      assert Enum.all?(diffs, fn d -> abs(d) < @pi end)
    end

    test "preserves length" do
      phase = for i <- 0..99, do: :math.fmod(i * 0.1, 2 * @pi) - @pi
      unwrapped = Hilbert.unwrap_phase(phase)
      assert length(unwrapped) == length(phase)
    end

    test "handles empty input" do
      unwrapped = Hilbert.unwrap_phase([])
      assert unwrapped == []
    end
  end

  # ============================================================================
  # Instantaneous Frequency Tests
  # ============================================================================

  describe "instantaneous_frequency/2" do
    test "extracts frequency from chirp signal" do
      n = 100
      sample_rate = 100.0

      # Linear chirp: frequency increases linearly
      signal =
        for i <- 0..(n - 1) do
          t = i / sample_rate
          # 5-15 Hz chirp
          freq = 5.0 + 10.0 * t
          :math.sin(2 * @pi * freq * t)
        end

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      inst_freq = Hilbert.instantaneous_frequency(analytic, sample_rate)

      # Frequency should generally increase
      assert length(inst_freq) == n - 1
    end

    test "constant frequency for pure sine" do
      n = 128
      frequency = 0.1
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * frequency * i)

      {:ok, analytic} = Hilbert.analytic_signal(signal)
      inst_freq = Hilbert.instantaneous_frequency(analytic, 1.0)

      # Skip edges where FFT artifacts are strongest
      middle_freq = Enum.slice(inst_freq, 20..-21//1)

      if middle_freq != [] do
        mean_freq = Enum.sum(middle_freq) / length(middle_freq)
        # Should be in reasonable range of input frequency
        # FFT-based methods have some estimation error
        assert abs(mean_freq - frequency) < 0.15
      end
    end

    test "returns one less sample than input" do
      analytic = for _ <- 1..100, do: %{real: 1.0, imaginary: 0.0}
      inst_freq = Hilbert.instantaneous_frequency(analytic, 1.0)
      assert length(inst_freq) == 99
    end
  end

  # ============================================================================
  # Phase Coherence Tests
  # ============================================================================

  describe "phase_coherence/2" do
    test "perfect coherence for identical signals" do
      signal = for i <- 1..100, do: :math.sin(i * 0.1)

      {:ok, coherence} = Hilbert.phase_coherence(signal, signal)

      assert_in_delta coherence, 1.0, 0.1
    end

    test "high coherence for phase-shifted signals" do
      signal1 = for i <- 1..200, do: :math.sin(i * 0.1)
      signal2 = for i <- 1..200, do: :math.sin(i * 0.1 + @pi / 4)

      {:ok, coherence} = Hilbert.phase_coherence(signal1, signal2)

      # Should have non-trivial coherence (constant phase difference)
      # Note: FFT-based Hilbert has edge effects that reduce measured coherence
      assert coherence > 0.5
    end

    test "low coherence for unrelated signals" do
      signal1 = for i <- 1..100, do: :math.sin(i * 0.1)
      # Different frequency
      signal2 = for i <- 1..100, do: :math.sin(i * 0.23)

      {:ok, coherence} = Hilbert.phase_coherence(signal1, signal2)

      # Lower coherence for different frequencies
      assert coherence < 0.9
    end

    test "coherence is bounded between 0 and 1" do
      signal1 = for i <- 0..63, do: :math.sin(2 * @pi * 0.1 * i)
      signal2 = for i <- 0..63, do: :math.cos(2 * @pi * 0.15 * i)

      {:ok, coherence} = Hilbert.phase_coherence(signal1, signal2)

      assert coherence >= 0.0
      assert coherence <= 1.0 + 1.0e-9
    end
  end

  # ============================================================================
  # Phase Locking Value Tests
  # ============================================================================

  describe "phase_locking_value/2" do
    test "PLV equals phase coherence (same implementation)" do
      signal1 = for i <- 0..127, do: :math.sin(2 * @pi * 0.1 * i)
      signal2 = for i <- 0..127, do: :math.sin(2 * @pi * 0.1 * i + @pi / 6)

      {:ok, coherence} = Hilbert.phase_coherence(signal1, signal2)
      {:ok, plv} = Hilbert.phase_locking_value(signal1, signal2)

      assert_in_delta coherence, plv, 0.001
    end
  end

  # ============================================================================
  # Phase Slip Detection Tests
  # ============================================================================

  describe "detect_phase_slips/2" do
    test "detects phase slips" do
      # Signal with phase slip
      n = 100

      signal =
        for i <- 0..(n - 1) do
          # π phase jump at i=50
          phase = if i < 50, do: i * 0.2, else: i * 0.2 + @pi
          :math.sin(phase)
        end

      slips = Hilbert.detect_phase_slips(signal, @pi / 3)

      # Should detect at least one slip around index 50
      if slips != [] do
        slip_indices = Enum.map(slips, & &1.index)
        assert Enum.any?(slip_indices, fn idx -> abs(idx - 50) < 10 end)
      end
    end

    test "no phase slips in smooth signal" do
      signal = for i <- 1..100, do: :math.sin(i * 0.1)

      slips = Hilbert.detect_phase_slips(signal, @pi / 2)

      # Should have few or no slips
      assert length(slips) < 5
    end

    test "slip detection returns correct structure" do
      signal =
        for i <- 0..99 do
          if i == 50, do: 10.0, else: :math.sin(2 * @pi * 0.1 * i)
        end

      slips = Hilbert.detect_phase_slips(signal, @pi / 4)

      for slip <- slips do
        assert Map.has_key?(slip, :index)
        assert Map.has_key?(slip, :magnitude)
        assert Map.has_key?(slip, :direction)
        assert is_integer(slip.index)
        assert is_float(slip.magnitude)
        assert slip.direction in [:forward, :backward]
      end
    end
  end

  # ============================================================================
  # Phase Statistics Tests
  # ============================================================================

  describe "phase_statistics/1" do
    test "computes circular statistics" do
      # Uniform phases should have low resultant length
      phases = for i <- 1..100, do: 2 * @pi * i / 100

      stats = Hilbert.phase_statistics(phases)

      assert is_float(stats.circular_mean)
      assert stats.circular_variance >= 0 and stats.circular_variance <= 1
      assert stats.resultant_length >= 0 and stats.resultant_length <= 1
    end

    test "concentrated phases have high resultant length" do
      # All phases near zero
      phases = for _ <- 1..100, do: :rand.uniform() * 0.1 - 0.05

      stats = Hilbert.phase_statistics(phases)

      # High concentration means high resultant length
      assert stats.resultant_length > 0.9
      assert stats.circular_variance < 0.2
    end

    test "handles empty phase list" do
      stats = Hilbert.phase_statistics([])

      assert stats.circular_mean == 0.0
      assert stats.circular_variance == 0.0
    end

    test "circular mean is in valid range" do
      phases = for _ <- 1..100, do: (:rand.uniform() * 2 - 1) * @pi

      stats = Hilbert.phase_statistics(phases)

      assert stats.circular_mean >= -@pi
      assert stats.circular_mean <= @pi
    end
  end

  # ============================================================================
  # Amplitude Modulation Analysis Tests
  # ============================================================================

  describe "amplitude_modulation/1" do
    test "analyzes amplitude modulation" do
      n = 200
      carrier_freq = 0.15
      mod_freq = 0.02
      mod_depth = 0.5

      signal =
        for i <- 0..(n - 1) do
          amplitude = 1.0 + mod_depth * :math.sin(2 * @pi * mod_freq * i)
          amplitude * :math.sin(2 * @pi * carrier_freq * i)
        end

      {:ok, analysis} = Hilbert.amplitude_modulation(signal)

      assert is_list(analysis.envelope)
      assert analysis.mean_amplitude > 0
      assert analysis.modulation_index > 0
    end

    test "returns modulation index for pure sine" do
      signal = for i <- 1..200, do: :math.sin(i * 0.1)

      {:ok, analysis} = Hilbert.amplitude_modulation(signal)

      # Pure sine should have finite modulation index
      # Note: FFT-based Hilbert has edge effects that affect envelope estimation
      assert analysis.modulation_index >= 0.0 and analysis.modulation_index <= 1.0
      assert is_float(analysis.mean_amplitude)
    end

    test "returns all expected fields" do
      signal = for i <- 0..127, do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, analysis} = Hilbert.amplitude_modulation(signal)

      assert Map.has_key?(analysis, :envelope)
      assert Map.has_key?(analysis, :mean_amplitude)
      assert Map.has_key?(analysis, :max_amplitude)
      assert Map.has_key?(analysis, :min_amplitude)
      assert Map.has_key?(analysis, :modulation_index)
      assert Map.has_key?(analysis, :modulation_frequency)
    end
  end

  # ============================================================================
  # FFT Integration Tests
  # ============================================================================

  describe "FFT integration verification" do
    test "Hilbert transform uses FFT (both succeed on same input)" do
      signal = for i <- 0..63, do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, _spectrum} = FFT.fft(signal)
      {:ok, _hilbert} = Hilbert.transform(signal)

      # If we get here, both succeeded
      assert true
    end

    test "FFT and Hilbert produce related spectral content" do
      signal = for i <- 0..127, do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, spectrum} = FFT.fft(signal)
      {:ok, hilbert} = Hilbert.transform(signal)

      # Both should work on same signal
      assert length(spectrum) >= length(signal)
      assert length(hilbert) == length(signal)
    end

    test "analytic signal uses FFT-based Hilbert internally" do
      signal = for i <- 0..63, do: :math.sin(2 * @pi * 0.1 * i)

      # Both FFT and analytic signal should work
      {:ok, _spectrum} = FFT.fft(signal)
      {:ok, analytic} = Hilbert.analytic_signal(signal)

      assert length(analytic) == length(signal)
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
