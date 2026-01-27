defmodule PrismaticBifurcation.DetectionBenchmarkTest do
  @moduledoc """
  Benchee performance tests for PrismaticBifurcation.Detection module.

  Measures performance characteristics of core detection functions
  across different data sizes and configurations.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.Detection

  # Mock detector for benchmarking
  defmodule BenchmarkDetector do
    defstruct [:type, :threshold]

    def new(type \\ :hopf, threshold \\ 0.5) do
      %__MODULE__{type: type, threshold: threshold}
    end

    def detect(_detector, time_series, _opts) do
      # Simple detection simulation for benchmarking
      variance = compute_variance(time_series)
      confidence = min(1.0, variance / 2.0)

      {:ok, %{
        bifurcation_type: if(confidence > 0.5, do: :hopf, else: :none),
        confidence: confidence,
        critical_parameter: if(confidence > 0.5, do: variance, else: nil),
        evidence: %{variance: variance},
        detector_info: %{type: :hopf},
        analysis_timestamp: DateTime.utc_now(),
        weak_signals: []
      }}
    end

    defp compute_variance(data) do
      mean = Enum.sum(data) / length(data)
      variance = data
                 |> Enum.map(fn x -> (x - mean) * (x - mean) end)
                 |> Enum.sum()
                 |> Kernel./(length(data))
      :math.sqrt(variance)
    end
  end

  # Test data generators
  defp generate_time_series(length) do
    Enum.map(1..length, fn i -> :math.sin(i / 10) + :rand.uniform() * 0.1 end)
  end

  defp generate_noisy_time_series(length, noise_factor \\ 0.5) do
    Enum.map(1..length, fn i ->
      :math.sin(i / 10) + (:rand.uniform() - 0.5) * noise_factor
    end)
  end

  defp generate_detector do
    BenchmarkDetector.new(:hopf, 0.5)
  end

  defp generate_detectors(count) do
    types = [:hopf, :saddle_node, :pitchfork, :transcritical]
    Enum.map(1..count, fn i ->
      type = Enum.at(types, rem(i, length(types)))
      BenchmarkDetector.new(type, 0.3 + i * 0.1)
    end)
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark analyze/3 across different time series sizes" do
    detector = generate_detector()

    data_sizes = [
      {"Small (50 points)", generate_time_series(50)},
      {"Medium (200 points)", generate_time_series(200)},
      {"Large (1000 points)", generate_time_series(1000)},
      {"Extra Large (5000 points)", generate_time_series(5000)}
    ]

    benchmark_data = for {name, time_series} <- data_sizes do
      {name, fn -> Detection.analyze(detector, time_series) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.analyze/3 Performance by Data Size",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_analyze_by_size.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark analyze/3 with different noise levels" do
    detector = generate_detector()
    base_series = generate_time_series(500)

    noise_scenarios = [
      {"Clean signal", base_series},
      {"Low noise", generate_noisy_time_series(500, 0.1)},
      {"Medium noise", generate_noisy_time_series(500, 0.5)},
      {"High noise", generate_noisy_time_series(500, 1.0)},
      {"Extreme noise", generate_noisy_time_series(500, 2.0)}
    ]

    benchmark_data = for {name, time_series} <- noise_scenarios do
      {name, fn -> Detection.analyze(detector, time_series) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.analyze/3 Performance by Noise Level",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_analyze_by_noise.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark multi_detect/3 with different detector counts" do
    time_series = generate_time_series(500)

    detector_scenarios = [
      {"Single detector", generate_detectors(1)},
      {"Two detectors", generate_detectors(2)},
      {"Three detectors", generate_detectors(3)},
      {"Five detectors", generate_detectors(5)},
      {"Ten detectors", generate_detectors(10)}
    ]

    benchmark_data = for {name, detectors} <- detector_scenarios do
      {name, fn -> Detection.multi_detect(detectors, time_series) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.multi_detect/3 Performance by Detector Count",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_multi_detect.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark weak_signals/2 across data sizes and sensitivity" do
    sensitivity_scenarios = [
      {"Low sensitivity", :low},
      {"Medium sensitivity", :medium},
      {"High sensitivity", :high},
      {"Ultra sensitivity", :ultra}
    ]

    time_series_sizes = [
      {"Small series", generate_time_series(100)},
      {"Large series", generate_time_series(1000)}
    ]

    benchmark_data = for {sens_name, sensitivity} <- sensitivity_scenarios,
                         {size_name, time_series} <- time_series_sizes do
      {"#{sens_name} - #{size_name}", fn ->
        Detection.weak_signals(time_series, sensitivity: sensitivity)
      end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.weak_signals/2 Performance Matrix",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_weak_signals.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 45_000
  test "benchmark adaptive_thresholds/3 computation" do
    data_scenarios = [
      {"Small history", generate_time_series(50)},
      {"Medium history", generate_time_series(200)},
      {"Large history", generate_time_series(1000)},
      {"Huge history", generate_time_series(5000)}
    ]

    noise_levels = [0.1, 0.5, 1.0, 2.0]

    benchmark_data = for {name, historical_data} <- data_scenarios do
      noise_level = Enum.random(noise_levels)
      {name, fn -> Detection.adaptive_thresholds(historical_data, noise_level) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.adaptive_thresholds/3 Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_adaptive_thresholds.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark validate_result/1 on different result types" do
    results = [
      # Hopf bifurcation result
      %{
        bifurcation_type: :hopf,
        confidence: 0.85,
        critical_parameter: 1.5,
        evidence: %{eigenvalues: [%{real: 0.0, imaginary: 0.5}]},
        detector_info: %{type: :hopf},
        analysis_timestamp: DateTime.utc_now(),
        weak_signals: []
      },
      # Saddle-node result
      %{
        bifurcation_type: :saddle_node,
        confidence: 0.7,
        critical_parameter: 2.0,
        evidence: %{eigenvalue_sign_change: true},
        detector_info: %{type: :saddle_node},
        analysis_timestamp: DateTime.utc_now(),
        weak_signals: []
      },
      # No bifurcation result
      %{
        bifurcation_type: :none,
        confidence: 0.1,
        critical_parameter: nil,
        evidence: %{},
        detector_info: %{},
        analysis_timestamp: DateTime.utc_now(),
        weak_signals: []
      },
      # Complex result with weak signals
      %{
        bifurcation_type: :pitchfork,
        confidence: 0.9,
        critical_parameter: 3.0,
        evidence: %{symmetry_breaking: true, critical_exponent: 0.5},
        detector_info: %{type: :pitchfork, variant: :supercritical},
        analysis_timestamp: DateTime.utc_now(),
        weak_signals: [
          %{signal_type: :slowing, strength: 0.6, confidence: 0.8},
          %{signal_type: :variance, strength: 0.7, confidence: 0.9}
        ]
      }
    ]

    benchmark_data = results
                     |> Enum.with_index()
                     |> Enum.map(fn {result, idx} ->
                       {"#{result.bifurcation_type} validation #{idx}",
                        fn -> Detection.validate_result(result) end}
                     end)

    Benchee.run(
      Map.new(benchmark_data),
      title: "Detection.validate_result/1 Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_validate_result.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark analyze_validated/3 overhead comparison" do
    detector = generate_detector()
    time_series = generate_time_series(500)

    Benchee.run(
      %{
        "analyze/3 (standard)" => fn -> Detection.analyze(detector, time_series) end,
        "analyze_validated/3 (with validation)" => fn -> Detection.analyze_validated(detector, time_series) end,
        "analyze_validated/3 (L1)" => fn -> Detection.analyze_validated(detector, time_series, validation_level: :l1) end,
        "analyze_validated/3 (L3)" => fn -> Detection.analyze_validated(detector, time_series, validation_level: :l3) end
      },
      title: "Validation Overhead Comparison",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_validation_overhead.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark infrastructure_health/0 call frequency" do
    Benchee.run(
      %{
        "infrastructure_health/0" => fn -> Detection.infrastructure_health() end,
        "10x health calls" => fn ->
          Enum.each(1..10, fn _ -> Detection.infrastructure_health() end)
        end,
        "100x health calls" => fn ->
          Enum.each(1..100, fn _ -> Detection.infrastructure_health() end)
        end
      },
      title: "Infrastructure Health Check Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_infrastructure_health.html"
      }
    )
  end

  # Memory profiling benchmark
  @tag :benchmark
  @tag timeout: 60_000
  test "memory usage patterns for large datasets" do
    detector = generate_detector()

    # Generate increasingly large datasets
    datasets = [
      {"1K points", generate_time_series(1_000)},
      {"10K points", generate_time_series(10_000)},
      {"50K points", generate_time_series(50_000)}
    ]

    benchmark_data = for {name, time_series} <- datasets do
      {name, fn -> Detection.analyze(detector, time_series) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "Memory Usage Scaling for Large Datasets",
      time: 5,
      memory_time: 3,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/detection_memory_scaling.html"
      }
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end