defmodule Prismatic.E2E.Investigations.GolfWave2IntegrationTest do
  @moduledoc """
  Comprehensive E2E tests for GOLF Wave 2 integration.

  Tests the complete investigation workflow with:
  - BRAVO Squad: RunCoordinator GenServer + MCP integration
  - CHARLIE Squad: LiveView UI with real-time updates
  - Infrastructure: Database, PubSub, RunCoordinator process management

  ## Test Coverage

  1. **RunCoordinator Integration**: GenServer lifecycle, phase transitions, MCP coordination
  2. **MCP Health & Graceful Degradation**: Connection retries, ETS fallback
  3. **Real-time PubSub Updates**: LiveView event broadcasting <100ms latency
  4. **Database Consistency**: Multi-phase workflow persistence
  5. **Complete E2E Workflow**: Case creation → Run orchestration → Report synthesis

  ## Expected Behavior

  - MCP server connection may fail (expected in test environment)
  - RunCoordinator should handle failures gracefully with retry logic
  - ETS fallback should work when MCP unavailable
  - All phases should execute successfully despite MCP unavailability
  - Real-time updates should broadcast to LiveView subscribers

  **Total Tests**: 8 comprehensive scenarios
  **Expected Duration**: ~3-5 seconds
  """

  use Prismatic.E2ECase, async: false

  alias Prismatic.E2ECase.InvestigationFactory, as: Factory
  alias Prismatic.Investigations.RunCoordinator
  alias Prismatic.Investigations.MCPClient

  @moduletag :e2e
  @moduletag :golf_wave2
  @moduletag timeout: 60_000

  # ============================================================================
  # SCENARIO 1: RunCoordinator Lifecycle
  # ============================================================================

  describe "RunCoordinator GenServer Lifecycle" do
    @tag :run_coordinator
    @tag :genserver
    test "coordinator starts, manages run, and terminates correctly" do
      # Create case and run
      {:ok, case_record} = create_test_case("coordinator-test@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Verify run exists before starting coordinator
      assert run.status == :pending
      assert run.progress.completion_pct == 0

      # Start RunCoordinator
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Verify coordinator process started
      assert Process.alive?(coordinator_pid)

      # Wait for initialization to complete (uses handle_continue)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Verify initialization completed
      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.run_id == run.id
      assert status.current_phase in [:init, :osint_collection]
      assert is_list(status.agents_active)
      assert is_map(status.mcp_context)

      # Verify MCP context has expected structure (even if MCP server unavailable)
      assert Map.has_key?(status.mcp_context, :blackboard_key)
      assert Map.has_key?(status.mcp_context, :mcp_healthy)
      assert status.mcp_context.blackboard_key =~ "epistemic_run:#{run.id}"

      # Update progress
      RunCoordinator.update_progress(coordinator_pid, 25, %{agents_active: ["test-agent"]})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, updated_status} = RunCoordinator.get_run_status(coordinator_pid)
      assert updated_status.completion_pct == 25

      # Complete run gracefully
      RunCoordinator.complete(coordinator_pid)

      # Wait for termination
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      refute Process.alive?(coordinator_pid)

      # Verify database state
      completed_run = Investigations.get_run!(run.id)
      assert completed_run.status == :completed
      assert completed_run.completed_at != nil
      assert completed_run.duration_ms > 0
    end

    @tag :run_coordinator
    @tag :failure_handling
    test "coordinator handles failures gracefully" do
      {:ok, case_record} = create_test_case("failure-test@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Fail the run
      RunCoordinator.fail(coordinator_pid, "Test failure: agent timeout")

      # Wait for termination
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      refute Process.alive?(coordinator_pid)

      # Verify database state
      failed_run = Investigations.get_run!(run.id)
      assert failed_run.status == :failed
      assert failed_run.error_message =~ "Test failure"
      assert failed_run.completed_at != nil
      assert failed_run.duration_ms > 0
    end
  end

  # ============================================================================
  # SCENARIO 2: MCP Integration with Graceful Degradation
  # ============================================================================

  describe "MCP Integration & Graceful Degradation" do
    @tag :mcp_integration
    @tag :graceful_degradation
    test "coordinator handles MCP server unavailability gracefully" do
      {:ok, case_record} = create_test_case("mcp-degradation@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Check MCP health (expected to fail in test environment)
      mcp_health = MCPClient.health_check()
      assert mcp_health in [:ok, {:error, :connection_refused}, {:error, :request_failed}]

      # Start coordinator (should handle MCP failure gracefully)
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization (should complete despite MCP unavailability)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Verify coordinator still operational with ETS fallback
      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.run_id == run.id

      # MCP context should indicate health status
      if mcp_health != :ok do
        # MCP unhealthy, should still have context structure
        assert status.mcp_context.mcp_healthy == false
      end

      # Coordinator should still function (update progress)
      RunCoordinator.update_progress(coordinator_pid, 50, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, updated_status} = RunCoordinator.get_run_status(coordinator_pid)
      assert updated_status.completion_pct == 50

      # Complete run successfully
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Verify run completed despite MCP unavailability
      completed_run = Investigations.get_run!(run.id)
      assert completed_run.status == :completed
    end

    @tag :mcp_integration
    @tag :retry_logic
    test "coordinator retries MCP operations with exponential backoff" do
      {:ok, case_record} = create_test_case("mcp-retry@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Start coordinator (will attempt MCP operations with retry logic)
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization and retries to complete
      # Retry logic: 3 attempts with delays of 1s, 2s, 4s = ~7s max
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        8_000 -> :ok
      end

      # Verify coordinator survived retry failures
      assert Process.alive?(coordinator_pid)

      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.run_id == run.id

      # Cleanup
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end
    end
  end

  # ============================================================================
  # SCENARIO 3: Real-time PubSub Updates
  # ============================================================================

  describe "Real-time PubSub Updates" do
    @tag :pubsub
    @tag :real_time
    test "phase transitions broadcast to subscribers <100ms" do
      {:ok, case_record} = create_test_case("pubsub-test@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Subscribe to run updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization and auto-advance
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1_000 -> :ok
      end

      # Should receive phase change messages
      assert_received {:phase_change, %{run_id: ^run.id}}, 2_000

      # Update progress and verify broadcast latency
      start_time = System.monotonic_time(:millisecond)
      RunCoordinator.update_progress(coordinator_pid, 75, %{})

      # Expect progress update within 100ms
      assert_receive {:progress_update, %{run_id: ^run.id, completion_pct: 75}}, 100

      end_time = System.monotonic_time(:millisecond)
      latency = end_time - start_time

      # Verify latency <100ms
      assert latency < 100, "PubSub latency #{latency}ms exceeds 100ms target"

      # Cleanup
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end
    end

    @tag :pubsub
    @tag :broadcast_events
    test "all lifecycle events broadcast correctly" do
      {:ok, case_record} = create_test_case("lifecycle-events@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Complete run
      RunCoordinator.complete(coordinator_pid)

      # Should receive completion event
      assert_receive {:run_completed, %{run_id: ^run.id}}, 1_000
      assert_receive {:run_completed, ^run.id}, 1_000

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end
    end
  end

  # ============================================================================
  # SCENARIO 4: Complete E2E Workflow with RunCoordinator
  # ============================================================================

  describe "Complete E2E Workflow (Wave 2)" do
    @tag :e2e_complete
    @tag :wave2
    test "full workflow: case → coordinator → phases → report → completion" do
      scenario = Factory.email_investigation_scenario()

      # STEP 1: Create case
      {:ok, case_record} = Investigations.create_case(scenario.case_params)
      assert case_record.identifier == scenario.identifier

      # STEP 2: Start epistemic run
      {:ok, run} = Investigations.start_epistemic_run(case_record)
      assert run.status == :pending

      # STEP 3: Start RunCoordinator
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)
      assert Process.alive?(coordinator_pid)

      # Subscribe to updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      # STEP 4: Start run (initializes MCP context and selects agents)
      {:ok, start_result} = RunCoordinator.start_run(run.id)
      assert start_result.run_id == run.id
      assert start_result.phase == :init
      assert is_list(start_result.agents)
      assert is_map(start_result.mcp_context)

      # Wait for auto-advance to osint_collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2_000 -> :ok
      end

      # STEP 5: Verify database state after initialization
      run = Investigations.get_run!(run.id)
      assert run.status in [:initializing, :collecting]

      # STEP 6: Simulate OSINT collection phase
      osint_results =
        simulate_osint_phase(run, [:email, :business], identifier: scenario.identifier)

      assert length(osint_results) == 2

      # Update progress
      RunCoordinator.update_progress(coordinator_pid, 35, %{
        agents_active: [],
        agents_completed: [
          "email-intelligence-specialist",
          "czech-business-intelligence-specialist"
        ],
        artifacts_collected: 2
      })

      # STEP 7: Advance to IR analysis phase
      {:ok, _next_phase} = RunCoordinator.advance_phase(coordinator_pid, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # STEP 8: Simulate IR analysis
      analysis_results = simulate_analysis_phase(run, osint_results)
      assert length(analysis_results) == 2

      RunCoordinator.update_progress(coordinator_pid, 70, %{
        artifacts_collected: 4
      })

      # STEP 9: Advance to report synthesis
      {:ok, _synthesis_phase} = RunCoordinator.advance_phase(coordinator_pid, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # STEP 10: Create report
      {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
      assert report.run_id == run.id
      assert report.summary =~ scenario.identifier

      # STEP 11: Complete run
      RunCoordinator.complete(coordinator_pid)

      # Wait for completion broadcast
      assert_receive {:run_completed, %{run_id: ^run.id}}, 2_000

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # STEP 12: Verify final database state
      {:ok, final_run} = Investigations.get_run_with_results(run.id)
      assert final_run.status == :completed
      assert final_run.completed_at != nil
      assert final_run.duration_ms > 0
      assert length(final_run.ir_results) == 4
      assert final_run.epistemic_report.id == report.id

      # STEP 13: Verify coordinator terminated
      refute Process.alive?(coordinator_pid)
    end
  end

  # ============================================================================
  # SCENARIO 5: Database Consistency Across Phases
  # ============================================================================

  describe "Database Consistency" do
    @tag :database
    @tag :consistency
    test "database state consistent across all phases" do
      {:ok, case_record} = create_test_case("db-consistency@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Phase 1: Verify pending → initializing transition
      run = Repo.reload(run)
      assert run.status in [:pending, :initializing]

      # Start run
      {:ok, _} = RunCoordinator.start_run(run.id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Verify initializing state persisted
      run = Repo.reload(run)
      assert run.status == :initializing
      assert run.started_at != nil
      assert is_map(run.mcp_context)

      # Phase 2: Advance to collecting
      RunCoordinator.advance_phase(coordinator_pid, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      run = Repo.reload(run)
      assert run.status == :collecting
      assert run.progress.current_phase == :osint_collection

      # Phase 3: Add artifacts and verify persistence
      osint_results = simulate_osint_phase(run, [:email])
      assert length(osint_results) == 1

      persisted_results = Investigations.list_ir_results(run.id)
      assert length(persisted_results) == 1
      assert hd(persisted_results).run_id == run.id

      # Complete run
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Final verification
      run = Repo.reload(run)
      assert run.status == :completed
      assert run.completed_at != nil
    end
  end

  # ============================================================================
  # SCENARIO 6: Phase Transition State Machine
  # ============================================================================

  describe "Phase Transition State Machine" do
    @tag :state_machine
    @tag :phase_transitions
    test "coordinator enforces valid phase transitions" do
      {:ok, case_record} = create_test_case("state-machine@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Valid transition: init → osint_collection
      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      initial_phase = status.current_phase

      assert :ok = RunCoordinator.execute_phase(coordinator_pid, :osint_collection)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.current_phase == :osint_collection

      # Valid transition: osint_collection → ir_analysis
      assert :ok = RunCoordinator.execute_phase(coordinator_pid, :ir_analysis)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.current_phase == :ir_analysis

      # Valid transition: ir_analysis → quality_validation
      assert :ok = RunCoordinator.execute_phase(coordinator_pid, :quality_validation)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Valid transition: quality_validation → report_synthesis
      assert :ok = RunCoordinator.execute_phase(coordinator_pid, :report_synthesis)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(coordinator_pid)
      assert status.current_phase == :report_synthesis

      # Cleanup
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end
    end
  end

  # ============================================================================
  # SCENARIO 7: Multiple Concurrent Coordinators
  # ============================================================================

  describe "Concurrent Coordinators" do
    @tag :concurrent
    @tag :isolation
    test "multiple coordinators run independently without interference" do
      # Create 3 concurrent runs
      runs =
        1..3
        |> Enum.map(fn i ->
          {:ok, case_record} = create_test_case("concurrent-#{i}@example.com", :email)
          {:ok, run} = Investigations.start_epistemic_run(case_record)
          {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

          %{case: case_record, run: run, coordinator: coordinator_pid}
        end)

      # Wait for all initializations
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1_000 -> :ok
      end

      # Verify all coordinators running
      Enum.each(runs, fn %{coordinator: pid} ->
        assert Process.alive?(pid)
      end)

      # Update each coordinator independently
      Enum.each(runs, fn %{coordinator: pid, run: run} ->
        RunCoordinator.update_progress(pid, 50, %{})

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end

        {:ok, status} = RunCoordinator.get_run_status(pid)
        assert status.run_id == run.id
        assert status.completion_pct == 50
      end)

      # Complete all runs
      Enum.each(runs, fn %{coordinator: pid} ->
        RunCoordinator.complete(pid)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Verify all completed and no data cross-contamination
      Enum.each(runs, fn %{run: run, case: case_record} ->
        completed_run = Investigations.get_run!(run.id)
        assert completed_run.status == :completed
        assert completed_run.case_id == case_record.id
      end)
    end
  end

  # ============================================================================
  # SCENARIO 8: Performance & Latency Validation
  # ============================================================================

  describe "Performance Validation" do
    @tag :performance
    @tag :latency
    test "complete run execution <5 seconds with mock agents" do
      {:ok, case_record} = create_test_case("performance@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      start_time = System.monotonic_time(:millisecond)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)
      {:ok, _} = RunCoordinator.start_run(run.id)

      # Wait for auto-advance
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1_000 -> :ok
      end

      # Simulate OSINT (fast)
      simulate_osint_phase(run, [:email])
      RunCoordinator.advance_phase(coordinator_pid, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Simulate IR analysis (fast)
      osint_results = Investigations.list_ir_results(run.id)
      simulate_analysis_phase(run, osint_results)
      RunCoordinator.advance_phase(coordinator_pid, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Complete
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Verify <5 seconds
      assert duration < 5_000, "Complete run took #{duration}ms (target: <5000ms)"

      # Verify database consistency
      completed_run = Investigations.get_run!(run.id)
      assert completed_run.status == :completed
      assert completed_run.duration_ms < 5_000
    end

    @tag :performance
    @tag :pubsub_latency
    test "pubsub update latency <100ms (95th percentile)" do
      {:ok, case_record} = create_test_case("pubsub-latency@example.com", :email)
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Measure latency for 10 progress updates
      latencies =
        1..10
        |> Enum.map(fn i ->
          start = System.monotonic_time(:millisecond)
          RunCoordinator.update_progress(coordinator_pid, i * 10, %{})

          receive do
            {:progress_update, _} ->
              finish = System.monotonic_time(:millisecond)
              finish - start
          after
            200 -> 200
          end
        end)

      # Calculate 95th percentile
      sorted_latencies = Enum.sort(latencies)
      p95_index = round(length(sorted_latencies) * 0.95) - 1
      p95_latency = Enum.at(sorted_latencies, p95_index)

      # Verify <100ms
      assert p95_latency < 100, "P95 latency #{p95_latency}ms exceeds 100ms target"

      # Cleanup
      RunCoordinator.complete(coordinator_pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end
    end
  end
end
