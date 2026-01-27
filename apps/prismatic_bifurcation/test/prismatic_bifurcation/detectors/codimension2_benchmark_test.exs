defmodule PrismaticBifurcation.Detectors.Codimension2BenchmarkTest do
  @moduledoc """
  Benchee performance tests for Codimension-2 bifurcation detector.

  Measures performance characteristics across different higher-order
  bifurcation scenarios, signal lengths, detector configurations, and
  mathematical complexity to establish baselines for detection.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detectors.Codimension2

  # Signal generators for different codimension-2 scenarios
  defp generate_bogdanov_takens_signal(length) do
    # Zero eigenvalue + simple zero characteristic
    1..length
    |> Enum.map(fn i ->
      t = i / length
      # BT normal form approximation
      x = t * 0.1 + t * t * 0.05
      if rem(i, 10) == 0, do: x + 0.1, else: x
    end)
  end

  defp generate_cusp_signal(length) do
    # Two saddle-nodes merging
    1..length
    |> Enum.map(fn i ->
      t = (i - length / 2) / (length / 4)
      # Cusp catastrophe: x^3 + ax
      a = 0.1 * :math.sin(i * 0.1)
      x = t + a
      x * x * x + a * x
    end)
  end

  defp generate_bautin_signal(length) do
    # Degenerate Hopf bifurcation
    1..length
    |> Enum.map(fn i ->
      # Hopf with higher-order terms
      amplitude = 0.1 + 0.01 * :math.sin(i / 20)
      frequency = 0.1 + 0.001 * i / length
      base_osc = amplitude * :math.sin(2 * :math.pi() * frequency * i)
      # Add degeneracy
      degeneracy = 0.05 * :math.sin(3 * 2 * :math.pi() * frequency * i)
      base_osc + degeneracy
    end)
  end

  defp generate_parameter_dependent_signal(length, param1, param2) do
    # Two-parameter dependent system
    1..length
    |> Enum.map(fn i ->
      t = i / length
      # System depending on two parameters
      x = param1 * t + param2 * t * t
      noise = (:rand.uniform() - 0.5) * 0.01
      x + noise
    end)
  end

  defp generate_higher_order_signal(length) do
    # Complex higher-order dynamics
    1..length
    |> Enum.map(fn i ->
      # Multiple nonlinear terms
      t = i / 100
      x = :math.sin(t) + 0.1 * :math.sin(3 * t) + 0.05 * :math.sin(5 * t)
      # Higher-order modulation
      x * (1 + 0.1 * :math.cos(t / 5))
    end)
  end

  defp generate_transitional_signal(length) do
    # Signal transitioning through codim-2 point
    mid = div(length, 2)

    before = for _ <- 1..mid, do: (:rand.uniform() - 0.5) * 0.1

    after_phase = for i <- 1..(length - mid) do
      # Sudden qualitative change
      if i < 20 do
        (:rand.uniform() - 0.5) * 0.5
      else
        growth = :math.exp(i / 50) * 0.1
        growth * (:rand.uniform() - 0.5)
      end
    end

    before ++ after_phase
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across parameter configurations" do
    Benchee.run(
      %{
        "Default parameters" => fn ->
          Codimension2.new()
        end,
        "High sensitivity" => fn ->
          Codimension2.new(sensitivity: 0.05)
        end,
        "Low sensitivity" => fn ->
          Codimension2.new(sensitivity: 0.3)
        end,
        "Large window" => fn ->
          Codimension2.new(window_size: 200, min_samples: 100)
        end,
        "Small window" => fn ->
          Codimension2.new(window_size: 50, min_samples: 25)
        end,
        "Complex config" => fn ->
          Codimension2.new(
            sensitivity: 0.08,
            window_size: 150,
            min_samples: 75
          )
        end
      },
      title: "Codimension2.new/1 Performance by Configuration",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_new.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal length" do
    detector = Codimension2.new()

    signal_lengths = [
      {"100 samples", 100},
      {"500 samples", 500},
      {"1,000 samples", 1000},
      {"2,500 samples", 2500},
      {"5,000 samples", 5000}
    ]

    benchmark_data = for {name, length} <- signal_lengths do
      signal = generate_cusp_signal(length)
      {name, fn -> Codimension2.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Codimension2.detect/3 Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_detect_by_length.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by bifurcation type" do
    detector = Codimension2.new()
    length = 1000

    Benchee.run(
      %{
        "Bogdanov-Takens" => fn ->
          signal = generate_bogdanov_takens_signal(length)
          Codimension2.detect(detector, signal)
        end,
        "Cusp bifurcation" => fn ->
          signal = generate_cusp_signal(length)
          Codimension2.detect(detector, signal)
        end,
        "Bautin bifurcation" => fn ->
          signal = generate_bautin_signal(length)
          Codimension2.detect(detector, signal)
        end,
        "Two-parameter system" => fn ->
          signal = generate_parameter_dependent_signal(length, 0.1, 0.05)
          Codimension2.detect(detector, signal)
        end,
        "Higher-order dynamics" => fn ->
          signal = generate_higher_order_signal(length)
          Codimension2.detect(detector, signal)
        end,
        "Transitional signal" => fn ->
          signal = generate_transitional_signal(length)
          Codimension2.detect(detector, signal)
        end,
        "Random noise" => fn ->
          signal = for _ <- 1..length, do: (:rand.uniform() - 0.5) * 2
          Codimension2.detect(detector, signal)
        end
      },
      title: "Codimension2.detect/3 Performance by Bifurcation Type",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_bifurcation_types.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by sensitivity threshold" do
    signal = generate_cusp_signal(1000)

    sensitivity_configs = [
      {"Very sensitive (0.01)", 0.01},
      {"Sensitive (0.05)", 0.05},
      {"Moderate (0.1)", 0.1},
      {"Conservative (0.2)", 0.2},
      {"Very conservative (0.5)", 0.5}
    ]

    benchmark_data = for {name, sensitivity} <- sensitivity_configs do
      detector = Codimension2.new(sensitivity: sensitivity)
      {name, fn -> Codimension2.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Codimension2.detect/3 Performance by Sensitivity",
      time: 4,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_sensitivity.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by window size" do
    signal = generate_bogdanov_takens_signal(2000)

    window_configs = [
      {"Small window (50)", 50},
      {"Medium window (100)", 100},
      {"Large window (200)", 200},
      {"Very large (400)", 400}
    ]

    benchmark_data = for {name, window_size} <- window_configs do
      detector = Codimension2.new(window_size: window_size, min_samples: div(window_size, 2))
      {name, fn -> Codimension2.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Codimension2.detect/3 Performance by Window Size",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_window_sizes.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark mathematical complexity analysis" do
    length = 1500

    # Create signals with different mathematical complexities
    polynomial_signal = 1..length |> Enum.map(fn i ->
      t = i / length
      t + 0.5 * t * t + 0.1 * t * t * t
    end)

    trigonometric_signal = 1..length |> Enum.map(fn i ->
      t = i / 100
      :math.sin(t) + 0.3 * :math.sin(1.7 * t) + 0.1 * :math.sin(2.3 * t)
    end)

    exponential_signal = 1..length |> Enum.map(fn i ->
      t = i / length
      :math.exp(-t) * :math.sin(10 * t)
    end)

    mixed_signal = 1..length |> Enum.map(fn i ->
      t = i / length
      poly = t * t * t - 1.5 * t * t + 0.6 * t
      trig = 0.2 * :math.sin(5 * t)
      exp_decay = :math.exp(-2 * t)
      (poly + trig) * exp_decay
    end)

    detector = Codimension2.new()

    Benchee.run(
      %{
        "Polynomial (cubic)" => fn ->
          Codimension2.detect(detector, polynomial_signal)
        end,
        "Multi-frequency trig" => fn ->
          Codimension2.detect(detector, trigonometric_signal)
        end,
        "Exponential decay" => fn ->
          Codimension2.detect(detector, exponential_signal)
        end,
        "Mixed complexity" => fn ->
          Codimension2.detect(detector, mixed_signal)
        end
      },
      title: "Mathematical Complexity Performance Analysis",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_mathematical_complexity.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "memory usage patterns for large signals" do
    detector = Codimension2.new()

    large_signals = [
      {"5K Bogdanov-Takens", generate_bogdanov_takens_signal(5_000)},
      {"10K Cusp", generate_cusp_signal(10_000)},
      {"15K Bautin", generate_bautin_signal(15_000)},
      {"20K Higher-order", generate_higher_order_signal(20_000)}
    ]

    benchmark_data = for {name, signal} <- large_signals do
      {name, fn -> Codimension2.detect(detector, signal) end}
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
        file: "test/benchmarks/codimension2_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "supported_bifurcations/1 performance" do
    detectors = [
      {"Default detector", Codimension2.new()},
      {"High sensitivity", Codimension2.new(sensitivity: 0.01)},
      {"Large window", Codimension2.new(window_size: 300, min_samples: 150)},
      {"Complex config", Codimension2.new(
        sensitivity: 0.06,
        window_size: 180,
        min_samples: 90
      )}
    ]

    benchmark_data = for {name, detector} <- detectors do
      {name, fn -> Codimension2.supported_bifurcations(detector) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Codimension2.supported_bifurcations/1 Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_supported_bifurcations.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "parameter space analysis" do
    detector = Codimension2.new()

    parameter_scenarios = [
      {"Low param values", generate_parameter_dependent_signal(1000, 0.01, 0.005)},
      {"Medium param values", generate_parameter_dependent_signal(1000, 0.1, 0.05)},
      {"High param values", generate_parameter_dependent_signal(1000, 0.5, 0.3)},
      {"Asymmetric params", generate_parameter_dependent_signal(1000, 0.3, 0.05)},
      {"Negative params", generate_parameter_dependent_signal(1000, -0.1, 0.1)}
    ]

    benchmark_data = for {name, signal} <- parameter_scenarios do
      {name, fn -> Codimension2.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Parameter Space Analysis Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/codimension2_parameter_space.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "edge case performance" do
    detector = Codimension2.new()

    edge_cases = [
      {"All zeros", List.duplicate(0.0, 1000)},
      {"Constant positive", List.duplicate(42.0, 1000)},
      {"Constant negative", List.duplicate(-42.0, 1000)},
      {"Alternating ±1", Enum.take(Stream.cycle([1.0, -1.0]), 1000)},
      {"Single outlier", List.duplicate(0.1, 500) ++ [100.0] ++ List.duplicate(0.1, 499)},
      {"Linear trend", Enum.to_list(1..1000) |> Enum.map(&(&1 / 1000))},
      {"Very small values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e-12)},
      {"Very large values", for(_ <- 1..1000, do: :rand.uniform() * 1.0e8)}
    ]

    benchmark_data = for {name, signal} <- edge_cases do
      {name, fn -> Codimension2.detect(detector, signal) end}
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
        file: "test/benchmarks/codimension2_edge_cases.html"
      }
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end