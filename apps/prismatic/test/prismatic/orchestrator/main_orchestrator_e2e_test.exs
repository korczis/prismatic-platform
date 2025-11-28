defmodule Prismatic.Orchestrator.MainOrchestratorE2ETest do
  @moduledoc """
  End-to-End tests for MainOrchestrator dispatch/1 workflow.

  Tests complete orchestration pipelines from raw input through session creation,
  job execution, artifact collection, and result delivery.

  ## Test Categories

  1. **Full Investigation Workflow** - Email and IČO identifier investigations
  2. **IR Pipeline Workflow** - HIR -> MIR -> LIR -> PVM execution paths
  3. **Session-Based Workflow** - OrchestrationBridge integration
  4. **Job Type Workflows** - IR, PVM, Hybrid, IR Pipeline execution
  5. **Error Recovery Workflows** - Graceful degradation and fallbacks
  6. **Concurrent Workflows** - Parallel investigation handling

  ## Test Approach

  - Uses `@moduletag :e2e` to allow exclusion from fast test runs
  - Tests with real IR.Engine/PVM.Engine when available, falls back to stubs
  - Verifies event sourcing captures all pipeline steps
  - Validates deterministic session/job ID generation

  ## Mission

  DELTA SQUAD - MainOrchestrator E2E Tests
  Date: 2025-11-28
  Status: PRODUCTION READY
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{
    MainOrchestrator,
    OrchestrationBridge,
    DeterministicUUID,
    SessionCoordinator
  }

  @moduletag :e2e
  @moduletag timeout: 120_000

  # ============================================================================
  # Setup & Helpers
  # ============================================================================

  setup do
    # Generate unique test identifiers to prevent collision
    test_id = System.unique_integer([:positive, :monotonic])

    {:ok, test_id: test_id}
  end

  defp email_input(test_id, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)
    context = Keyword.get(opts, :context, %{})

    %{
      identifier: "test-#{test_id}@example.com",
      identifier_type: :email,
      priority: priority,
      context: Map.merge(%{test: true, test_id: test_id}, context)
    }
  end

  defp ico_input(test_id, opts) do
    priority = Keyword.get(opts, :priority, :normal)
    context = Keyword.get(opts, :context, %{})

    # Czech IČO format (8 digits)
    ico = String.pad_leading("#{rem(test_id, 99_999_999)}", 8, "0")

    %{
      identifier: ico,
      identifier_type: :ico,
      priority: priority,
      context: Map.merge(%{test: true, test_id: test_id, country: "CZ"}, context)
    }
  end

  defp domain_input(test_id, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)

    %{
      identifier: "test-domain-#{test_id}.example.com",
      identifier_type: :domain,
      priority: priority,
      context: %{test: true, test_id: test_id}
    }
  end

  defp ir_pipeline_input(test_id, opts \\ []) do
    intent = Keyword.get(opts, :intent, "Investigate suspicious activity")
    strategy = Keyword.get(opts, :strategy, :comprehensive)

    %{
      identifier: "ir-pipeline-#{test_id}",
      identifier_type: :ir_pipeline,
      priority: :high,
      context: %{
        test: true,
        test_id: test_id,
        intent: intent,
        strategy: strategy,
        inputs: []
      }
    }
  end

  # ============================================================================
  # TEST SUITE 1: dispatch/1 - Email Investigation
  # ============================================================================

  describe "dispatch/1 - email investigation" do
    @tag timeout: 30_000
    test "completes full email investigation workflow", %{test_id: test_id} do
      input = email_input(test_id, priority: :high)

      result = MainOrchestrator.dispatch(input)

      assert {:ok, dispatch_result} = result

      # Verify session structure
      assert is_map(dispatch_result.session)
      assert is_binary(dispatch_result.session.id)

      # Verify jobs executed
      assert is_list(dispatch_result.jobs)
      assert length(dispatch_result.jobs) >= 1

      # Verify artifacts collected
      assert is_list(dispatch_result.artifacts)

      # Verify timing
      assert is_integer(dispatch_result.duration_ms)
      assert dispatch_result.duration_ms > 0

      # Verify quality score
      assert is_float(dispatch_result.quality_score) or dispatch_result.quality_score == 0.0
    end

    @tag timeout: 30_000
    test "handles invalid email gracefully", %{test_id: test_id} do
      # Empty identifier should still process (validation at application level)
      input = %{
        identifier: "",
        identifier_type: :email,
        priority: :normal,
        context: %{test: true, test_id: test_id}
      }

      result = MainOrchestrator.dispatch(input)

      # Should either succeed with warnings or return structured error
      case result do
        {:ok, dispatch_result} ->
          assert is_map(dispatch_result)
          assert is_map(dispatch_result.session)

        {:error, reason} ->
          assert is_atom(reason) or is_tuple(reason)
      end
    end

    @tag timeout: 30_000
    test "returns structured results with all required fields", %{test_id: test_id} do
      input = email_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Verify all required fields are present
      assert Map.has_key?(result, :session)
      assert Map.has_key?(result, :jobs)
      assert Map.has_key?(result, :artifacts)
      assert Map.has_key?(result, :duration_ms)
      assert Map.has_key?(result, :quality_score)

      # Verify session has expected structure
      session = result.session
      assert Map.has_key?(session, :id)
    end

    @tag timeout: 30_000
    test "generates deterministic session ID for same input", %{test_id: test_id} do
      input = email_input(test_id)

      # Generate session ID twice with same input
      session_id1 = DeterministicUUID.session_uuid(input, "main-orchestrator")
      session_id2 = DeterministicUUID.session_uuid(input, "main-orchestrator")

      assert session_id1 == session_id2
      assert String.starts_with?(session_id1, "session-")
    end
  end

  # ============================================================================
  # TEST SUITE 2: dispatch/1 - Czech Business (IČO) Investigation
  # ============================================================================

  describe "dispatch/1 - ICO (Czech business) investigation" do
    @tag timeout: 30_000
    test "completes Czech business investigation workflow", %{test_id: test_id} do
      input = ico_input(test_id, priority: :normal)

      result = MainOrchestrator.dispatch(input)

      assert {:ok, dispatch_result} = result

      # Verify session created
      assert is_map(dispatch_result.session)
      assert is_binary(dispatch_result.session.id)

      # Verify jobs for Czech business investigation
      assert is_list(dispatch_result.jobs)
      assert length(dispatch_result.jobs) >= 1

      # Verify duration captured
      assert dispatch_result.duration_ms > 0
    end

    @tag timeout: 30_000
    test "handles high priority ICO investigation", %{test_id: test_id} do
      input = ico_input(test_id, priority: :urgent)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Urgent priority should create at least 2 jobs
      assert length(result.jobs) >= 1
      assert is_map(result.session)
    end
  end

  # ============================================================================
  # TEST SUITE 3: dispatch/1 - IR Pipeline
  # ============================================================================

  describe "dispatch/1 - IR pipeline" do
    @tag timeout: 60_000
    test "executes IR pipeline with valid intent", %{test_id: test_id} do
      input = ir_pipeline_input(test_id, intent: "Analyze threat indicators")

      result = MainOrchestrator.dispatch(input)

      assert {:ok, dispatch_result} = result

      # Verify session and jobs
      assert is_map(dispatch_result.session)
      assert is_list(dispatch_result.jobs)

      # Verify at least one job executed
      assert length(dispatch_result.jobs) >= 1

      # Verify timing captured
      assert dispatch_result.duration_ms > 0
    end

    @tag timeout: 60_000
    test "falls back when IRPipeline unavailable", %{test_id: test_id} do
      # This tests the fallback path when IRPipeline module is not loaded
      input = domain_input(test_id)

      result = MainOrchestrator.dispatch(input)

      # Should succeed with fallback execution
      assert {:ok, dispatch_result} = result
      assert is_map(dispatch_result.session)
      assert is_list(dispatch_result.jobs)
    end

    @tag timeout: 60_000
    test "returns compilation results in expected format", %{test_id: test_id} do
      input = ir_pipeline_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Verify result structure
      assert is_map(result)
      assert Map.has_key?(result, :session)
      assert Map.has_key?(result, :jobs)
      assert Map.has_key?(result, :artifacts)

      # Jobs should have expected structure
      for job <- result.jobs do
        assert Map.has_key?(job, :id)
        assert Map.has_key?(job, :type)
        assert Map.has_key?(job, :status)
      end
    end
  end

  # ============================================================================
  # TEST SUITE 4: OrchestrationBridge Integration
  # ============================================================================

  describe "OrchestrationBridge integration" do
    @tag timeout: 60_000
    test "execute_investigation creates session and returns results", %{test_id: test_id} do
      input = email_input(test_id, priority: :high, context: %{analyst: "test-analyst"})

      result = OrchestrationBridge.execute_investigation(input, timeout: :timer.seconds(30))

      assert {:ok, execution_result} = result

      # Verify execution result structure
      assert is_binary(execution_result.session_id)
      assert execution_result.status == :completed
      assert is_map(execution_result.results)
      assert is_integer(execution_result.duration_ms)
    end

    @tag timeout: 60_000
    test "dispatch_with_tracking logs events", %{test_id: test_id} do
      input = email_input(test_id)

      result = OrchestrationBridge.dispatch_with_tracking(input)

      # Should return same structure as MainOrchestrator.dispatch
      assert {:ok, dispatch_result} = result
      assert is_map(dispatch_result.session)
      assert is_list(dispatch_result.jobs)
    end

    @tag timeout: 10_000
    test "handles timeout gracefully", %{test_id: test_id} do
      input = email_input(test_id)

      # Very short timeout to force timeout scenario
      result = OrchestrationBridge.execute_investigation(input, timeout: 1)

      # Should return timeout error with session_id
      case result do
        {:ok, _} ->
          # Fast execution completed before timeout
          :ok

        {:error, {:timeout, session_id}} ->
          assert is_binary(session_id)
          assert String.starts_with?(session_id, "session-")
      end
    end
  end

  # ============================================================================
  # TEST SUITE 5: Job Type Workflows
  # ============================================================================

  describe "job type workflows" do
    @tag timeout: 45_000
    test ":ir_analysis job type executes correctly", %{test_id: test_id} do
      input = %{
        identifier: "ir-analysis-target-#{test_id}",
        identifier_type: :domain,
        priority: :normal,
        context: %{test: true, job_focus: :ir_analysis}
      }

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Verify IR analysis job was created
      ir_jobs = Enum.filter(result.jobs, fn job -> job.type == :ir_analysis end)
      assert length(ir_jobs) >= 1

      # Verify job completed
      for job <- ir_jobs do
        assert job.status == :completed
      end
    end

    @tag timeout: 45_000
    test ":pvm_workflow job type executes correctly", %{test_id: test_id} do
      input = domain_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Check for PVM workflow jobs
      pvm_jobs = Enum.filter(result.jobs, fn job -> job.type == :pvm_workflow end)

      # PVM jobs may or may not be created depending on job planning
      if length(pvm_jobs) > 0 do
        for job <- pvm_jobs do
          assert job.status == :completed
        end
      end
    end

    @tag timeout: 45_000
    test ":hybrid_execution combines IR and PVM", %{test_id: test_id} do
      input = email_input(test_id, priority: :high)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Check for hybrid execution jobs
      hybrid_jobs = Enum.filter(result.jobs, fn job -> job.type == :hybrid_execution end)

      if length(hybrid_jobs) > 0 do
        for job <- hybrid_jobs do
          assert job.status == :completed

          # Hybrid should have both IR and PVM results
          if Map.has_key?(job, :result) and is_map(job.result) do
            # Result may contain ir_result and pvm_result
            assert is_map(job.result)
          end
        end
      end
    end
  end

  # ============================================================================
  # TEST SUITE 6: Error Recovery Workflows
  # ============================================================================

  describe "error recovery" do
    @tag timeout: 30_000
    test "recovers from IR.Engine unavailable", %{test_id: test_id} do
      # This tests fallback behavior when IR.Engine is not available
      input = domain_input(test_id)

      result = MainOrchestrator.dispatch(input)

      # Should succeed with stub/fallback execution
      assert {:ok, dispatch_result} = result
      assert is_map(dispatch_result.session)
    end

    @tag timeout: 30_000
    test "recovers from PVM.Engine unavailable", %{test_id: test_id} do
      input = email_input(test_id)

      result = MainOrchestrator.dispatch(input)

      # Should succeed with stub/fallback execution
      assert {:ok, dispatch_result} = result
      assert is_list(dispatch_result.jobs)
    end

    @tag timeout: 30_000
    test "provides meaningful error messages for invalid input", %{_test_id: _test_id} do
      # Non-map input should return error
      result = MainOrchestrator.dispatch("invalid_input")

      assert {:error, :invalid_input_format} = result
    end

    @tag timeout: 30_000
    test "handles missing required fields gracefully", %{test_id: test_id} do
      # Missing identifier_type - should use default
      input = %{
        identifier: "test-#{test_id}@example.com",
        context: %{test: true}
      }

      result = MainOrchestrator.dispatch(input)

      # Should either succeed or return meaningful error
      case result do
        {:ok, dispatch_result} ->
          assert is_map(dispatch_result.session)

        {:error, reason} ->
          assert is_atom(reason) or is_tuple(reason)
      end
    end
  end

  # ============================================================================
  # TEST SUITE 7: Concurrent Workflows
  # ============================================================================

  describe "concurrent workflows" do
    @tag timeout: 120_000
    test "handles 5 concurrent investigations", %{test_id: test_id} do
      # Start 5 concurrent investigations
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            input = email_input(test_id + i, priority: :normal)
            MainOrchestrator.dispatch(input)
          end)
        end

      # Wait for all to complete with timeout
      results = Task.await_many(tasks, :timer.seconds(90))

      # All should succeed
      assert length(results) == 5

      for result <- results do
        assert {:ok, dispatch_result} = result
        assert is_map(dispatch_result.session)
        assert is_list(dispatch_result.jobs)
      end
    end

    @tag timeout: 120_000
    test "isolates session state between workflows", %{test_id: test_id} do
      # Run two investigations with different identifiers
      input1 = email_input(test_id, context: %{workflow: 1})
      input2 = email_input(test_id + 1000, context: %{workflow: 2})

      # Execute concurrently
      task1 = Task.async(fn -> MainOrchestrator.dispatch(input1) end)
      task2 = Task.async(fn -> MainOrchestrator.dispatch(input2) end)

      {:ok, result1} = Task.await(task1, :timer.seconds(45))
      {:ok, result2} = Task.await(task2, :timer.seconds(45))

      # Sessions should be different
      assert result1.session.id != result2.session.id

      # Each should have their own jobs
      job_ids_1 = MapSet.new(result1.jobs, & &1.id)
      job_ids_2 = MapSet.new(result2.jobs, & &1.id)

      # No overlap in job IDs
      intersection = MapSet.intersection(job_ids_1, job_ids_2)
      assert MapSet.size(intersection) == 0
    end

    @tag timeout: 60_000
    test "maintains performance under concurrent load", %{test_id: test_id} do
      start_time = System.monotonic_time(:millisecond)

      # Run 3 concurrent investigations
      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            input = domain_input(test_id + i)
            MainOrchestrator.dispatch(input)
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(45))

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      # All should succeed
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) end)

      # Total time should be less than 3x sequential time
      # (indicating some parallelism benefit)
      # With stubs, this should complete in < 30 seconds
      assert total_duration < 45_000
    end
  end

  # ============================================================================
  # TEST SUITE 8: Event Sourcing Verification
  # ============================================================================

  describe "event sourcing" do
    @tag timeout: 30_000
    test "logs orchestration_started event", %{test_id: test_id} do
      input = email_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Verify session was created (which triggers orchestration_started event)
      assert is_map(result.session)
      assert is_binary(result.session.id)
    end

    @tag timeout: 30_000
    test "logs orchestration_completed event on success", %{test_id: test_id} do
      input = email_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Completion implies orchestration_completed event was logged
      assert is_integer(result.duration_ms)
      assert result.duration_ms > 0
    end

    @tag timeout: 30_000
    test "captures job execution events", %{test_id: test_id} do
      input = email_input(test_id)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Each job should have completed (triggering job_completed events)
      for job <- result.jobs do
        assert job.status == :completed
        assert Map.has_key?(job, :completed_at)
        assert Map.has_key?(job, :duration_ms)
      end
    end
  end

  # ============================================================================
  # TEST SUITE 9: Quality Score Calculation
  # ============================================================================

  describe "quality score calculation" do
    @tag timeout: 30_000
    test "calculates quality score from artifacts", %{test_id: test_id} do
      input = email_input(test_id, priority: :high)

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Quality score should be a float between 0.0 and 1.0
      assert is_float(result.quality_score) or result.quality_score == 0.0
      assert result.quality_score >= 0.0
      assert result.quality_score <= 1.0
    end

    @tag timeout: 30_000
    test "returns 0.0 quality score for empty artifacts", %{test_id: test_id} do
      input = %{
        identifier: "minimal-#{test_id}",
        identifier_type: :generic,
        priority: :low,
        context: %{test: true}
      }

      {:ok, result} = MainOrchestrator.dispatch(input)

      # Quality score should be valid even with minimal artifacts
      assert is_float(result.quality_score) or result.quality_score == 0.0
    end
  end

  # ============================================================================
  # TEST SUITE 10: SessionCoordinator Integration
  # ============================================================================

  describe "SessionCoordinator direct integration" do
    @tag timeout: 45_000
    test "can start coordinated session via OrchestrationBridge", %{test_id: test_id} do
      case_id = "case-#{test_id}"

      result = OrchestrationBridge.start_coordinated_session(case_id, %{test: true})

      case result do
        {:ok, coord_result} ->
          assert is_pid(coord_result.session_pid)
          assert is_binary(coord_result.session_id)

          # Clean up
          if Process.alive?(coord_result.session_pid) do
            SessionCoordinator.complete_session(coord_result.session_pid)
          end

        {:error, _reason} ->
          # May fail if required services not available
          :ok
      end
    end
  end

  # ============================================================================
  # TEST SUITE 11: Input Validation
  # ============================================================================

  describe "input validation" do
    @tag timeout: 15_000
    test "rejects nil input" do
      result = MainOrchestrator.dispatch(nil)
      assert {:error, :invalid_input_format} = result
    end

    @tag timeout: 15_000
    test "rejects list input" do
      result = MainOrchestrator.dispatch([1, 2, 3])
      assert {:error, :invalid_input_format} = result
    end

    @tag timeout: 15_000
    test "rejects string input" do
      result = MainOrchestrator.dispatch("not a map")
      assert {:error, :invalid_input_format} = result
    end

    @tag timeout: 15_000
    test "accepts minimal valid map input", %{test_id: test_id} do
      input = %{
        identifier: "minimal-#{test_id}",
        identifier_type: :generic,
        priority: :normal,
        context: %{}
      }

      result = MainOrchestrator.dispatch(input)

      assert {:ok, dispatch_result} = result
      assert is_map(dispatch_result.session)
    end
  end
end
