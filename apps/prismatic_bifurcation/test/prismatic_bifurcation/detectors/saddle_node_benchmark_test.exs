defmodule PrismaticBifurcation.Detectors.SaddleNodeBenchmarkTest do
  @moduledoc """
  Benchee performance tests for PrismaticBifurcation.Detectors.SaddleNode detector.

  Measures performance characteristics across different signal sizes, complexity levels,
  detection parameters, and signal characteristics to establish performance baselines
  for saddle-node bifurcation detection operations.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detectors.SaddleNode

  # Signal generators for different scenarios
  defp generate_constant_signal(length, value \\ 1.0) do
    List.duplicate(value, length)
  end

  defp generate_noisy_signal(length, noise_level \\ 0.1) do
    1..length
    |> Enum.map(fn _ -> 1.0 + (:rand.uniform() - 0.5) * noise_level end)
  end

  defp generate_step_signal(length, step_position \\ nil) do
    step_pos = step_position || div(length, 2)

    1..length
    |> Enum.map(fn i ->
      if i <= step_pos do
        1.0 + (:rand.uniform() - 0.5) * 0.05
      else
        3.0 + (:rand.uniform() - 0.5) * 0.05
      end
    end)
  end

  defp generate_multi_step_signal(length, steps \\ 3) do
    step_size = div(length, steps)

    1..length
    |> Enum.map(fn i ->
      step_level = div(i - 1, step_size) * 2.0
      step_level + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_smooth_transition(length) do
    1..length
    |> Enum.map(fn i ->
      # Smooth transition using tanh
      x = (i - length/2) / (length/10)
      :math.tanh(x) + (:rand.uniform() - 0.5) * 0.05
    end)
  end

  defp generate_oscillatory_signal(length, frequency \\ 0.1) do
    1..length
    |> Enum.map(fn i ->
      :math.sin(i * frequency) + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across different parameter combinations" do
    Benchee.run(
      %{
        "Default parameters" => fn ->
          SaddleNode.new()
        end,
        "High threshold (0.5)" => fn ->
          SaddleNode.new(threshold: 0.5)
        end,
        "Low threshold (0.01)" => fn ->
          SaddleNode.new(threshold: 0.01)
        end,
        "Large window (500)" => fn ->
          SaddleNode.new(window_size: 500)
        end,
        "Small window (25)" => fn ->
          SaddleNode.new(window_size: 25)
        end,
        "Complex config" => fn ->
          SaddleNode.new(threshold: 0.075, window_size: 150, min_samples: 75)
        end
      },
      title: "SaddleNode.new/1 Performance by Parameter Configuration",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_new.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by signal length" do
    detector = SaddleNode.new()

    signal_lengths = [
      {"100 samples", 100},
      {"500 samples", 500},
      {"1,000 samples", 1000},
      {"5,000 samples", 5000},
      {"10,000 samples", 10000}
    ]

    benchmark_data = for {name, length} <- signal_lengths do
      signal = generate_step_signal(length)
      {name, fn -> SaddleNode.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "SaddleNode.detect/3 Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_detect_by_length.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by signal characteristics" do
    detector = SaddleNode.new(threshold: 0.1)
    length = 1000

    Benchee.run(
      %{
        "Constant signal" => fn ->
          signal = generate_constant_signal(length)
          SaddleNode.detect(detector, signal)
        end,
        "Low noise signal" => fn ->
          signal = generate_noisy_signal(length, 0.05)
          SaddleNode.detect(detector, signal)
        end,
        "High noise signal" => fn ->
          signal = generate_noisy_signal(length, 1.0)
          SaddleNode.detect(detector, signal)
        end,
        "Step transition" => fn ->
          signal = generate_step_signal(length)
          SaddleNode.detect(detector, signal)
        end,
        "Multi-step signal" => fn ->
          signal = generate_multi_step_signal(length, 4)
          SaddleNode.detect(detector, signal)
        end,
        "Smooth transition" => fn ->
          signal = generate_smooth_transition(length)
          SaddleNode.detect(detector, signal)
        end,
        "Oscillatory signal" => fn ->
          signal = generate_oscillatory_signal(length, 0.05)
          SaddleNode.detect(detector, signal)
        end
      },
      title: "SaddleNode.detect/3 Performance by Signal Characteristics",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_signal_types.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark detect/3 by window size configuration" do
    signal = generate_step_signal(2000)

    window_configs = [
      {"Small windows (25)", 25},
      {"Medium windows (100)", 100},
      {"Large windows (200)", 200},
      {"Very large windows (500)", 500},
      {"Huge windows (1000)", 1000}
    ]

    benchmark_data = for {name, window_size} <- window_configs do
      detector = SaddleNode.new(window_size: window_size)
      {name, fn -> SaddleNode.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "SaddleNode.detect/3 Performance by Window Size",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_window_sizes.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark detect/3 by threshold sensitivity" do
    # Signal with moderate variance change
    signal = generate_multi_step_signal(1000, 3)

    threshold_configs = [
      {"Very sensitive (0.001)", 0.001},
      {"Sensitive (0.01)", 0.01},
      {"Moderate (0.1)", 0.1},
      {"Conservative (0.3)", 0.3},
      {"Very conservative (0.8)", 0.8}
    ]

    benchmark_data = for {name, threshold} <- threshold_configs do
      detector = SaddleNode.new(threshold: threshold)
      {name, fn -> SaddleNode.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "SaddleNode.detect/3 Performance by Detection Threshold",
      time: 4,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_thresholds.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "memory usage patterns for large signal detection" do
    detector = SaddleNode.new()

    large_signals = [
      {"10K samples", generate_step_signal(10_000)},
      {"25K samples", generate_step_signal(25_000)},
      {"50K samples", generate_step_signal(50_000)},
      {"100K samples", generate_step_signal(100_000)}
    ]

    benchmark_data = for {name, signal} <- large_signals do
      {name, fn -> SaddleNode.detect(detector, signal) end}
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
        file: "test/benchmarks/saddle_node_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "supported_bifurcations/1 performance" do
    detectors = [
      {"Default detector", SaddleNode.new()},
      {"Custom threshold", SaddleNode.new(threshold: 0.05)},
      {"Large window", SaddleNode.new(window_size: 500)},
      {"Complex config", SaddleNode.new(threshold: 0.025, window_size: 250, min_samples: 125)}
    ]

    benchmark_data = for {name, detector} <- detectors do
      {name, fn -> SaddleNode.supported_bifurcations(detector) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "SaddleNode.supported_bifurcations/1 Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_supported_bifurcations.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "variance computation scaling by data complexity" do
    detector = SaddleNode.new(window_size: 100)

    complexity_signals = [
      {"Random walk", generate_random_walk(1000)},
      {"Fractal noise", generate_fractal_noise(1000)},
      {"Mixed frequencies", generate_mixed_frequency(1000)},
      {"Exponential decay", generate_exponential_decay(1000)},
      {"Polynomial trend", generate_polynomial_trend(1000)}
    ]

    benchmark_data = for {name, signal} <- complexity_signals do
      {name, fn -> SaddleNode.detect(detector, signal) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Variance Computation Performance by Signal Complexity",
      time: 5,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/saddle_node_variance_complexity.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "edge case detection performance" do
    detector = SaddleNode.new()

    edge_cases = [
      {"All zeros", List.duplicate(0.0, 1000)},
      {"All identical", List.duplicate(42.0, 1000)},
      {"Single spike", generate_single_spike(1000)},
      {"Alternating values", generate_alternating_signal(1000)},
      {"Extreme values", generate_extreme_values(1000)},
      {"Very small values", generate_tiny_values(1000)}
    ]

    benchmark_data = for {name, signal} <- edge_cases do
      {name, fn -> SaddleNode.detect(detector, signal) end}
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
        file: "test/benchmarks/saddle_node_edge_cases.html"
      }
    )
  end

  # Complex signal generators for benchmarks
  defp generate_random_walk(length) do
    {_, signal} =
      Enum.reduce(1..length, {0.0, []}, fn _, {current, acc} ->
        next = current + (:rand.uniform() - 0.5) * 0.5
        {next, [next | acc]}
      end)
    Enum.reverse(signal)
  end

  defp generate_fractal_noise(length) do
    1..length
    |> Enum.map(fn i ->
      # Simple fractal-like noise with multiple scales
      :math.sin(i * 0.1) * 1.0 +
      :math.sin(i * 0.31) * 0.3 +
      :math.sin(i * 0.83) * 0.1 +
      (:rand.uniform() - 0.5) * 0.05
    end)
  end

  defp generate_mixed_frequency(length) do
    1..length
    |> Enum.map(fn i ->
      :math.sin(i * 0.05) +  # Low frequency
      :math.sin(i * 0.3) * 0.5 +  # Medium frequency
      :math.sin(i * 1.2) * 0.2 +  # High frequency
      (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_exponential_decay(length) do
    1..length
    |> Enum.map(fn i ->
      :math.exp(-i / (length / 5)) * 10 + (:rand.uniform() - 0.5) * 0.1
    end)
  end

  defp generate_polynomial_trend(length) do
    1..length
    |> Enum.map(fn i ->
      x = i / length
      x * x * x - 2 * x * x + x + (:rand.uniform() - 0.5) * 0.2
    end)
  end

  defp generate_single_spike(length) do
    spike_position = div(length, 2)
    1..length
    |> Enum.map(fn i ->
      if i == spike_position do
        100.0
      else
        1.0 + (:rand.uniform() - 0.5) * 0.05
      end
    end)
  end

  defp generate_alternating_signal(length) do
    1..length
    |> Enum.map(fn i ->
      if rem(i, 2) == 0, do: 1.0, else: -1.0
    end)
  end

  defp generate_extreme_values(length) do
    1..length
    |> Enum.map(fn _ ->
      if :rand.uniform() < 0.1 do
        (:rand.uniform() - 0.5) * 1000  # Extreme outlier
      else
        (:rand.uniform() - 0.5) * 0.1  # Normal value
      end
    end)
  end

  defp generate_tiny_values(length) do
    1..length
    |> Enum.map(fn _ ->
      (:rand.uniform() - 0.5) * 1.0e-10
    end)
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end