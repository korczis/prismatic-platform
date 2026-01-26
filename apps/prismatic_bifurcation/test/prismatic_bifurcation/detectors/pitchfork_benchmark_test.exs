defmodule PrismaticBifurcation.Detectors.PitchforkBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Pitchfork bifurcation detector.

  Measures performance characteristics across different signal types,
  lengths, detector configurations, and mathematical complexity to
  establish baselines for pitchfork bifurcation detection.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detectors.Pitchfork

  # Signal generators for different scenarios
  defp generate_symmetric_signal(length) do
    1..length
    |> Enum.map(fn i -> :math.sin(i * 0.1) + (:rand.uniform() - 0.5) * 0.1 end)
  end

  defp generate_asymmetric_signal(length, asymmetry_factor \\ 0.7) do
    split_point = round(length * asymmetry_factor)

    positive_part = for _ <- 1..split_point do
      abs(:rand.normal()) + 0.5
    end

    negative_part = for _ <- 1..(length - split_point) do
      -abs(:rand.normal()) * 0.3
    end

    Enum.shuffle(positive_part ++ negative_part)
  end

  defp generate_supercritical_signal(length) do
    # Characteristic: positive skewness, one dominant mode with tail
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.2 do
        abs(:rand.normal()) + 1.0  # Main positive mode
      else
        :rand.normal() * 0.1  # Small negative tail
      end
    end)
  end

  defp generate_subcritical_signal(length) do
    # Characteristic: negative skewness, negative dominant mode
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.2 do
        -abs(:rand.normal()) - 1.0  # Main negative mode
      else
        :rand.normal() * 0.1  # Small positive tail
      end
    end)
  end

  defp generate_bimodal_signal(length) do
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() > 0.5 do
        1.5 + :rand.normal() * 0.3  # Mode 1
      else
        -1.5 + :rand.normal() * 0.3  # Mode 2
      end
    end)
  end

  defp generate_noisy_signal(length, noise_level \\ 1.0) do
    1..length
    |> Enum.map(fn _ -> :rand.normal() * noise_level end)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across parameter configurations" do
    Benchee.run(
      %{
        "Default parameters" => fn ->
          Pitchfork.new()
        end,
        "High sensitivity" => fn ->
          Pitchfork.new(symmetry_threshold: 0.05)
        end,
        "Low sensitivity" => fn ->
          Pitchfork.new(symmetry_threshold: 0.5)
        end,
        "Large window" => fn ->
          Pitchfork.new(window_size: 500)
        end,
        "Small window" => fn ->
          Pitchfork.new(window_size: 25)
        end,
        "Complex config" => fn ->
          Pitchfork.new(symmetry_threshold: 0.075, window_size: 200, min_samples: 100)
        end
      },
      title: "Pitchfork.new/1 Performance by Configuration",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_new.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal length" do
    detector = Pitchfork.new()

    signal_lengths = [
      {"100 samples", 100},
      {"500 samples", 500},
      {"1,000 samples", 1000},
      {"5,000 samples", 5000},
      {"10,000 samples", 10000}
    ]

    benchmark_data = for {name, length} <- signal_lengths do
      signal = generate_asymmetric_signal(length)
      {name, fn -> Pitchfork.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Pitchfork.detect/3 Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_detect_by_length.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal characteristics" do
    detector = Pitchfork.new()
    length = 1000

    Benchee.run(
      %{
        "Symmetric signal" => fn ->
          signal = generate_symmetric_signal(length)
          Pitchfork.detect(detector, signal)
        end,
        "Asymmetric signal" => fn ->
          signal = generate_asymmetric_signal(length, 0.8)
          Pitchfork.detect(detector, signal)
        end,
        "Supercritical pattern" => fn ->
          signal = generate_supercritical_signal(length)
          Pitchfork.detect(detector, signal)
        end,
        "Subcritical pattern" => fn ->
          signal = generate_subcritical_signal(length)
          Pitchfork.detect(detector, signal)
        end,
        "Bimodal distribution" => fn ->
          signal = generate_bimodal_signal(length)
          Pitchfork.detect(detector, signal)
        end,
        "High noise signal" => fn ->
          signal = generate_noisy_signal(length, 2.0)
          Pitchfork.detect(detector, signal)
        end,
        "Low noise signal" => fn ->
          signal = generate_noisy_signal(length, 0.1)
          Pitchfork.detect(detector, signal)
        end
      },
      title: "Pitchfork.detect/3 Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_signal_types.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by symmetry threshold" do
    signal = generate_asymmetric_signal(1000, 0.6)

    threshold_configs = [
      {"Very sensitive (0.01)", 0.01},
      {"Sensitive (0.05)", 0.05},
      {"Moderate (0.1)", 0.1},
      {"Conservative (0.3)", 0.3},
      {"Very conservative (0.7)", 0.7}
    ]

    benchmark_data = for {name, threshold} <- threshold_configs do
      detector = Pitchfork.new(symmetry_threshold: threshold)
      {name, fn -> Pitchfork.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Pitchfork.detect/3 Performance by Symmetry Threshold",
      time: 4,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_thresholds.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark mathematical computations" do
    length = 2000

    # Create signals with different mathematical properties
    uniform_signal = 1..length |> Enum.map(fn i -> i / length end)
    exponential_signal = 1..length |> Enum.map(fn i -> :math.exp(-i / (length / 5)) end)
    polynomial_signal = 1..length |> Enum.map(fn i ->
      x = i / length
      x * x * x - 2 * x * x + x
    end)
    trigonometric_signal = 1..length |> Enum.map(fn i ->
      :math.sin(i * 0.05) + :math.cos(i * 0.03) * 0.5
    end)
    power_law_signal = 1..length |> Enum.map(fn i ->
      :math.pow(i / length, 2.5) * (if rem(i, 2) == 0, do: 1, else: -1)
    end)

    detector = Pitchfork.new()

    Benchee.run(
      %{
        "Uniform distribution" => fn ->
          Pitchfork.detect(detector, uniform_signal)
        end,
        "Exponential decay" => fn ->
          Pitchfork.detect(detector, exponential_signal)
        end,
        "Polynomial trend" => fn ->
          Pitchfork.detect(detector, polynomial_signal)
        end,
        "Trigonometric mix" => fn ->
          Pitchfork.detect(detector, trigonometric_signal)
        end,
        "Power law" => fn ->
          Pitchfork.detect(detector, power_law_signal)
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
        file: "test/benchmarks/pitchfork_mathematical_functions.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "memory usage patterns for large signals" do
    detector = Pitchfork.new()

    large_signals = [
      {"10K asymmetric", generate_asymmetric_signal(10_000)},
      {"25K supercritical", generate_supercritical_signal(25_000)},
      {"50K bimodal", generate_bimodal_signal(50_000)},
      {"100K noisy", generate_noisy_signal(100_000)}
    ]

    benchmark_data = for {name, signal} <- large_signals do
      {name, fn -> Pitchfork.detect(detector, signal) end}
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
        file: "test/benchmarks/pitchfork_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "supported_bifurcations/1 performance" do
    detectors = [
      {"Default detector", Pitchfork.new()},
      {"High threshold", Pitchfork.new(symmetry_threshold: 0.5)},
      {"Large window", Pitchfork.new(window_size: 1000)},
      {"Complex config", Pitchfork.new(
        symmetry_threshold: 0.025,
        window_size: 300,
        min_samples: 150
      )}
    ]

    benchmark_data = for {name, detector} <- detectors do
      {name, fn -> Pitchfork.supported_bifurcations(detector) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Pitchfork.supported_bifurcations/1 Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_supported_bifurcations.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "skewness computation scaling" do
    detector = Pitchfork.new()

    skewness_scenarios = [
      {"High positive skew", generate_high_skew_signal(1000, :positive)},
      {"High negative skew", generate_high_skew_signal(1000, :negative)},
      {"Low skewness", generate_low_skew_signal(1000)},
      {"Mixed skewness", generate_mixed_skew_signal(1000)}
    ]

    benchmark_data = for {name, signal} <- skewness_scenarios do
      {name, fn -> Pitchfork.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Skewness Computation Performance by Distribution Type",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_skewness_computation.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "detector configuration impact" do
    signal = generate_bimodal_signal(1000)

    configurations = [
      {"Minimal config", Pitchfork.new(min_samples: 10)},
      {"Conservative", Pitchfork.new(symmetry_threshold: 0.8, min_samples: 200)},
      {"Balanced", Pitchfork.new(symmetry_threshold: 0.2, window_size: 150)},
      {"Aggressive", Pitchfork.new(symmetry_threshold: 0.01, min_samples: 25)}
    ]

    benchmark_data = for {name, detector} <- configurations do
      {name, fn -> Pitchfork.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detector Configuration Impact on Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/pitchfork_configuration_impact.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "edge case performance" do
    detector = Pitchfork.new()

    edge_cases = [
      {"All zeros", List.duplicate(0.0, 1000)},
      {"All positive", List.duplicate(42.0, 1000)},
      {"All negative", List.duplicate(-42.0, 1000)},
      {"Alternating ±1", Enum.take(Stream.cycle([1.0, -1.0]), 1000)},
      {"Single spike", [0.0] ++ [100.0] ++ List.duplicate(0.0, 998)},
      {"Very small values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e-10)},
      {"Very large values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e10)}
    ]

    benchmark_data = for {name, signal} <- edge_cases do
      {name, fn -> Pitchfork.detect(detector, signal) end}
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
        file: "test/benchmarks/pitchfork_edge_cases.html"
      }
    )
  end

  # Specialized signal generators for benchmarks
  defp generate_high_skew_signal(length, direction) do
    case direction do
      :positive ->
        # Exponential-like distribution (high positive skew)
        1..length
        |> Enum.map(fn _ ->
          base = :rand.uniform()
          :math.pow(base, 3)  # Power < 1 creates positive skew
        end)

      :negative ->
        # Negative exponential-like distribution
        1..length
        |> Enum.map(fn _ ->
          base = :rand.uniform()
          -:math.pow(base, 0.3)  # Negative of power > 1 creates negative skew
        end)
    end
  end

  defp generate_low_skew_signal(length) do
    # Near-normal distribution with low skewness
    1..length
    |> Enum.map(fn _ -> :rand.normal() end)
  end

  defp generate_mixed_skew_signal(length) do
    # Mix of different skewness patterns
    part1 = for _ <- 1..div(length, 3), do: :rand.uniform()
    part2 = for _ <- 1..div(length, 3), do: -:rand.uniform()
    part3 = for _ <- 1..(length - 2 * div(length, 3)), do: :rand.normal() * 0.1

    Enum.shuffle(part1 ++ part2 ++ part3)
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end