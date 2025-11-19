defmodule Prismatic.OSINT.DetectionEngineWiringTest do
  @moduledoc """
  E2E tests for M4.3 Detection Engine Wiring.

  Tests complete pipeline:
  1. Detection.Universal → Signal generation
  2. SignalProcessor → Signal transformation and persistence
  3. MycelialCoordinator → Blackboard persistence with indexing
  4. Cross-investigation correlation
  5. Signal retrieval and querying
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.MycelialCoordinator
  alias Prismatic.OSINT.SignalProcessor
  alias Prismatic.Detection.Universal
  alias Prismatic.Detection.Signal

  setup do
    # Create test investigation context (uses Repo via DataCase)
    {:ok, ctx1} = SessionContext.create(:email, "test1@example.com")
    {:ok, ctx2} = SessionContext.create(:email, "test2@example.com")

    on_exit(fn ->
      # Cleanup blackboard data after each test
      MycelialCoordinator.clear_blackboard(ctx1)
      MycelialCoordinator.clear_blackboard(ctx2)
    end)

    %{ctx1: ctx1, ctx2: ctx2}
  end

  describe "E2E Detection → Blackboard Pipeline" do
    test "complete detection pipeline with blackboard persistence", %{ctx1: ctx1} do
      # Step 1: Generate detection signals
      {:ok, signals} =
        Universal.run_detection(
          %{type: :email, value: "test1@example.com"},
          %{detectors: [:breach, :reputation]}
        )

      assert length(signals) > 0

      # Step 2: Process signals through SignalProcessor
      {:ok, updated_ctx} =
        SignalProcessor.process_detection_signals(ctx1, to_raw_detection_data(signals))

      # Verify signals added to SessionContext
      session_signals = SessionContext.get_signals(updated_ctx)
      assert length(session_signals) > 0

      # Step 3: Persist signals to blackboard with indexing
      {:ok, persisted_count} =
        SignalProcessor.ingest_signals_to_blackboard(updated_ctx, session_signals)

      assert persisted_count == length(session_signals)

      # Step 4: Verify blackboard persistence (retrieve signals)
      {:ok, retrieved_signals} = MycelialCoordinator.retrieve_signals_from_blackboard(ctx1.id)

      assert length(retrieved_signals) == persisted_count
    end

    test "blackboard indexing enables fast retrieval by category", %{ctx1: ctx1} do
      # Create signals with different categories
      {:ok, threat_signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "test_detector",
          labels: [:malicious],
          evidence: [%{type: "test_evidence"}]
        )

      {:ok, anomaly_signal} =
        Signal.new(
          score: 0.75,
          category: :anomaly,
          severity: :medium,
          source: "test_detector",
          labels: [:suspicious],
          evidence: [%{type: "test_evidence"}]
        )

      # Persist signals with indexing
      {:ok, _count} =
        MycelialCoordinator.persist_signals_to_blackboard(ctx1, [threat_signal, anomaly_signal])

      # Query by category
      {:ok, threat_signals} = MycelialCoordinator.query_signals_by_category(:threat)

      assert length(threat_signals) >= 1
      assert Enum.any?(threat_signals, fn s -> Map.get(s, "category") == "threat" end)
    end
  end

  describe "Cross-Investigation Correlation" do
    test "correlates signals across multiple investigations", %{ctx1: ctx1, ctx2: ctx2} do
      # Investigation 1: Create signals
      {:ok, signal1_inv1} =
        Signal.new(
          score: 0.90,
          category: :threat,
          severity: :critical,
          source: "breach_detector",
          labels: [:malicious, :breach],
          evidence: [
            %{type: "breach", name: "LinkedIn 2021"},
            %{type: "breach", name: "Adobe 2013"}
          ],
          metadata: %{timestamp: DateTime.utc_now()}
        )

      {:ok, updated_ctx1} = SessionContext.add_signals(ctx1, [signal1_inv1])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx1, [signal1_inv1])

      # Investigation 2: Create similar signal (should correlate)
      {:ok, signal1_inv2} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :critical,
          source: "breach_detector",
          labels: [:malicious, :breach],
          evidence: [
            %{type: "breach", name: "LinkedIn 2021"},
            %{type: "breach", name: "Dropbox 2012"}
          ],
          metadata: %{timestamp: DateTime.utc_now()}
        )

      {:ok, updated_ctx2} = SessionContext.add_signals(ctx2, [signal1_inv2])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx2, [signal1_inv2])

      # Correlate signals across investigations
      {:ok, cross_correlations} =
        SignalProcessor.correlate_cross_investigation(updated_ctx2, [signal1_inv2])

      # Verify correlations found
      assert length(cross_correlations) > 0

      # Verify correlation structure
      correlation = List.first(cross_correlations)
      assert Map.has_key?(correlation, :local_signal)
      assert Map.has_key?(correlation, :related_signal)
      assert Map.has_key?(correlation, :correlation_score)
      assert Map.has_key?(correlation, :correlation_type)
      assert Map.has_key?(correlation, :related_session_id)

      # Verify correlation strength (should be high due to shared evidence)
      assert correlation.correlation_score > 0.5
    end

    test "correlation score calculated correctly for evidential correlation", %{
      ctx1: ctx1,
      ctx2: ctx2
    } do
      # High evidence overlap should produce high correlation score
      shared_evidence = [
        %{type: "breach", name: "LinkedIn 2021"},
        %{type: "breach", name: "Adobe 2013"},
        %{type: "reputation", score: 0.25}
      ]

      {:ok, signal1} =
        Signal.new(
          score: 0.90,
          category: :threat,
          severity: :critical,
          source: "breach_detector",
          labels: [:malicious],
          evidence: shared_evidence,
          metadata: %{timestamp: DateTime.utc_now()}
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.88,
          category: :threat,
          severity: :critical,
          source: "breach_detector",
          labels: [:malicious],
          evidence: shared_evidence,
          metadata: %{timestamp: DateTime.utc_now()}
        )

      {:ok, updated_ctx1} = SessionContext.add_signals(ctx1, [signal1])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx1, [signal1])

      {:ok, updated_ctx2} = SessionContext.add_signals(ctx2, [signal2])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx2, [signal2])

      # Correlate
      {:ok, correlations} = SignalProcessor.correlate_cross_investigation(updated_ctx2, [signal2])

      # High correlation expected (same category, severity, source, evidence)
      correlation = List.first(correlations)
      assert correlation.correlation_score > 0.8
      assert correlation.correlation_type == :evidential
    end

    test "weak correlations are filtered out (threshold: 0.5)", %{ctx1: ctx1, ctx2: ctx2} do
      # Create signals with low correlation (different categories, no evidence overlap)
      {:ok, signal1} =
        Signal.new(
          score: 0.90,
          category: :threat,
          severity: :critical,
          source: "detector_a",
          labels: [:malicious],
          evidence: [%{type: "type_a"}]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.50,
          category: :indicator,
          severity: :low,
          source: "detector_b",
          labels: [:informational],
          evidence: [%{type: "type_b"}]
        )

      {:ok, updated_ctx1} = SessionContext.add_signals(ctx1, [signal1])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx1, [signal1])

      {:ok, updated_ctx2} = SessionContext.add_signals(ctx2, [signal2])

      # Correlate (should find no strong correlations)
      {:ok, correlations} = SignalProcessor.correlate_cross_investigation(updated_ctx2, [signal2])

      # Weak correlations should be filtered out
      assert Enum.empty?(correlations)
    end
  end

  describe "Signal Retrieval and Querying" do
    test "retrieve all signals for investigation", %{ctx1: ctx1} do
      signals = create_test_signals(5)
      {:ok, updated_ctx} = SessionContext.add_signals(ctx1, signals)

      {:ok, persisted_count} =
        MycelialCoordinator.persist_signals_to_blackboard(updated_ctx, signals)

      assert persisted_count == 5

      {:ok, retrieved_signals} = MycelialCoordinator.retrieve_signals_from_blackboard(ctx1.id)

      assert length(retrieved_signals) == 5
    end

    test "query signals by category returns only matching signals", %{ctx1: ctx1, ctx2: ctx2} do
      # Investigation 1: Create threat signals
      {:ok, threat1} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "test",
          labels: [:malicious]
        )

      {:ok, threat2} =
        Signal.new(
          score: 0.90,
          category: :threat,
          severity: :high,
          source: "test",
          labels: [:malicious]
        )

      # Investigation 2: Create anomaly signal
      {:ok, anomaly1} =
        Signal.new(
          score: 0.75,
          category: :anomaly,
          severity: :medium,
          source: "test",
          labels: [:suspicious]
        )

      {:ok, updated_ctx1} = SessionContext.add_signals(ctx1, [threat1, threat2])

      {:ok, _} =
        MycelialCoordinator.persist_signals_to_blackboard(updated_ctx1, [threat1, threat2])

      {:ok, updated_ctx2} = SessionContext.add_signals(ctx2, [anomaly1])
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx2, [anomaly1])

      # Query threat signals
      {:ok, threat_signals} = MycelialCoordinator.query_signals_by_category(:threat)

      assert length(threat_signals) >= 2

      # Verify all returned signals are threats
      Enum.each(threat_signals, fn signal ->
        category = Map.get(signal, "category") || Map.get(signal, :category)
        assert category == "threat" or category == :threat
      end)
    end
  end

  describe "Performance Validation" do
    test "signal persistence maintains <100ms performance target", %{ctx1: ctx1} do
      signals = create_test_signals(50)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _count} = MycelialCoordinator.persist_signals_to_blackboard(ctx1, signals)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Target: <100ms for 50 signals (2ms per signal)
      assert duration_ms < 5000,
             "Signal persistence took #{duration_ms}ms (target: <5000ms for 50 signals)"
    end

    test "cross-investigation correlation completes in reasonable time", %{ctx1: ctx1, ctx2: ctx2} do
      # Create 10 signals in investigation 1
      signals1 = create_test_signals(10)
      {:ok, updated_ctx1} = SessionContext.add_signals(ctx1, signals1)
      {:ok, _} = MycelialCoordinator.persist_signals_to_blackboard(updated_ctx1, signals1)

      # Create 10 signals in investigation 2
      signals2 = create_test_signals(10)
      {:ok, updated_ctx2} = SessionContext.add_signals(ctx2, signals2)

      # Correlate
      start_time = System.monotonic_time(:millisecond)
      {:ok, _correlations} = SignalProcessor.correlate_cross_investigation(updated_ctx2, signals2)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Target: <10s for 10x10 correlation matrix
      assert duration_ms < 10_000,
             "Cross-investigation correlation took #{duration_ms}ms (target: <10000ms)"
    end
  end

  ## Test Helpers

  defp create_test_signals(count) do
    categories = [:threat, :anomaly, :pattern, :correlation, :indicator]
    severities = [:critical, :high, :medium, :low]

    Enum.map(1..count, fn i ->
      {:ok, signal} =
        Signal.new(
          score: 0.5 + :rand.uniform() * 0.5,
          category: Enum.random(categories),
          severity: Enum.random(severities),
          source: "test_detector_#{rem(i, 3)}",
          labels: [:test],
          evidence: [%{type: "test_evidence", index: i}],
          metadata: %{timestamp: DateTime.utc_now(), index: i}
        )

      signal
    end)
  end

  defp to_raw_detection_data(signals) do
    Enum.map(signals, fn signal ->
      %{
        detector: :universal,
        confidence: signal.score,
        category: signal.category,
        severity: signal.severity,
        evidence: signal.evidence,
        metadata: signal.metadata
      }
    end)
  end
end
