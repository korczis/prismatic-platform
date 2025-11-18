defmodule Prismatic.SessionContextDetectionTest do
  @moduledoc """
  Comprehensive test suite for SessionContext ↔ Detection Engine integration.

  Tests the mycelial signal propagation between SessionContext and the Detection Engine,
  covering all aspects of the bidirectional integration:

  - Detection execution from SessionContext
  - Signal storage and retrieval
  - Signal correlation analysis
  - Progress tracking with detection phases
  - Real-time streaming for LiveView
  - Error handling and edge cases
  """
  use Prismatic.DataCase, async: true

  alias Prismatic.{SessionContext, Detection.Signal, Detection.Universal}
  alias Prismatic.Repo

  describe "run_detection/2" do
    test "runs detection for email investigation and stores signals" do
      # Create email investigation SessionContext
      {:ok, ctx} = SessionContext.create(:email, "test@malicious-site.com", tags: ["suspicious"])

      # Run detection
      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      # Verify SessionContext was updated
      assert updated_ctx.id == ctx.id
      assert is_map(updated_ctx.detection_state)
      assert Map.has_key?(updated_ctx.detection_state, "signals")

      # Verify signals were stored
      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) >= 1

      # Check signal structure
      signal_map = hd(signals)
      assert is_map(signal_map)
      assert Map.has_key?(signal_map, "id")
      assert Map.has_key?(signal_map, "score")
      assert Map.has_key?(signal_map, "category")
      assert Map.has_key?(signal_map, "severity")
      assert Map.has_key?(signal_map, "source")

      # Verify database persistence
      ctx_from_db = Repo.get!(SessionContext, updated_ctx.id)
      assert is_map(ctx_from_db.detection_state)
      assert length(ctx_from_db.detection_state["signals"]) >= 1
    end

    test "runs detection for domain investigation" do
      {:ok, ctx} = SessionContext.create(:domain, "suspicious-domain.com")

      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) >= 1

      # Check domain-specific signal
      signal_map = Enum.find(signals, fn s -> s["source"] == "mock_reputation_detector" end)
      assert signal_map
      assert signal_map["metadata"]["domain"] == "suspicious-domain.com"
    end

    test "runs detection for IP investigation" do
      {:ok, ctx} = SessionContext.create(:ip, "192.168.1.100")

      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)

      # Check IP-specific signal
      signal_map = Enum.find(signals, fn s -> s["metadata"]["ip"] == "192.168.1.100" end)
      assert signal_map
    end

    test "runs detection for phone investigation" do
      {:ok, ctx} = SessionContext.create(:phone, "+420123456789")

      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)

      signal_map = hd(signals)
      assert signal_map["source"] == "mock_whois_detector"
    end

    test "runs detection for URL investigation" do
      {:ok, ctx} = SessionContext.create(:url, "https://malicious.example.com/exploit")

      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)

      signal_map = hd(signals)
      assert signal_map["metadata"]["url"] == "https://malicious.example.com/exploit"
    end

    test "supports detection options" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      opts = %{mode: :sequential, timeout: 10_000}
      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx, opts)

      signals = updated_ctx.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) >= 1
    end

    test "preserves existing detection_state when running detection" do
      # Create context with existing detection_state
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      existing_state = %{"custom_data" => "preserved", "signals" => []}
      {:ok, ctx} = SessionContext.update(ctx, %{detection_state: existing_state})

      # Run detection
      assert {:ok, updated_ctx} = SessionContext.run_detection(ctx)

      # Verify existing data is preserved and new signals added
      assert updated_ctx.detection_state["custom_data"] == "preserved"
      assert length(updated_ctx.detection_state["signals"]) >= 1
    end

    test "handles detection errors gracefully" do
      # Test would require mocking Universal.detect_for_session to return error
      # For now, test with invalid SessionContext
      invalid_ctx = %SessionContext{id: "invalid"}

      # Should handle gracefully (specific error handling depends on implementation)
      result = SessionContext.run_detection(invalid_ctx)
      assert {:error, _reason} = result
    end
  end

  describe "add_signals/2" do
    test "adds Signal structs to SessionContext detection_state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal1} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test_detector_1",
          labels: [:malicious, :email]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.65,
          category: :anomaly,
          severity: :medium,
          source: "test_detector_2",
          labels: [:suspicious]
        )

      assert {:ok, updated_ctx} = SessionContext.add_signals(ctx, [signal1, signal2])

      # Check signals were added
      signals = updated_ctx.detection_state["signals"]
      assert length(signals) == 2

      # Verify signal data
      signal_ids = Enum.map(signals, & &1["id"])
      assert signal1.id in signal_ids
      assert signal2.id in signal_ids
    end

    test "adds signal maps to SessionContext detection_state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      signal_map = %{
        "id" => "manual_signal_123",
        "score" => 0.9,
        "category" => :threat,
        "severity" => :critical,
        "source" => "manual_analysis",
        "labels" => [:manual, :critical],
        "evidence" => [],
        "metadata" => %{},
        "created_at" => DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:ok, updated_ctx} = SessionContext.add_signals(ctx, [signal_map])

      signals = updated_ctx.detection_state["signals"]
      assert length(signals) == 1
      assert hd(signals)["id"] == "manual_signal_123"
    end

    test "appends to existing signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add first batch of signals
      {:ok, signal1} =
        Signal.new(score: 0.8, category: :threat, severity: :high, source: "detector1")

      {:ok, ctx_with_signal1} = SessionContext.add_signals(ctx, [signal1])

      # Add second batch of signals
      {:ok, signal2} =
        Signal.new(score: 0.7, category: :anomaly, severity: :medium, source: "detector2")

      {:ok, ctx_with_both} = SessionContext.add_signals(ctx_with_signal1, [signal2])

      # Verify both signals exist
      signals = ctx_with_both.detection_state["signals"]
      assert length(signals) == 2

      signal_sources = Enum.map(signals, & &1["source"])
      assert "detector1" in signal_sources
      assert "detector2" in signal_sources
    end

    test "initializes detection_state if not present" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      # Ensure no detection_state
      {:ok, ctx} = SessionContext.update(ctx, %{detection_state: nil})

      {:ok, signal} = Signal.new(score: 0.8, category: :threat, severity: :high, source: "test")
      assert {:ok, updated_ctx} = SessionContext.add_signals(ctx, [signal])

      # Verify detection_state was initialized
      assert is_map(updated_ctx.detection_state)
      assert length(updated_ctx.detection_state["signals"]) == 1
    end

    test "handles empty signal list" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated_ctx} = SessionContext.add_signals(ctx, [])

      # Should initialize detection_state but no signals
      detection_state = updated_ctx.detection_state || %{}
      signals = Map.get(detection_state, "signals", [])
      assert signals == []
    end
  end

  describe "get_signals/1" do
    test "retrieves signals as Signal structs" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add signals
      {:ok, original_signal} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "test_detector",
          labels: [:test, :signal]
        )

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, [original_signal])

      # Retrieve signals
      retrieved_signals = SessionContext.get_signals(ctx_with_signals)

      assert length(retrieved_signals) == 1
      retrieved_signal = hd(retrieved_signals)
      assert %Signal{} = retrieved_signal
      assert retrieved_signal.id == original_signal.id
      assert retrieved_signal.score == original_signal.score
      assert retrieved_signal.category == original_signal.category
      assert retrieved_signal.source == original_signal.source
    end

    test "returns empty list when no signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      signals = SessionContext.get_signals(ctx)
      assert signals == []
    end

    test "returns empty list when detection_state is nil" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      {:ok, ctx} = SessionContext.update(ctx, %{detection_state: nil})

      signals = SessionContext.get_signals(ctx)
      assert signals == []
    end
  end

  describe "correlate_signals/2" do
    test "correlates new signals with existing SessionContext signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add existing signals to SessionContext
      {:ok, existing_signal} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "existing_detector",
          labels: [:malicious, :email, :phishing]
        )

      {:ok, ctx_with_existing} = SessionContext.add_signals(ctx, [existing_signal])

      # Create new signals for correlation
      {:ok, new_signal1} =
        Signal.new(
          score: 0.75,
          category: :threat,
          severity: :medium,
          source: "new_detector_1",
          labels: [:malicious, :phishing, :suspicious]
        )

      {:ok, new_signal2} =
        Signal.new(
          score: 0.6,
          category: :anomaly,
          severity: :low,
          source: "new_detector_2",
          labels: [:network, :traffic]
        )

      # Run correlation
      assert {:ok, correlations} =
               SessionContext.correlate_signals(ctx_with_existing, [new_signal1, new_signal2])

      # Verify correlations
      assert is_list(correlations)
      # 2 new signals × 1 existing signal
      assert length(correlations) == 2

      correlation = hd(correlations)
      assert Map.has_key?(correlation, :signal1)
      assert Map.has_key?(correlation, :signal2)
      assert Map.has_key?(correlation, :correlation_score)
      assert Map.has_key?(correlation, :correlation_type)

      # Check correlation score is valid
      assert correlation.correlation_score >= 0.0
      assert correlation.correlation_score <= 1.0
    end

    test "returns empty correlations when no existing signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, new_signal} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "test_detector"
        )

      assert {:ok, correlations} = SessionContext.correlate_signals(ctx, [new_signal])
      assert correlations == []
    end

    test "handles empty new signals list" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, correlations} = SessionContext.correlate_signals(ctx, [])
      assert correlations == []
    end
  end

  describe "aggregate_signals/1" do
    test "aggregates signals for summary reporting" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add diverse signals
      signals = [
        Signal.new!(score: 0.9, category: :threat, severity: :critical, source: "detector1"),
        Signal.new!(score: 0.7, category: :threat, severity: :high, source: "detector2"),
        Signal.new!(score: 0.5, category: :anomaly, severity: :medium, source: "detector3"),
        Signal.new!(score: 0.3, category: :indicator, severity: :low, source: "detector4")
      ]

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, signals)

      # Aggregate signals
      aggregation = SessionContext.aggregate_signals(ctx_with_signals)

      # Verify aggregation structure
      assert is_map(aggregation)
      assert Map.has_key?(aggregation, :total_signals)
      assert Map.has_key?(aggregation, :average_score)
      assert Map.has_key?(aggregation, :max_score)
      assert Map.has_key?(aggregation, :categories)
      assert Map.has_key?(aggregation, :severity_distribution)

      # Verify aggregation values
      assert aggregation.total_signals == 4
      # (0.9 + 0.7 + 0.5 + 0.3) / 4
      assert aggregation.average_score == 0.6
      assert aggregation.max_score == 0.9
      assert aggregation.categories.threat == 2
      assert aggregation.categories.anomaly == 1
      assert aggregation.categories.indicator == 1
    end

    test "returns empty aggregation when no signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      aggregation = SessionContext.aggregate_signals(ctx)

      assert aggregation.total_signals == 0
      assert aggregation.average_score == 0.0
      assert aggregation.max_score == 0.0
      assert aggregation.categories == %{}
      assert aggregation.severity_distribution == %{}
    end
  end

  describe "update_detection_progress/4" do
    test "updates progress and adds phase-specific signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Create phase-specific signals
      {:ok, breach_signal} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "breach_detector",
          labels: [:breach, :haveibeenpwned]
        )

      {:ok, reputation_signal} =
        Signal.new(
          score: 0.6,
          category: :indicator,
          severity: :medium,
          source: "reputation_detector",
          labels: [:reputation, :domain]
        )

      phase_signals = [breach_signal, reputation_signal]

      # Update detection progress
      assert {:ok, updated_ctx} =
               SessionContext.update_detection_progress(
                 ctx,
                 "breach_detection",
                 75,
                 phase_signals
               )

      # Verify progress was updated
      assert updated_ctx.progress_percentage == 75
      assert updated_ctx.current_phase == "breach_detection"
      assert updated_ctx.status == :running

      # Verify signals were added
      signals = updated_ctx.detection_state["signals"]
      assert length(signals) == 2

      signal_sources = Enum.map(signals, & &1["source"])
      assert "breach_detector" in signal_sources
      assert "reputation_detector" in signal_sources
    end

    test "completes investigation when progress reaches 100" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, final_signal} =
        Signal.new(
          score: 0.8,
          category: :indicator,
          severity: :high,
          source: "final_detector"
        )

      # Update to 100% progress
      assert {:ok, completed_ctx} =
               SessionContext.update_detection_progress(
                 ctx,
                 "completion",
                 100,
                 [final_signal]
               )

      # Verify completion
      assert completed_ctx.progress_percentage == 100
      assert completed_ctx.current_phase == "completion"
      assert completed_ctx.status == :completed
      assert completed_ctx.completed_at != nil
    end

    test "handles empty phase signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated_ctx} =
               SessionContext.update_detection_progress(
                 ctx,
                 "initialization",
                 25,
                 []
               )

      assert updated_ctx.progress_percentage == 25
      assert updated_ctx.current_phase == "initialization"
      # Should have empty or initialized signals array
      detection_state = updated_ctx.detection_state || %{}
      signals = Map.get(detection_state, "signals", [])
      assert signals == []
    end
  end

  describe "stream_signals/1" do
    test "returns enumerable stream of signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add signals
      signals = [
        Signal.new!(score: 0.8, category: :threat, severity: :high, source: "detector1"),
        Signal.new!(score: 0.6, category: :anomaly, severity: :medium, source: "detector2")
      ]

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, signals)

      # Get signal stream
      signal_stream = SessionContext.stream_signals(ctx_with_signals)

      # Verify it's enumerable
      assert is_function(signal_stream)

      # Convert to list to test contents
      stream_items = Enum.to_list(signal_stream)
      assert length(stream_items) == 2

      # Check stream item format (should be {signal_id, signal})
      {signal_id, signal} = hd(stream_items)
      assert is_binary(signal_id)
      assert %Signal{} = signal
      assert signal.id == signal_id
    end

    test "returns empty stream when no signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      signal_stream = SessionContext.stream_signals(ctx)
      stream_items = Enum.to_list(signal_stream)
      assert stream_items == []
    end
  end

  describe "integration patterns" do
    test "full mycelial signal propagation workflow" do
      # Create investigation
      {:ok, ctx} =
        SessionContext.create(:email, "target@suspicious-domain.com", tags: ["investigation"])

      # Step 1: Run initial detection
      assert {:ok, ctx_step1} = SessionContext.run_detection(ctx)

      initial_signals = SessionContext.get_signals(ctx_step1)
      assert length(initial_signals) >= 1

      # Step 2: Add manual analysis signal
      {:ok, manual_signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "manual_analysis",
          labels: [:manual, :high_confidence],
          metadata: %{analyst: "security_team", confidence: "high"}
        )

      assert {:ok, ctx_step2} = SessionContext.add_signals(ctx_step1, [manual_signal])

      # Step 3: Run correlation analysis
      new_signals = [manual_signal]
      assert {:ok, correlations} = SessionContext.correlate_signals(ctx_step2, new_signals)
      assert is_list(correlations)

      # Step 4: Update progress through detection phases
      phase_signals = [manual_signal]

      assert {:ok, ctx_step4} =
               SessionContext.update_detection_progress(
                 ctx_step2,
                 "manual_analysis",
                 90,
                 phase_signals
               )

      # Step 5: Complete investigation
      assert {:ok, completed_ctx} =
               SessionContext.update_detection_progress(
                 ctx_step4,
                 "completed",
                 100,
                 []
               )

      # Verify final state
      assert completed_ctx.status == :completed
      assert completed_ctx.progress_percentage == 100

      final_signals = SessionContext.get_signals(completed_ctx)
      # Should have initial signals + manual signal (possibly duplicated)
      assert length(final_signals) >= 2

      # Verify aggregation works
      aggregation = SessionContext.aggregate_signals(completed_ctx)
      assert aggregation.total_signals >= 2
      # From manual signal
      assert aggregation.max_score == 0.95
    end

    test "real-time investigation monitoring pattern" do
      {:ok, ctx} = SessionContext.create(:email, "monitor@target.com")

      # Simulate real-time signal addition
      phases = [
        {"initialization", 10, []},
        {"email_detection", 30,
         [
           Signal.new!(
             score: 0.7,
             category: :indicator,
             severity: :medium,
             source: "email_detector"
           )
         ]},
        {"breach_detection", 60,
         [Signal.new!(score: 0.9, category: :threat, severity: :high, source: "breach_detector")]},
        {"reputation_analysis", 85,
         [
           Signal.new!(
             score: 0.5,
             category: :anomaly,
             severity: :low,
             source: "reputation_detector"
           )
         ]},
        {"completion", 100, []}
      ]

      final_ctx =
        Enum.reduce(phases, ctx, fn {phase, progress, phase_signals}, acc_ctx ->
          {:ok, updated_ctx} =
            SessionContext.update_detection_progress(
              acc_ctx,
              phase,
              progress,
              phase_signals
            )

          updated_ctx
        end)

      # Verify final state
      assert final_ctx.status == :completed
      assert final_ctx.current_phase == "completion"

      all_signals = SessionContext.get_signals(final_ctx)
      # email + breach + reputation
      assert length(all_signals) == 3

      # Verify signal streaming works
      signal_stream = SessionContext.stream_signals(final_ctx)
      stream_items = Enum.to_list(signal_stream)
      assert length(stream_items) == 3
    end

    test "investigation resumption with existing signals" do
      # Create initial investigation
      {:ok, ctx} = SessionContext.create(:email, "resume@test.com")

      # Add initial signals and partial progress
      {:ok, initial_signal} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "initial_scan"
        )

      {:ok, ctx_with_progress} =
        SessionContext.update_detection_progress(
          ctx,
          "initial_scan",
          40,
          [initial_signal]
        )

      # Simulate resumption: run additional detection
      assert {:ok, resumed_ctx} = SessionContext.run_detection(ctx_with_progress)

      # Verify we have both existing and new signals
      all_signals = SessionContext.get_signals(resumed_ctx)
      # Initial + new detection results
      assert length(all_signals) >= 2

      # Verify existing signal preserved
      signal_sources = Enum.map(all_signals, & &1.source)
      assert "initial_scan" in signal_sources
    end
  end

  describe "error handling" do
    test "handles invalid SessionContext gracefully" do
      invalid_ctx = %SessionContext{}

      result = SessionContext.run_detection(invalid_ctx)
      assert {:error, _reason} = result
    end

    test "handles corrupted detection_state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      # Corrupt detection_state with invalid format
      {:ok, corrupted_ctx} = SessionContext.update(ctx, %{detection_state: "invalid"})

      # Should handle gracefully
      signals = SessionContext.get_signals(corrupted_ctx)
      assert signals == []

      aggregation = SessionContext.aggregate_signals(corrupted_ctx)
      assert aggregation.total_signals == 0
    end

    test "handles malformed signal maps in detection_state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add malformed signal data
      invalid_detection_state = %{
        "signals" => [
          # Missing required fields
          %{"id" => "valid"},
          # Not a map
          "invalid_signal",
          # Invalid types
          %{"score" => "not_a_number"}
        ]
      }

      {:ok, corrupted_ctx} =
        SessionContext.update(ctx, %{detection_state: invalid_detection_state})

      # Should handle gracefully and skip invalid signals
      signals = SessionContext.get_signals(corrupted_ctx)
      # May return empty or partially parsed signals depending on error handling
      assert is_list(signals)
    end
  end

  describe "performance characteristics" do
    test "handles large numbers of signals efficiently" do
      {:ok, ctx} = SessionContext.create(:email, "performance@test.com")

      # Generate 100 signals
      large_signal_batch =
        for i <- 1..100 do
          Signal.new!(
            # Random score 0.5-1.0
            score: :rand.uniform() * 0.5 + 0.5,
            category: Enum.random([:threat, :anomaly, :indicator]),
            severity: Enum.random([:low, :medium, :high, :critical]),
            source: "generator_#{i}",
            labels: [String.to_atom("label_#{i}")]
          )
        end

      # Add signals in batch
      start_time = :os.system_time(:millisecond)
      {:ok, ctx_with_many} = SessionContext.add_signals(ctx, large_signal_batch)
      add_time = :os.system_time(:millisecond) - start_time

      # Retrieve signals
      start_time = :os.system_time(:millisecond)
      all_signals = SessionContext.get_signals(ctx_with_many)
      get_time = :os.system_time(:millisecond) - start_time

      # Aggregate signals
      start_time = :os.system_time(:millisecond)
      aggregation = SessionContext.aggregate_signals(ctx_with_many)
      agg_time = :os.system_time(:millisecond) - start_time

      # Verify operations completed
      assert length(all_signals) == 100
      assert aggregation.total_signals == 100

      # Verify reasonable performance (adjust thresholds as needed)
      # Less than 1 second to add 100 signals
      assert add_time < 1000
      # Less than 500ms to retrieve 100 signals
      assert get_time < 500
      # Less than 200ms to aggregate 100 signals
      assert agg_time < 200
    end
  end
end
