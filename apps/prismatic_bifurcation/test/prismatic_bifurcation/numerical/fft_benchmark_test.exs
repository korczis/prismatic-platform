defmodule PrismaticBifurcation.Numerical.FFTBenchmarkTest do
  @moduledoc """
  Benchee performance tests for FFT module.

  Measures performance characteristics across different signal lengths,
  window types, and spectral analysis operations to establish baselines
  for frequency domain analysis in bifurcation detection.
  """
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.FFT

  # Signal generators
  defp random_signal(length) do
    for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
  end

  defp sinusoid_signal(length, frequency) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * frequency * i / length)
    end
  end

  defp multi_frequency_signal(length, frequencies) do
    for i <- 0..(length - 1) do
      Enum.reduce(frequencies, 0.0, fn {freq, amp}, acc ->
        acc + amp * :math.sin(2 * :math.pi() * freq * i / length)
      end)
    end
  end

  defp chirp_signal(length, start_freq, end_freq) do
    for i <- 0..(length - 1) do
      t = i / length
      freq = start_freq + (end_freq - start_freq) * t
      :math.sin(2 * :math.pi() * freq * i / length)
    end
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark FFT by signal length (O(n log n) expected)" do
    Benchee.run(
      %{
        "FFT 16 samples" => fn ->
          FFT.fft(random_signal(16))
        end,
        "FFT 64 samples" => fn ->
          FFT.fft(random_signal(64))
        end,
        "FFT 256 samples" => fn ->
          FFT.fft(random_signal(256))
        end,
        "FFT 1024 samples" => fn ->
          FFT.fft(random_signal(1024))
        end,
        "FFT 4096 samples" => fn ->
          FFT.fft(random_signal(4096))
        end,
        "FFT 8192 samples" => fn ->
          FFT.fft(random_signal(8192))
        end
      },
      title: "FFT Performance by Signal Length (O(n log n) expected)",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_by_length.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark IFFT performance" do
    # Pre-compute spectra for IFFT
    spectrum_64 = elem(FFT.fft(random_signal(64)), 1)
    spectrum_256 = elem(FFT.fft(random_signal(256)), 1)
    spectrum_1024 = elem(FFT.fft(random_signal(1024)), 1)
    spectrum_4096 = elem(FFT.fft(random_signal(4096)), 1)

    Benchee.run(
      %{
        "IFFT 64 samples" => fn ->
          FFT.ifft(spectrum_64)
        end,
        "IFFT 256 samples" => fn ->
          FFT.ifft(spectrum_256)
        end,
        "IFFT 1024 samples" => fn ->
          FFT.ifft(spectrum_1024)
        end,
        "IFFT 4096 samples" => fn ->
          FFT.ifft(spectrum_4096)
        end
      },
      title: "IFFT Performance by Spectrum Size",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_ifft.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark power spectrum computation" do
    Benchee.run(
      %{
        "PSD 64 samples" => fn ->
          FFT.power_spectrum(random_signal(64))
        end,
        "PSD 256 samples" => fn ->
          FFT.power_spectrum(random_signal(256))
        end,
        "PSD 1024 samples" => fn ->
          FFT.power_spectrum(random_signal(1024))
        end,
        "PSD 4096 samples" => fn ->
          FFT.power_spectrum(random_signal(4096))
        end,
        "PSD sinusoid 1024" => fn ->
          FFT.power_spectrum(sinusoid_signal(1024, 50))
        end,
        "PSD multi-freq 1024" => fn ->
          signal = multi_frequency_signal(1024, [{10, 1.0}, {25, 0.5}, {50, 0.3}])
          FFT.power_spectrum(signal)
        end
      },
      title: "Power Spectrum Computation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_power_spectrum.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark Welch method" do
    long_signal = random_signal(10_000)

    Benchee.run(
      %{
        "Welch default opts" => fn ->
          FFT.welch(long_signal)
        end,
        "Welch 128 window" => fn ->
          FFT.welch(long_signal, window_size: 128)
        end,
        "Welch 256 window" => fn ->
          FFT.welch(long_signal, window_size: 256)
        end,
        "Welch 512 window" => fn ->
          FFT.welch(long_signal, window_size: 512)
        end,
        "Welch 50% overlap" => fn ->
          FFT.welch(long_signal, overlap: 0.5)
        end,
        "Welch 75% overlap" => fn ->
          FFT.welch(long_signal, overlap: 0.75)
        end,
        "Welch Hamming window" => fn ->
          FFT.welch(long_signal, window: :hamming)
        end,
        "Welch Blackman window" => fn ->
          FFT.welch(long_signal, window: :blackman)
        end
      },
      title: "Welch Method Performance by Configuration",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_welch.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark window generation" do
    Benchee.run(
      %{
        "Rectangular 64" => fn ->
          FFT.generate_window(:rectangular, 64)
        end,
        "Hanning 64" => fn ->
          FFT.generate_window(:hanning, 64)
        end,
        "Hamming 64" => fn ->
          FFT.generate_window(:hamming, 64)
        end,
        "Blackman 64" => fn ->
          FFT.generate_window(:blackman, 64)
        end,
        "Rectangular 1024" => fn ->
          FFT.generate_window(:rectangular, 1024)
        end,
        "Hanning 1024" => fn ->
          FFT.generate_window(:hanning, 1024)
        end,
        "Hamming 1024" => fn ->
          FFT.generate_window(:hamming, 1024)
        end,
        "Blackman 1024" => fn ->
          FFT.generate_window(:blackman, 1024)
        end
      },
      title: "Window Function Generation Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_windows.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark spectral analysis" do
    signal = random_signal(1024)
    {:ok, psd} = FFT.power_spectrum(signal)
    centroid = FFT.spectral_centroid(psd)

    Benchee.run(
      %{
        "spectral_centroid 64" => fn ->
          {:ok, psd_64} = FFT.power_spectrum(random_signal(64))
          FFT.spectral_centroid(psd_64)
        end,
        "spectral_centroid 1024" => fn ->
          FFT.spectral_centroid(psd)
        end,
        "spectral_spread 64" => fn ->
          {:ok, psd_64} = FFT.power_spectrum(random_signal(64))
          c = FFT.spectral_centroid(psd_64)
          FFT.spectral_spread(psd_64, c)
        end,
        "spectral_spread 1024" => fn ->
          FFT.spectral_spread(psd, centroid)
        end,
        "find_peaks 64" => fn ->
          {:ok, psd_64} = FFT.power_spectrum(random_signal(64))
          FFT.find_peaks(psd_64)
        end,
        "find_peaks 1024" => fn ->
          FFT.find_peaks(psd)
        end,
        "bin_to_frequency" => fn ->
          for bin <- 0..512, do: FFT.bin_to_frequency(bin, 1024, 44_100.0)
        end
      },
      title: "Spectral Analysis Operations Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_spectral_analysis.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark complex number operations" do
    Benchee.run(
      %{
        "complex_magnitude" => fn ->
          for _ <- 1..1000, do: FFT.complex_magnitude(%{real: :rand.uniform(), imaginary: :rand.uniform()})
        end,
        "complex_phase" => fn ->
          for _ <- 1..1000, do: FFT.complex_phase(%{real: :rand.uniform(), imaginary: :rand.uniform()})
        end
      },
      title: "Complex Number Operations Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_complex_ops.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark signal types comparison" do
    length = 1024

    Benchee.run(
      %{
        "FFT random" => fn ->
          FFT.fft(random_signal(length))
        end,
        "FFT sinusoid" => fn ->
          FFT.fft(sinusoid_signal(length, 50))
        end,
        "FFT multi-frequency" => fn ->
          signal = multi_frequency_signal(length, [{10, 1.0}, {25, 0.5}, {50, 0.3}, {100, 0.1}])
          FFT.fft(signal)
        end,
        "FFT chirp" => fn ->
          FFT.fft(chirp_signal(length, 10, 100))
        end,
        "FFT DC + noise" => fn ->
          signal = for _ <- 1..length, do: 5.0 + :rand.uniform() * 0.1
          FFT.fft(signal)
        end,
        "FFT impulse" => fn ->
          signal = [1.0 | List.duplicate(0.0, length - 1)]
          FFT.fft(signal)
        end
      },
      title: "FFT Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_signal_types.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark complete Hopf bifurcation analysis workflow" do
    # Simulate typical Hopf bifurcation detection workflow
    Benchee.run(
      %{
        "Hopf workflow 256" => fn ->
          signal = sinusoid_signal(256, 10) |> Enum.map(&(&1 + :rand.uniform() * 0.1))
          {:ok, psd} = FFT.power_spectrum(signal)
          centroid = FFT.spectral_centroid(psd)
          _spread = FFT.spectral_spread(psd, centroid)
          _peaks = FFT.find_peaks(psd, 0.1)
        end,
        "Hopf workflow 1024" => fn ->
          signal = sinusoid_signal(1024, 25) |> Enum.map(&(&1 + :rand.uniform() * 0.1))
          {:ok, psd} = FFT.power_spectrum(signal)
          centroid = FFT.spectral_centroid(psd)
          _spread = FFT.spectral_spread(psd, centroid)
          _peaks = FFT.find_peaks(psd, 0.1)
        end,
        "Hopf Welch workflow" => fn ->
          signal = sinusoid_signal(4096, 50) |> Enum.map(&(&1 + :rand.uniform() * 0.1))
          {:ok, psd} = FFT.welch(signal, window_size: 256)
          centroid = FFT.spectral_centroid(psd)
          _spread = FFT.spectral_spread(psd, centroid)
          _peaks = FFT.find_peaks(psd, 0.1)
        end,
        "Multi-freq analysis" => fn ->
          signal = multi_frequency_signal(1024, [{5, 1.0}, {12, 0.7}, {30, 0.5}])
          {:ok, psd} = FFT.power_spectrum(signal)
          peaks = FFT.find_peaks(psd, 0.05)
          Enum.map(peaks, fn {bin, _power} ->
            FFT.bin_to_frequency(bin, 1024, 1000.0)
          end)
        end
      },
      title: "Hopf Bifurcation Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_hopf_workflow.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases" do
    Benchee.run(
      %{
        "FFT empty" => fn ->
          FFT.fft([])
        end,
        "FFT single sample" => fn ->
          FFT.fft([1.0])
        end,
        "FFT 2 samples" => fn ->
          FFT.fft([1.0, -1.0])
        end,
        "IFFT empty" => fn ->
          FFT.ifft([])
        end,
        "PSD single" => fn ->
          FFT.power_spectrum([42.0])
        end,
        "Centroid empty" => fn ->
          FFT.spectral_centroid([])
        end,
        "Find peaks threshold 0" => fn ->
          {:ok, psd} = FFT.power_spectrum(random_signal(64))
          FFT.find_peaks(psd, 0.0)
        end,
        "Find peaks threshold 1" => fn ->
          {:ok, psd} = FFT.power_spectrum(random_signal(64))
          FFT.find_peaks(psd, 1.0)
        end
      },
      title: "FFT Edge Case Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "test/benchmarks/fft_edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end
