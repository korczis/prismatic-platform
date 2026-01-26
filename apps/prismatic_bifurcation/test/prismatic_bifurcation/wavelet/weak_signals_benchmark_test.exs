defmodule PrismaticBifurcation.Wavelet.WeakSignalsBenchmarkTest do
  @moduledoc """
  Benchee performance tests for Weak Signals module.

  Measures performance characteristics across different:
  - Signal lengths (64, 256, 1024, 4096)
  - Sensitivity levels (low, medium, high, ultra)
  - Signal types (stable, step, impulse, approaching bifurcation)
  - Analysis pipeline stages
  - Event processing

  ## ARCHER SUPREME FOXTROT Squad - Performance Benchmark Suite

  Produces HTML reports in test/benchmarks/wavelet/weak_signals_*.html
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Wavelet.WeakSignals

  @benchmark_output_dir "test/benchmarks/wavelet"
  @pi :math.pi()

  # ============================================================================
  # Signal Generators
  # ============================================================================

  defp stable_sinusoid(length, frequency \\ 0.1, amplitude \\ 1.0) do
    for i <- 0..(length - 1) do
      amplitude * :math.sin(2 * @pi * frequency * i)
    end
  end

  defp step_signal(length, step_point \\ nil, step_height \\ 1.0) do
    step = step_point || div(length, 2)

    for i <- 0..(length - 1) do
      if i < step, do: 0.0, else: step_height
    end
  end

  defp impulse_signal(length, impulse_locations, impulse_strength \\ 3.0) do
    for i <- 0..(length - 1) do
      base = 0.1 * :math.sin(2 * @pi * 0.1 * i)
      impulse = if i in impulse_locations, do: impulse_strength, else: 0.0
      base + impulse
    end
  end

  defp approaching_bifurcation(length, frequency \\ 0.1, growth_rate \\ 2.0) do
    for i <- 0..(length - 1) do
      amplitude = :math.pow(i / length, growth_rate)
      amplitude * :math.sin(2 * @pi * frequency * i)
    end
  end

  defp multi_component_signal(length, components) do
    for i <- 0..(length - 1) do
      Enum.reduce(components, 0.0, fn {freq, amp}, acc ->
        acc + amp * :math.sin(2 * @pi * freq * i / length)
      end)
    end
  end

  defp noisy_transition_signal(length, noise_level \\ 0.2) do
    mid = div(length, 2)

    for i <- 0..(length - 1) do
      base = if i < mid, do: 0.0, else: 1.0
      noise = noise_level * (:rand.uniform() * 2.0 - 1.0)
      base + noise
    end
  end

  defp chirp_signal(length, start_freq \\ 0.01, end_freq \\ 0.3) do
    for i <- 0..(length - 1) do
      t = i / length
      freq = start_freq + (end_freq - start_freq) * t
      :math.sin(2 * @pi * freq * i)
    end
  end

  defp create_events(count, base_interval_ms \\ 5000) do
    base_time = DateTime.utc_now()

    for i <- 0..(count - 1) do
      jitter = :rand.uniform(div(base_interval_ms, 2))
      offset_ms = i * base_interval_ms + jitter
      %{timestamp: DateTime.add(base_time, offset_ms, :millisecond)}
    end
  end

  defp create_events_with_pattern_change(count, base_interval_ms \\ 5000) do
    base_time = DateTime.utc_now()
    half = div(count, 2)

    for i <- 0..(count - 1) do
      # Second half has more frequent events
      interval = if i < half, do: base_interval_ms, else: div(base_interval_ms, 2)
      jitter = :rand.uniform(div(interval, 4))
      offset_ms = i * interval + jitter
      %{timestamp: DateTime.add(base_time, offset_ms, :millisecond)}
    end
  end

  # ============================================================================
  # Benchmark: Analysis by Signal Length
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark analyze by signal length" do
    Benchee.run(
      %{
        "analyze 64 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(64))
        end,
        "analyze 128 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(128))
        end,
        "analyze 256 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(256))
        end,
        "analyze 512 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(512))
        end,
        "analyze 1024 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(1024))
        end,
        "analyze 2048 samples" => fn ->
          WeakSignals.analyze(stable_sinusoid(2048))
        end
      },
      title: "Weak Signals Analysis Performance by Signal Length",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_length.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Analysis by Sensitivity Level
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark analyze by sensitivity level" do
    signal = step_signal(256)

    Benchee.run(
      %{
        "sensitivity: low" => fn ->
          WeakSignals.analyze(signal, sensitivity: :low)
        end,
        "sensitivity: medium" => fn ->
          WeakSignals.analyze(signal, sensitivity: :medium)
        end,
        "sensitivity: high" => fn ->
          WeakSignals.analyze(signal, sensitivity: :high)
        end,
        "sensitivity: ultra" => fn ->
          WeakSignals.analyze(signal, sensitivity: :ultra)
        end
      },
      title: "Weak Signals Analysis Performance by Sensitivity Level",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_sensitivity.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Analysis by Wavelet Type
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark analyze by wavelet type" do
    signal = approaching_bifurcation(256)

    Benchee.run(
      %{
        "wavelet: db4" => fn ->
          WeakSignals.analyze(signal, wavelet: :db4)
        end,
        "wavelet: db6" => fn ->
          WeakSignals.analyze(signal, wavelet: :db6)
        end,
        "wavelet: db8" => fn ->
          WeakSignals.analyze(signal, wavelet: :db8)
        end
      },
      title: "Weak Signals Analysis Performance by Wavelet Type",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_wavelet.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Analysis by Signal Type
  # ============================================================================

  @tag :benchmark
  @tag timeout: 150_000
  test "benchmark analyze by signal type" do
    length = 512

    Benchee.run(
      %{
        "stable sinusoid" => fn ->
          WeakSignals.analyze(stable_sinusoid(length))
        end,
        "step change" => fn ->
          WeakSignals.analyze(step_signal(length))
        end,
        "impulse signal" => fn ->
          WeakSignals.analyze(impulse_signal(length, [100, 200, 300, 400]))
        end,
        "approaching bifurcation" => fn ->
          WeakSignals.analyze(approaching_bifurcation(length))
        end,
        "multi-component" => fn ->
          WeakSignals.analyze(multi_component_signal(length, [{10, 1.0}, {25, 0.5}, {50, 0.3}]))
        end,
        "noisy transition" => fn ->
          WeakSignals.analyze(noisy_transition_signal(length, 0.3))
        end,
        "chirp signal" => fn ->
          WeakSignals.analyze(chirp_signal(length))
        end
      },
      title: "Weak Signals Analysis Performance by Signal Type",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_signal_type.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Bifurcation Prediction
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark bifurcation prediction" do
    {:ok, analysis_256} = WeakSignals.analyze(approaching_bifurcation(256), sensitivity: :high)
    {:ok, analysis_512} = WeakSignals.analyze(approaching_bifurcation(512), sensitivity: :high)
    {:ok, analysis_1024} = WeakSignals.analyze(approaching_bifurcation(1024), sensitivity: :high)

    Benchee.run(
      %{
        "predict_bifurcation 256" => fn ->
          WeakSignals.predict_bifurcation(analysis_256)
        end,
        "predict_bifurcation 512" => fn ->
          WeakSignals.predict_bifurcation(analysis_512)
        end,
        "predict_bifurcation 1024" => fn ->
          WeakSignals.predict_bifurcation(analysis_1024)
        end
      },
      title: "Bifurcation Prediction Performance",
      time: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_prediction.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Event Analysis
  # ============================================================================

  @tag :benchmark
  @tag timeout: 120_000
  test "benchmark event analysis" do
    events_32 = create_events(32)
    events_64 = create_events(64)
    events_128 = create_events(128)
    events_pattern = create_events_with_pattern_change(64)

    Benchee.run(
      %{
        "analyze_events 32" => fn ->
          WeakSignals.analyze_events(events_32, resolution: 5000)
        end,
        "analyze_events 64" => fn ->
          WeakSignals.analyze_events(events_64, resolution: 5000)
        end,
        "analyze_events 128" => fn ->
          WeakSignals.analyze_events(events_128, resolution: 5000)
        end,
        "analyze_events pattern change" => fn ->
          WeakSignals.analyze_events(events_pattern, resolution: 5000)
        end
      },
      title: "Event Analysis Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_events.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Format Conversion
  # ============================================================================

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark format conversion" do
    {:ok, analysis_small} = WeakSignals.analyze(impulse_signal(128, [30, 60, 90]), sensitivity: :high)
    {:ok, analysis_medium} = WeakSignals.analyze(impulse_signal(256, [50, 100, 150, 200]), sensitivity: :high)
    {:ok, analysis_large} = WeakSignals.analyze(impulse_signal(512, [100, 200, 300, 400]), sensitivity: :ultra)

    Benchee.run(
      %{
        "to_detection_format small" => fn ->
          WeakSignals.to_detection_format(analysis_small)
        end,
        "to_detection_format medium" => fn ->
          WeakSignals.to_detection_format(analysis_medium)
        end,
        "to_detection_format large" => fn ->
          WeakSignals.to_detection_format(analysis_large)
        end,
        "to_epistemic_format small" => fn ->
          WeakSignals.to_epistemic_format(analysis_small)
        end,
        "to_epistemic_format medium" => fn ->
          WeakSignals.to_epistemic_format(analysis_medium)
        end,
        "to_epistemic_format large" => fn ->
          WeakSignals.to_epistemic_format(analysis_large)
        end
      },
      title: "Format Conversion Performance",
      time: 3,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_format.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Stream Monitor
  # ============================================================================

  @tag :benchmark
  @tag timeout: 150_000
  test "benchmark stream monitor" do
    data_256 = stable_sinusoid(256)
    data_512 = stable_sinusoid(512)
    data_1024 = stable_sinusoid(1024)

    Benchee.run(
      %{
        "stream_monitor 256 window=32" => fn ->
          WeakSignals.stream_monitor(data_256, window_size: 32, step_size: 16)
          |> Enum.take(3)
        end,
        "stream_monitor 256 window=64" => fn ->
          WeakSignals.stream_monitor(data_256, window_size: 64, step_size: 32)
          |> Enum.take(3)
        end,
        "stream_monitor 512 window=64" => fn ->
          WeakSignals.stream_monitor(data_512, window_size: 64, step_size: 32)
          |> Enum.take(5)
        end,
        "stream_monitor 1024 window=128" => fn ->
          WeakSignals.stream_monitor(data_1024, window_size: 128, step_size: 64)
          |> Enum.take(5)
        end
      },
      title: "Stream Monitor Performance",
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_stream.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Complete Analysis Pipeline
  # ============================================================================

  @tag :benchmark
  @tag timeout: 180_000
  test "benchmark complete analysis pipeline" do
    Benchee.run(
      %{
        "full pipeline 256 low sensitivity" => fn ->
          signal = approaching_bifurcation(256)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :low)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          _detection = WeakSignals.to_detection_format(analysis)
          _epistemic = WeakSignals.to_epistemic_format(analysis)
          prediction
        end,
        "full pipeline 256 high sensitivity" => fn ->
          signal = approaching_bifurcation(256)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          _detection = WeakSignals.to_detection_format(analysis)
          _epistemic = WeakSignals.to_epistemic_format(analysis)
          prediction
        end,
        "full pipeline 512 high sensitivity" => fn ->
          signal = approaching_bifurcation(512)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          _detection = WeakSignals.to_detection_format(analysis)
          _epistemic = WeakSignals.to_epistemic_format(analysis)
          prediction
        end,
        "full pipeline 1024 ultra sensitivity" => fn ->
          signal = approaching_bifurcation(1024)
          {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :ultra)
          {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
          _detection = WeakSignals.to_detection_format(analysis)
          _epistemic = WeakSignals.to_epistemic_format(analysis)
          prediction
        end
      },
      title: "Complete Analysis Pipeline Performance",
      time: 6,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_pipeline.html"},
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
    short_signal = stable_sinusoid(16)
    constant_signal = List.duplicate(1.0, 128)
    zero_signal = List.duplicate(0.0, 128)

    Benchee.run(
      %{
        "analyze short signal (16)" => fn ->
          WeakSignals.analyze(short_signal)
        end,
        "analyze constant signal" => fn ->
          WeakSignals.analyze(constant_signal)
        end,
        "analyze zero signal" => fn ->
          WeakSignals.analyze(zero_signal)
        end,
        "analyze_events empty" => fn ->
          WeakSignals.analyze_events([])
        end
      },
      title: "Edge Case Performance",
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_edge_cases.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: High-Load Continuous Analysis
  # ============================================================================

  @tag :benchmark
  @tag timeout: 180_000
  test "benchmark high-load continuous analysis" do
    # Simulate continuous monitoring scenario
    data_stream = Stream.repeatedly(fn ->
      stable_sinusoid(64, 0.1 + :rand.uniform() * 0.1)
    end)

    Benchee.run(
      %{
        "continuous 10 windows" => fn ->
          data_stream
          |> Stream.take(10)
          |> Enum.map(fn signal -> WeakSignals.analyze(signal, sensitivity: :medium) end)
        end,
        "continuous 25 windows" => fn ->
          data_stream
          |> Stream.take(25)
          |> Enum.map(fn signal -> WeakSignals.analyze(signal, sensitivity: :medium) end)
        end,
        "continuous 50 windows" => fn ->
          data_stream
          |> Stream.take(50)
          |> Enum.map(fn signal -> WeakSignals.analyze(signal, sensitivity: :medium) end)
        end
      },
      title: "High-Load Continuous Analysis Performance",
      time: 8,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_continuous.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Benchmark: Memory Scaling
  # ============================================================================

  @tag :benchmark
  @tag timeout: 150_000
  test "benchmark memory scaling" do
    Benchee.run(
      %{
        "memory: 128 samples" => fn ->
          WeakSignals.analyze(approaching_bifurcation(128), sensitivity: :high)
        end,
        "memory: 256 samples" => fn ->
          WeakSignals.analyze(approaching_bifurcation(256), sensitivity: :high)
        end,
        "memory: 512 samples" => fn ->
          WeakSignals.analyze(approaching_bifurcation(512), sensitivity: :high)
        end,
        "memory: 1024 samples" => fn ->
          WeakSignals.analyze(approaching_bifurcation(1024), sensitivity: :high)
        end,
        "memory: 2048 samples" => fn ->
          WeakSignals.analyze(approaching_bifurcation(2048), sensitivity: :high)
        end
      },
      title: "Memory Scaling Performance",
      time: 5,
      memory_time: 4,
      formatters: [
        {Benchee.Formatters.HTML, file: "#{@benchmark_output_dir}/weak_signals_memory.html"},
        Benchee.Formatters.Console
      ]
    )
  end

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    File.mkdir_p!(@benchmark_output_dir)
    :ok
  end
end
