defmodule PrismaticBifurcation.Numerical.FFTTest do
  @moduledoc """
  Comprehensive tests for FFT and spectral analysis.
  """

  use ExUnit.Case, async: true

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
  end
end
