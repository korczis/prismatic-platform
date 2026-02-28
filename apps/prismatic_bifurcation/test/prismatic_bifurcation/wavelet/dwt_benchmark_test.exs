defmodule PrismaticBifurcation.Wavelet.DWTBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Daubechies Discrete Wavelet Transform module.

  Measures performance characteristics across different signal lengths,
  wavelet types, decomposition levels, and analysis operations to establish
  baselines for bifurcation detection workflows.

  ## ARCHER SUPREME ECHO Squad - Performance Benchmark Suite

  Produces HTML reports in test/benchmarks/wavelet/dwt_*.html
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Wavelet.DWT

  @benchmark_output_dir "test/benchmarks/wavelet"

  # ============================================================================
  # Signal Generators
  # ============================================================================

  defp sinusoid_signal(length, frequency \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * frequency * i)
    end
  end

  defp multi_frequency_signal(length, frequencies) do
    for i <- 0..(length - 1) do
      Enum.reduce(frequencies, 0.0, fn {freq, amp}, acc ->
        acc + amp * :math.sin(2 * :math.pi() * freq * i / length)
      end)
    end
  end

  defp step_signal(length) do
    half = div(length, 2)
    List.duplicate(0.0, half) ++ List.duplicate(1.0, length - half)
  end

  defp impulse_signal(length, position \\ nil) do
    pos = position || div(length, 2)

    for i <- 0..(length - 1) do
      if i == pos, do: 1.0, else: 0.0
    end
  end

  defp chirp_signal(length, start_freq, end_freq) do
    for i <- 0..(length - 1) do
      t = i / length
      freq = start_freq + (end_freq - start_freq) * t
      :math.sin(2 * :math.pi() * freq * i / length)
    end
  end

  defp noisy_signal(length, noise_level \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * 0.1 * i) + noise_level * (:rand.uniform() - 0.5)
    end
  end

  defp random_signal(length) do
    for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
  end

  defp bifurcation_precursor_signal(length) do
    # Signal mimicking pre-bifurcation behavior:
    # Stable oscillation that starts showing amplitude modulation
    for i <- 0..(length - 1) do
      t = i / length
      # Increasing amplitude modulation as we approach the "bifurcation"
      modulation = 1.0 + 0.3 * t * :math.sin(2 * :math.pi() * 0.02 * i)
      modulation * :math.sin(2 * :math.pi() * 0.1 * i)
    end
  end

  # ============================================================================
  # Benchmark Tests
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark DWT decomposition by signal length" do
    Benchee.run(
      %{
        "DWT decompose 128 samples" => fn ->
          DWT.decompose(sinusoid_signal(128), :db4, levels: 3)
        end,
        "DWT decompose 256 samples" => fn ->
          DWT.decompose(sinusoid_signal(256), :db4, levels: 4)
        end,
        "DWT decompose 512 samples" => fn ->
          DWT.decompose(sinusoid_signal(512), :db4, levels: 5)
        end,
        "DWT decompose 1024 samples" => fn ->
          DWT.decompose(sinusoid_signal(1024), :db4, levels: 6)
        end,
        "DWT decompose 2048 samples" => fn ->
          DWT.decompose(sinusoid_signal(2048), :db4, levels: 7)
        end
      },
      title: "DWT Decomposition Performance by Signal Length",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_by_length.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark DWT decomposition by wavelet type" do
    signal = sinusoid_signal(512)

    Benchee.run(
      %{
        "db4 (8 coefficients)" => fn ->
          DWT.decompose(signal, :db4, levels: 4)
        end,
        "db6 (12 coefficients)" => fn ->
          DWT.decompose(signal, :db6, levels: 4)
        end,
        "db8 (16 coefficients)" => fn ->
          DWT.decompose(signal, :db8, levels: 4)
        end
      },
      title: "DWT Decomposition Performance by Wavelet Type",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_by_wavelet.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark DWT decomposition by number of levels" do
    signal = sinusoid_signal(1024)

    Benchee.run(
      %{
        "1 level" => fn ->
          DWT.decompose(signal, :db4, levels: 1)
        end,
        "2 levels" => fn ->
          DWT.decompose(signal, :db4, levels: 2)
        end,
        "3 levels" => fn ->
          DWT.decompose(signal, :db4, levels: 3)
        end,
        "4 levels" => fn ->
          DWT.decompose(signal, :db4, levels: 4)
        end,
        "5 levels" => fn ->
          DWT.decompose(signal, :db4, levels: 5)
        end,
        "6 levels" => fn ->
          DWT.decompose(signal, :db4, levels: 6)
        end
      },
      title: "DWT Decomposition Performance by Number of Levels",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_by_levels.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark DWT reconstruction" do
    # Pre-compute decompositions
    {:ok, decomp_256} = DWT.decompose(sinusoid_signal(256), :db4, levels: 4)
    {:ok, decomp_512} = DWT.decompose(sinusoid_signal(512), :db4, levels: 5)
    {:ok, decomp_1024} = DWT.decompose(sinusoid_signal(1024), :db4, levels: 6)
    {:ok, decomp_2048} = DWT.decompose(sinusoid_signal(2048), :db4, levels: 7)

    Benchee.run(
      %{
        "Reconstruct 256" => fn ->
          DWT.reconstruct(decomp_256)
        end,
        "Reconstruct 512" => fn ->
          DWT.reconstruct(decomp_512)
        end,
        "Reconstruct 1024" => fn ->
          DWT.reconstruct(decomp_1024)
        end,
        "Reconstruct 2048" => fn ->
          DWT.reconstruct(decomp_2048)
        end
      },
      title: "DWT Reconstruction Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_reconstruction.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark weak signal analysis" do
    {:ok, decomp_256} = DWT.decompose(step_signal(256), :db4, levels: 4)
    {:ok, decomp_512} = DWT.decompose(step_signal(512), :db4, levels: 5)
    {:ok, decomp_1024} = DWT.decompose(step_signal(1024), :db4, levels: 6)

    Benchee.run(
      %{
        "Weak signals 256" => fn ->
          DWT.analyze_weak_signals(decomp_256)
        end,
        "Weak signals 512" => fn ->
          DWT.analyze_weak_signals(decomp_512)
        end,
        "Weak signals 1024" => fn ->
          DWT.analyze_weak_signals(decomp_1024)
        end,
        "Weak signals 256 persistence=1" => fn ->
          DWT.analyze_weak_signals(decomp_256, min_persistence: 1)
        end,
        "Weak signals 256 persistence=3" => fn ->
          DWT.analyze_weak_signals(decomp_256, min_persistence: 3)
        end
      },
      title: "Weak Signal Analysis Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_weak_signals.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark energy analysis" do
    {:ok, decomp_256} = DWT.decompose(sinusoid_signal(256), :db4, levels: 4)
    {:ok, decomp_512} = DWT.decompose(sinusoid_signal(512), :db4, levels: 5)
    {:ok, decomp_1024} = DWT.decompose(sinusoid_signal(1024), :db4, levels: 6)

    Benchee.run(
      %{
        "Energy analysis 256" => fn ->
          DWT.energy_analysis(decomp_256)
        end,
        "Energy analysis 512" => fn ->
          DWT.energy_analysis(decomp_512)
        end,
        "Energy analysis 1024" => fn ->
          DWT.energy_analysis(decomp_1024)
        end,
        "Energy concentration 256" => fn ->
          DWT.energy_concentration(decomp_256)
        end,
        "Energy concentration 512" => fn ->
          DWT.energy_concentration(decomp_512)
        end,
        "Energy concentration 1024" => fn ->
          DWT.energy_concentration(decomp_1024)
        end
      },
      title: "Energy Analysis Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_energy_analysis.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark events_to_signal conversion" do
    # Generate timestamp events
    base_ts = 1_000_000
    events_100 = for i <- 0..99, do: {base_ts + i * 100, :rand.uniform() * 10}
    events_500 = for i <- 0..499, do: {base_ts + i * 100, :rand.uniform() * 10}
    events_1000 = for i <- 0..999, do: {base_ts + i * 100, :rand.uniform() * 10}

    Benchee.run(
      %{
        "events_to_signal 100 events" => fn ->
          DWT.events_to_signal(events_100, resolution: 100)
        end,
        "events_to_signal 500 events" => fn ->
          DWT.events_to_signal(events_500, resolution: 100)
        end,
        "events_to_signal 1000 events" => fn ->
          DWT.events_to_signal(events_1000, resolution: 100)
        end,
        "events_to_signal 1000 count" => fn ->
          DWT.events_to_signal(events_1000, resolution: 100, aggregation: :count)
        end,
        "events_to_signal 1000 sum" => fn ->
          DWT.events_to_signal(events_1000, resolution: 100, aggregation: :sum)
        end,
        "events_to_signal 1000 mean" => fn ->
          DWT.events_to_signal(events_1000, resolution: 100, aggregation: :mean)
        end
      },
      title: "Events to Signal Conversion Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_events_to_signal.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark DWT by signal type" do
    length = 512

    Benchee.run(
      %{
        "DWT sinusoid" => fn ->
          DWT.decompose(sinusoid_signal(length), :db4, levels: 4)
        end,
        "DWT step" => fn ->
          DWT.decompose(step_signal(length), :db4, levels: 4)
        end,
        "DWT impulse" => fn ->
          DWT.decompose(impulse_signal(length), :db4, levels: 4)
        end,
        "DWT chirp" => fn ->
          DWT.decompose(chirp_signal(length, 0.01, 0.2), :db4, levels: 4)
        end,
        "DWT noisy" => fn ->
          DWT.decompose(noisy_signal(length, 0.3), :db4, levels: 4)
        end,
        "DWT random" => fn ->
          DWT.decompose(random_signal(length), :db4, levels: 4)
        end,
        "DWT bifurcation precursor" => fn ->
          DWT.decompose(bifurcation_precursor_signal(length), :db4, levels: 4)
        end
      },
      title: "DWT Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_by_signal_type.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark boundary modes" do
    signal = sinusoid_signal(512)

    Benchee.run(
      %{
        "periodic boundary" => fn ->
          DWT.decompose(signal, :db4, levels: 4, boundary: :periodic)
        end,
        "symmetric boundary" => fn ->
          DWT.decompose(signal, :db4, levels: 4, boundary: :symmetric)
        end,
        "zero_pad boundary" => fn ->
          DWT.decompose(signal, :db4, levels: 4, boundary: :zero_pad)
        end
      },
      title: "DWT Performance by Boundary Mode",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_boundary_modes.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 180_000
  test "benchmark complete bifurcation analysis workflow" do
    Benchee.run(
      %{
        "Full workflow 256" => fn ->
          signal = bifurcation_precursor_signal(256)
          {:ok, decomp} = DWT.decompose(signal, :db4, levels: 4)
          {:ok, _weak_signals} = DWT.analyze_weak_signals(decomp)
          {:ok, _energy} = DWT.energy_analysis(decomp)
          {:ok, _concentration} = DWT.energy_concentration(decomp)
          {:ok, _reconstructed} = DWT.reconstruct(decomp)
        end,
        "Full workflow 512" => fn ->
          signal = bifurcation_precursor_signal(512)
          {:ok, decomp} = DWT.decompose(signal, :db4, levels: 5)
          {:ok, _weak_signals} = DWT.analyze_weak_signals(decomp)
          {:ok, _energy} = DWT.energy_analysis(decomp)
          {:ok, _concentration} = DWT.energy_concentration(decomp)
          {:ok, _reconstructed} = DWT.reconstruct(decomp)
        end,
        "Full workflow 1024" => fn ->
          signal = bifurcation_precursor_signal(1024)
          {:ok, decomp} = DWT.decompose(signal, :db4, levels: 6)
          {:ok, _weak_signals} = DWT.analyze_weak_signals(decomp)
          {:ok, _energy} = DWT.energy_analysis(decomp)
          {:ok, _concentration} = DWT.energy_concentration(decomp)
          {:ok, _reconstructed} = DWT.reconstruct(decomp)
        end,
        "Events -> DWT -> Analysis workflow" => fn ->
          base_ts = 1_000_000
          events = for i <- 0..499, do: {base_ts + i * 100, :rand.uniform() * 10}
          {:ok, signal} = DWT.events_to_signal(events, resolution: 100)
          {:ok, decomp} = DWT.decompose(signal, :db4, levels: 4)
          {:ok, _weak_signals} = DWT.analyze_weak_signals(decomp)
          {:ok, _energy} = DWT.energy_analysis(decomp)
        end
      },
      title: "Complete Bifurcation Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_full_workflow.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark filter coefficient retrieval" do
    Benchee.run(
      %{
        "get_filters :db4" => fn ->
          DWT.get_filters(:db4)
        end,
        "get_filters :db6" => fn ->
          DWT.get_filters(:db6)
        end,
        "get_filters :db8" => fn ->
          DWT.get_filters(:db8)
        end,
        "get_filters :unknown" => fn ->
          DWT.get_filters(:db99)
        end
      },
      title: "Filter Coefficient Retrieval Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_get_filters.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark edge cases" do
    short_signal = sinusoid_signal(16)
    minimum_signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]

    Benchee.run(
      %{
        "DWT very short signal (16)" => fn ->
          DWT.decompose(short_signal, :db4, levels: 1)
        end,
        "DWT minimum viable signal (8)" => fn ->
          DWT.decompose(minimum_signal, :db4, levels: 1)
        end,
        "DWT empty signal error" => fn ->
          DWT.decompose([], :db4)
        end,
        "events_to_signal empty" => fn ->
          DWT.events_to_signal([])
        end
      },
      title: "DWT Edge Cases Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/dwt_edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark multi-frequency signal analysis" do
    # Signals with multiple frequency components are common in bifurcation detection
    length = 1024

    single_freq = sinusoid_signal(length, 0.1)
    dual_freq = multi_frequency_signal(length, [{10, 1.0}, {50, 0.5}])
    triple_freq = multi_frequency_signal(length, [{10, 1.0}, {30, 0.7}, {70, 0.3}])
    complex_freq = multi_frequency_signal(length, [{5, 1.0}, {15, 0.8}, {45, 0.5}, {100, 0.2}])

    Benchee.run(
      %{
        "Single frequency" => fn ->
          {:ok, decomp} = DWT.decompose(single_freq, :db4, levels: 5)
          {:ok, _energy} = DWT.energy_analysis(decomp)
        end,
        "Dual frequency" => fn ->
          {:ok, decomp} = DWT.decompose(dual_freq, :db4, levels: 5)
          {:ok, _energy} = DWT.energy_analysis(decomp)
        end,
        "Triple frequency" => fn ->
          {:ok, decomp} = DWT.decompose(triple_freq, :db4, levels: 5)
          {:ok, _energy} = DWT.energy_analysis(decomp)
        end,
        "Complex frequency" => fn ->
          {:ok, decomp} = DWT.decompose(complex_freq, :db4, levels: 5)
          {:ok, _energy} = DWT.energy_analysis(decomp)
        end
      },
      title: "Multi-Frequency Signal Analysis Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML,
         file: "#{@benchmark_output_dir}/dwt_multi_frequency_analysis.html"},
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
