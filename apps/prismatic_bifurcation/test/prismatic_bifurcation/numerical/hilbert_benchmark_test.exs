defmodule PrismaticBifurcation.Numerical.HilbertBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Hilbert transform module.

  Measures performance characteristics across different signal lengths,
  analysis types, and phase computation operations to establish baselines
  for Hopf bifurcation phase analysis.

  ## ARCHER SUPREME CHARLIE Squad - Performance Benchmark Suite

  Produces HTML reports in test/benchmarks/numerical/hilbert_*.html
  """
  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Numerical.Hilbert

  @benchmark_output_dir "test/benchmarks/numerical"

  # Signal generators
  defp sinusoid_signal(length, frequency \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * frequency * i)
    end
  end

  defp amplitude_modulated_signal(length, carrier_freq, mod_freq, mod_depth) do
    for i <- 0..(length - 1) do
      modulation = 1.0 + mod_depth * :math.sin(2 * :math.pi() * mod_freq * i / length)
      modulation * :math.sin(2 * :math.pi() * carrier_freq * i / length)
    end
  end

  defp frequency_modulated_signal(length, carrier_freq, mod_freq, mod_index) do
    for i <- 0..(length - 1) do
      phase = 2 * :math.pi() * carrier_freq * i / length +
              mod_index * :math.sin(2 * :math.pi() * mod_freq * i / length)
      :math.sin(phase)
    end
  end

  defp chirp_signal(length, start_freq, end_freq) do
    for i <- 0..(length - 1) do
      t = i / length
      freq = start_freq + (end_freq - start_freq) * t
      :math.sin(2 * :math.pi() * freq * i / length)
    end
  end

  defp multi_component_signal(length, frequencies) do
    for i <- 0..(length - 1) do
      Enum.reduce(frequencies, 0.0, fn {freq, amp}, acc ->
        acc + amp * :math.sin(2 * :math.pi() * freq * i / length)
      end)
    end
  end

  defp random_signal(length) do
    for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark Hilbert transform by signal length" do
    Benchee.run(
      %{
        "Hilbert 32 samples" => fn ->
          Hilbert.transform(sinusoid_signal(32))
        end,
        "Hilbert 64 samples" => fn ->
          Hilbert.transform(sinusoid_signal(64))
        end,
        "Hilbert 256 samples" => fn ->
          Hilbert.transform(sinusoid_signal(256))
        end,
        "Hilbert 1024 samples" => fn ->
          Hilbert.transform(sinusoid_signal(1024))
        end,
        "Hilbert 4096 samples" => fn ->
          Hilbert.transform(sinusoid_signal(4096))
        end
      },
      title: "Hilbert Transform Performance by Signal Length",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_transform_length.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark analytic signal computation" do
    Benchee.run(
      %{
        "Analytic 64 samples" => fn ->
          Hilbert.analytic_signal(sinusoid_signal(64))
        end,
        "Analytic 256 samples" => fn ->
          Hilbert.analytic_signal(sinusoid_signal(256))
        end,
        "Analytic 1024 samples" => fn ->
          Hilbert.analytic_signal(sinusoid_signal(1024))
        end,
        "Analytic 4096 samples" => fn ->
          Hilbert.analytic_signal(sinusoid_signal(4096))
        end
      },
      title: "Analytic Signal Computation Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_analytic_signal.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark instantaneous amplitude extraction" do
    # Pre-compute analytic signals
    {:ok, analytic_256} = Hilbert.analytic_signal(sinusoid_signal(256))
    {:ok, analytic_1024} = Hilbert.analytic_signal(sinusoid_signal(1024))
    {:ok, analytic_4096} = Hilbert.analytic_signal(sinusoid_signal(4096))

    Benchee.run(
      %{
        "Amplitude 256" => fn ->
          Hilbert.instantaneous_amplitude(analytic_256)
        end,
        "Amplitude 1024" => fn ->
          Hilbert.instantaneous_amplitude(analytic_1024)
        end,
        "Amplitude 4096" => fn ->
          Hilbert.instantaneous_amplitude(analytic_4096)
        end
      },
      title: "Instantaneous Amplitude Extraction Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_amplitude.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark instantaneous phase extraction" do
    {:ok, analytic_256} = Hilbert.analytic_signal(sinusoid_signal(256))
    {:ok, analytic_1024} = Hilbert.analytic_signal(sinusoid_signal(1024))
    {:ok, analytic_4096} = Hilbert.analytic_signal(sinusoid_signal(4096))

    Benchee.run(
      %{
        "Phase 256" => fn ->
          Hilbert.instantaneous_phase(analytic_256)
        end,
        "Phase 1024" => fn ->
          Hilbert.instantaneous_phase(analytic_1024)
        end,
        "Phase 4096" => fn ->
          Hilbert.instantaneous_phase(analytic_4096)
        end
      },
      title: "Instantaneous Phase Extraction Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_phase.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark phase unwrapping" do
    {:ok, analytic_256} = Hilbert.analytic_signal(sinusoid_signal(256))
    {:ok, analytic_1024} = Hilbert.analytic_signal(sinusoid_signal(1024))
    {:ok, analytic_4096} = Hilbert.analytic_signal(sinusoid_signal(4096))

    phase_256 = Hilbert.instantaneous_phase(analytic_256)
    phase_1024 = Hilbert.instantaneous_phase(analytic_1024)
    phase_4096 = Hilbert.instantaneous_phase(analytic_4096)

    Benchee.run(
      %{
        "Unwrap 256" => fn ->
          Hilbert.unwrap_phase(phase_256)
        end,
        "Unwrap 1024" => fn ->
          Hilbert.unwrap_phase(phase_1024)
        end,
        "Unwrap 4096" => fn ->
          Hilbert.unwrap_phase(phase_4096)
        end
      },
      title: "Phase Unwrapping Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_unwrap.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark instantaneous frequency computation" do
    {:ok, analytic_256} = Hilbert.analytic_signal(sinusoid_signal(256))
    {:ok, analytic_1024} = Hilbert.analytic_signal(sinusoid_signal(1024))
    {:ok, analytic_4096} = Hilbert.analytic_signal(sinusoid_signal(4096))

    Benchee.run(
      %{
        "InstFreq 256" => fn ->
          Hilbert.instantaneous_frequency(analytic_256)
        end,
        "InstFreq 1024" => fn ->
          Hilbert.instantaneous_frequency(analytic_1024)
        end,
        "InstFreq 4096" => fn ->
          Hilbert.instantaneous_frequency(analytic_4096)
        end
      },
      title: "Instantaneous Frequency Computation Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_frequency.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark phase coherence computation" do
    signal1_256 = sinusoid_signal(256, 0.1)
    signal2_256 = sinusoid_signal(256, 0.1)

    signal1_1024 = sinusoid_signal(1024, 0.1)
    signal2_1024 = sinusoid_signal(1024, 0.1)

    Benchee.run(
      %{
        "Coherence 256" => fn ->
          Hilbert.phase_coherence(signal1_256, signal2_256)
        end,
        "Coherence 1024" => fn ->
          Hilbert.phase_coherence(signal1_1024, signal2_1024)
        end,
        "PLV 256" => fn ->
          Hilbert.phase_locking_value(signal1_256, signal2_256)
        end,
        "PLV 1024" => fn ->
          Hilbert.phase_locking_value(signal1_1024, signal2_1024)
        end
      },
      title: "Phase Coherence and PLV Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_coherence.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark phase statistics computation" do
    {:ok, analytic_256} = Hilbert.analytic_signal(sinusoid_signal(256))
    {:ok, analytic_1024} = Hilbert.analytic_signal(sinusoid_signal(1024))

    phase_256 = Hilbert.instantaneous_phase(analytic_256)
    phase_1024 = Hilbert.instantaneous_phase(analytic_1024)

    Benchee.run(
      %{
        "Phase stats 256" => fn ->
          Hilbert.phase_statistics(phase_256)
        end,
        "Phase stats 1024" => fn ->
          Hilbert.phase_statistics(phase_1024)
        end
      },
      title: "Phase Statistics Computation Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_statistics.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark amplitude modulation analysis" do
    am_signal_256 = amplitude_modulated_signal(256, 20, 2, 0.5)
    am_signal_1024 = amplitude_modulated_signal(1024, 50, 5, 0.5)

    Benchee.run(
      %{
        "AM analysis 256" => fn ->
          Hilbert.amplitude_modulation(am_signal_256)
        end,
        "AM analysis 1024" => fn ->
          Hilbert.amplitude_modulation(am_signal_1024)
        end
      },
      title: "Amplitude Modulation Analysis Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_am_analysis.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark phase slip detection" do
    # Signal with phase jumps
    signal_with_slips = for i <- 0..1023 do
      phase = 2 * :math.pi() * 0.1 * i
      phase_offset = if rem(div(i, 100), 2) == 0, do: 0.0, else: :math.pi()
      :math.sin(phase + phase_offset)
    end

    Benchee.run(
      %{
        "Slip detection 256" => fn ->
          Hilbert.detect_phase_slips(Enum.take(signal_with_slips, 256))
        end,
        "Slip detection 1024" => fn ->
          Hilbert.detect_phase_slips(signal_with_slips)
        end
      },
      title: "Phase Slip Detection Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_slip_detection.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark signal type comparison" do
    length = 1024

    Benchee.run(
      %{
        "Hilbert sinusoid" => fn ->
          Hilbert.analytic_signal(sinusoid_signal(length))
        end,
        "Hilbert AM signal" => fn ->
          Hilbert.analytic_signal(amplitude_modulated_signal(length, 50, 5, 0.5))
        end,
        "Hilbert FM signal" => fn ->
          Hilbert.analytic_signal(frequency_modulated_signal(length, 50, 5, 2.0))
        end,
        "Hilbert chirp" => fn ->
          Hilbert.analytic_signal(chirp_signal(length, 10, 100))
        end,
        "Hilbert multi-component" => fn ->
          Hilbert.analytic_signal(multi_component_signal(length, [{10, 1.0}, {25, 0.5}, {50, 0.3}]))
        end,
        "Hilbert random" => fn ->
          Hilbert.analytic_signal(random_signal(length))
        end
      },
      title: "Hilbert Transform Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_signal_types.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark complete Hopf bifurcation phase analysis workflow" do
    Benchee.run(
      %{
        "Hopf phase workflow 256" => fn ->
          signal = sinusoid_signal(256, 0.1)
          {:ok, analytic} = Hilbert.analytic_signal(signal)
          _amplitude = Hilbert.instantaneous_amplitude(analytic)
          phase = Hilbert.instantaneous_phase(analytic)
          _unwrapped = Hilbert.unwrap_phase(phase)
          _stats = Hilbert.phase_statistics(phase)
        end,
        "Hopf phase workflow 1024" => fn ->
          signal = sinusoid_signal(1024, 0.1)
          {:ok, analytic} = Hilbert.analytic_signal(signal)
          _amplitude = Hilbert.instantaneous_amplitude(analytic)
          phase = Hilbert.instantaneous_phase(analytic)
          _unwrapped = Hilbert.unwrap_phase(phase)
          _stats = Hilbert.phase_statistics(phase)
        end,
        "Coherence analysis workflow" => fn ->
          signal1 = sinusoid_signal(512, 0.1)
          signal2 = sinusoid_signal(512, 0.1)
          {:ok, _coherence} = Hilbert.phase_coherence(signal1, signal2)
          {:ok, _plv} = Hilbert.phase_locking_value(signal1, signal2)
        end,
        "AM analysis workflow" => fn ->
          signal = amplitude_modulated_signal(1024, 50, 5, 0.5)
          {:ok, _result} = Hilbert.amplitude_modulation(signal)
        end
      },
      title: "Hopf Bifurcation Phase Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_hopf_workflow.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases" do
    Benchee.run(
      %{
        "Hilbert empty" => fn ->
          Hilbert.transform([])
        end,
        "Hilbert single" => fn ->
          Hilbert.transform([1.0])
        end,
        "Hilbert 2 samples" => fn ->
          Hilbert.transform([1.0, -1.0])
        end,
        "Phase stats empty" => fn ->
          Hilbert.phase_statistics([])
        end,
        "Coherence short" => fn ->
          Hilbert.phase_coherence([1.0, 2.0], [1.0, 2.0])
        end
      },
      title: "Hilbert Transform Edge Case Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark FFT integration pipeline" do
    alias PrismaticBifurcation.Numerical.FFT

    Benchee.run(
      %{
        "FFT -> Hilbert 256" => fn ->
          signal = sinusoid_signal(256)
          {:ok, spectrum} = FFT.fft(signal)
          {:ok, _psd} = FFT.power_spectrum(signal)
          {:ok, analytic} = Hilbert.analytic_signal(signal)
          _phase = Hilbert.instantaneous_phase(analytic)
          {:ok, spectrum, analytic}
        end,
        "FFT -> Hilbert 1024" => fn ->
          signal = sinusoid_signal(1024)
          {:ok, spectrum} = FFT.fft(signal)
          {:ok, _psd} = FFT.power_spectrum(signal)
          {:ok, analytic} = Hilbert.analytic_signal(signal)
          _phase = Hilbert.instantaneous_phase(analytic)
          {:ok, spectrum, analytic}
        end,
        "Full spectral analysis 512" => fn ->
          signal = sinusoid_signal(512)
          {:ok, spectrum} = FFT.fft(signal)
          {:ok, psd} = FFT.power_spectrum(signal)
          _centroid = FFT.spectral_centroid(psd)
          {:ok, analytic} = Hilbert.analytic_signal(signal)
          phase = Hilbert.instantaneous_phase(analytic)
          _stats = Hilbert.phase_statistics(phase)
          {:ok, spectrum, analytic}
        end
      },
      title: "FFT-Hilbert Integration Pipeline Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/hilbert_fft_integration.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!(@benchmark_output_dir)
    :ok
  end
end
