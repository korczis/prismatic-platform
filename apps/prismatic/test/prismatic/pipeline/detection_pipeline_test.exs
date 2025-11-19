defmodule Prismatic.Pipeline.DetectionPipelineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Pipeline.DetectionPipeline
  alias Prismatic.{SessionContext, Detection.Signal}
  alias Prismatic.SessionContext.DetectionBridge

  describe "execute/2 - complete pipeline" do
    setup do
      # Create SessionContext with detection signals
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])

      {:ok, signal1} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "test_source_1",
          labels: [:breach, :email],
          evidence: [%{type: "breach", name: "Test Breach"}]
        )

      {:ok, signal2} =
        Signal.new(
          score: 0.75,
          category: :anomaly,
          severity: :medium,
          source: "test_source_2",
          labels: [:dns, :unusual]
        )

      {:ok, ctx_with_signals} = DetectionBridge.add_signals(ctx, [signal1, signal2])

      %{ctx: ctx_with_signals, signals: [signal1, signal2]}
    end

    test "executes complete pipeline successfully", %{ctx: ctx} do
      assert {:ok, result} = DetectionPipeline.execute(ctx)

      # Verify result structure
      assert is_map(result)
      assert result.status == :completed
      assert result.duration_ms >= 0
      assert result.signal_count == 2
      assert result.ir_node_count >= 2
      assert result.pvm_instruction_count >= 2
      assert is_list(result.artifacts)
      assert is_nil(result.error)
    end

    test "persists IR state in SessionContext", %{ctx: ctx} do
      {:ok, _result} = DetectionPipeline.execute(ctx)

      # Reload context to verify state persistence
      reloaded_ctx = SessionContext.get(ctx.id)
      ir_state = SessionContext.get_ir_state(reloaded_ctx)

      assert is_map(ir_state)
      assert is_map(ir_state["graph"])
      assert length(ir_state["graph"]["nodes"]) >= 2
    end

    test "persists PVM program in SessionContext", %{ctx: ctx} do
      {:ok, _result} = DetectionPipeline.execute(ctx)

      reloaded_ctx = SessionContext.get(ctx.id)
      pvm_runtime = SessionContext.get_pvm_runtime(reloaded_ctx)

      assert is_map(pvm_runtime)
      assert is_map(pvm_runtime["program"])
      assert is_list(pvm_runtime["program"]["instructions"])
    end

    test "records PVM execution traces", %{ctx: ctx} do
      {:ok, _result} = DetectionPipeline.execute(ctx)

      reloaded_ctx = SessionContext.get(ctx.id)
      pvm_runtime = SessionContext.get_pvm_runtime(reloaded_ctx)

      assert is_list(pvm_runtime["audit_trail"])
      assert length(pvm_runtime["audit_trail"]) > 0
    end

    test "marks reasoning as complete", %{ctx: ctx} do
      {:ok, _result} = DetectionPipeline.execute(ctx)

      reloaded_ctx = SessionContext.get(ctx.id)
      ir_state = SessionContext.get_ir_state(reloaded_ctx)

      assert ir_state["status"] == "completed"
      assert is_binary(ir_state["metadata"]["completed_at"])
    end

    test "executes within performance target (<5s)", %{ctx: ctx} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = DetectionPipeline.execute(ctx)
      total_time = System.monotonic_time(:millisecond) - start_time

      # Verify execution time
      assert total_time < 5000, "Pipeline took #{total_time}ms (target: <5000ms)"
      assert result.duration_ms < 5000
    end
  end

  describe "execute/2 - with options" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)
      %{ctx: ctx}
    end

    test "respects optimization_level option", %{ctx: ctx} do
      {:ok, result_opt0} = DetectionPipeline.execute(ctx, optimization_level: 0)
      {:ok, result_opt2} = DetectionPipeline.execute(ctx, optimization_level: 2)

      # Both should succeed
      assert result_opt0.status == :completed
      assert result_opt2.status == :completed

      # Optimized version may have fewer instructions
      assert result_opt2.pvm_instruction_count <= result_opt0.pvm_instruction_count
    end

    test "respects max_signals option", %{ctx: ctx} do
      # Add more signals
      signals =
        for i <- 1..5 do
          {:ok, sig} =
            Signal.new(score: 0.8, category: :threat, severity: :medium, source: "source_#{i}")

          sig
        end

      {:ok, ctx_many_signals} = DetectionBridge.add_signals(ctx, signals)

      {:ok, result} = DetectionPipeline.execute(ctx_many_signals, max_signals: 3)

      # Should only process 3 signals
      assert result.signal_count <= 3
    end

    test "respects signal_filters option", %{ctx: ctx} do
      # Add signals with different categories
      {:ok, anomaly_signal} =
        Signal.new(score: 0.7, category: :anomaly, severity: :medium, source: "test2")

      {:ok, ctx_multi} = DetectionBridge.add_signal(ctx, anomaly_signal)

      # Filter for threats only
      {:ok, result} = DetectionPipeline.execute(ctx_multi, signal_filters: %{category: :threat})

      # Should only process threat signals
      assert result.signal_count == 1
    end
  end

  describe "resume/2 - pipeline resumption" do
    test "resumes from IR construction phase" do
      # Create context with signals but no IR
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      # Resume should construct IR and continue
      assert {:ok, result} = DetectionPipeline.resume(ctx)
      assert result.status == :completed
      assert result.ir_node_count >= 2
    end

    test "resumes from PVM generation phase" do
      # Create context with IR but no PVM
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      # Run partial pipeline (IR construction only)
      {:ok, ctx_with_ir} = run_partial_pipeline_to_ir(ctx)

      # Resume should generate PVM and continue
      assert {:ok, result} = DetectionPipeline.resume(ctx_with_ir)
      assert result.status == :completed
      assert result.pvm_instruction_count > 0
    end

    test "returns completed result if already finished" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      # Run complete pipeline
      {:ok, _first_result} = DetectionPipeline.execute(ctx)

      # Resume should return completed status
      reloaded_ctx = SessionContext.get(ctx.id)
      assert {:ok, result} = DetectionPipeline.resume(reloaded_ctx)
      assert result.status == :completed
    end
  end

  describe "error handling" do
    test "handles empty signals gracefully" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # No signals in context
      assert {:error, error_details} = DetectionPipeline.execute(ctx)
      assert is_map(error_details)
      assert Map.has_key?(error_details, :reason)
    end

    test "preserves state on failure" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add invalid signal (this may or may not cause failure depending on validation)
      # The test is to ensure state is preserved even if execution fails

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      # Even if execution fails, signal should be preserved
      result = DetectionPipeline.execute(ctx)

      # Verify signals are preserved
      reloaded_ctx = SessionContext.get(ctx.id)
      signals = DetectionBridge.get_signals(reloaded_ctx)
      assert length(signals) > 0
    end
  end

  describe "performance monitoring" do
    test "tracks execution time accurately", %{} do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = DetectionPipeline.execute(ctx)
      actual_duration = System.monotonic_time(:millisecond) - start_time

      # Reported duration should be close to actual duration (within 100ms tolerance)
      assert abs(result.duration_ms - actual_duration) < 100
    end

    test "includes performance metrics in result" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      {:ok, signal} =
        Signal.new(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, ctx} = DetectionBridge.add_signal(ctx, signal)

      {:ok, result} = DetectionPipeline.execute(ctx)

      # Verify all performance metrics are present
      assert is_integer(result.duration_ms)
      assert is_integer(result.signal_count)
      assert is_integer(result.ir_node_count)
      assert is_integer(result.pvm_instruction_count)
      assert result.duration_ms >= 0
    end
  end

  describe "integration tests" do
    test "end-to-end pipeline with multiple signal types" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Add diverse signals
      {:ok, threat_signal} =
        Signal.new(
          score: 0.95,
          category: :threat,
          severity: :critical,
          source: "threat_detector"
        )

      {:ok, anomaly_signal} =
        Signal.new(
          score: 0.75,
          category: :anomaly,
          severity: :medium,
          source: "anomaly_detector"
        )

      {:ok, correlation_signal} =
        Signal.new(score: 0.65, category: :correlation, severity: :low, source: "correlator")

      {:ok, ctx} =
        DetectionBridge.add_signals(ctx, [threat_signal, anomaly_signal, correlation_signal])

      {:ok, result} = DetectionPipeline.execute(ctx)

      # Verify comprehensive processing
      assert result.status == :completed
      assert result.signal_count == 3
      # At least 2 nodes per signal
      assert result.ir_node_count >= 6
      # At least 2 instructions per signal
      assert result.pvm_instruction_count >= 6
    end

    test "pipeline with high-confidence threat signals" do
      {:ok, ctx} = SessionContext.create(:email, "critical@example.com")

      {:ok, critical_signal} =
        Signal.new(
          score: 1.0,
          category: :threat,
          severity: :critical,
          source: "critical_threat",
          labels: [:breach, :malware, :c2],
          evidence: [
            %{type: "breach", name: "Critical Breach", severity: "critical"},
            %{type: "malware", family: "ransomware"},
            %{type: "c2", server: "malicious.example.com"}
          ]
        )

      {:ok, ctx} = DetectionBridge.add_signal(ctx, critical_signal)

      {:ok, result} = DetectionPipeline.execute(ctx)

      # Critical threats should be processed successfully
      assert result.status == :completed
      assert result.signal_count == 1
    end
  end

  # Helper Functions

  defp run_partial_pipeline_to_ir(ctx) do
    # Simulate running pipeline up to IR construction
    signals = DetectionBridge.get_signals(ctx)

    case Prismatic.IR.SignalConstructor.construct_from_signals(signals) do
      {:ok, ir_graph} ->
        SessionContext.start_reasoning(ctx, %{graph: ir_graph})

      error ->
        error
    end
  end
end
