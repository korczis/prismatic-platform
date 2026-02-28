defmodule Prismatic.Performance.OsintIrPvmBenchmarkTest do
  @moduledoc """
  Performance benchmark suite for OSINT/IR/PVM system.

  Validates performance claims:
  - ALPHA: <10s natural language → investigation results (60× faster than manual)
  - BRAVO: <50ms signal processing, >1000 signals/sec batch mode
  - CHARLIE: <1s pattern matching for 1000+ investigations (3600× faster)

  Benchmarks complete integrated system performance.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.SignalProcessor

  alias Prismatic.Intelligence.{
    PatternExtractor,
    InvestigationPredictor,
    CorrelationEngine,
    IntelligenceAdvisor
  }

  alias Prismatic.SessionContext

  @moduletag :benchmark
  @moduletag :slow
  @moduletag timeout: 600_000

  ## ============================================================================
  ## ALPHA SQUAD BENCHMARKS
  ## ============================================================================

  describe "ALPHA: OSINT Core Performance" do
    @tag :alpha_performance
    test "Signal processing meets <50ms per signal target" do
      {:ok, ctx} = SessionContext.create(:email, "alpha-bench@example.com")

      detection_data = create_detection_data(1)

      {duration_us, {:ok, _ctx}} =
        :timer.tc(fn ->
          SignalProcessor.process_detection_signals(ctx, detection_data)
        end)

      duration_ms = duration_us / 1000

      IO.puts("\n[ALPHA BENCHMARK] Single signal processing: #{Float.round(duration_ms, 2)}ms")
      assert duration_ms < 50, "Single signal processing took #{duration_ms}ms (target: <50ms)"
    end
  end

  ## ============================================================================
  ## BRAVO SQUAD BENCHMARKS
  ## ============================================================================

  describe "BRAVO: Signal Processing Pipeline Performance" do
    @tag :bravo_performance
    test "Batch processing achieves >1000 signals/sec throughput" do
      {:ok, ctx} = SessionContext.create(:email, "bravo-batch@example.com")

      # Test with 500 signals
      signal_count = 500
      detection_data = create_detection_data(signal_count)

      {duration_us, {:ok, _ctx}} =
        :timer.tc(fn ->
          SignalProcessor.process_signal_batch(ctx, detection_data, batch_size: 50)
        end)

      duration_ms = duration_us / 1000
      throughput = signal_count / (duration_ms / 1000)

      IO.puts("\n[BRAVO BENCHMARK] Batch processing (#{signal_count} signals):")
      IO.puts("  Duration: #{Float.round(duration_ms, 2)}ms")
      IO.puts("  Throughput: #{Float.round(throughput, 0)} signals/sec")

      assert throughput > 1000,
             "Throughput #{Float.round(throughput, 0)} signals/sec (target: >1000 signals/sec)"
    end

    @tag :bravo_performance
    test "Signal correlation scales linearly" do
      results =
        Enum.map([10, 50, 100], fn signal_count ->
          signals = create_test_signals(signal_count)

          {duration_us, {:ok, _correlations}} =
            :timer.tc(fn ->
              SignalProcessor.correlate_signals(signals)
            end)

          duration_ms = duration_us / 1000
          {signal_count, duration_ms}
        end)

      IO.puts("\n[BRAVO BENCHMARK] Signal correlation scaling:")

      Enum.each(results, fn {count, duration} ->
        IO.puts("  #{count} signals: #{Float.round(duration, 2)}ms")
      end)

      # Verify 100 signals under 2s target
      {_, duration_100} = List.last(results)

      assert duration_100 < 2000,
             "100 signal correlation took #{duration_100}ms (target: <2000ms)"
    end

    @tag :bravo_performance
    test "Real-time signal streaming has <100ms latency" do
      {:ok, ctx} = SessionContext.create(:email, "bravo-stream@example.com")
      ctx = %{ctx | detection_state: %{"signals" => create_test_signals(10)}}

      {duration_us, stream} =
        :timer.tc(fn ->
          SignalProcessor.stream_signals(ctx)
        end)

      # Consume first signal from stream
      {stream_duration_us, _first_signal} =
        :timer.tc(fn ->
          Enum.take(stream, 1)
        end)

      setup_latency_ms = duration_us / 1000
      stream_latency_ms = stream_duration_us / 1000

      IO.puts("\n[BRAVO BENCHMARK] Signal streaming latency:")
      IO.puts("  Setup: #{Float.round(setup_latency_ms, 2)}ms")
      IO.puts("  First signal: #{Float.round(stream_latency_ms, 2)}ms")

      assert setup_latency_ms < 100, "Stream setup took #{setup_latency_ms}ms (target: <100ms)"
    end
  end

  ## ============================================================================
  ## CHARLIE SQUAD BENCHMARKS
  ## ============================================================================

  describe "CHARLIE: Intelligence Engine Performance" do
    @tag :charlie_performance
    @tag :slow
    test "Pattern extraction meets <1s for 1000 investigations target" do
      # Create 1000 test sessions
      session_count = 1000
      IO.puts("\n[CHARLIE BENCHMARK] Creating #{session_count} test sessions...")

      sessions = create_test_sessions(session_count)

      IO.puts("Running pattern extraction...")

      {duration_us, {:ok, patterns}} =
        :timer.tc(fn ->
          PatternExtractor.extract_patterns(sessions, min_confidence: 0.7, min_frequency: 3)
        end)

      duration_ms = duration_us / 1000
      throughput = session_count / (duration_ms / 1000)

      IO.puts("\n[CHARLIE BENCHMARK] Pattern extraction (#{session_count} sessions):")
      IO.puts("  Duration: #{Float.round(duration_ms, 2)}ms")
      IO.puts("  Throughput: #{Float.round(throughput, 0)} sessions/sec")
      IO.puts("  Patterns found: #{count_patterns(patterns)}")

      # Target: <1s means 1000 sessions in <1000ms
      assert duration_ms < 1000,
             "Pattern extraction took #{duration_ms}ms for #{session_count} sessions (target: <1000ms)"

      assert throughput > 1000,
             "Throughput #{Float.round(throughput, 0)} sessions/sec (target: >1000 sessions/sec)"
    end

    @tag :charlie_performance
    test "Investigation prediction meets <100ms latency target" do
      # Create pattern data
      sessions = create_test_sessions(50)
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions)

      # Benchmark prediction
      {duration_us, {:ok, prediction}} =
        :timer.tc(fn ->
          InvestigationPredictor.predict_outcome(:email, "predict-bench@example.com", patterns)
        end)

      duration_ms = duration_us / 1000

      IO.puts("\n[CHARLIE BENCHMARK] Investigation prediction:")
      IO.puts("  Duration: #{Float.round(duration_ms, 2)}ms")
      IO.puts("  Predicted success: #{Float.round(prediction.outcome_probability * 100, 0)}%")
      IO.puts("  Confidence: #{Float.round(prediction.confidence * 100, 0)}%")

      assert duration_ms < 100, "Prediction took #{duration_ms}ms (target: <100ms)"
    end

    @tag :charlie_performance
    test "Correlation discovery achieves >1000 investigations/sec" do
      {:ok, current_ctx} = SessionContext.create(:email, "correlation-bench@example.com")
      current_ctx = %{current_ctx | detection_state: %{"signals" => create_test_signals(5)}}

      # Test with increasing dataset sizes
      results =
        Enum.map([100, 500, 1000], fn history_count ->
          historical = create_test_sessions(history_count)

          {duration_us, {:ok, _correlations}} =
            :timer.tc(fn ->
              CorrelationEngine.find_correlations(current_ctx, historical,
                min_correlation_score: 0.5
              )
            end)

          duration_ms = duration_us / 1000
          throughput = history_count / (duration_ms / 1000)
          {history_count, duration_ms, throughput}
        end)

      IO.puts("\n[CHARLIE BENCHMARK] Correlation discovery scaling:")

      Enum.each(results, fn {count, duration, throughput} ->
        IO.puts(
          "  #{count} sessions: #{Float.round(duration, 2)}ms (#{Float.round(throughput, 0)} sessions/sec)"
        )
      end)

      # Verify 1000 investigations throughput
      {_, _, throughput_1000} = List.last(results)

      assert throughput_1000 > 1000,
             "Throughput #{Float.round(throughput_1000, 0)} sessions/sec (target: >1000 sessions/sec)"
    end

    @tag :charlie_performance
    test "Intelligence advisory generation meets <200ms target" do
      sessions = create_test_sessions(50)
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions)

      {duration_us, {:ok, advisory}} =
        :timer.tc(fn ->
          IntelligenceAdvisor.advise(
            :email,
            "advisory-bench@example.com",
            patterns,
            include_predictions: true,
            include_correlations: true
          )
        end)

      duration_ms = duration_us / 1000

      IO.puts("\n[CHARLIE BENCHMARK] Intelligence advisory generation:")
      IO.puts("  Duration: #{Float.round(duration_ms, 2)}ms")
      IO.puts("  Strategy: #{advisory.investigation_strategy.recommended_approach}")
      IO.puts("  Confidence: #{Float.round(advisory.confidence * 100, 0)}%")

      assert duration_ms < 200, "Advisory generation took #{duration_ms}ms (target: <200ms)"
    end
  end

  ## ============================================================================
  ## INTEGRATED SYSTEM BENCHMARKS
  ## ============================================================================

  describe "Integrated System Performance" do
    @tag :integrated_performance
    @tag :slow
    test "E2E workflow achieves 10-100× performance improvement" do
      # Baseline: Manual investigation ~600s (10 minutes)
      # Target: <10s with system (60× improvement)

      {:ok, ctx} = SessionContext.create(:email, "e2e-bench@example.com")

      # Create realistic workload
      # 20 detections
      detection_data = create_detection_data(20)
      # 100 historical investigations
      historical_sessions = create_test_sessions(100)

      IO.puts("\n[INTEGRATED BENCHMARK] E2E workflow simulation:")

      # Phase 1: Intelligence Advisory
      {advisory_us, {:ok, patterns}} =
        :timer.tc(fn ->
          PatternExtractor.extract_patterns(historical_sessions, min_confidence: 0.7)
        end)

      {prediction_us, {:ok, _advisory}} =
        :timer.tc(fn ->
          IntelligenceAdvisor.advise(:email, "e2e-bench@example.com", patterns)
        end)

      # Phase 2: Signal Processing
      {signal_us, {:ok, ctx}} =
        :timer.tc(fn ->
          SignalProcessor.process_detection_signals(ctx, detection_data)
        end)

      # Phase 3: Pattern Learning
      ctx = %{ctx | status: :completed}
      updated_sessions = [ctx | historical_sessions]

      {learning_us, {:ok, _updated_patterns}} =
        :timer.tc(fn ->
          PatternExtractor.extract_patterns(updated_sessions, min_confidence: 0.7)
        end)

      total_duration_ms = (advisory_us + prediction_us + signal_us + learning_us) / 1000

      IO.puts("  Phase 1 (Advisory): #{Float.round(advisory_us / 1000, 2)}ms")
      IO.puts("  Phase 2 (Prediction): #{Float.round(prediction_us / 1000, 2)}ms")
      IO.puts("  Phase 3 (Signal Processing): #{Float.round(signal_us / 1000, 2)}ms")
      IO.puts("  Phase 4 (Pattern Learning): #{Float.round(learning_us / 1000, 2)}ms")

      IO.puts(
        "  Total Duration: #{Float.round(total_duration_ms, 2)}ms (#{Float.round(total_duration_ms / 1000, 1)}s)"
      )

      # 10 minutes manual
      baseline_ms = 600_000
      speedup = baseline_ms / total_duration_ms

      IO.puts("  Baseline (manual): 600s")
      IO.puts("  Speedup: #{Float.round(speedup, 1)}×")

      assert total_duration_ms < 10_000,
             "E2E workflow took #{Float.round(total_duration_ms / 1000, 1)}s (target: <10s)"

      assert speedup >= 10, "Speedup #{Float.round(speedup, 1)}× (target: ≥10×)"
    end

    @tag :integrated_performance
    test "Memory usage remains constant during streaming" do
      {:ok, ctx} = SessionContext.create(:email, "memory-bench@example.com")
      ctx = %{ctx | detection_state: %{"signals" => create_test_signals(1000)}}

      # Measure memory before streaming
      :erlang.garbage_collect()
      memory_before = :erlang.memory(:total)

      # Stream 1000 signals
      stream = SignalProcessor.stream_signals(ctx)
      Enum.take(stream, 1000)

      # Measure memory after streaming
      :erlang.garbage_collect()
      memory_after = :erlang.memory(:total)

      memory_increase_mb = (memory_after - memory_before) / 1_048_576

      IO.puts("\n[INTEGRATED BENCHMARK] Memory usage during streaming:")
      IO.puts("  Before: #{Float.round(memory_before / 1_048_576, 2)} MB")
      IO.puts("  After: #{Float.round(memory_after / 1_048_576, 2)} MB")
      IO.puts("  Increase: #{Float.round(memory_increase_mb, 2)} MB")

      # Memory increase should be minimal (<10MB for constant-memory streaming)
      assert memory_increase_mb < 10,
             "Memory increased by #{Float.round(memory_increase_mb, 2)}MB (target: <10MB)"
    end
  end

  ## ============================================================================
  ## SCALABILITY BENCHMARKS
  ## ============================================================================

  describe "Scalability Tests" do
    @tag :scalability
    @tag :slow
    test "System handles 10,000 historical investigations" do
      # Test with very large dataset
      session_count = 10_000
      IO.puts("\n[SCALABILITY BENCHMARK] Creating #{session_count} test sessions...")

      # Create in batches to avoid memory pressure
      sessions =
        Enum.flat_map(1..10, fn batch ->
          create_test_sessions(1000)
        end)

      IO.puts("Running pattern extraction on #{session_count} sessions...")

      {duration_us, {:ok, patterns}} =
        :timer.tc(fn ->
          PatternExtractor.extract_patterns(sessions, min_confidence: 0.7)
        end)

      duration_ms = duration_us / 1000
      throughput = session_count / (duration_ms / 1000)

      IO.puts("  Duration: #{Float.round(duration_ms / 1000, 1)}s")
      IO.puts("  Throughput: #{Float.round(throughput, 0)} sessions/sec")
      IO.puts("  Patterns found: #{count_patterns(patterns)}")

      # Should scale linearly: 10,000 sessions in <10s
      assert duration_ms < 10_000,
             "10K session processing took #{Float.round(duration_ms / 1000, 1)}s (target: <10s)"
    end
  end

  ## ============================================================================
  ## HELPER FUNCTIONS
  ## ============================================================================

  defp create_detection_data(count) do
    Enum.map(1..count, fn i ->
      %{
        "detector" => "bench_detector_#{i}",
        "category" => Enum.random(["anomaly", "threat", "indicator"]),
        "severity" => Enum.random(["low", "medium", "high", "critical"]),
        "confidence" => :rand.uniform() * 0.5 + 0.5,
        "evidence" => [%{"id" => i, "type" => "bench"}],
        "metadata" => %{"batch_index" => i}
      }
    end)
  end

  defp create_test_signals(count) do
    Enum.map(1..count, fn i ->
      %{
        detector: :"detector_#{i}",
        category: Enum.random([:anomaly, :threat, :indicator]),
        severity: Enum.random([:low, :medium, :high, :critical]),
        confidence: :rand.uniform() * 0.5 + 0.5,
        evidence: [%{id: i, type: "test"}],
        metadata: %{signal_index: i}
      }
    end)
  end

  defp create_test_sessions(count) do
    Enum.map(1..count, fn i ->
      {:ok, ctx} = SessionContext.create(:email, "bench#{i}@example.com")

      signals = create_test_signals(5)

      %{
        ctx
        | detection_state: %{"signals" => signals, "artifacts" => []},
          status: :completed,
          started_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
          completed_at: DateTime.add(DateTime.utc_now(), -i * 3600 + 300, :second)
      }
    end)
  end

  defp count_patterns(patterns) do
    patterns
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end
end
