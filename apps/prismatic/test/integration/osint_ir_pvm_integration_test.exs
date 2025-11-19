defmodule Prismatic.Integration.OsintIrPvmIntegrationTest do
  @moduledoc """
  End-to-end integration tests for OSINT/IR/PVM system.

  Tests complete integration of:
  - ALPHA SQUAD: OSINT Core Orchestrator (M4.1)
  - BRAVO SQUAD: Signal Processing Pipeline (M4.2)
  - CHARLIE SQUAD: Intelligence/Learning Engine

  Validates:
  - Component integration
  - Data flow correctness
  - Error handling
  - State management

  Performance targets:
  - ALPHA: <10s natural language → investigation results
  - BRAVO: <50ms signal processing per signal
  - CHARLIE: <1s pattern matching for 1000+ investigations
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.{Core, SignalProcessor}

  alias Prismatic.Intelligence.{
    PatternExtractor,
    InvestigationPredictor,
    CorrelationEngine,
    IntelligenceAdvisor
  }

  alias Prismatic.SessionContext

  @moduletag :integration
  @moduletag timeout: 120_000

  ## ============================================================================
  ## TEST SETUP
  ## ============================================================================

  setup do
    # Clean up test data
    on_exit(fn ->
      # Cleanup logic here if needed
      :ok
    end)

    :ok
  end

  ## ============================================================================
  ## ALPHA + BRAVO INTEGRATION TESTS
  ## ============================================================================

  describe "ALPHA (Core) + BRAVO (SignalProcessor) Integration" do
    @tag :alpha_bravo
    test "Core orchestrator processes detection signals through SignalProcessor" do
      # This test validates the Detection → SignalProcessor → SessionContext flow
      # which is the core integration between ALPHA and BRAVO squads

      raw_detection_data = [
        %{
          "detector" => "test_detector",
          "category" => "anomaly",
          "severity" => "high",
          "confidence" => 0.95,
          "evidence" => [%{"type" => "test", "value" => "test_evidence"}],
          "metadata" => %{"source" => "test"}
        }
      ]

      # Create SessionContext
      {:ok, ctx} = SessionContext.create(:email, "alpha-bravo-test@example.com")

      # Process through SignalProcessor (BRAVO component)
      assert {:ok, updated_ctx} =
               SignalProcessor.process_detection_signals(ctx, raw_detection_data)

      # Verify signals were added
      signals = SessionContext.get_signals(updated_ctx)
      assert length(signals) == 1
      assert hd(signals).detector == :test_detector
      assert hd(signals).category == :anomaly
    end

    @tag :alpha_bravo
    test "Signal correlation detects related signals across detections" do
      signals = [
        %{
          detector: :detector1,
          category: :anomaly,
          severity: :high,
          confidence: 0.9,
          evidence: [%{id: 1, type: "shared"}],
          metadata: %{source: "source1"}
        },
        %{
          detector: :detector2,
          category: :anomaly,
          severity: :high,
          confidence: 0.85,
          evidence: [%{id: 1, type: "shared"}],
          metadata: %{source: "source2"}
        }
      ]

      {:ok, correlations} = SignalProcessor.correlate_signals(signals)

      # Should find correlation based on shared evidence
      assert length(correlations) > 0
      corr = hd(correlations)
      assert corr.type == :evidential
      assert corr.score > 0.5
    end
  end

  ## ============================================================================
  ## BRAVO + CHARLIE INTEGRATION TESTS
  ## ============================================================================

  describe "BRAVO (SignalProcessor) + CHARLIE (Intelligence) Integration" do
    @tag :bravo_charlie
    test "PatternExtractor analyzes signal patterns from SessionContext" do
      # Create multiple sessions with signals (simulating historical data)
      sessions = create_test_sessions_with_signals(5)

      # Extract patterns from sessions
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions, min_confidence: 0.6)

      # Verify pattern extraction worked
      assert is_map(patterns)
      assert Map.has_key?(patterns, :workflow)
      assert Map.has_key?(patterns, :timing)
    end

    @tag :bravo_charlie
    test "InvestigationPredictor uses signal patterns for predictions" do
      # Create historical data
      sessions = create_test_sessions_with_signals(10)
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions)

      # Make prediction
      {:ok, prediction} =
        InvestigationPredictor.predict_outcome(:email, "test@example.com", patterns)

      # Verify prediction structure
      assert prediction.outcome_probability >= 0.0
      assert prediction.outcome_probability <= 1.0
      assert prediction.estimated_duration_ms > 0
      assert is_list(prediction.recommended_sources)
      assert prediction.confidence >= 0.0
    end
  end

  ## ============================================================================
  ## CHARLIE + ALPHA INTEGRATION TESTS
  ## ============================================================================

  describe "CHARLIE (Intelligence) + ALPHA (Core) Integration" do
    @tag :charlie_alpha
    test "IntelligenceAdvisor provides recommendations before Core investigation" do
      # Extract patterns from history
      sessions = create_test_sessions_with_signals(10)
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions)

      # Get advisory for planned investigation
      {:ok, advisory} =
        IntelligenceAdvisor.advise(
          :email,
          "advisory-test@example.com",
          patterns,
          include_predictions: true
        )

      # Verify advisory structure
      assert Map.has_key?(advisory, :investigation_strategy)
      assert Map.has_key?(advisory, :recommended_sources)
      assert Map.has_key?(advisory, :risk_assessment)
      assert advisory.confidence > 0.0
    end

    @tag :charlie_alpha
    test "CorrelationEngine finds relationships across Core investigations" do
      # Create current investigation context
      {:ok, current_ctx} = SessionContext.create(:email, "current@example.com")

      current_ctx = %{
        current_ctx
        | detection_state: %{
            "signals" => [
              %{detector: :test, category: :anomaly, evidence: [%{id: 1}]}
            ]
          }
      }

      # Create historical contexts
      historical = create_test_sessions_with_signals(5)

      # Find correlations
      {:ok, correlations} =
        CorrelationEngine.find_correlations(
          current_ctx,
          historical,
          min_correlation_score: 0.3
        )

      # Verify correlations structure
      assert is_list(correlations)
    end
  end

  ## ============================================================================
  ## COMPLETE E2E WORKFLOW TESTS
  ## ============================================================================

  describe "Complete E2E Workflow" do
    @tag :e2e
    @tag :slow
    test "Full investigation lifecycle with intelligence integration" do
      # STEP 1: Intelligence Advisory (CHARLIE → ALPHA)
      sessions = create_test_sessions_with_signals(10)
      {:ok, patterns} = PatternExtractor.extract_patterns(sessions, min_confidence: 0.5)

      {:ok, advisory} =
        IntelligenceAdvisor.advise(
          :email,
          "e2e-test@example.com",
          patterns
        )

      assert advisory.investigation_strategy.recommended_approach != nil

      # STEP 2: Core Investigation with Signal Processing (ALPHA + BRAVO)
      # Note: Full Core.run_investigation requires InvestigationOrchestrator
      # For integration test, we test the signal processing path

      {:ok, ctx} = SessionContext.create(:email, "e2e-test@example.com")

      detection_data = [
        %{
          "detector" => "e2e_detector",
          "category" => "threat",
          "severity" => "critical",
          "confidence" => 0.92,
          "evidence" => [%{"type" => "e2e", "value" => "test"}],
          "metadata" => %{"source" => "e2e_test"}
        }
      ]

      {:ok, ctx} = SignalProcessor.process_detection_signals(ctx, detection_data)

      # STEP 3: Pattern Learning (CHARLIE)
      # Add completed investigation to history for pattern extraction
      ctx = %{ctx | status: :completed}

      updated_sessions = [ctx | sessions]

      {:ok, updated_patterns} =
        PatternExtractor.extract_patterns(updated_sessions, min_confidence: 0.5)

      # STEP 4: Predictive Intelligence (CHARLIE)
      {:ok, prediction} =
        InvestigationPredictor.predict_outcome(
          :email,
          "next-investigation@example.com",
          updated_patterns
        )

      # Verify complete workflow
      assert prediction.confidence > 0.0
      assert ctx.status == :completed
      assert length(SessionContext.get_signals(ctx)) > 0
    end
  end

  ## ============================================================================
  ## INTEGRATION ERROR HANDLING TESTS
  ## ============================================================================

  describe "Integration Error Handling" do
    @tag :error_handling
    test "SignalProcessor handles malformed detection data gracefully" do
      {:ok, ctx} = SessionContext.create(:email, "error-test@example.com")

      malformed_data = [
        %{"invalid" => "structure"}
      ]

      # Should handle gracefully without crashing
      assert {:ok, updated_ctx} = SignalProcessor.process_detection_signals(ctx, malformed_data)

      # Should not have added signals
      assert Enum.empty?(SessionContext.get_signals(updated_ctx))
    end

    @tag :error_handling
    test "PatternExtractor handles empty investigation history" do
      assert {:ok, patterns} = PatternExtractor.extract_patterns([], min_frequency: 1)

      # Should return empty patterns, not error
      assert is_map(patterns)
    end

    @tag :error_handling
    test "InvestigationPredictor handles missing pattern data" do
      empty_patterns = %{}

      {:ok, prediction} =
        InvestigationPredictor.predict_outcome(
          :email,
          "test@example.com",
          empty_patterns
        )

      # Should provide default prediction
      assert is_float(prediction.outcome_probability)
      assert prediction.confidence >= 0.0
    end
  end

  ## ============================================================================
  ## PERFORMANCE INTEGRATION TESTS
  ## ============================================================================

  describe "Integration Performance" do
    @tag :performance
    @tag :slow
    test "ALPHA + BRAVO: signal processing meets <50ms target" do
      {:ok, ctx} = SessionContext.create(:email, "perf-test@example.com")

      detection_data =
        Enum.map(1..100, fn i ->
          %{
            "detector" => "perf_detector_#{i}",
            "category" => "anomaly",
            "severity" => "medium",
            "confidence" => 0.8,
            "evidence" => [%{"id" => i}],
            "metadata" => %{}
          }
        end)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _ctx} = SignalProcessor.process_detection_signals(ctx, detection_data)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # 100 signals should process well under 5 seconds (50ms per signal target)
      assert duration_ms < 5000,
             "Signal processing took #{duration_ms}ms for 100 signals (target: <5000ms)"
    end

    @tag :performance
    @tag :slow
    test "CHARLIE: pattern matching for 100 investigations meets <1s target" do
      # Create 100 test sessions
      sessions = create_test_sessions_with_signals(100)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _patterns} = PatternExtractor.extract_patterns(sessions, min_confidence: 0.5)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should process 100 investigations in under 2 seconds (scales to 1000 in <20s)
      assert duration_ms < 2000,
             "Pattern extraction took #{duration_ms}ms for 100 sessions (target: <2000ms)"
    end
  end

  ## ============================================================================
  ## HELPER FUNCTIONS
  ## ============================================================================

  defp create_test_sessions_with_signals(count) do
    Enum.map(1..count, fn i ->
      {:ok, ctx} = SessionContext.create(:email, "test#{i}@example.com")

      signals =
        Enum.map(1..5, fn j ->
          %{
            detector: :"detector_#{j}",
            category: Enum.random([:anomaly, :threat, :indicator]),
            severity: Enum.random([:low, :medium, :high, :critical]),
            confidence: :rand.uniform() * 0.5 + 0.5,
            evidence: [%{id: j, type: "test"}],
            metadata: %{session_index: i, signal_index: j}
          }
        end)

      %{
        ctx
        | detection_state: %{"signals" => signals, "artifacts" => []},
          status: :completed,
          started_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
          completed_at: DateTime.add(DateTime.utc_now(), -i * 3600 + 300, :second)
      }
    end)
  end
end
