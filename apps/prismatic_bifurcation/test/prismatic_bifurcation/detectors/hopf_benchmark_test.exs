defmodule PrismaticBifurcation.Detectors.HopfBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Hopf bifurcation detector.

  Measures performance characteristics across different signal types,
  lengths, detector configurations, and mathematical complexity to
  establish baselines for Hopf bifurcation detection.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detectors.Hopf

  # Signal generators for different Hopf scenarios
  defp generate_hopf_signal(length, frequency \\ 0.1, amplitude_growth \\ 0.01) do
    1..length
    |> Enum.map(fn i ->
      amplitude = 0.1 * (1 + amplitude_growth * i)
      amplitude * :math.sin(2 * :math.pi() * frequency * i)
    end)
  end

  defp generate_supercritical_hopf(length) do
    # Growing amplitude oscillation (supercritical characteristic)
    1..length
    |> Enum.map(fn i ->
      base_amplitude = 0.05 * :math.sqrt(max(i - 50, 0))
      freq1 = 0.1
      freq2 = 0.05  # Harmonic
      base_amplitude * (:math.sin(2 * :math.pi() * freq1 * i) + 0.3 * :math.sin(2 * :math.pi() * freq2 * i))
    end)
  end

  defp generate_subcritical_hopf(length) do
    # Decaying amplitude oscillation (subcritical characteristic)
    1..length
    |> Enum.map(fn i ->
      decay_factor = :math.exp(-i / (length / 3))
      amplitude = 1.0 * decay_factor
      freq = 0.15
      amplitude * :math.sin(2 * :math.pi() * freq * i) + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_multi_frequency_signal(length) do
    # Multiple frequency components for complex analysis
    1..length
    |> Enum.map(fn i ->
      f1 = 0.05  # Low frequency
      f2 = 0.15  # Medium frequency
      f3 = 0.3   # High frequency
      a1 = 0.5
      a2 = 0.3 * (1 + 0.01 * i)  # Growing component
      a3 = 0.2
      a1 * :math.sin(2 * :math.pi() * f1 * i) +
      a2 * :math.sin(2 * :math.pi() * f2 * i) +
      a3 * :math.sin(2 * :math.pi() * f3 * i)
    end)
  end

  defp generate_noisy_oscillation(length, noise_level \\ 0.2) do
    1..length
    |> Enum.map(fn i ->
      signal = 0.5 * :math.sin(2 * :math.pi() * 0.1 * i)
      noise = (:rand.uniform() - 0.5) * noise_level
      signal + noise
    end)
  end

  defp generate_chirp_signal(length) do
    # Frequency sweeping signal
    1..length
    |> Enum.map(fn i ->
      t = i / length
      frequency = 0.05 + 0.2 * t  # Frequency increases over time
      0.5 * :math.sin(2 * :math.pi() * frequency * i)
    end)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across parameter configurations" do
    Benchee.run(
      %{
        "Default parameters" => fn ->
          Hopf.new()
        end,
        "High sensitivity" => fn ->
          Hopf.new(frequency_threshold: 0.05, amplitude_threshold: 0.01)
        end,
        "Large window" => fn ->
          Hopf.new(window_size: 2048)
        end,
        "Small window" => fn ->
          Hopf.new(window_size: 512)
        end,
        "High phase tolerance" => fn ->
          Hopf.new(phase_tolerance: 0.5, min_cycles: 2)
        end,
        "Complex config" => fn ->
          Hopf.new(
            frequency_threshold: 0.075,
            amplitude_threshold: 0.02,
            window_size: 1500,
            min_cycles: 4,
            phase_tolerance: 0.15,
            fft_overlap: 0.75
          )
        end
      },
      title: "Hopf.new/1 Performance by Configuration",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_new.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal length" do
    detector = Hopf.new()

    signal_lengths = [
      {"100 samples", 100},
      {"500 samples", 500},
      {"1,000 samples", 1000},
      {"2,000 samples", 2000},
      {"5,000 samples", 5000}
    ]

    benchmark_data = for {name, length} <- signal_lengths do
      signal = generate_hopf_signal(length)
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Hopf.detect/3 Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_detect_by_length.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal characteristics" do
    detector = Hopf.new()
    length = 1000

    Benchee.run(
      %{
        "Simple oscillation" => fn ->
          signal = generate_hopf_signal(length, 0.1, 0)
          Hopf.detect(detector, signal)
        end,
        "Growing amplitude (Supercritical)" => fn ->
          signal = generate_supercritical_hopf(length)
          Hopf.detect(detector, signal)
        end,
        "Decaying amplitude (Subcritical)" => fn ->
          signal = generate_subcritical_hopf(length)
          Hopf.detect(detector, signal)
        end,
        "Multi-frequency signal" => fn ->
          signal = generate_multi_frequency_signal(length)
          Hopf.detect(detector, signal)
        end,
        "Noisy oscillation" => fn ->
          signal = generate_noisy_oscillation(length, 0.3)
          Hopf.detect(detector, signal)
        end,
        "Frequency sweep (Chirp)" => fn ->
          signal = generate_chirp_signal(length)
          Hopf.detect(detector, signal)
        end,
        "High noise signal" => fn ->
          signal = generate_noisy_oscillation(length, 1.0)
          Hopf.detect(detector, signal)
        end
      },
      title: "Hopf.detect/3 Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_signal_types.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by frequency threshold" do
    signal = generate_supercritical_hopf(1000)

    threshold_configs = [
      {"Very sensitive (0.01)", 0.01},
      {"Sensitive (0.05)", 0.05},
      {"Moderate (0.1)", 0.1},
      {"Conservative (0.2)", 0.2},
      {"Very conservative (0.5)", 0.5}
    ]

    benchmark_data = for {name, threshold} <- threshold_configs do
      detector = Hopf.new(frequency_threshold: threshold)
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Hopf.detect/3 Performance by Frequency Threshold",
      time: 4,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_frequency_thresholds.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by window size" do
    signal = generate_multi_frequency_signal(2000)

    window_configs = [
      {"Small window (256)", 256},
      {"Medium window (512)", 512},
      {"Default window (1000)", 1000},
      {"Large window (1500)", 1500},
      {"Very large (2048)", 2048}
    ]

    benchmark_data = for {name, window_size} <- window_configs do
      detector = Hopf.new(window_size: window_size)
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Hopf.detect/3 Performance by Window Size",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_window_sizes.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark mathematical computations" do
    length = 1500

    # Create signals with different mathematical properties
    linear_chirp = 1..length |> Enum.map(fn i ->
      freq = 0.05 + (0.3 * i / length)
      :math.sin(2 * :math.pi() * freq * i)
    end)

    exponential_decay = 1..length |> Enum.map(fn i ->
      amplitude = :math.exp(-i / (length / 4))
      amplitude * :math.sin(2 * :math.pi() * 0.15 * i)
    end)

    polynomial_modulation = 1..length |> Enum.map(fn i ->
      t = i / length
      amplitude = t * t * (3 - 2 * t)  # Smooth polynomial
      amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
    end)

    harmonic_series = 1..length |> Enum.map(fn i ->
      # Multiple harmonics
      sum = for n <- 1..5, reduce: 0 do
        acc -> acc + (1 / n) * :math.sin(2 * :math.pi() * 0.1 * n * i)
      end
      sum
    end)

    detector = Hopf.new()

    Benchee.run(
      %{
        "Linear frequency sweep" => fn ->
          Hopf.detect(detector, linear_chirp)
        end,
        "Exponential decay" => fn ->
          Hopf.detect(detector, exponential_decay)
        end,
        "Polynomial modulation" => fn ->
          Hopf.detect(detector, polynomial_modulation)
        end,
        "Harmonic series" => fn ->
          Hopf.detect(detector, harmonic_series)
        end
      },
      title: "Mathematical Function Performance Analysis",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_mathematical_functions.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "memory usage patterns for large signals" do
    detector = Hopf.new()

    large_signals = [
      {"5K supercritical", generate_supercritical_hopf(5_000)},
      {"10K multi-frequency", generate_multi_frequency_signal(10_000)},
      {"15K chirp", generate_chirp_signal(15_000)},
      {"20K noisy", generate_noisy_oscillation(20_000, 0.5)}
    ]

    benchmark_data = for {name, signal} <- large_signals do
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Memory Usage for Large Signal Detection",
      time: 6,
      memory_time: 3,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "supported_bifurcations/1 performance" do
    detectors = [
      {"Default detector", Hopf.new()},
      {"High sensitivity", Hopf.new(frequency_threshold: 0.01, amplitude_threshold: 0.005)},
      {"Large window", Hopf.new(window_size: 2048)},
      {"Complex config", Hopf.new(
        frequency_threshold: 0.03,
        amplitude_threshold: 0.015,
        window_size: 1500,
        min_cycles: 5,
        phase_tolerance: 0.1,
        fft_overlap: 0.8
      )}
    ]

    benchmark_data = for {name, detector} <- detectors do
      {name, fn -> Hopf.supported_bifurcations(detector) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Hopf.supported_bifurcations/1 Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_supported_bifurcations.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "amplitude growth rate analysis" do
    detector = Hopf.new()

    growth_scenarios = [
      {"Slow growth", generate_hopf_signal(1000, 0.1, 0.005)},
      {"Medium growth", generate_hopf_signal(1000, 0.1, 0.02)},
      {"Fast growth", generate_hopf_signal(1000, 0.1, 0.05)},
      {"Variable growth", 1..1000 |> Enum.map(fn i ->
        growth = 0.01 * :math.sin(i / 50)
        amplitude = 0.1 * (1 + growth * i)
        amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
      end)}
    ]

    benchmark_data = for {name, signal} <- growth_scenarios do
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Amplitude Growth Rate Performance Analysis",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_amplitude_growth.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "phase dynamics analysis" do
    detector = Hopf.new(phase_tolerance: 0.1)

    phase_scenarios = [
      {"Coherent phase", generate_hopf_signal(1000, 0.1)},
      {"Phase drift", 1..1000 |> Enum.map(fn i ->
        # Slowly changing phase
        phase = 0.01 * i
        0.5 * :math.sin(2 * :math.pi() * 0.1 * i + phase)
      end)},
      {"Phase jumps", 1..1000 |> Enum.map(fn i ->
        # Occasional phase jumps
        phase = if rem(i, 200) == 0, do: :math.pi() / 4, else: 0
        0.5 * :math.sin(2 * :math.pi() * 0.1 * i + phase)
      end)},
      {"Random phase", 1..1000 |> Enum.map(fn i ->
        phase = (:rand.uniform() - 0.5) * 0.5
        0.5 * :math.sin(2 * :math.pi() * 0.1 * i + phase)
      end)}
    ]

    benchmark_data = for {name, signal} <- phase_scenarios do
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Phase Dynamics Performance Analysis",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_phase_dynamics.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "edge case performance" do
    detector = Hopf.new()

    edge_cases = [
      {"All zeros", List.duplicate(0.0, 1000)},
      {"Constant value", List.duplicate(42.0, 1000)},
      {"Single spike", [0.0] ++ [100.0] ++ List.duplicate(0.0, 998)},
      {"Alternating ±1", Enum.take(Stream.cycle([1.0, -1.0]), 1000)},
      {"Very small values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e-10)},
      {"Very large values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e6)},
      {"Step function", List.duplicate(0.0, 500) ++ List.duplicate(1.0, 500)}
    ]

    benchmark_data = for {name, signal} <- edge_cases do
      {name, fn -> Hopf.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Edge Case Detection Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/hopf_edge_cases.html"
      }
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end