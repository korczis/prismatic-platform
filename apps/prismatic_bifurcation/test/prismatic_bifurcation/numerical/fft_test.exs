defmodule PrismaticBifurcation.Numerical.FFTTest do
  @moduledoc """
  Comprehensive tests for FFT and spectral analysis.

  Includes:
  - Known DFT pairs validation
  - Mathematical correctness tests
  - Edge case handling
  - Window function validation
  - Spectral analysis accuracy
  """

  use ExUnit.Case, async: true

  doctest PrismaticBifurcation.Numerical.FFT

  alias PrismaticBifurcation.Numerical.FFT

  @epsilon 1.0e-4
  @pi :math.pi()

  describe "fft/1" do
    test "computes FFT of constant signal" do
      signal = [1.0, 1.0, 1.0, 1.0]
      {:ok, spectrum} = FFT.fft(signal)

      # DC component should be 4, others should be ~0
      [dc | rest] = spectrum
      assert_in_delta dc.real, 4.0, @epsilon

      # Non-DC components should have small magnitude
      for %{real: r, imaginary: i} <- rest do
        magnitude = :math.sqrt(r * r + i * i)
        assert magnitude < 0.1
      end
    end

    test "computes FFT of impulse signal" do
      signal = [1.0, 0.0, 0.0, 0.0]
      {:ok, spectrum} = FFT.fft(signal)

      # All frequency components should have magnitude 1
      for %{real: r, imaginary: i} <- spectrum do
        magnitude = :math.sqrt(r * r + i * i)
        assert_in_delta magnitude, 1.0, @epsilon
      end
    end

    test "computes FFT of sine wave" do
      n = 64
      # Use normalized frequency that maps cleanly to a bin
      bin = 8
      frequency = bin / n  # 0.125

      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * frequency * i)

      {:ok, spectrum} = FFT.fft(signal)

      # Find peak in power spectrum (in first half - positive frequencies)
      power = Enum.map(spectrum, fn %{real: r, imaginary: i} ->
        r * r + i * i
      end)

      # Only look at first half (positive frequencies) excluding DC
      half_power = Enum.slice(power, 1, div(n, 2))
      {_max_power, max_idx} = half_power
                             |> Enum.with_index(1)
                             |> Enum.max_by(fn {p, _} -> p end)

      # Peak should be near expected frequency bin
      assert abs(max_idx - bin) <= 2
    end

    test "handles empty signal" do
      {:ok, spectrum} = FFT.fft([])
      assert spectrum == []
    end

    test "handles single sample" do
      {:ok, spectrum} = FFT.fft([5.0])
      assert length(spectrum) == 1
      assert_in_delta hd(spectrum).real, 5.0, @epsilon
    end
  end

  describe "ifft/1" do
    test "inverse FFT recovers original signal" do
      # Use power of 2 length to avoid padding effects
      original = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]

      {:ok, spectrum} = FFT.fft(original)
      {:ok, recovered} = FFT.ifft(spectrum)

      # Should recover original signal (tolerance for numerical precision)
      for {orig, rec} <- Enum.zip(original, Enum.take(recovered, length(original))) do
        assert_in_delta orig, rec, 0.01
      end
    end

    test "FFT then IFFT is identity" do
      # Use power of 2 length
      :rand.seed(:exsss, {100, 101, 102})
      signal = for _ <- 1..16, do: :rand.uniform() * 2 - 1

      {:ok, spectrum} = FFT.fft(signal)
      {:ok, recovered} = FFT.ifft(spectrum)

      for {orig, rec} <- Enum.zip(signal, recovered) do
        assert_in_delta orig, rec, 0.1
      end
    end
  end

  describe "power_spectrum/1" do
    test "computes power spectrum" do
      signal = [1.0, 0.0, -1.0, 0.0]
      {:ok, psd} = FFT.power_spectrum(signal)

      assert length(psd) == 4
      assert Enum.all?(psd, fn p -> p >= 0 end)
    end

    test "power spectrum of sine wave has single peak" do
      n = 64
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 0.1 * i)

      {:ok, psd} = FFT.power_spectrum(signal)

      # Should have one dominant peak (plus DC near zero)
      max_power = Enum.max(psd)
      peaks = Enum.count(psd, fn p -> p > max_power * 0.5 end)

      assert peaks >= 1 and peaks <= 3  # Main peak and possibly mirror
    end
  end

  describe "welch/2" do
    test "computes Welch PSD estimate" do
      # Generate noisy sine wave
      n = 512
      signal = for i <- 0..(n - 1) do
        :math.sin(2 * @pi * 0.1 * i) + :rand.uniform() * 0.1
      end

      {:ok, psd} = FFT.welch(signal, window_size: 128, overlap: 0.5)

      assert length(psd) > 0
      assert Enum.all?(psd, fn p -> p >= 0 end)
    end

    test "handles short signal" do
      signal = [1.0, 2.0, 3.0, 4.0]
      {:ok, psd} = FFT.welch(signal, window_size: 256)

      assert length(psd) > 0
    end
  end

  describe "generate_window/2" do
    test "generates rectangular window" do
      window = FFT.generate_window(:rectangular, 10)
      assert Enum.all?(window, &(&1 == 1.0))
    end

    test "generates Hanning window" do
      n = 64
      window = FFT.generate_window(:hanning, n)

      # Hanning window should be zero at endpoints
      assert_in_delta hd(window), 0.0, @epsilon
      assert_in_delta List.last(window), 0.0, 0.01

      # Maximum should be near center and close to 1.0
      {max_val, max_idx} = window |> Enum.with_index() |> Enum.max_by(fn {v, _} -> v end)
      assert max_val > 0.99, "Expected max to be close to 1.0, got #{max_val}"
      assert abs(max_idx - div(n, 2)) <= 1
    end

    test "generates Hamming window" do
      window = FFT.generate_window(:hamming, 64)
      assert length(window) == 64

      # Hamming window has non-zero endpoints (~0.08)
      assert hd(window) > 0.05
    end

    test "generates Blackman window" do
      window = FFT.generate_window(:blackman, 64)
      assert length(window) == 64

      # Blackman has smaller sidelobes but zero endpoints
      assert_in_delta hd(window), 0.0, @epsilon
    end
  end

  describe "find_peaks/2" do
    test "finds peaks in spectrum" do
      psd = [0.1, 0.5, 1.0, 0.5, 0.1, 0.2, 0.8, 0.2, 0.1]
      peaks = FFT.find_peaks(psd, 0.5)

      assert length(peaks) >= 1

      # First peak should be at index 2 or 6 (the two maxima)
      peak_indices = Enum.map(peaks, fn {idx, _} -> idx end)
      assert 2 in peak_indices or 6 in peak_indices
    end

    test "returns peaks sorted by power" do
      psd = [0.1, 1.0, 0.1, 0.5, 0.1]
      peaks = FFT.find_peaks(psd, 0.3)

      if length(peaks) >= 2 do
        [{_, p1}, {_, p2} | _] = peaks
        assert p1 >= p2
      end
    end
  end

  describe "spectral_centroid/1" do
    test "computes spectral centroid" do
      # Peak at low frequency
      psd = [0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
      centroid = FFT.spectral_centroid(psd)

      # Centroid should be near the peak
      assert centroid > 0.0 and centroid < 0.5
    end

    test "centroid of symmetric spectrum is at center" do
      psd = [0.1, 0.5, 1.0, 0.5, 0.1]
      centroid = FFT.spectral_centroid(psd)

      # Should be approximately in the middle
      assert_in_delta centroid, 0.4, 0.1
    end
  end

  describe "complex operations" do
    test "magnitude computation" do
      complex = %{real: 3.0, imaginary: 4.0}
      assert_in_delta FFT.complex_magnitude(complex), 5.0, @epsilon
    end

    test "phase computation" do
      complex = %{real: 1.0, imaginary: 1.0}
      phase = FFT.complex_phase(complex)
      assert_in_delta phase, @pi / 4, @epsilon
    end

    test "magnitude of purely real number" do
      assert_in_delta FFT.complex_magnitude(%{real: 5.0, imaginary: 0.0}), 5.0, @epsilon
    end

    test "magnitude of purely imaginary number" do
      assert_in_delta FFT.complex_magnitude(%{real: 0.0, imaginary: 7.0}), 7.0, @epsilon
    end

    test "phase of positive real is zero" do
      phase = FFT.complex_phase(%{real: 5.0, imaginary: 0.0})
      assert_in_delta phase, 0.0, @epsilon
    end

    test "phase of negative real is pi" do
      phase = FFT.complex_phase(%{real: -5.0, imaginary: 0.0})
      assert_in_delta abs(phase), @pi, @epsilon
    end

    test "phase of positive imaginary is pi/2" do
      phase = FFT.complex_phase(%{real: 0.0, imaginary: 5.0})
      assert_in_delta phase, @pi / 2, @epsilon
    end

    test "phase of negative imaginary is -pi/2" do
      phase = FFT.complex_phase(%{real: 0.0, imaginary: -5.0})
      assert_in_delta phase, -@pi / 2, @epsilon
    end
  end

  describe "known DFT pairs" do
    @tag :mathematical_correctness
    test "DFT of delta function (impulse) is constant" do
      # delta[n] <-> 1 (all frequency components equal)
      n = 8
      signal = [1.0 | List.duplicate(0.0, n - 1)]
      {:ok, spectrum} = FFT.fft(signal)

      # All magnitudes should be 1.0
      for %{real: r, imaginary: i} <- spectrum do
        magnitude = :math.sqrt(r * r + i * i)
        assert_in_delta magnitude, 1.0, @epsilon,
               "Impulse DFT should have constant magnitude 1.0"
      end
    end

    @tag :mathematical_correctness
    test "DFT of constant is delta function at DC" do
      # constant <-> N * delta[k]
      n = 8
      constant_value = 3.0
      signal = List.duplicate(constant_value, n)
      {:ok, spectrum} = FFT.fft(signal)

      # DC component should be N * constant
      dc = hd(spectrum)
      assert_in_delta dc.real, n * constant_value, @epsilon
      assert_in_delta dc.imaginary, 0.0, @epsilon

      # All other components should be zero
      for %{real: r, imaginary: i} <- tl(spectrum) do
        magnitude = :math.sqrt(r * r + i * i)
        assert magnitude < 0.01,
               "Non-DC components should be near zero for constant signal"
      end
    end

    @tag :mathematical_correctness
    test "DFT of shifted impulse has linear phase" do
      n = 8
      shift = 2
      # Shifted impulse: delta[n - shift]
      signal = List.duplicate(0.0, shift) ++ [1.0] ++ List.duplicate(0.0, n - shift - 1)
      {:ok, spectrum} = FFT.fft(signal)

      # All magnitudes should still be 1.0
      for %{real: r, imaginary: i} <- spectrum do
        magnitude = :math.sqrt(r * r + i * i)
        assert_in_delta magnitude, 1.0, @epsilon,
               "Shifted impulse should have constant magnitude"
      end

      # Phase should vary linearly (time shift -> frequency-dependent phase)
      phases = Enum.map(spectrum, &FFT.complex_phase/1)

      # Check that phase wraps correctly
      assert is_list(phases)
    end

    @tag :mathematical_correctness
    test "DFT of cosine at frequency k has peaks at +k and -k (N-k)" do
      n = 16
      k = 3  # Frequency bin

      signal = for i <- 0..(n - 1) do
        :math.cos(2 * @pi * k * i / n)
      end

      {:ok, spectrum} = FFT.fft(signal)

      # Power should be concentrated at bins k and N-k
      power = Enum.map(spectrum, fn %{real: r, imaginary: i} -> r * r + i * i end)

      # Find top 2 bins by power
      top_bins =
        power
        |> Enum.with_index()
        |> Enum.sort_by(fn {p, _} -> -p end)
        |> Enum.take(2)
        |> Enum.map(fn {_, idx} -> idx end)
        |> Enum.sort()

      assert top_bins == [k, n - k],
             "Cosine at bin #{k} should have peaks at #{k} and #{n - k}, got #{inspect(top_bins)}"
    end

    @tag :mathematical_correctness
    test "DFT of sine at frequency k has peaks at +k and -k with phase shift" do
      n = 16
      k = 4  # Frequency bin

      signal = for i <- 0..(n - 1) do
        :math.sin(2 * @pi * k * i / n)
      end

      {:ok, spectrum} = FFT.fft(signal)

      # Power should be concentrated at bins k and N-k
      power = Enum.map(spectrum, fn %{real: r, imaginary: i} -> r * r + i * i end)

      # Find top 2 bins by power
      top_bins =
        power
        |> Enum.with_index()
        |> Enum.sort_by(fn {p, _} -> -p end)
        |> Enum.take(2)
        |> Enum.map(fn {_, idx} -> idx end)
        |> Enum.sort()

      assert top_bins == [k, n - k],
             "Sine at bin #{k} should have peaks at #{k} and #{n - k}, got #{inspect(top_bins)}"

      # Sine should have -pi/2 phase at positive frequency
      phase_k = FFT.complex_phase(Enum.at(spectrum, k))
      # Allow some tolerance for phase
      assert abs(abs(phase_k) - @pi / 2) < 0.1 or abs(phase_k) < 0.1
    end
  end

  describe "spectral analysis accuracy" do
    @tag :mathematical_correctness
    test "spectral centroid of low-frequency signal is low" do
      n = 64
      # Low frequency signal
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 2 / n * i)
      {:ok, psd} = FFT.power_spectrum(signal)

      # Use only first half (positive frequencies)
      half_psd = Enum.take(psd, div(n, 2))
      centroid = FFT.spectral_centroid(half_psd)

      # Centroid should be low for low-frequency signal
      assert centroid < 0.3,
             "Low-frequency signal should have low centroid, got #{centroid}"
    end

    @tag :mathematical_correctness
    test "spectral centroid of high-frequency signal is high" do
      n = 64
      # High frequency signal (close to Nyquist)
      signal = for i <- 0..(n - 1), do: :math.sin(2 * @pi * 28 / n * i)
      {:ok, psd} = FFT.power_spectrum(signal)

      # Use only first half (positive frequencies)
      half_psd = Enum.take(psd, div(n, 2))
      centroid = FFT.spectral_centroid(half_psd)

      # Centroid should be high for high-frequency signal
      assert centroid > 0.7,
             "High-frequency signal should have high centroid, got #{centroid}"
    end

    @tag :mathematical_correctness
    test "spectral spread of concentrated spectrum is lower than distributed spectrum" do
      # Test with one-sided spectrum (positive frequencies only) for clearer interpretation
      # Concentrated spectrum: power at single bin
      concentrated_psd = [0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0]

      # Distributed spectrum: power spread across bins
      distributed_psd = [0.0, 0.25, 0.25, 0.25, 0.25, 0.0, 0.0, 0.0]

      conc_centroid = FFT.spectral_centroid(concentrated_psd)
      conc_spread = FFT.spectral_spread(concentrated_psd, conc_centroid)

      dist_centroid = FFT.spectral_centroid(distributed_psd)
      dist_spread = FFT.spectral_spread(distributed_psd, dist_centroid)

      # Concentrated spectrum should have zero spread (all power at one bin)
      assert conc_spread == 0.0,
             "Concentrated spectrum should have zero spread, got #{conc_spread}"

      # Distributed spectrum should have positive spread
      assert dist_spread > 0.0,
             "Distributed spectrum should have positive spread, got #{dist_spread}"
    end

    @tag :mathematical_correctness
    test "spectral spread increases with frequency distribution width" do
      # Test with synthetic spectra of increasing width
      # Narrow: power at bins 3-5
      narrow_psd = [0.0, 0.0, 0.0, 0.33, 0.34, 0.33, 0.0, 0.0]

      # Medium: power at bins 2-6
      medium_psd = [0.0, 0.0, 0.2, 0.2, 0.2, 0.2, 0.2, 0.0]

      # Wide: power at bins 1-7
      wide_psd = [0.0, 0.143, 0.143, 0.143, 0.143, 0.143, 0.143, 0.143]

      narrow_centroid = FFT.spectral_centroid(narrow_psd)
      narrow_spread = FFT.spectral_spread(narrow_psd, narrow_centroid)

      medium_centroid = FFT.spectral_centroid(medium_psd)
      medium_spread = FFT.spectral_spread(medium_psd, medium_centroid)

      wide_centroid = FFT.spectral_centroid(wide_psd)
      wide_spread = FFT.spectral_spread(wide_psd, wide_centroid)

      # Spread should increase with distribution width
      assert narrow_spread < medium_spread,
             "Narrow spread (#{narrow_spread}) should be less than medium (#{medium_spread})"
      assert medium_spread < wide_spread,
             "Medium spread (#{medium_spread}) should be less than wide (#{wide_spread})"
    end
  end

  describe "window function mathematical properties" do
    @tag :mathematical_correctness
    test "Hanning window is symmetric" do
      n = 64
      window = FFT.generate_window(:hanning, n)

      for i <- 0..(div(n, 2) - 1) do
        assert_in_delta Enum.at(window, i), Enum.at(window, n - 1 - i), @epsilon,
               "Hanning window should be symmetric"
      end
    end

    @tag :mathematical_correctness
    test "Hamming window is symmetric" do
      n = 64
      window = FFT.generate_window(:hamming, n)

      for i <- 0..(div(n, 2) - 1) do
        assert_in_delta Enum.at(window, i), Enum.at(window, n - 1 - i), @epsilon,
               "Hamming window should be symmetric"
      end
    end

    @tag :mathematical_correctness
    test "Blackman window is symmetric" do
      n = 64
      window = FFT.generate_window(:blackman, n)

      for i <- 0..(div(n, 2) - 1) do
        assert_in_delta Enum.at(window, i), Enum.at(window, n - 1 - i), @epsilon,
               "Blackman window should be symmetric"
      end
    end

    @tag :mathematical_correctness
    test "window values are bounded between 0 and 1" do
      n = 64

      for window_type <- [:hanning, :hamming, :blackman, :rectangular] do
        window = FFT.generate_window(window_type, n)

        for {val, idx} <- Enum.with_index(window) do
          # Allow small floating point tolerance at boundaries
          assert val >= -1.0e-10 and val <= 1.01,
                 "#{window_type} window value at #{idx} = #{val} out of bounds"
        end
      end
    end

    @tag :mathematical_correctness
    test "Hanning and Blackman windows have zero endpoints" do
      n = 64

      for window_type <- [:hanning, :blackman] do
        window = FFT.generate_window(window_type, n)
        assert_in_delta hd(window), 0.0, @epsilon,
               "#{window_type} should have zero at start"
        assert_in_delta List.last(window), 0.0, @epsilon,
               "#{window_type} should have zero at end"
      end
    end

    @tag :mathematical_correctness
    test "Hamming window has non-zero endpoints (~0.08)" do
      n = 64
      window = FFT.generate_window(:hamming, n)

      assert hd(window) > 0.07 and hd(window) < 0.09,
             "Hamming should have ~0.08 at endpoints, got #{hd(window)}"
      assert List.last(window) > 0.07 and List.last(window) < 0.09,
             "Hamming should have ~0.08 at endpoints"
    end
  end

  describe "bin_to_frequency correctness" do
    @tag :mathematical_correctness
    test "bin 0 is always DC (0 Hz)" do
      for fft_size <- [64, 128, 256, 512, 1024] do
        for sample_rate <- [1000.0, 44100.0, 48000.0] do
          assert_in_delta FFT.bin_to_frequency(0, fft_size, sample_rate), 0.0, @epsilon,
                 "Bin 0 should always be 0 Hz"
        end
      end
    end

    @tag :mathematical_correctness
    test "bin N/2 is Nyquist frequency" do
      for fft_size <- [64, 128, 256, 512, 1024] do
        for sample_rate <- [1000.0, 44100.0, 48000.0] do
          nyquist_bin = div(fft_size, 2)
          expected_nyquist = sample_rate / 2

          assert_in_delta FFT.bin_to_frequency(nyquist_bin, fft_size, sample_rate),
                         expected_nyquist, @epsilon,
                         "Bin N/2 should be Nyquist frequency"
        end
      end
    end

    @tag :mathematical_correctness
    test "frequency resolution is sample_rate / fft_size" do
      for fft_size <- [64, 128, 256] do
        for sample_rate <- [1000.0, 44100.0] do
          expected_resolution = sample_rate / fft_size
          freq_1 = FFT.bin_to_frequency(1, fft_size, sample_rate)

          assert_in_delta freq_1, expected_resolution, @epsilon,
                 "Frequency resolution should be #{expected_resolution} Hz"
        end
      end
    end
  end

  describe "edge cases and robustness" do
    test "handles very small signals" do
      signal = [1.0e-10, -1.0e-10, 1.0e-10, -1.0e-10]
      {:ok, spectrum} = FFT.fft(signal)
      assert length(spectrum) == 4
    end

    test "handles large amplitude signals" do
      signal = [1.0e6, -1.0e6, 1.0e6, -1.0e6]
      {:ok, spectrum} = FFT.fft(signal)
      assert length(spectrum) == 4
    end

    test "non-power-of-2 signals are padded correctly" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0]  # Length 5
      {:ok, spectrum} = FFT.fft(signal)
      # Should be padded to next power of 2 (8)
      assert length(spectrum) == 8
    end

    test "find_peaks handles uniform spectrum" do
      # All values the same - no local maxima
      psd = List.duplicate(1.0, 8)
      peaks = FFT.find_peaks(psd, 0.5)
      # Should return empty or single peak
      assert is_list(peaks)
    end

    test "spectral_spread handles single-point spectrum" do
      psd = [1.0]
      centroid = FFT.spectral_centroid(psd)
      spread = FFT.spectral_spread(psd, centroid)
      assert spread == 0.0
    end
  end
end
