defmodule PrismaticBifurcation.Wavelet.BifurcationBridgeBenchmarkTest do
  @moduledoc """
  Benchee performance tests for BifurcationBridge module.

  ARCHER SUPREME: 6+ benchmark scenarios measuring performance characteristics
  across different signal lengths, sensitivities, and analysis operations.

  Benchmarks:
  1. to_epistemic_context performance by signal length
  2. monitor_confidence performance
  3. enhanced_stability_analysis performance
  4. monitor_stream throughput
  5. analyze_events performance
  6. generate_decision_support performance
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Wavelet.BifurcationBridge
  alias PrismaticBifurcation.Wavelet.WeakSignals
  alias PrismaticBifurcation.State

  # ============================================================================
  # Signal Generators
  # ============================================================================

  defp stable_signal(length) do
    for i <- 0..(length - 1), do: :math.sin(2 * :math.pi * 0.05 * i)
  end

  defp transition_signal(length) do
    mid = div(length, 2)
    first = for i <- 0..(mid - 1), do: :math.sin(2 * :math.pi * 0.05 * i)
    second = for i <- mid..(length - 1), do: :math.sin(2 * :math.pi * 0.1 * i) + 0.5
    first ++ second
  end

  defp chaotic_signal(length) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi * 0.05 * i) +
        0.3 * :math.sin(2 * :math.pi * 0.13 * i) +
        0.2 * :math.sin(2 * :math.pi * 0.29 * i) +
        :rand.uniform() * 0.1
    end
  end

  defp random_signal(length) do
    for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
  end

  defp generate_events(count) do
    base_time = DateTime.utc_now()
    for i <- 0..(count - 1), do: %{timestamp: DateTime.add(base_time, i * 5, :second)}
  end

  defp create_enhanced_result(signal) do
    {:ok, analysis} = WeakSignals.analyze(signal)
    {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

    %{
      wavelet_analysis: analysis,
      bifurcation_prediction: prediction,
      combined_confidence: 0.65,
      unified_assessment: %{warning_level: :medium}
    }
  end

  # ============================================================================
  # Benchmark: to_epistemic_context by Signal Length
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark to_epistemic_context by signal length" do
    # Pre-compute wavelet analyses
    {:ok, analysis_64} = WeakSignals.analyze(stable_signal(64))
    {:ok, analysis_128} = WeakSignals.analyze(stable_signal(128))
    {:ok, analysis_256} = WeakSignals.analyze(stable_signal(256))
    {:ok, analysis_512} = WeakSignals.analyze(transition_signal(512))
    {:ok, analysis_1024} = WeakSignals.analyze(chaotic_signal(1024))

    interpretation = %{model_type: :linear, confidence: 0.8}

    Benchee.run(
      %{
        "to_epistemic_context 64" => fn ->
          BifurcationBridge.to_epistemic_context(analysis_64, interpretation)
        end,
        "to_epistemic_context 128" => fn ->
          BifurcationBridge.to_epistemic_context(analysis_128, interpretation)
        end,
        "to_epistemic_context 256" => fn ->
          BifurcationBridge.to_epistemic_context(analysis_256, interpretation)
        end,
        "to_epistemic_context 512" => fn ->
          BifurcationBridge.to_epistemic_context(analysis_512, interpretation)
        end,
        "to_epistemic_context 1024" => fn ->
          BifurcationBridge.to_epistemic_context(analysis_1024, interpretation)
        end
      },
      title: "to_epistemic_context Performance by Analysis Size",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/to_epistemic_context.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: monitor_confidence Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark monitor_confidence by signal complexity" do
    trajectory = for _ <- 1..10, do: %{confidence: :rand.uniform()}

    Benchee.run(
      %{
        "monitor_confidence stable 128" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, stable_signal(128))
        end,
        "monitor_confidence stable 256" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, stable_signal(256))
        end,
        "monitor_confidence transition 128" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, transition_signal(128))
        end,
        "monitor_confidence transition 256" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, transition_signal(256))
        end,
        "monitor_confidence chaotic 128" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, chaotic_signal(128))
        end,
        "monitor_confidence chaotic 256" => fn ->
          BifurcationBridge.monitor_confidence(trajectory, chaotic_signal(256))
        end
      },
      title: "monitor_confidence Performance by Signal Type",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/monitor_confidence.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: enhanced_stability_analysis Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark enhanced_stability_analysis by sensitivity" do
    state = State.new(variables: %{x: 1.0, y: 0.5}, parameters: %{mu: 0.1, beta: 0.8})
    signal_128 = transition_signal(128)
    signal_256 = transition_signal(256)

    Benchee.run(
      %{
        "stability low 128" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_128, sensitivity: :low)
        end,
        "stability medium 128" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_128, sensitivity: :medium)
        end,
        "stability high 128" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_128, sensitivity: :high)
        end,
        "stability low 256" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_256, sensitivity: :low)
        end,
        "stability medium 256" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_256, sensitivity: :medium)
        end,
        "stability high 256" => fn ->
          BifurcationBridge.enhanced_stability_analysis(state, signal_256, sensitivity: :high)
        end
      },
      title: "enhanced_stability_analysis Performance by Sensitivity",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/stability_analysis.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: monitor_stream Throughput
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark monitor_stream throughput" do
    data_256 = stable_signal(256)
    data_512 = transition_signal(512)
    data_1024 = chaotic_signal(1024)

    Benchee.run(
      %{
        "stream 256 window 32" => fn ->
          BifurcationBridge.monitor_stream(data_256, window_size: 32, step_size: 16)
          |> Enum.take(5)
        end,
        "stream 256 window 64" => fn ->
          BifurcationBridge.monitor_stream(data_256, window_size: 64, step_size: 32)
          |> Enum.take(3)
        end,
        "stream 512 window 64" => fn ->
          BifurcationBridge.monitor_stream(data_512, window_size: 64, step_size: 32)
          |> Enum.take(5)
        end,
        "stream 512 window 128" => fn ->
          BifurcationBridge.monitor_stream(data_512, window_size: 128, step_size: 64)
          |> Enum.take(3)
        end,
        "stream 1024 window 64" => fn ->
          BifurcationBridge.monitor_stream(data_1024, window_size: 64, step_size: 32)
          |> Enum.take(10)
        end,
        "stream 1024 window 128" => fn ->
          BifurcationBridge.monitor_stream(data_1024, window_size: 128, step_size: 64)
          |> Enum.take(5)
        end
      },
      title: "monitor_stream Throughput by Data Size and Window",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/monitor_stream.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: analyze_events Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark analyze_events by event count" do
    events_50 = generate_events(50)
    events_100 = generate_events(100)
    events_200 = generate_events(200)

    Benchee.run(
      %{
        "events 50 res 1000" => fn ->
          BifurcationBridge.analyze_events(events_50, resolution: 1000)
        end,
        "events 50 res 5000" => fn ->
          BifurcationBridge.analyze_events(events_50, resolution: 5000)
        end,
        "events 100 res 1000" => fn ->
          BifurcationBridge.analyze_events(events_100, resolution: 1000)
        end,
        "events 100 res 5000" => fn ->
          BifurcationBridge.analyze_events(events_100, resolution: 5000)
        end,
        "events 200 res 1000" => fn ->
          BifurcationBridge.analyze_events(events_200, resolution: 1000)
        end,
        "events 200 res 5000" => fn ->
          BifurcationBridge.analyze_events(events_200, resolution: 5000)
        end
      },
      title: "analyze_events Performance by Event Count and Resolution",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/analyze_events.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: generate_decision_support Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark generate_decision_support by complexity" do
    enhanced_stable = create_enhanced_result(stable_signal(128))
    enhanced_transition = create_enhanced_result(transition_signal(128))
    enhanced_chaotic = create_enhanced_result(chaotic_signal(128))
    enhanced_large = create_enhanced_result(chaotic_signal(256))

    Benchee.run(
      %{
        "decision_support stable" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_stable)
        end,
        "decision_support transition" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_transition)
        end,
        "decision_support chaotic" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_chaotic)
        end,
        "decision_support large" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_large)
        end,
        "decision_support with threshold" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_chaotic, decision_threshold: 0.5)
        end,
        "decision_support high threshold" => fn ->
          BifurcationBridge.generate_decision_support(enhanced_chaotic, decision_threshold: 0.9)
        end
      },
      title: "generate_decision_support Performance by Complexity",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/decision_support.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Complete Workflow Performance
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark complete bifurcation analysis workflow" do
    Benchee.run(
      %{
        "workflow stable 128" => fn ->
          signal = stable_signal(128)
          {:ok, analysis} = WeakSignals.analyze(signal)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          enhanced = %{
            wavelet_analysis: analysis,
            bifurcation_prediction: prediction,
            combined_confidence: 0.5,
            unified_assessment: %{warning_level: :low}
          }
          _context = BifurcationBridge.to_epistemic_context(analysis, %{})
          _support = BifurcationBridge.generate_decision_support(enhanced)
        end,
        "workflow transition 256" => fn ->
          signal = transition_signal(256)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          enhanced = %{
            wavelet_analysis: analysis,
            bifurcation_prediction: prediction,
            combined_confidence: 0.7,
            unified_assessment: %{warning_level: :medium}
          }
          _context = BifurcationBridge.to_epistemic_context(analysis, %{model: :nonlinear})
          _support = BifurcationBridge.generate_decision_support(enhanced)
        end,
        "workflow chaotic 512" => fn ->
          signal = chaotic_signal(512)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          enhanced = %{
            wavelet_analysis: analysis,
            bifurcation_prediction: prediction,
            combined_confidence: 0.85,
            unified_assessment: %{warning_level: :high}
          }
          _context = BifurcationBridge.to_epistemic_context(analysis, %{critical: true})
          _support = BifurcationBridge.generate_decision_support(enhanced)
        end,
        "workflow with stability" => fn ->
          signal = transition_signal(128)
          state = State.new(variables: %{x: 1.0}, parameters: %{mu: 0.5})
          {:ok, _stability} = BifurcationBridge.enhanced_stability_analysis(state, signal)
        end,
        "workflow with confidence monitor" => fn ->
          signal = chaotic_signal(128)
          trajectory = for _ <- 1..5, do: %{confidence: :rand.uniform()}
          {:ok, _monitor} = BifurcationBridge.monitor_confidence(trajectory, signal)
        end,
        "workflow events to decision" => fn ->
          events = generate_events(50)
          {:ok, result} = BifurcationBridge.analyze_events(events, resolution: 1000)
          enhanced = %{
            wavelet_analysis: result.wavelet_analysis,
            bifurcation_prediction: result.bifurcation_prediction,
            combined_confidence: 0.6,
            unified_assessment: %{warning_level: :medium}
          }
          _support = BifurcationBridge.generate_decision_support(enhanced)
        end
      },
      title: "Complete Bifurcation Analysis Workflow Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/complete_workflow.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Edge Cases
  # ============================================================================

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark edge cases" do
    min_signal = random_signal(32)
    {:ok, min_analysis} = WeakSignals.analyze(min_signal)
    short_trajectory = [%{confidence: 0.5}]
    events_20 = generate_events(20)

    Benchee.run(
      %{
        "context minimal signal" => fn ->
          BifurcationBridge.to_epistemic_context(min_analysis, %{})
        end,
        "confidence short trajectory" => fn ->
          BifurcationBridge.monitor_confidence(short_trajectory, min_signal)
        end,
        "events minimal count" => fn ->
          BifurcationBridge.analyze_events(events_20, resolution: 1000)
        end,
        "stream small window" => fn ->
          BifurcationBridge.monitor_stream(random_signal(128), window_size: 32, step_size: 8)
          |> Enum.take(2)
        end
      },
      title: "BifurcationBridge Edge Case Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "benchmarks/wavelet/bifurcation_bridge/edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("benchmarks/wavelet/bifurcation_bridge")
    :ok
  end
end
