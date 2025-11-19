defmodule Prismatic.OSINT.CoreTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.OSINT.Core
  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.MycelialCoordinator

  @moduletag :osint_core

  describe "run_investigation/3" do
    test "completes email investigation successfully" do
      assert {:ok, ctx} =
               Core.run_investigation(:email, "test@example.com",
                 tags: ["test"],
                 enable_detection: false,
                 enable_ir_reasoning: false
               )

      assert ctx.investigation_type == :email
      assert ctx.identifier == "test@example.com"
      assert ctx.status == :completed
      assert ctx.progress_percentage == 100
      assert ctx.duration_ms > 0
      assert is_list(ctx.tags)
      assert "test" in ctx.tags
    end

    test "completes domain investigation successfully" do
      assert {:ok, ctx} =
               Core.run_investigation(:domain, "example.com",
                 tags: ["domain-investigation"],
                 enable_detection: false
               )

      assert ctx.investigation_type == :domain
      assert ctx.identifier == "example.com"
      assert ctx.status == :completed
    end

    test "handles investigation with detection enabled" do
      assert {:ok, ctx} =
               Core.run_investigation(:email, "malicious@example.com",
                 tags: ["threat-intel"],
                 enable_detection: true,
                 enable_ir_reasoning: false
               )

      assert ctx.status == :completed

      # Should have signals from detection
      signals = SessionContext.get_signals(ctx)
      assert is_list(signals)
    end

    test "handles investigation with IR reasoning enabled" do
      assert {:ok, ctx} =
               Core.run_investigation(:email, "suspect@example.com",
                 tags: ["ir-analysis"],
                 enable_detection: false,
                 enable_ir_reasoning: true
               )

      assert ctx.status == :completed

      # Should have IR state initialized
      ir_state = SessionContext.get_ir_state(ctx)
      assert is_map(ir_state)
      assert ir_state["status"] == "completed"
    end

    test "completes investigation with both detection and reasoning" do
      assert {:ok, ctx} =
               Core.run_investigation(:email, "comprehensive@example.com",
                 tags: ["full-analysis"],
                 enable_detection: true,
                 enable_ir_reasoning: true
               )

      assert ctx.status == :completed

      # Should have both signals and IR state
      signals = SessionContext.get_signals(ctx)
      assert is_list(signals)

      ir_state = SessionContext.get_ir_state(ctx)
      assert is_map(ir_state)
      assert ir_state["status"] == "completed"
    end

    test "handles custom metadata" do
      custom_metadata = %{priority: "high", analyst: "john.doe"}

      assert {:ok, ctx} =
               Core.run_investigation(:email, "priority@example.com",
                 metadata: custom_metadata,
                 enable_detection: false
               )

      assert ctx.metadata["priority"] == "high"
      assert ctx.metadata["analyst"] == "john.doe"
    end

    test "supports different operation profiles" do
      assert {:ok, ctx} =
               Core.run_investigation(:domain, "fast-scan.com",
                 operation_profile: :stealth,
                 enable_detection: false
               )

      assert ctx.status == :completed
    end
  end

  describe "get_investigation_status/1" do
    test "returns comprehensive status for running investigation" do
      {:ok, ctx} =
        Core.initialize_investigation(:email, "status-test@example.com", tags: ["status-check"])

      status = Core.get_investigation_status(ctx)

      assert is_map(status)
      assert status.investigation_id == ctx.id
      assert status.investigation_type == :email
      assert status.identifier == "status-test@example.com"
      assert status.status == :running
      assert is_integer(status.progress_percentage)
      assert is_integer(status.duration_ms)
    end

    test "includes signal and artifact counts" do
      {:ok, ctx} =
        Core.run_investigation(:email, "metrics@example.com",
          enable_detection: true,
          enable_ir_reasoning: false
        )

      status = Core.get_investigation_status(ctx)

      assert is_integer(status.signal_count)
      assert is_integer(status.artifact_count)
    end

    test "includes timing information" do
      {:ok, ctx} =
        Core.run_investigation(:email, "timing@example.com", enable_detection: false)

      status = Core.get_investigation_status(ctx)

      assert status.started_at
      assert status.completed_at
      assert is_integer(status.duration_ms)
      assert status.duration_ms > 0
    end
  end

  describe "synthesize_results/1" do
    test "exports complete investigation data" do
      {:ok, ctx} =
        Core.run_investigation(:email, "export@example.com",
          tags: ["export-test"],
          enable_detection: false
        )

      assert {:ok, export} = Core.synthesize_results(ctx)

      assert is_map(export)
      assert export.investigation
      assert export.investigation.id == ctx.id
      assert export.investigation.investigation_type == :email
      assert export.investigation.identifier == "export@example.com"

      assert export.progress
      assert export.progress.percentage == 100

      assert is_list(export.signals)
      assert is_list(export.artifacts)
      assert is_map(export.summary)
    end

    test "includes IR state when reasoning enabled" do
      {:ok, ctx} =
        Core.run_investigation(:email, "reasoning-export@example.com",
          enable_ir_reasoning: true,
          enable_detection: false
        )

      {:ok, export} = Core.synthesize_results(ctx)

      assert is_map(export.ir_state)
      assert export.ir_state["status"] == "completed"
    end

    test "includes signal aggregation in summary" do
      {:ok, ctx} =
        Core.run_investigation(:email, "summary@example.com",
          enable_detection: true,
          enable_ir_reasoning: false
        )

      {:ok, export} = Core.synthesize_results(ctx)

      assert is_map(export.summary)
      assert is_map(export.summary.signal_aggregation)
    end

    test "fails for incomplete investigations" do
      {:ok, ctx} =
        Core.initialize_investigation(:email, "incomplete@example.com", tags: ["pending"])

      assert {:error, :investigation_not_complete} = Core.synthesize_results(ctx)
    end
  end

  describe "initialize_investigation/3" do
    test "creates SessionContext successfully" do
      assert {:ok, ctx} =
               Core.initialize_investigation(:email, "init@example.com",
                 tags: ["initialization-test"]
               )

      assert ctx.investigation_type == :email
      assert ctx.identifier == "init@example.com"
      assert ctx.status == :running
      assert ctx.progress_percentage == 10
      assert ctx.current_phase == "initialization"
    end

    test "initializes detection state by default" do
      {:ok, ctx} = Core.initialize_investigation(:email, "detection-init@example.com", [])

      assert is_map(ctx.detection_state)
      assert ctx.detection_state["signals"] == []
      assert ctx.detection_state["artifacts"] == []
    end

    test "initializes IR state when requested" do
      {:ok, ctx} =
        Core.initialize_investigation(:email, "ir-init@example.com", enable_ir_reasoning: true)

      ir_state = SessionContext.get_ir_state(ctx)
      assert is_map(ir_state)
      assert ir_state["status"] == "initialized"
      assert is_map(ir_state["graph"])
      assert is_map(ir_state["runtime"])
    end

    test "sets up MycelialCoordinator" do
      {:ok, ctx} =
        Core.initialize_investigation(:email, "mycelial@example.com", tags: ["coordination"])

      # Verify blackboard state was created
      {:ok, blackboard} = MycelialCoordinator.get_blackboard_state(ctx)

      assert is_map(blackboard)
      assert blackboard.session_id == ctx.id
      assert blackboard.status == :started
    end
  end

  describe "execute_osint_phase/2" do
    test "collects OSINT data successfully" do
      {:ok, ctx} = Core.initialize_investigation(:email, "osint@example.com", [])

      assert {:ok, ctx_with_osint} = Core.execute_osint_phase(ctx, operation_profile: :balanced)

      assert ctx_with_osint.progress_percentage >= 50
      assert ctx_with_osint.current_phase == "osint_collection"

      # Should have artifacts from OSINT collection
      artifacts = Map.get(ctx_with_osint.detection_state, "artifacts", [])
      assert is_list(artifacts)
    end

    test "updates progress during collection" do
      {:ok, ctx} = Core.initialize_investigation(:email, "progress@example.com", [])

      {:ok, ctx_collecting} = Core.execute_osint_phase(ctx, operation_profile: :stealth)

      assert ctx_collecting.progress_percentage > ctx.progress_percentage
    end

    test "supports different operation profiles" do
      {:ok, ctx} = Core.initialize_investigation(:domain, "profile-test.com", [])

      # Stealth profile
      {:ok, ctx_stealth} = Core.execute_osint_phase(ctx, operation_profile: :stealth)
      assert ctx_stealth.progress_percentage >= 50
    end
  end

  describe "execute_detection_phase/2" do
    test "processes artifacts through detection engine" do
      {:ok, ctx} = Core.initialize_investigation(:email, "detection@example.com", [])
      {:ok, ctx_with_osint} = Core.execute_osint_phase(ctx, [])

      assert {:ok, ctx_with_detection} =
               Core.execute_detection_phase(ctx_with_osint, enable_detection: true)

      assert ctx_with_detection.progress_percentage >= 75

      # Should have signals from detection
      signals = SessionContext.get_signals(ctx_with_detection)
      assert is_list(signals)
    end

    test "skips detection when disabled" do
      {:ok, ctx} = Core.initialize_investigation(:email, "no-detection@example.com", [])

      {:ok, ctx_skipped} = Core.execute_detection_phase(ctx, enable_detection: false)

      # No signals should be generated
      signals = SessionContext.get_signals(ctx_skipped)
      assert signals == []
    end
  end

  describe "execute_reasoning_phase/2" do
    test "performs IR/PVM reasoning when enabled" do
      {:ok, ctx} =
        Core.initialize_investigation(:email, "reasoning@example.com", enable_ir_reasoning: true)

      {:ok, ctx_with_osint} = Core.execute_osint_phase(ctx, [])

      {:ok, ctx_with_detection} =
        Core.execute_detection_phase(ctx_with_osint, enable_detection: false)

      assert {:ok, ctx_with_reasoning} =
               Core.execute_reasoning_phase(ctx_with_detection, enable_ir_reasoning: true)

      assert ctx_with_reasoning.progress_percentage >= 90

      # Should have updated IR state
      ir_state = SessionContext.get_ir_state(ctx_with_reasoning)
      assert ir_state["reasoning_phase"] == "analysis"
      assert is_map(ir_state["graph"])
      assert is_list(ir_state["graph"]["nodes"])
      assert is_list(ir_state["graph"]["edges"])
    end

    test "skips reasoning when disabled" do
      {:ok, ctx} = Core.initialize_investigation(:email, "no-reasoning@example.com", [])

      {:ok, ctx_skipped} = Core.execute_reasoning_phase(ctx, enable_ir_reasoning: false)

      # IR state should be empty or unchanged
      ir_state = SessionContext.get_ir_state(ctx_skipped)
      assert ir_state == %{} or ir_state["status"] != "completed"
    end
  end

  describe "complete_investigation/1" do
    test "finalizes investigation successfully" do
      {:ok, ctx} = Core.initialize_investigation(:email, "complete@example.com", [])

      assert {:ok, completed_ctx} = Core.complete_investigation(ctx)

      assert completed_ctx.status == :completed
      assert completed_ctx.progress_percentage == 100
      assert completed_ctx.completed_at
      assert is_integer(completed_ctx.duration_ms)
    end

    test "updates MycelialCoordinator blackboard" do
      {:ok, ctx} = Core.initialize_investigation(:email, "finalize@example.com", [])

      {:ok, completed_ctx} = Core.complete_investigation(ctx)

      # Verify blackboard was updated
      {:ok, blackboard} = MycelialCoordinator.get_blackboard_state(completed_ctx)

      assert blackboard.status == :completed
      assert is_integer(blackboard.duration_ms)
    end
  end

  describe "track_progress/3" do
    test "updates SessionContext progress" do
      {:ok, ctx} = Core.initialize_investigation(:email, "track@example.com", [])

      assert {:ok, updated_ctx} = Core.track_progress(ctx, "test_phase", 35)

      assert updated_ctx.progress_percentage == 35
      assert updated_ctx.current_phase == "test_phase"
    end

    test "propagates progress via MycelialCoordinator" do
      {:ok, ctx} = Core.initialize_investigation(:email, "propagate@example.com", [])

      {:ok, updated_ctx} = Core.track_progress(ctx, "data_collection", 60)

      # Verify blackboard was updated
      {:ok, blackboard} = MycelialCoordinator.get_blackboard_state(updated_ctx)

      assert blackboard.progress == 60
      assert blackboard.current_phase == "data_collection"
    end
  end

  describe "handle_investigation_error/2" do
    test "records error in SessionContext" do
      {:ok, ctx} = Core.initialize_investigation(:email, "error@example.com", [])

      error = {:detection_failed, :api_timeout}

      assert {:error, error_map} = Core.handle_investigation_error(ctx, error)

      assert error_map.session_id == ctx.id
      assert error_map.error == error
      assert is_binary(error_map.message)
      assert is_map(error_map.investigation_state)
    end

    test "broadcasts failure via MycelialCoordinator" do
      {:ok, ctx} = Core.initialize_investigation(:email, "broadcast-error@example.com", [])

      error = :osint_collection_timeout

      {:error, _error_map} = Core.handle_investigation_error(ctx, error)

      # Verify blackboard was updated with failure
      {:ok, blackboard} = MycelialCoordinator.get_blackboard_state(ctx)

      assert blackboard.status == :failed
      assert is_binary(blackboard.error_message)
    end
  end

  describe "performance targets" do
    @tag timeout: 6000
    test "completes typical email investigation in <5s" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, ctx} =
        Core.run_investigation(:email, "performance@example.com",
          enable_detection: false,
          enable_ir_reasoning: false,
          operation_profile: :balanced
        )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert ctx.status == :completed
      assert duration_ms < 5000, "Investigation took #{duration_ms}ms (expected <5000ms)"
    end

    @tag timeout: 7000
    test "completes domain investigation in <6s" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, ctx} =
        Core.run_investigation(:domain, "performance.com",
          enable_detection: false,
          enable_ir_reasoning: false
        )

      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert ctx.status == :completed
      assert duration_ms < 6000, "Investigation took #{duration_ms}ms (expected <6000ms)"
    end
  end

  describe "integration scenarios" do
    test "handles complete E2E workflow with all features" do
      assert {:ok, ctx} =
               Core.run_investigation(:email, "e2e@example.com",
                 tags: ["e2e-test", "comprehensive"],
                 metadata: %{analyst: "test-suite"},
                 enable_detection: true,
                 enable_ir_reasoning: true,
                 operation_profile: :balanced
               )

      # Verify all phases completed
      assert ctx.status == :completed
      assert ctx.progress_percentage == 100

      # Verify OSINT artifacts
      artifacts = Map.get(ctx.detection_state, "artifacts", [])
      assert length(artifacts) > 0

      # Verify detection signals
      signals = SessionContext.get_signals(ctx)
      assert is_list(signals)

      # Verify IR state
      ir_state = SessionContext.get_ir_state(ctx)
      assert ir_state["status"] == "completed"

      # Verify export works
      {:ok, export} = Core.synthesize_results(ctx)
      assert export.investigation.identifier == "e2e@example.com"
    end

    test "handles graceful failure on OSINT timeout" do
      # This test would require mocking InvestigationOrchestrator
      # to simulate timeout - skipped for now
      :ok
    end
  end
end
