defmodule PrismaticBifurcation.Infrastructure.RealtimeValidatorBenchmarkTest do
  @moduledoc """
  Benchee performance tests for RealtimeValidator module.

  Measures performance characteristics of validation operations across:
  - Validation levels (L1-L4)
  - Batch sizes
  - Historical data accumulation
  - Cross-detector validation scenarios
  - Memory usage patterns

  ## Benchmark Categories

  1. Validation Throughput by Level
  2. Batch Validation Performance
  3. Memory Usage During Validation
  4. Real-time Validation Latency
  5. Cross-Detector Validation Performance
  6. Statistical Anomaly Detection Speed
  7. GenServer State Management Overhead
  8. Callback Execution Overhead
  9. Historical Data Impact
  10. Configuration Sensitivity
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Infrastructure.RealtimeValidator

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp valid_detection(type \\ :hopf, confidence \\ 0.8) do
    %{
      bifurcation_type: type,
      confidence: confidence,
      evidence: %{
        eigenvalues: [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}],
        frequency: 0.5,
        amplitude: 1.0
      }
    }
  end

  defp invalid_detection do
    %{
      bifurcation_type: :invalid_type,
      confidence: 0.5,
      evidence: %{}
    }
  end

  defp detection_with_large_evidence(evidence_size) do
    evidence = for i <- 1..evidence_size, into: %{} do
      {"field_#{i}", :rand.uniform() * 10.0}
    end

    %{
      bifurcation_type: :hopf,
      confidence: 0.85,
      evidence: evidence
    }
  end

  defp random_bifurcation_type do
    types = [:hopf, :saddle_node, :pitchfork, :period_doubling, :none]
    Enum.random(types)
  end

  defp generate_detections(count) do
    for _ <- 1..count do
      valid_detection(random_bifurcation_type(), :rand.uniform())
    end
  end

  defp start_validator(name) do
    {:ok, pid} = RealtimeValidator.start_link(name: name)
    pid
  end

  defp unique_name do
    :"validator_bench_#{:erlang.unique_integer([:positive])}"
  end

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end

  # ============================================================================
  # B1: Validation Throughput by Level
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B1: benchmark validation throughput by level" do
    name = unique_name()
    pid = start_validator(name)

    # Pre-populate with historical data for L3/L4
    for _ <- 1..20 do
      RealtimeValidator.validate(valid_detection(), server: pid, level: :l1)
    end

    detection = valid_detection()

    try do
      Benchee.run(
        %{
          "L1 - Input Validation" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l1)
          end,
          "L2 - Detection Validation" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l2)
          end,
          "L3 - Cross-Validation" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l3)
          end,
          "L4 - Temporal Validation" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l4)
          end
        },
        title: "RealtimeValidator Throughput by Validation Level",
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_by_level.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B2: Batch Validation Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B2: benchmark batch validation performance by size" do
    name = unique_name()
    pid = start_validator(name)

    batch_1 = generate_detections(1)
    batch_5 = generate_detections(5)
    batch_10 = generate_detections(10)
    batch_25 = generate_detections(25)
    batch_50 = generate_detections(50)
    batch_100 = generate_detections(100)

    try do
      Benchee.run(
        %{
          "Batch 1" => fn ->
            RealtimeValidator.validate_batch(batch_1, server: pid, level: :l1)
          end,
          "Batch 5" => fn ->
            RealtimeValidator.validate_batch(batch_5, server: pid, level: :l1)
          end,
          "Batch 10" => fn ->
            RealtimeValidator.validate_batch(batch_10, server: pid, level: :l1)
          end,
          "Batch 25" => fn ->
            RealtimeValidator.validate_batch(batch_25, server: pid, level: :l1)
          end,
          "Batch 50" => fn ->
            RealtimeValidator.validate_batch(batch_50, server: pid, level: :l1)
          end,
          "Batch 100" => fn ->
            RealtimeValidator.validate_batch(batch_100, server: pid, level: :l1)
          end
        },
        title: "RealtimeValidator Batch Performance",
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_batch_size.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B3: Memory Usage During Validation
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B3: benchmark memory usage with varying evidence sizes" do
    name = unique_name()
    pid = start_validator(name)

    small_evidence = detection_with_large_evidence(5)
    medium_evidence = detection_with_large_evidence(50)
    large_evidence = detection_with_large_evidence(200)
    huge_evidence = detection_with_large_evidence(1000)

    try do
      Benchee.run(
        %{
          "Small evidence (5 fields)" => fn ->
            RealtimeValidator.validate(small_evidence, server: pid, level: :l2)
          end,
          "Medium evidence (50 fields)" => fn ->
            RealtimeValidator.validate(medium_evidence, server: pid, level: :l2)
          end,
          "Large evidence (200 fields)" => fn ->
            RealtimeValidator.validate(large_evidence, server: pid, level: :l2)
          end,
          "Huge evidence (1000 fields)" => fn ->
            RealtimeValidator.validate(huge_evidence, server: pid, level: :l2)
          end
        },
        title: "RealtimeValidator Memory Usage by Evidence Size",
        time: 4,
        memory_time: 3,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_memory_usage.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B4: Real-time Validation Latency
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B4: benchmark real-time validation latency distribution" do
    name = unique_name()
    pid = start_validator(name)

    # Pre-populate for realistic L3/L4 scenarios
    for _ <- 1..50 do
      RealtimeValidator.validate(valid_detection(), server: pid, level: :l1)
    end

    valid = valid_detection()
    invalid = invalid_detection()
    edge_case = %{bifurcation_type: :hopf, confidence: 0.0, evidence: %{}}

    try do
      Benchee.run(
        %{
          "Valid detection (typical)" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l2)
          end,
          "Invalid detection (failure path)" => fn ->
            RealtimeValidator.validate(invalid, server: pid, level: :l2)
          end,
          "Edge case (zero confidence)" => fn ->
            RealtimeValidator.validate(edge_case, server: pid, level: :l2)
          end,
          "Full L4 pipeline" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l4)
          end
        },
        title: "RealtimeValidator Real-time Latency",
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_latency.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B5: Cross-Detector Validation Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B5: benchmark cross-validation with varying historical data" do
    detection = valid_detection(:saddle_node, 0.85)

    # Different historical data sizes
    scenarios = [
      {"Empty history", 0},
      {"Minimal history (5)", 5},
      {"Medium history (20)", 20},
      {"Large history (100)", 100},
      {"Very large history (500)", 500}
    ]

    benchmark_data = for {label, history_size} <- scenarios do
      name = unique_name()
      pid = start_validator(name)

      # Pre-populate with historical data
      for _ <- 1..history_size do
        RealtimeValidator.validate(
          valid_detection(:hopf, 0.8),
          server: pid,
          level: :l1
        )
      end

      {label, fn ->
        RealtimeValidator.validate(detection, server: pid, level: :l3)
      end, pid}
    end

    benchmark_map = for {label, func, _} <- benchmark_data, into: %{}, do: {label, func}

    try do
      Benchee.run(
        benchmark_map,
        title: "RealtimeValidator Cross-Validation by History Size",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_cross_validation.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      for {_, _, pid} <- benchmark_data, do: GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B6: Statistical Anomaly Detection Speed
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "B6: benchmark anomaly detection scenarios" do
    name = unique_name()
    pid = start_validator(name)

    # Various anomaly scenarios
    perfect_confidence = %{bifurcation_type: :hopf, confidence: 1.0, evidence: %{test: true}}
    near_perfect = %{bifurcation_type: :hopf, confidence: 0.995, evidence: %{test: true}}
    extreme_evidence = detection_with_large_evidence(100)
    normal_detection = valid_detection(:hopf, 0.75)

    try do
      Benchee.run(
        %{
          "Perfect confidence (anomaly)" => fn ->
            RealtimeValidator.validate(perfect_confidence, server: pid, level: :l2)
          end,
          "Near-perfect confidence" => fn ->
            RealtimeValidator.validate(near_perfect, server: pid, level: :l2)
          end,
          "Extreme evidence values" => fn ->
            RealtimeValidator.validate(extreme_evidence, server: pid, level: :l2)
          end,
          "Normal detection baseline" => fn ->
            RealtimeValidator.validate(normal_detection, server: pid, level: :l2)
          end
        },
        title: "RealtimeValidator Anomaly Detection Performance",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_anomaly_detection.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B7: GenServer State Management Overhead
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "B7: benchmark GenServer state operations" do
    name = unique_name()
    pid = start_validator(name)

    detection = valid_detection()

    # Pre-populate
    for _ <- 1..100 do
      RealtimeValidator.validate(detection, server: pid, level: :l1)
    end

    try do
      Benchee.run(
        %{
          "get_stats (read)" => fn ->
            RealtimeValidator.get_stats(server: pid)
          end,
          "reset_stats (write)" => fn ->
            RealtimeValidator.reset_stats(server: pid)
          end,
          "validate + state update" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l1)
          end
        },
        title: "RealtimeValidator GenServer State Operations",
        time: 3,
        memory_time: 1,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_state_ops.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B8: Callback Execution Overhead
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "B8: benchmark callback execution overhead" do
    name_no_callback = unique_name()
    name_light_callback = unique_name()
    name_heavy_callback = unique_name()

    pid_no_callback = start_validator(name_no_callback)
    pid_light_callback = start_validator(name_light_callback)
    pid_heavy_callback = start_validator(name_heavy_callback)

    # Register callbacks
    RealtimeValidator.register_callback(fn _result -> :ok end, server: pid_light_callback)

    RealtimeValidator.register_callback(fn result ->
      # Simulate heavy callback processing
      _ = Map.keys(result)
      _ = Enum.reduce(1..100, 0, &(&1 + &2))
      :ok
    end, server: pid_heavy_callback)

    detection = valid_detection()

    try do
      Benchee.run(
        %{
          "No callback" => fn ->
            RealtimeValidator.validate(detection, server: pid_no_callback, level: :l1)
          end,
          "Light callback" => fn ->
            RealtimeValidator.validate(detection, server: pid_light_callback, level: :l1)
          end,
          "Heavy callback" => fn ->
            RealtimeValidator.validate(detection, server: pid_heavy_callback, level: :l1)
          end
        },
        title: "RealtimeValidator Callback Overhead",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_callback_overhead.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid_no_callback)
      GenServer.stop(pid_light_callback)
      GenServer.stop(pid_heavy_callback)
    end
  end

  # ============================================================================
  # B9: Historical Data Impact
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B9: benchmark impact of accumulated historical data" do
    detection = valid_detection()

    # Create validators with different max_recent_validations
    configs = [
      {"max_recent=10", %{max_recent_validations: 10}},
      {"max_recent=100", %{max_recent_validations: 100}},
      {"max_recent=500", %{max_recent_validations: 500}},
      {"max_recent=1000", %{max_recent_validations: 1000}}
    ]

    validators = for {label, config} <- configs do
      name = unique_name()
      {:ok, pid} = RealtimeValidator.start_link(name: name, config: config)

      # Saturate history
      max_recent = config.max_recent_validations
      for _ <- 1..(max_recent + 50) do
        RealtimeValidator.validate(detection, server: pid, level: :l1)
      end

      {label, pid}
    end

    benchmark_map = for {label, pid} <- validators, into: %{} do
      {label, fn -> RealtimeValidator.validate(detection, server: pid, level: :l3) end}
    end

    try do
      Benchee.run(
        benchmark_map,
        title: "RealtimeValidator Historical Data Impact",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_historical_impact.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      for {_, pid} <- validators, do: GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B10: Configuration Sensitivity
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B10: benchmark configuration sensitivity" do
    detection = valid_detection(:hopf, 0.75)

    configs = [
      {"Default config", %{}},
      {"High confidence threshold", %{confidence_threshold: 0.9}},
      {"Low confidence threshold", %{confidence_threshold: 0.1}},
      {"Cross-validation disabled", %{enable_cross_validation: false}},
      {"Anomaly detection disabled", %{enable_anomaly_detection: false}},
      {"Both disabled", %{enable_cross_validation: false, enable_anomaly_detection: false}}
    ]

    validators = for {label, config} <- configs do
      name = unique_name()
      {:ok, pid} = RealtimeValidator.start_link(name: name, config: config)

      # Add some history for L3/L4
      for _ <- 1..20 do
        RealtimeValidator.validate(detection, server: pid, level: :l1)
      end

      {label, pid}
    end

    benchmark_map = for {label, pid} <- validators, into: %{} do
      {label, fn -> RealtimeValidator.validate(detection, server: pid, level: :l3) end}
    end

    try do
      Benchee.run(
        benchmark_map,
        title: "RealtimeValidator Configuration Sensitivity",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_config_sensitivity.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      for {_, pid} <- validators, do: GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B11: Mixed Workload Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B11: benchmark mixed workload scenarios" do
    name = unique_name()
    pid = start_validator(name)

    # Pre-populate for realistic scenario
    for _ <- 1..50 do
      RealtimeValidator.validate(valid_detection(), server: pid, level: :l1)
    end

    valid = valid_detection()
    invalid = invalid_detection()
    batch = generate_detections(10)

    try do
      Benchee.run(
        %{
          "Pure L1 validation" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l1)
          end,
          "Pure L2 validation" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l2)
          end,
          "Validation + stats read" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l1)
            RealtimeValidator.get_stats(server: pid)
          end,
          "Mixed valid/invalid L1" => fn ->
            RealtimeValidator.validate(valid, server: pid, level: :l1)
            RealtimeValidator.validate(invalid, server: pid, level: :l1)
          end,
          "Batch + stats" => fn ->
            RealtimeValidator.validate_batch(batch, server: pid, level: :l1)
            RealtimeValidator.get_stats(server: pid)
          end
        },
        title: "RealtimeValidator Mixed Workload Performance",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_mixed_workload.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B12: Bifurcation Type Validation Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "B12: benchmark validation by bifurcation type" do
    name = unique_name()
    pid = start_validator(name)

    types = [:hopf, :saddle_node, :pitchfork, :period_doubling, :bogdanov_takens, :none]

    detections = for type <- types, into: %{} do
      {"Type: #{type}", valid_detection(type, 0.8)}
    end

    benchmark_map = for {label, detection} <- detections, into: %{} do
      {label, fn -> RealtimeValidator.validate(detection, server: pid, level: :l2) end}
    end

    try do
      Benchee.run(
        benchmark_map,
        title: "RealtimeValidator Performance by Bifurcation Type",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_by_bifurcation_type.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B13: Concurrent Validation Stress Test
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B13: benchmark sequential vs concurrent validation" do
    name = unique_name()
    pid = start_validator(name)

    detection = valid_detection()
    batch_size = 20

    try do
      Benchee.run(
        %{
          "Sequential (1 at a time)" => fn ->
            for _ <- 1..batch_size do
              RealtimeValidator.validate(detection, server: pid, level: :l1)
            end
          end,
          "Batch (single call)" => fn ->
            RealtimeValidator.validate_batch(generate_detections(batch_size), server: pid, level: :l1)
          end,
          "Tasks (concurrent to same server)" => fn ->
            1..batch_size
            |> Task.async_stream(fn _ ->
              RealtimeValidator.validate(detection, server: pid, level: :l1)
            end, max_concurrency: 4)
            |> Enum.to_list()
          end
        },
        title: "RealtimeValidator Concurrency Patterns",
        time: 5,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_concurrency.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B14: Validation Confidence Impact
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "B14: benchmark impact of confidence level on validation" do
    name = unique_name()
    pid = start_validator(name)

    # Different confidence levels
    confidence_levels = [0.1, 0.3, 0.5, 0.7, 0.9, 0.99]

    detections = for conf <- confidence_levels, into: %{} do
      {"Confidence: #{conf}", valid_detection(:hopf, conf)}
    end

    benchmark_map = for {label, detection} <- detections, into: %{} do
      {label, fn -> RealtimeValidator.validate(detection, server: pid, level: :l2) end}
    end

    try do
      Benchee.run(
        benchmark_map,
        title: "RealtimeValidator Performance by Confidence Level",
        time: 4,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_by_confidence.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # B15: Complete Validation Pipeline
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "B15: benchmark complete validation pipeline scenarios" do
    # Create a realistic production-like scenario
    name = unique_name()
    {:ok, pid} = RealtimeValidator.start_link(name: name, config: %{max_recent_validations: 500})

    # Pre-populate with diverse historical data
    for _ <- 1..100 do
      RealtimeValidator.validate(
        valid_detection(random_bifurcation_type(), :rand.uniform()),
        server: pid,
        level: :l1
      )
    end

    # Register a monitoring callback
    RealtimeValidator.register_callback(fn _result -> :ok end, server: pid)

    detection = valid_detection(:hopf, 0.85)

    try do
      Benchee.run(
        %{
          "Minimal pipeline (L1 only)" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l1)
          end,
          "Standard pipeline (L2)" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l2)
          end,
          "Cross-validated pipeline (L3)" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l3)
          end,
          "Full pipeline (L4)" => fn ->
            RealtimeValidator.validate(detection, server: pid, level: :l4)
          end,
          "Production workflow (L3 + stats)" => fn ->
            {:ok, _result} = RealtimeValidator.validate(detection, server: pid, level: :l3)
            _stats = RealtimeValidator.get_stats(server: pid)
          end,
          "Batch production (10 L2 + stats)" => fn ->
            {:ok, _results} = RealtimeValidator.validate_batch(
              generate_detections(10),
              server: pid,
              level: :l2
            )
            _stats = RealtimeValidator.get_stats(server: pid)
          end
        },
        title: "RealtimeValidator Complete Pipeline Performance",
        time: 5,
        memory_time: 3,
        formatters: [
          {Benchee.Formatters.HTML, file: "test/benchmarks/validator_complete_pipeline.html"},
          Benchee.Formatters.Console
        ]
      )
    after
      GenServer.stop(pid)
    end
  end
end
