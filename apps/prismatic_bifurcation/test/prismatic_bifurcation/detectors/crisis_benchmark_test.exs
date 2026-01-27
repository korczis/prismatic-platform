defmodule PrismaticBifurcation.Detectors.CrisisBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Crisis bifurcation detector.

  Measures performance characteristics across different crisis scenarios,
  signal lengths, detector configurations, and mathematical complexity to
  establish baselines for crisis bifurcation detection.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detectors.Crisis

  # Signal generators for different crisis scenarios
  defp generate_interior_crisis_signal(length) do
    # Sudden expansion of attractor (interior crisis)
    mid_point = div(length, 2)
    stable_phase = for _ <- 1..mid_point, do: (:rand.uniform() - 0.5) * 0.2

    # Crisis: sudden expansion
    expansion_phase = for _ <- 1..(length - mid_point) do
      (:rand.uniform() - 0.5) * 1.5  # 7.5x larger range
    end

    stable_phase ++ expansion_phase
  end

  defp generate_boundary_crisis_signal(length) do
    # Attractor destruction/reconstruction (boundary crisis)
    quarter = div(length, 4)

    # Initial chaotic regime
    chaotic_phase = for _ <- 1..quarter do
      :math.sin(:rand.uniform() * 10) * 0.5
    end

    # Crisis transition - near destruction
    crisis_phase = for _ <- 1..quarter do
      if :rand.uniform() > 0.7 do
        (:rand.uniform() - 0.5) * 2.0  # Occasional large excursions
      else
        (:rand.uniform() - 0.5) * 0.1  # Mostly small values
      end
    end

    # Post-crisis regime
    post_crisis = for _ <- 1..(length - 2 * quarter) do
      :math.sin(:rand.uniform() * 15) * 0.8  # Different attractor
    end

    chaotic_phase ++ crisis_phase ++ post_crisis
  end

  defp generate_gradual_expansion_signal(length) do
    # Gradual expansion (not a crisis)
    1..length
    |> Enum.map(fn i ->
      expansion_factor = 1 + (i / length) * 2  # Gradual 3x expansion
      (:rand.uniform() - 0.5) * 0.2 * expansion_factor
    end)
  end

  defp generate_multi_crisis_signal(length) do
    # Multiple crises in sequence
    segment_length = div(length, 3)

    stable1 = for _ <- 1..segment_length, do: (:rand.uniform() - 0.5) * 0.1
    crisis1 = for _ <- 1..segment_length, do: (:rand.uniform() - 0.5) * 0.8
    crisis2 = for _ <- 1..(length - 2 * segment_length), do: (:rand.uniform() - 0.5) * 1.5

    stable1 ++ crisis1 ++ crisis2
  end

  defp generate_chaotic_signal(length) do
    # Pure chaotic signal without crises
    1..length
    |> Enum.map(fn i ->
      # Lorenz-like dynamics approximation
      x = :math.sin(i * 0.1) + 0.3 * :math.sin(i * 0.17)
      y = :math.cos(i * 0.13) + 0.2 * :math.cos(i * 0.23)
      x + y * 0.5
    end)
  end

  defp generate_intermittent_signal(length) do
    # Intermittency (Type-I)
    1..length
    |> Enum.map(fn i ->
      if rem(i, 100) < 80 do
        # Laminar phase
        0.1 * :math.sin(i * 0.05) + (:rand.uniform() - 0.5) * 0.05
      else
        # Burst phase
        (:rand.uniform() - 0.5) * 2.0
      end
    end)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across parameter configurations" do
    Benchee.run(
      %{
        "Default parameters" => fn ->
          Crisis.new()
        end,
        "High sensitivity" => fn ->
          Crisis.new(expansion_threshold: 0.2, lyapunov_threshold: 0.05)
        end,
        "Conservative" => fn ->
          Crisis.new(expansion_threshold: 0.8, lyapunov_threshold: 0.3)
        end,
        "Large window" => fn ->
          Crisis.new(window_size: 200, min_samples: 100)
        end,
        "Small window" => fn ->
          Crisis.new(window_size: 50, min_samples: 25)
        end,
        "Complex config" => fn ->
          Crisis.new(
            expansion_threshold: 0.35,
            lyapunov_threshold: 0.08,
            window_size: 150,
            min_samples: 75
          )
        end
      },
      title: "Crisis.new/1 Performance by Configuration",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_new.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal length" do
    detector = Crisis.new()

    signal_lengths = [
      {"100 samples", 100},
      {"500 samples", 500},
      {"1,000 samples", 1000},
      {"2,500 samples", 2500},
      {"5,000 samples", 5000}
    ]

    benchmark_data = for {name, length} <- signal_lengths do
      signal = generate_interior_crisis_signal(length)
      {name, fn -> Crisis.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Crisis.detect/3 Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_detect_by_length.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by crisis characteristics" do
    detector = Crisis.new()
    length = 1000

    Benchee.run(
      %{
        "Interior crisis" => fn ->
          signal = generate_interior_crisis_signal(length)
          Crisis.detect(detector, signal)
        end,
        "Boundary crisis" => fn ->
          signal = generate_boundary_crisis_signal(length)
          Crisis.detect(detector, signal)
        end,
        "Multi-crisis sequence" => fn ->
          signal = generate_multi_crisis_signal(length)
          Crisis.detect(detector, signal)
        end,
        "Gradual expansion (no crisis)" => fn ->
          signal = generate_gradual_expansion_signal(length)
          Crisis.detect(detector, signal)
        end,
        "Pure chaotic signal" => fn ->
          signal = generate_chaotic_signal(length)
          Crisis.detect(detector, signal)
        end,
        "Intermittent dynamics" => fn ->
          signal = generate_intermittent_signal(length)
          Crisis.detect(detector, signal)
        end,
        "White noise" => fn ->
          signal = for _ <- 1..length, do: (:rand.uniform() - 0.5) * 2
          Crisis.detect(detector, signal)
        end
      },
      title: "Crisis.detect/3 Performance by Signal Type",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_signal_types.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by expansion threshold" do
    signal = generate_interior_crisis_signal(1000)

    threshold_configs = [
      {"Very sensitive (0.1)", 0.1},
      {"Sensitive (0.3)", 0.3},
      {"Moderate (0.5)", 0.5},
      {"Conservative (0.7)", 0.7},
      {"Very conservative (0.9)", 0.9}
    ]

    benchmark_data = for {name, threshold} <- threshold_configs do
      detector = Crisis.new(expansion_threshold: threshold)
      {name, fn -> Crisis.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Crisis.detect/3 Performance by Expansion Threshold",
      time: 4,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_expansion_thresholds.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by window size" do
    signal = generate_boundary_crisis_signal(2000)

    window_configs = [
      {"Small window (50)", 50},
      {"Medium window (100)", 100},
      {"Large window (200)", 200},
      {"Very large (400)", 400}
    ]

    benchmark_data = for {name, window_size} <- window_configs do
      detector = Crisis.new(window_size: window_size, min_samples: div(window_size, 2))
      {name, fn -> Crisis.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Crisis.detect/3 Performance by Window Size",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_window_sizes.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark mathematical analysis functions" do
    length = 1500

    # Create signals with different mathematical properties
    exponential_growth = 1..length |> Enum.map(fn i ->
      base_chaos = :math.sin(i * 0.1) * 0.2
      growth = :math.exp(i / 500) * 0.01
      base_chaos + growth
    end)

    power_law_signal = 1..length |> Enum.map(fn i ->
      # Power law scaling
      amplitude = :math.pow(i / 100, 1.5) * 0.1
      phase_chaos = :math.sin(i * 0.15 + :rand.uniform() * 0.5)
      amplitude * phase_chaos
    end)

    fractal_signal = 1..length |> Enum.map(fn i ->
      # Self-similar structure at different scales
      sum = for scale <- [1, 3, 9, 27], reduce: 0 do
        acc -> acc + :math.sin(i * 0.1 * scale) / scale
      end
      sum * 0.5
    end)

    detector = Crisis.new()

    Benchee.run(
      %{
        "Exponential growth crisis" => fn ->
          Crisis.detect(detector, exponential_growth)
        end,
        "Power law expansion" => fn ->
          Crisis.detect(detector, power_law_signal)
        end,
        "Fractal structure" => fn ->
          Crisis.detect(detector, fractal_signal)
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
        file: "test/benchmarks/crisis_mathematical_functions.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "memory usage patterns for large signals" do
    detector = Crisis.new()

    large_signals = [
      {"5K interior crisis", generate_interior_crisis_signal(5_000)},
      {"10K boundary crisis", generate_boundary_crisis_signal(10_000)},
      {"15K multi-crisis", generate_multi_crisis_signal(15_000)},
      {"20K chaotic", generate_chaotic_signal(20_000)}
    ]

    benchmark_data = for {name, signal} <- large_signals do
      {name, fn -> Crisis.detect(detector, signal) end}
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
        file: "test/benchmarks/crisis_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "supported_bifurcations/1 performance" do
    detectors = [
      {"Default detector", Crisis.new()},
      {"High sensitivity", Crisis.new(expansion_threshold: 0.1, lyapunov_threshold: 0.01)},
      {"Large window", Crisis.new(window_size: 300, min_samples: 150)},
      {"Complex config", Crisis.new(
        expansion_threshold: 0.25,
        lyapunov_threshold: 0.06,
        window_size: 180,
        min_samples: 90
      )}
    ]

    benchmark_data = for {name, detector} <- detectors do
      {name, fn -> Crisis.supported_bifurcations(detector) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Crisis.supported_bifurcations/1 Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_supported_bifurcations.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "lyapunov exponent analysis scaling" do
    detector = Crisis.new()

    lyapunov_scenarios = [
      {"Stable (negative)", (for _ <- 1..1000, do: 0.1 * :math.sin(:rand.uniform() * 5))},
      {"Marginally stable", (for i <- 1..1000, do: 0.1 * :math.sin(i * 0.1) * (1 + 0.001 * i))},
      {"Chaotic (positive)", generate_chaotic_signal(1000)},
      {"Hyperchaotic", (for i <- 1..1000, do: :math.sin(i * 0.1) + 0.5 * :math.sin(i * 0.17) + 0.3 * :math.sin(i * 0.23))}
    ]

    benchmark_data = for {name, signal} <- lyapunov_scenarios do
      {name, fn -> Crisis.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Lyapunov Exponent Analysis Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_lyapunov_analysis.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "attractor analysis performance" do
    detector = Crisis.new()

    attractor_scenarios = [
      {"Fixed point", List.duplicate(1.5, 1000)},
      {"Limit cycle", (for i <- 1..1000, do: :math.sin(2 * :math.pi * i / 50))},
      {"Torus (quasi-periodic)",
       (for i <- 1..1000,
            do: :math.sin(2 * :math.pi * i / 50) + 0.5 * :math.sin(2 * :math.pi * i / 73))},
      {"Strange attractor", generate_chaotic_signal(1000)},
      {"Switching attractors",
       Enum.concat([
         (for _ <- 1..500, do: :math.sin(:rand.uniform() * 10) * 0.5),
         (for _ <- 1..500, do: :math.cos(:rand.uniform() * 15) * 0.8)
       ])}
    ]

    benchmark_data = for {name, signal} <- attractor_scenarios do
      {name, fn -> Crisis.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Attractor Analysis Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/crisis_attractor_analysis.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "edge case performance" do
    detector = Crisis.new()

    edge_cases = [
      {"All zeros", List.duplicate(0.0, 1000)},
      {"Constant value", List.duplicate(42.0, 1000)},
      {"Single outlier", List.duplicate(0.1, 500) ++ [10.0] ++ List.duplicate(0.1, 499)},
      {"Step function", List.duplicate(0.0, 500) ++ List.duplicate(1.0, 500)},
      {"Alternating ±1", Enum.take(Stream.cycle([1.0, -1.0]), 1000)},
      {"Very small values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e-12)},
      {"Very large values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e8)},
      {"Linear ramp", Enum.to_list(1..1000) |> Enum.map(&(&1 / 1000))}
    ]

    benchmark_data = for {name, signal} <- edge_cases do
      {name, fn -> Crisis.detect(detector, signal) end}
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
        file: "test/benchmarks/crisis_edge_cases.html"
      }
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end