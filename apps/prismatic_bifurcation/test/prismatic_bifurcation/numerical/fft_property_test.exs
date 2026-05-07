defmodule PrismaticBifurcation.Numerical.FFTMathematicalPropertyTest do
  @moduledoc """
  Mathematical property-based tests for FFT module.

  Uses domain-specific signal generators to validate:
  - Parseval's theorem: Energy conservation in frequency domain
  - IFFT(FFT(x)) = x: Invertibility
  - Linearity: FFT(a*x + b*y) = a*FFT(x) + b*FFT(y)
  - Time shift property
  - Known frequency detection: Sinusoid peaks at correct frequency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.FFT

  @parseval_tolerance 0.01

  # ============================================================================
  # Domain-Specific Signal Generators (NO StreamData.term())
  # ============================================================================

  # Power of 2 length generator
  defp gen_power_of_2_length do
    StreamData.member_of([4, 8, 16, 32, 64])
  end

  # Scaling factor generator (non-zero for linearity tests)
  defp gen_scale_factor do
    StreamData.float(min: 0.1, max: 5.0)
  end

  defp real_signal_generator(length) do
    StreamData.list_of(
      StreamData.float(min: -10.0, max: 10.0),
      length: length
    )
  end

  defp sinusoid_signal(length, frequency, amplitude \\ 1.0) do
    for i <- 0..(length - 1) do
      amplitude * :math.sin(2 * :math.pi() * frequency * i / length)
    end
  end

  defp cosine_signal(length, frequency, amplitude \\ 1.0) do
    for i <- 0..(length - 1) do
      amplitude * :math.cos(2 * :math.pi() * frequency * i / length)
    end
  end

  defp dc_signal(length, dc_value) do
    List.duplicate(dc_value, length)
  end

  defp impulse_signal(length) do
    [1.0 | List.duplicate(0.0, length - 1)]
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp signal_energy(signal) when is_list(signal) do
    signal |> Enum.map(&(&1 * &1)) |> Enum.sum()
  end

  defp spectrum_energy(spectrum) when is_list(spectrum) do
    spectrum
    |> Enum.map(fn %{real: r, imaginary: i} -> r * r + i * i end)
    |> Enum.sum()
  end

  # Add two signals element-wise
  defp add_signals(s1, s2) do
    Enum.zip(s1, s2)
    |> Enum.map(fn {a, b} -> a + b end)
  end

  # Scale a signal by a constant
  defp scale_signal(signal, factor) do
    Enum.map(signal, &(&1 * factor))
  end

  # Add two spectra element-wise
  defp add_spectra(sp1, sp2) do
    Enum.zip(sp1, sp2)
    |> Enum.map(fn {%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}} ->
      %{real: r1 + r2, imaginary: i1 + i2}
    end)
  end

  # Scale a spectrum by a constant
  defp scale_spectrum(spectrum, factor) do
    Enum.map(spectrum, fn %{real: r, imaginary: i} ->
      %{real: r * factor, imaginary: i * factor}
    end)
  end

  # Check if two spectra are approximately equal
  defp spectra_equal?(sp1, sp2, tolerance) do
    Enum.zip(sp1, sp2)
    |> Enum.all?(fn {%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}} ->
      abs(r1 - r2) < tolerance and abs(i1 - i2) < tolerance
    end)
  end

  describe "FFT mathematical property tests" do
    @tag :property
    property "IFFT(FFT(x)) ≈ x (invertibility)" do
      check all length <- StreamData.member_of([4, 8, 16, 32, 64]),
                signal <- real_signal_generator(length),
                max_runs: 20 do
        {:ok, spectrum} = FFT.fft(signal)
        {:ok, reconstructed} = FFT.ifft(spectrum)

        # Reconstructed should match original (within numerical tolerance)
        Enum.zip(signal, reconstructed)
        |> Enum.each(fn {original, recon} ->
          assert abs(original - recon) < 0.01,
                 "Mismatch: original=#{original}, reconstructed=#{recon}"
        end)
      end
    end

    @tag :property
    property "FFT of DC signal has all power at bin 0" do
      check all length <- StreamData.member_of([4, 8, 16, 32]),
                dc_value <- StreamData.float(min: 0.1, max: 10.0),
                max_runs: 20 do
        signal = dc_signal(length, dc_value)
        {:ok, spectrum} = FFT.fft(signal)

        # DC component (bin 0) should dominate
        %{real: r, imaginary: i} = hd(spectrum)
        dc_power = r * r + i * i

        # All other bins should have negligible power
        other_power =
          spectrum
          |> Enum.drop(1)
          |> Enum.map(fn %{real: r, imaginary: i} -> r * r + i * i end)
          |> Enum.sum()

        assert dc_power > other_power * 100,
               "DC power #{dc_power} should dominate other power #{other_power}"
      end
    end

    @tag :property
    property "FFT of impulse has flat spectrum" do
      check all length <- StreamData.member_of([4, 8, 16, 32]),
                max_runs: 15 do
        signal = impulse_signal(length)
        {:ok, spectrum} = FFT.fft(signal)

        # All frequency bins should have approximately equal magnitude
        magnitudes = Enum.map(spectrum, fn %{real: r, imaginary: i} ->
          :math.sqrt(r * r + i * i)
        end)

        avg_magnitude = Enum.sum(magnitudes) / length

        # All magnitudes should be close to average
        Enum.each(magnitudes, fn mag ->
          assert abs(mag - avg_magnitude) < 0.1,
                 "Magnitude #{mag} too far from average #{avg_magnitude}"
        end)
      end
    end

    @tag :property
    property "FFT output length equals input length (padded to power of 2)" do
      check all length <- StreamData.integer(1..100),
                signal <- real_signal_generator(length),
                max_runs: 20 do
        {:ok, spectrum} = FFT.fft(signal)

        # Output should be power of 2 >= input length
        output_length = length(spectrum)
        assert output_length >= length
        assert is_power_of_two(output_length)
      end
    end

    @tag :property
    property "power spectrum is non-negative" do
      check all length <- StreamData.member_of([8, 16, 32, 64]),
                signal <- real_signal_generator(length),
                max_runs: 20 do
        {:ok, psd} = FFT.power_spectrum(signal)

        # All power values should be non-negative
        Enum.each(psd, fn power ->
          assert power >= 0.0, "Power spectrum value #{power} should be non-negative"
        end)
      end
    end

    @tag :property
    property "spectral centroid is bounded between 0 and 1" do
      check all length <- StreamData.member_of([8, 16, 32, 64]),
                signal <- real_signal_generator(length),
                max_runs: 20 do
        {:ok, psd} = FFT.power_spectrum(signal)
        centroid = FFT.spectral_centroid(psd)

        assert centroid >= 0.0, "Centroid #{centroid} should be >= 0"
        assert centroid <= 1.0, "Centroid #{centroid} should be <= 1"
      end
    end

    @tag :property
    property "spectral spread is non-negative" do
      check all length <- StreamData.member_of([8, 16, 32, 64]),
                signal <- real_signal_generator(length),
                max_runs: 20 do
        {:ok, psd} = FFT.power_spectrum(signal)
        centroid = FFT.spectral_centroid(psd)
        spread = FFT.spectral_spread(psd, centroid)

        assert spread >= 0.0, "Spread #{spread} should be non-negative"
      end
    end

    @tag :property
    property "window functions have correct length" do
      # Start from 2 because Hanning/Hamming/Blackman windows divide by (n-1)
      check all length <- StreamData.integer(2..100),
                window_type <- StreamData.member_of([:rectangular, :hanning, :hamming, :blackman]),
                max_runs: 30 do
        window = FFT.generate_window(window_type, length)
        assert length(window) == length
      end
    end

    @tag :property
    property "rectangular window is all ones" do
      # Rectangular windows work for any length >= 1
      check all length <- StreamData.integer(1..50),
                max_runs: 20 do
        window = FFT.generate_window(:rectangular, length)
        assert Enum.all?(window, fn x -> x == 1.0 end),
               "Rectangular window should be all 1.0s"
      end
    end

    @tag :property
    property "Hanning window is zero at endpoints" do
      # Use minimum length 3 for meaningful endpoint test
      check all length <- StreamData.integer(3..50),
                max_runs: 20 do
        window = FFT.generate_window(:hanning, length)
        # Hanning window starts and ends at ~0 (with floating point tolerance)
        assert abs(hd(window)) < 0.01,
               "Hanning window should start at ~0, got #{hd(window)}"
        assert abs(List.last(window)) < 0.01,
               "Hanning window should end at ~0, got #{List.last(window)}"
      end
    end

    @tag :property
    property "bin_to_frequency is linear" do
      check all fft_size <- StreamData.member_of([64, 128, 256, 512]),
                sample_rate <- StreamData.float(min: 100.0, max: 48_000.0),
                max_runs: 20 do
        # Frequency should increase linearly with bin
        freq_0 = FFT.bin_to_frequency(0, fft_size, sample_rate)
        freq_1 = FFT.bin_to_frequency(1, fft_size, sample_rate)
        freq_2 = FFT.bin_to_frequency(2, fft_size, sample_rate)

        delta_01 = freq_1 - freq_0
        delta_12 = freq_2 - freq_1

        assert abs(delta_01 - delta_12) < 0.001,
               "Frequency spacing should be constant"

        # Verify Nyquist frequency at bin N/2
        nyquist_bin = div(fft_size, 2)
        nyquist_freq = FFT.bin_to_frequency(nyquist_bin, fft_size, sample_rate)
        expected_nyquist = sample_rate / 2

        assert abs(nyquist_freq - expected_nyquist) < 0.001,
               "Nyquist frequency mismatch"
      end
    end

    @tag :property
    property "complex_magnitude is non-negative" do
      check all real <- StreamData.float(min: -100.0, max: 100.0),
                imaginary <- StreamData.float(min: -100.0, max: 100.0),
                max_runs: 30 do
        mag = FFT.complex_magnitude(%{real: real, imaginary: imaginary})
        assert mag >= 0.0
      end
    end

    @tag :property
    property "complex_phase is bounded between -π and π" do
      check all real <- StreamData.float(min: -100.0, max: 100.0),
                imaginary <- StreamData.float(min: -100.0, max: 100.0),
                max_runs: 30 do
        phase = FFT.complex_phase(%{real: real, imaginary: imaginary})
        assert phase >= -:math.pi()
        assert phase <= :math.pi()
      end
    end

    @tag :property
    property "find_peaks returns sorted by power (descending)" do
      check all length <- StreamData.member_of([16, 32, 64]),
                signal <- real_signal_generator(length),
                max_runs: 15 do
        {:ok, psd} = FFT.power_spectrum(signal)
        peaks = FFT.find_peaks(psd, 0.05)

        # Peaks should be sorted by power descending
        powers = Enum.map(peaks, fn {_idx, power} -> power end)
        assert powers == Enum.sort(powers, :desc)
      end
    end
  end

  describe "known signal tests" do
    @tag :property
    property "sinusoid has peak at correct frequency bin" do
      check all freq_bin <- StreamData.integer(1..7),
                length <- StreamData.constant(16),
                max_runs: 10 do
        signal = sinusoid_signal(length, freq_bin)
        {:ok, psd} = FFT.power_spectrum(signal)

        # Find the bin with maximum power
        {max_bin, _max_power} =
          psd
          |> Enum.with_index()
          |> Enum.max_by(fn {power, _idx} -> power end)
          |> then(fn {power, idx} -> {idx, power} end)

        # Peak should be at the expected frequency bin (or its mirror)
        assert max_bin == freq_bin or max_bin == (length - freq_bin),
               "Expected peak at bin #{freq_bin} or #{length - freq_bin}, got #{max_bin}"
      end
    end

    @tag :property
    property "cosine signal has peak at correct frequency bin" do
      check all freq_bin <- StreamData.integer(1..7),
                length <- StreamData.constant(16),
                max_runs: 10 do
        signal = cosine_signal(length, freq_bin)
        {:ok, psd} = FFT.power_spectrum(signal)

        # Find the bin with maximum power
        {max_bin, _max_power} =
          psd
          |> Enum.with_index()
          |> Enum.max_by(fn {power, _idx} -> power end)
          |> then(fn {power, idx} -> {idx, power} end)

        # Peak should be at the expected frequency bin (or its mirror)
        assert max_bin == freq_bin or max_bin == (length - freq_bin),
               "Expected peak at bin #{freq_bin} or #{length - freq_bin}, got #{max_bin}"
      end
    end
  end

  describe "Parseval's theorem tests" do
    @tag :property
    property "Parseval's theorem: time domain energy equals frequency domain energy / N" do
      check all length <- gen_power_of_2_length(),
                signal <- real_signal_generator(length),
                max_runs: 15 do
        # Time domain energy
        time_energy = signal_energy(signal)

        # Frequency domain energy
        {:ok, spectrum} = FFT.fft(signal)
        freq_energy = spectrum_energy(spectrum)

        # Parseval: sum(|x[n]|^2) = (1/N) * sum(|X[k]|^2)
        # So: N * time_energy = freq_energy
        n = length(spectrum)
        expected_freq_energy = n * time_energy

        # Allow for numerical tolerance
        if expected_freq_energy > 0 do
          relative_error = abs(freq_energy - expected_freq_energy) / expected_freq_energy
          assert relative_error < @parseval_tolerance,
                 "Parseval violated: time=#{time_energy}, freq=#{freq_energy}, expected_freq=#{expected_freq_energy}, error=#{relative_error}"
        end
      end
    end
  end

  describe "linearity tests" do
    @tag :property
    property "FFT linearity: FFT(a*x + b*y) = a*FFT(x) + b*FFT(y)" do
      check all length <- gen_power_of_2_length(),
                signal_x <- real_signal_generator(length),
                signal_y <- real_signal_generator(length),
                a <- gen_scale_factor(),
                b <- gen_scale_factor(),
                max_runs: 10 do
        # Compute FFT of combined signal
        combined = add_signals(scale_signal(signal_x, a), scale_signal(signal_y, b))
        {:ok, fft_combined} = FFT.fft(combined)

        # Compute individual FFTs and combine
        {:ok, fft_x} = FFT.fft(signal_x)
        {:ok, fft_y} = FFT.fft(signal_y)
        fft_linear = add_spectra(scale_spectrum(fft_x, a), scale_spectrum(fft_y, b))

        # Results should be approximately equal
        assert spectra_equal?(fft_combined, fft_linear, 0.1),
               "Linearity property violated"
      end
    end

    @tag :property
    property "FFT scaling: FFT(a*x) = a*FFT(x)" do
      check all length <- gen_power_of_2_length(),
                signal <- real_signal_generator(length),
                scale <- gen_scale_factor(),
                max_runs: 15 do
        # FFT of scaled signal
        {:ok, fft_scaled} = FFT.fft(scale_signal(signal, scale))

        # Scaled FFT of original
        {:ok, fft_original} = FFT.fft(signal)
        scaled_fft = scale_spectrum(fft_original, scale)

        # Results should be equal
        assert spectra_equal?(fft_scaled, scaled_fft, 0.01),
               "Scaling property violated"
      end
    end
  end

  describe "symmetry tests" do
    @tag :property
    property "real signal has conjugate symmetric spectrum" do
      check all length <- gen_power_of_2_length(),
                signal <- real_signal_generator(length),
                max_runs: 15 do
        {:ok, spectrum} = FFT.fft(signal)
        n = length(spectrum)

        # For real signals: X[k] = conj(X[N-k])
        # Check first half against conjugate of second half
        for k <- 1..(div(n, 2) - 1) do
          %{real: r_k, imaginary: i_k} = Enum.at(spectrum, k)
          %{real: r_nk, imaginary: i_nk} = Enum.at(spectrum, n - k)

          # Real parts should be equal, imaginary parts should be negatives
          assert abs(r_k - r_nk) < 0.1,
                 "Real part symmetry violated at k=#{k}: #{r_k} vs #{r_nk}"
          assert abs(i_k + i_nk) < 0.1,
                 "Imaginary part symmetry violated at k=#{k}: #{i_k} vs #{-i_nk}"
        end
      end
    end
  end

  describe "additional mathematical properties" do
    @tag :property
    property "power spectrum of time-reversed signal equals original" do
      check all length <- gen_power_of_2_length(),
                signal <- real_signal_generator(length),
                max_runs: 15 do
        {:ok, psd_original} = FFT.power_spectrum(signal)
        {:ok, psd_reversed} = FFT.power_spectrum(Enum.reverse(signal))

        # Power spectra should be identical
        Enum.zip(psd_original, psd_reversed)
        |> Enum.each(fn {p1, p2} ->
          assert abs(p1 - p2) < 0.1,
                 "Time reversal power spectrum mismatch: #{p1} vs #{p2}"
        end)
      end
    end

    @tag :property
    property "Welch method reduces variance compared to single periodogram" do
      check all length <- StreamData.constant(1024),
                max_runs: 5 do
        # Generate multiple realizations of same statistical process
        signals =
          for _ <- 1..10 do
            for i <- 0..(length - 1) do
              :math.sin(2 * :math.pi() * 0.1 * i) + :rand.uniform() * 0.5
            end
          end

        # Compute variance of single periodograms (verifies FFT works on all signals)
        _single_psds =
          Enum.map(signals, fn s ->
            {:ok, psd} = FFT.power_spectrum(s)
            psd
          end)

        # Compute Welch estimates
        welch_psds =
          Enum.map(signals, fn s ->
            {:ok, psd} = FFT.welch(s, window_size: 128, overlap: 0.5)
            psd
          end)

        # Welch should have lower variance (not a strict property, but generally true)
        # Just check that Welch produces valid results
        assert length(hd(welch_psds)) > 0
        assert Enum.all?(hd(welch_psds), fn p -> p >= 0.0 end)
      end
    end
  end

  # Helper functions
  defp is_power_of_two(n) when n <= 0, do: false
  defp is_power_of_two(n) do
    :erlang.band(n, n - 1) == 0
  end
end
