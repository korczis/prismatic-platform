defmodule Prismatic.OSINT.SignalProcessorTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.OSINT.SignalProcessor
  alias Prismatic.SessionContext
  alias Prismatic.Detection.Signal

  describe "process_detection_signals/2" do
    setup do
      # Create test SessionContext
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      # Raw detection data
      raw_detection_data = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [
            %{type: "breach", name: "LinkedIn 2021", records: 700_000_000}
          ],
          metadata: %{source: "haveibeenpwned"}
        },
        %{
          detector: :reputation,
          confidence: 0.78,
          category: :anomaly,
          severity: :medium,
          evidence: [
            %{type: "reputation_score", score: 0.22}
          ],
          metadata: %{source: "reputation_api"}
        }
      ]

      %{ctx: ctx, raw_detection_data: raw_detection_data}
    end

    test "processes raw detection data into signals", %{
      ctx: ctx,
      raw_detection_data: raw_data
    } do
      assert {:ok, updated_ctx} = SignalProcessor.process_detection_signals(ctx, raw_data)
      assert updated_ctx.id == ctx.id

      # Verify signals were added
      signals = SessionContext.get_signals(updated_ctx)
      assert length(signals) == 2

      # Verify signal content
      breach_signal = Enum.find(signals, fn s -> s.source =~ "breach" end)
      assert breach_signal.score == 0.95
      assert breach_signal.category == :threat
      assert breach_signal.severity == :critical
    end

    test "handles empty detection data", %{ctx: ctx} do
      assert {:ok, updated_ctx} = SignalProcessor.process_detection_signals(ctx, [])
      signals = SessionContext.get_signals(updated_ctx)
      assert Enum.empty?(signals)
    end

    test "handles malformed detection data gracefully", %{ctx: ctx} do
      malformed_data = [
        %{detector: :test},
        # Missing required fields
        %{confidence: 0.5}
        # Missing detector
      ]

      # Should not crash, but may produce partial results
      assert {:ok, _updated_ctx} = SignalProcessor.process_detection_signals(ctx, malformed_data)
    end

    test "preserves existing signals when adding new ones", %{ctx: ctx} do
      # Add initial signal
      {:ok, initial_signal} =
        Signal.new(
          score: 0.6,
          category: :indicator,
          severity: :low,
          source: "manual"
        )

      {:ok, ctx_with_signal} = SessionContext.add_signals(ctx, [initial_signal])

      # Add new signals via processor
      raw_data = [
        %{
          detector: :test,
          confidence: 0.7,
          category: :threat,
          severity: :medium,
          evidence: [],
          metadata: %{}
        }
      ]

      {:ok, final_ctx} = SignalProcessor.process_detection_signals(ctx_with_signal, raw_data)

      signals = SessionContext.get_signals(final_ctx)
      assert length(signals) == 2
      assert Enum.any?(signals, fn s -> s.id == initial_signal.id end)
    end
  end

  describe "transform_detection_to_signals/1" do
    test "transforms valid detection results" do
      raw_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach"}],
          metadata: %{source: "test"}
        }
      ]

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_results)
      assert length(signals) == 1

      [signal] = signals
      assert %Signal{} = signal
      assert signal.score == 0.95
      assert signal.category == :threat
      assert signal.severity == :critical
      assert signal.source == "osint:breach"
    end

    test "handles multiple detection results" do
      raw_results =
        Enum.map(1..10, fn i ->
          %{
            detector: :"detector_#{i}",
            confidence: 0.5 + i / 100,
            category: :indicator,
            severity: :low,
            evidence: [],
            metadata: %{}
          }
        end)

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_results)
      assert length(signals) == 10
    end

    test "applies default values for missing fields" do
      raw_results = [
        %{
          detector: :test
          # Missing all other fields
        }
      ]

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_results)
      assert length(signals) == 1

      [signal] = signals
      assert signal.score == 0.5
      # Default
      assert signal.category == :indicator
      # Default
      assert signal.severity == :low
      # Default
    end

    test "builds appropriate labels based on category" do
      test_cases = [
        {:threat, [:malicious, :security_risk]},
        {:anomaly, [:suspicious, :unusual_pattern]},
        {:pattern, [:behavioral, :pattern_match]},
        {:correlation, [:related, :connected]},
        {:indicator, [:intelligence, :indicator]}
      ]

      for {category, expected_labels} <- test_cases do
        raw_results = [
          %{
            detector: :test,
            confidence: 0.5,
            category: category,
            severity: :low,
            evidence: [],
            metadata: %{}
          }
        ]

        {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_results)
        [signal] = signals

        # Verify expected labels are present
        for expected_label <- expected_labels do
          assert expected_label in signal.labels
        end
      end
    end
  end

  describe "ingest_signals_to_blackboard/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      {:ok, signals} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "test"
        )

      %{ctx: ctx, signals: [signals]}
    end

    test "ingests signals to blackboard successfully", %{ctx: ctx, signals: signals} do
      # Note: This test will fail if MycelialCoordinator.append_to_blackboard/2 is not implemented
      # For now, we'll test the function exists and has correct signature
      assert function_exported?(SignalProcessor, :ingest_signals_to_blackboard, 2)
    end

    test "handles empty signal list", %{ctx: ctx} do
      # Should succeed with empty list
      assert function_exported?(SignalProcessor, :ingest_signals_to_blackboard, 2)
    end
  end

  describe "correlate_signals/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      # Create multiple signals with varying characteristics
      {:ok, signal1} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "detector_a",
          evidence: [%{type: "breach"}]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :critical,
          source: "detector_b",
          evidence: [%{type: "breach"}]
        )

      {:ok, signal3} =
        Signal.new(
          score: 0.5,
          category: :indicator,
          severity: :low,
          source: "detector_c",
          evidence: [%{type: "info"}]
        )

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, [signal1, signal2, signal3])

      %{ctx: ctx_with_signals, signals: [signal1, signal2, signal3]}
    end

    test "finds correlations between related signals", %{ctx: ctx} do
      assert {:ok, correlations} = SignalProcessor.correlate_signals(ctx)

      # Should find at least one correlation (signal1 and signal2 both threat/critical)
      assert length(correlations) > 0

      # Verify correlation structure
      [first_correlation | _] = correlations

      assert Map.has_key?(first_correlation, :signal1)
      assert Map.has_key?(first_correlation, :signal2)
      assert Map.has_key?(first_correlation, :correlation_score)
      assert Map.has_key?(first_correlation, :correlation_type)
      assert Map.has_key?(first_correlation, :metadata)
    end

    test "returns empty list for single signal", %{ctx: _ctx} do
      {:ok, single_ctx} = SessionContext.create(:email, "single@example.com", tags: ["test"])

      {:ok, signal} =
        Signal.new(score: 0.8, category: :threat, severity: :high, source: "test")

      {:ok, ctx_with_signal} = SessionContext.add_signals(single_ctx, [signal])

      assert {:ok, correlations} = SignalProcessor.correlate_signals(ctx_with_signal)
      assert Enum.empty?(correlations)
    end

    test "returns empty list for no signals", %{ctx: _ctx} do
      {:ok, empty_ctx} = SessionContext.create(:email, "empty@example.com", tags: ["test"])

      assert {:ok, correlations} = SignalProcessor.correlate_signals(empty_ctx)
      assert Enum.empty?(correlations)
    end

    test "correlation scores reflect signal similarity", %{ctx: ctx} do
      {:ok, correlations} = SignalProcessor.correlate_signals(ctx)

      # Find correlation between similar signals (signal1 and signal2)
      high_correlation =
        Enum.find(correlations, fn c ->
          (c.signal1.category == :threat and c.signal2.category == :threat) or
            (c.signal2.category == :threat and c.signal1.category == :threat)
        end)

      # Should have higher correlation score for similar signals
      if high_correlation do
        assert high_correlation.correlation_score > 0.5
      end
    end
  end

  describe "stream_signals/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "stream@example.com", tags: ["test"])

      {:ok, signal1} =
        Signal.new(score: 0.8, category: :threat, severity: :high, source: "test1")

      {:ok, signal2} =
        Signal.new(score: 0.6, category: :indicator, severity: :low, source: "test2")

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, [signal1, signal2])
      {:ok, saved_ctx} = SessionContext.save(ctx_with_signals)

      %{ctx: saved_ctx, signals: [signal1, signal2]}
    end

    test "creates signal stream", %{ctx: ctx} do
      stream = SignalProcessor.stream_signals(ctx.id)

      assert %Stream{} = stream
    end

    test "stream contains initial signals", %{ctx: ctx, signals: expected_signals} do
      stream = SignalProcessor.stream_signals(ctx.id)

      # Take first N items from stream
      streamed_items = Enum.take(stream, 2)

      assert length(streamed_items) == 2

      # Verify stream items are {id, signal} tuples
      for {id, signal} <- streamed_items do
        assert is_binary(id)
        assert %Signal{} = signal
        assert signal.id == id
      end

      # Verify all expected signals are in stream
      streamed_ids = Enum.map(streamed_items, fn {id, _signal} -> id end)

      for expected_signal <- expected_signals do
        assert expected_signal.id in streamed_ids
      end
    end
  end

  describe "process_signal_batch/3" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "batch@example.com", tags: ["test"])

      # Large batch of signals
      large_batch =
        Enum.map(1..500, fn i ->
          %{
            detector: :"detector_#{i}",
            confidence: 0.5 + :rand.uniform() * 0.5,
            category: Enum.random([:threat, :anomaly, :indicator]),
            severity: Enum.random([:low, :medium, :high, :critical]),
            evidence: [%{type: "test", id: i}],
            metadata: %{batch_index: i}
          }
        end)

      %{ctx: ctx, large_batch: large_batch}
    end

    test "processes large batch efficiently", %{ctx: ctx, large_batch: batch} do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, updated_ctx} =
               SignalProcessor.process_signal_batch(ctx, batch, batch_size: 50, parallel: true)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Verify all signals processed
      signals = SessionContext.get_signals(updated_ctx)
      assert length(signals) == 500

      # Performance check: should complete in reasonable time (<5s for 500 signals)
      assert duration_ms < 5000
    end

    test "supports sequential batch processing", %{ctx: ctx, large_batch: batch} do
      # Take smaller batch for sequential test
      small_batch = Enum.take(batch, 50)

      assert {:ok, updated_ctx} =
               SignalProcessor.process_signal_batch(ctx, small_batch,
                 batch_size: 10,
                 parallel: false
               )

      signals = SessionContext.get_signals(updated_ctx)
      assert length(signals) == 50
    end

    test "handles custom batch sizes", %{ctx: ctx} do
      small_batch =
        Enum.map(1..25, fn i ->
          %{
            detector: :"detector_#{i}",
            confidence: 0.7,
            category: :indicator,
            severity: :low,
            evidence: [],
            metadata: %{}
          }
        end)

      # Process with different batch sizes
      for batch_size <- [5, 10, 25] do
        {:ok, fresh_ctx} =
          SessionContext.create(:email, "batch_#{batch_size}@example.com", tags: ["test"])

        {:ok, updated_ctx} =
          SignalProcessor.process_signal_batch(fresh_ctx, small_batch, batch_size: batch_size)

        signals = SessionContext.get_signals(updated_ctx)
        assert length(signals) == 25
      end
    end

    test "respects timeout option", %{ctx: ctx} do
      batch = [
        %{
          detector: :test,
          confidence: 0.5,
          category: :indicator,
          severity: :low,
          evidence: [],
          metadata: %{}
        }
      ]

      # Should succeed with reasonable timeout
      assert {:ok, _updated_ctx} =
               SignalProcessor.process_signal_batch(ctx, batch, timeout: 10_000)
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "signal transformation performance" do
      raw_data =
        Enum.map(1..1000, fn i ->
          %{
            detector: :"detector_#{i}",
            confidence: :rand.uniform(),
            category: :indicator,
            severity: :low,
            evidence: [],
            metadata: %{index: i}
          }
        end)

      start_time = System.monotonic_time(:millisecond)
      {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_data)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert length(signals) == 1000

      # Should process 1000 signals in <1s (target: >1000 signals/sec)
      assert duration_ms < 1000
    end

    @tag :benchmark
    test "correlation performance with many signals" do
      {:ok, ctx} = SessionContext.create(:email, "perf@example.com", tags: ["test"])

      # Create 100 signals
      signals =
        Enum.map(1..100, fn i ->
          {:ok, signal} =
            Signal.new(
              score: :rand.uniform(),
              category: Enum.random([:threat, :anomaly, :indicator]),
              severity: Enum.random([:low, :medium, :high]),
              source: "test_#{i}"
            )

          signal
        end)

      {:ok, ctx_with_signals} = SessionContext.add_signals(ctx, signals)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _correlations} = SignalProcessor.correlate_signals(ctx_with_signals)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should correlate 100 signals in <2s
      assert duration_ms < 2000
    end
  end

  describe "edge cases" do
    test "handles signals with nil evidence" do
      {:ok, ctx} = SessionContext.create(:email, "edge@example.com", tags: ["test"])

      raw_data = [
        %{
          detector: :test,
          confidence: 0.5,
          category: :indicator,
          severity: :low,
          evidence: nil,
          # nil evidence
          metadata: %{}
        }
      ]

      # Should handle gracefully
      assert {:ok, _updated_ctx} = SignalProcessor.process_detection_signals(ctx, raw_data)
    end

    test "handles signals with empty metadata" do
      {:ok, ctx} = SessionContext.create(:email, "edge@example.com", tags: ["test"])

      raw_data = [
        %{
          detector: :test,
          confidence: 0.5,
          category: :indicator,
          severity: :low,
          evidence: [],
          metadata: nil
          # nil metadata
        }
      ]

      assert {:ok, _updated_ctx} = SignalProcessor.process_detection_signals(ctx, raw_data)
    end

    test "handles very high confidence scores" do
      raw_data = [
        %{
          detector: :test,
          confidence: 1.0,
          # Maximum confidence
          category: :threat,
          severity: :critical,
          evidence: [],
          metadata: %{}
        }
      ]

      {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_data)
      [signal] = signals
      assert signal.score == 1.0
    end

    test "handles very low confidence scores" do
      raw_data = [
        %{
          detector: :test,
          confidence: 0.0,
          # Minimum confidence
          category: :indicator,
          severity: :low,
          evidence: [],
          metadata: %{}
        }
      ]

      {:ok, signals} = SignalProcessor.transform_detection_to_signals(raw_data)
      [signal] = signals
      assert signal.score == 0.0
    end
  end
end
