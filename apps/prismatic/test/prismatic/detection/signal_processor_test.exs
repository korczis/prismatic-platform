defmodule Prismatic.Detection.SignalProcessorTest do
  # async: false for Ecto.Sandbox
  use ExUnit.Case, async: false

  alias Ecto.Adapters.SQL.Sandbox
  alias Prismatic.SignalBlackboard
  alias Prismatic.{Detection.Signal, Detection.SignalProcessor, Repo, SessionContext}

  setup do
    # Setup database sandbox
    :ok = Sandbox.checkout(Repo)

    # Create test session
    {:ok, ctx} = SessionContext.create(:email, "test@example.com", status: :active)

    on_exit(fn ->
      # Cleanup session - sessions are automatically cleaned up by ETS/DB
      :ok
    end)

    {:ok, session_id: ctx.id, session_context: ctx}
  end

  describe "process_signals/2" do
    test "processes detection results into signals and stores in SessionContext", %{
      session_id: session_id
    } do
      detection_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach", name: "LinkedIn 2021"}],
          metadata: %{email: "test@example.com"}
        },
        %{
          detector: :reputation,
          confidence: 0.72,
          category: :anomaly,
          severity: :medium,
          evidence: [%{type: "reputation", score: 72}],
          metadata: %{source: "reputation_api"}
        }
      ]

      assert {:ok, result} = SignalProcessor.process_signals(session_id, detection_results)

      assert result.session_id == session_id
      assert result.signals_processed == 2
      assert result.blackboard_key == "investigation:email:test@example.com"
      assert is_integer(result.processing_time_ms)
      assert result.processing_time_ms >= 0

      # Verify signals stored in SessionContext
      {:ok, ctx} = SessionContext.load(session_id)
      signals = Map.get(ctx.detection_state, "signals", [])
      assert length(signals) == 2
    end

    test "handles empty detection results", %{session_id: session_id} do
      assert {:ok, result} = SignalProcessor.process_signals(session_id, [])

      assert result.session_id == session_id
      assert result.signals_processed == 0
      assert is_integer(result.processing_time_ms)
    end

    test "returns error for non-existent session" do
      assert {:error, _reason} = SignalProcessor.process_signals("non_existent_session", [])
    end

    test "handles malformed detection results gracefully", %{session_id: session_id} do
      detection_results = [
        # Missing required fields
        %{detector: :breach, confidence: 0.95},
        %{
          detector: :reputation,
          confidence: 0.72,
          category: :anomaly,
          severity: :medium,
          evidence: [%{type: "reputation"}],
          metadata: %{source: "test"}
        }
      ]

      # Should still process valid results, skip invalid ones
      assert {:ok, result} = SignalProcessor.process_signals(session_id, detection_results)
      assert result.signals_processed >= 0
    end
  end

  describe "transform_detection_to_signals/1" do
    test "transforms valid detection results into Signal structs" do
      detection_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach", name: "Test Breach"}],
          metadata: %{email: "test@example.com"}
        }
      ]

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(detection_results)
      assert length(signals) == 1

      signal = List.first(signals)
      assert %Signal{} = signal
      assert signal.score == 0.95
      assert signal.category == :threat
      assert signal.severity == :critical
      assert signal.source == "breach"
    end

    test "handles multiple detection results" do
      detection_results =
        Enum.map(1..10, fn i ->
          %{
            detector: :test_detector,
            confidence: i / 10,
            category: :pattern,
            severity: :low,
            evidence: [%{type: "test", index: i}],
            metadata: %{index: i}
          }
        end)

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(detection_results)
      assert length(signals) == 10
    end

    test "filters out invalid detection results" do
      detection_results = [
        %{
          detector: :valid,
          confidence: 0.8,
          category: :threat,
          severity: :high,
          evidence: [],
          metadata: %{}
        },
        %{invalid: :format},
        %{
          detector: :another_valid,
          confidence: 0.6,
          category: :anomaly,
          severity: :medium,
          evidence: [],
          metadata: %{}
        }
      ]

      assert {:ok, signals} = SignalProcessor.transform_detection_to_signals(detection_results)
      assert length(signals) == 2
    end
  end

  describe "benchmark_signal_processing/1" do
    test "benchmarks signal processing with 100 signals" do
      stats = SignalProcessor.benchmark_signal_processing(100)

      assert stats.signals_processed == 100
      assert is_integer(stats.total_time_ms)
      assert is_float(stats.avg_time_per_signal_ms)
      assert is_float(stats.throughput_signals_per_sec)
      assert is_float(stats.memory_mb)

      # Verify performance targets
      assert stats.avg_time_per_signal_ms < 1.0, "Average time per signal should be <1ms"
      assert stats.throughput_signals_per_sec > 100, "Throughput should be >100 signals/sec"
    end

    test "benchmarks signal processing with 1000 signals" do
      stats = SignalProcessor.benchmark_signal_processing(1000)

      assert stats.signals_processed == 1000
      assert stats.total_time_ms < 5000, "Should process 1000 signals in <5 seconds"
    end

    test "benchmarks signal processing with different batch sizes" do
      sizes = [10, 50, 100, 500]

      results =
        Enum.map(sizes, fn size ->
          {size, SignalProcessor.benchmark_signal_processing(size)}
        end)

      # Verify all benchmarks complete successfully
      Enum.each(results, fn {size, stats} ->
        assert stats.signals_processed == size
        assert is_integer(stats.total_time_ms)
      end)
    end
  end

  describe "run_detection_pipeline/3" do
    test "runs complete detection pipeline for email investigation", %{session_id: session_id} do
      input = %{type: :email, value: "test@example.com"}
      opts = %{detectors: [:breach, :reputation]}

      assert {:ok, result} = SignalProcessor.run_detection_pipeline(session_id, input, opts)

      assert result.session_id == session_id
      assert is_list(result.detection_results)
      assert is_integer(result.signals_generated)
      assert is_integer(result.signals_stored)
      assert is_boolean(result.blackboard_ingested)
      assert is_integer(result.total_time_ms)
    end

    test "handles different investigation types", %{session_id: session_id} do
      test_cases = [
        %{type: :email, value: "test@example.com"},
        %{type: :domain, value: "example.com"},
        %{type: :ip, value: "192.0.2.1"}
      ]

      Enum.each(test_cases, fn input ->
        assert {:ok, result} = SignalProcessor.run_detection_pipeline(session_id, input, %{})
        assert result.session_id == session_id
      end)
    end
  end

  describe "integration with SessionContext" do
    test "signals are persisted in detection_state", %{session_id: session_id} do
      detection_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach"}],
          metadata: %{}
        }
      ]

      {:ok, _result} = SignalProcessor.process_signals(session_id, detection_results)

      # Load context and verify signals
      {:ok, ctx} = SessionContext.load(session_id)
      assert Map.has_key?(ctx.detection_state, "signals")
      assert is_list(ctx.detection_state["signals"])
      assert length(ctx.detection_state["signals"]) == 1

      # Verify signal structure
      signal = List.first(ctx.detection_state["signals"])
      assert Map.has_key?(signal, "score")
      assert Map.has_key?(signal, "category")
      assert Map.has_key?(signal, "severity")
    end

    test "signals accumulate across multiple processing calls", %{session_id: session_id} do
      # First batch
      detection_results_1 = [
        %{
          detector: :breach,
          confidence: 0.9,
          category: :threat,
          severity: :high,
          evidence: [],
          metadata: %{}
        }
      ]

      {:ok, _result1} = SignalProcessor.process_signals(session_id, detection_results_1)

      # Second batch
      detection_results_2 = [
        %{
          detector: :reputation,
          confidence: 0.7,
          category: :anomaly,
          severity: :medium,
          evidence: [],
          metadata: %{}
        }
      ]

      {:ok, _result2} = SignalProcessor.process_signals(session_id, detection_results_2)

      # Verify both batches stored
      {:ok, ctx} = SessionContext.load(session_id)
      signals = ctx.detection_state["signals"]
      assert length(signals) == 2
    end
  end

  describe "performance requirements" do
    test "signal processing meets <50ms target for typical batch", %{session_id: session_id} do
      # Generate 20 detection results (typical batch size)
      detection_results =
        Enum.map(1..20, fn i ->
          %{
            detector: :test,
            confidence: 0.5 + i / 40,
            category: :pattern,
            severity: :low,
            evidence: [%{type: "test", index: i}],
            metadata: %{index: i}
          }
        end)

      {:ok, result} = SignalProcessor.process_signals(session_id, detection_results)

      assert result.processing_time_ms < 50, "Processing should complete in <50ms"
    end

    test "batch processing of 100 signals completes in reasonable time", %{session_id: session_id} do
      # Generate 100 detection results
      detection_results =
        Enum.map(1..100, fn i ->
          %{
            detector: :test,
            confidence: :rand.uniform(),
            category: Enum.random([:threat, :anomaly, :pattern]),
            severity: Enum.random([:low, :medium, :high, :critical]),
            evidence: [%{type: "test", index: i}],
            metadata: %{index: i}
          }
        end)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = SignalProcessor.process_signals(session_id, detection_results)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Should process 100 signals in <500ms"
    end
  end
end
