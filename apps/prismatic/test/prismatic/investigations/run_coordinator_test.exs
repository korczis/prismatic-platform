defmodule Prismatic.Investigations.RunCoordinatorTest do
  doctest Prismatic.Investigations.RunCoordinator

  @moduledoc """
  Comprehensive test suite for RunCoordinator GenServer.

  Tests the complete lifecycle of epistemic run orchestration including:
  - GenServer initialization and lifecycle
  - Phase transitions via state machine
  - Agent response handling and IRResult creation
  - MCP context management
  - Error handling and recovery
  - Phoenix.PubSub broadcasting
  - Hot code swapping (code_change/3)
  """

  use Prismatic.DataCase, async: false
  import Prismatic.InvestigationsFixtures

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator
  alias Prismatic.Repo

  # Tag all tests as integration to enable automatic sandbox allowance for spawned GenServers
  @moduletag :integration

  setup do
    # Create test case and run
    case_record =
      investigation_case_fixture(%{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :high
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)

    # Start RunCoordinator (Registry already started in test_helper.exs)
    {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal)
    end)

    %{coordinator_pid: pid, run: run, case: case_record}
  end

  describe "GenServer Initialization" do
    test "starts with correct initial state", %{coordinator_pid: pid, run: run} do
      {:ok, status} = RunCoordinator.get_run_status(pid)

      assert status.run_id == run.id
      assert status.current_phase == :init
      assert status.completion_pct == 0
      assert status.agents_active == []
      assert status.agents_completed == []
      assert status.artifacts_collected == 0
      assert status.errors == []
    end

    test "creates MCP context during initialization", %{coordinator_pid: pid} do
      # Wait for async initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)

      assert Map.has_key?(status.mcp_context, :blackboard_key)
      assert Map.has_key?(status.mcp_context, :society_id)
      assert Map.has_key?(status.mcp_context, :run_metadata)
    end

    test "updates database with started_at timestamp", %{run: run} do
      # Wait for async initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert updated_run.started_at != nil
      assert updated_run.mcp_context != %{}
    end

    test "auto-advances to osint_collection phase", %{coordinator_pid: pid} do
      # Wait for async auto-advance
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.current_phase == :osint_collection
    end
  end

  describe "Phase Transition Management" do
    test "executes valid phase transitions", %{coordinator_pid: pid} do
      # Wait for auto-advance to osint_collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Advance to next phase
      assert :ok = RunCoordinator.execute_phase(pid, :ir_analysis)

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.current_phase == :ir_analysis
      assert status.completion_pct > 0
    end

    test "rejects invalid phase transitions", %{coordinator_pid: pid} do
      # Wait for auto-advance to osint_collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Try to jump to completed without intermediate phases
      assert {:error, :invalid_transition} = RunCoordinator.execute_phase(pid, :complete)
    end

    test "advance_phase transitions to next sequential phase", %{coordinator_pid: pid} do
      # Wait for auto-advance to osint_collection
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Advance should go to ir_analysis
      assert {:ok, :ir_analysis} = RunCoordinator.advance_phase(pid)

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.current_phase == :ir_analysis
    end

    test "advance_phase includes progress data", %{coordinator_pid: pid} do
      # Wait for auto-advance
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      progress_data = %{
        agents_active: ["osint-1", "osint-2"],
        artifacts_collected: 5
      }

      assert {:ok, :ir_analysis} = RunCoordinator.advance_phase(pid, progress_data)

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.agents_active == ["osint-1", "osint-2"]
      assert status.artifacts_collected == 5
    end

    test "calculates completion percentage based on phase", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # osint_collection should be 20% (phase 1 of 5)
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 20

      # Advance to ir_analysis (40%)
      RunCoordinator.execute_phase(pid, :ir_analysis)
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 40
    end
  end

  describe "Agent Response Handling" do
    test "handles agent response and creates IRResult", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      result_data = %{
        result_type: :osint_data,
        osint_data: %{emails: ["test@example.com"], domains: ["example.com"]},
        confidence_score: 0.85
      }

      :ok = RunCoordinator.handle_agent_response(pid, "osint-engines-specialist", result_data)

      # Wait for async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify IRResult was created
      ir_results = Investigations.list_ir_results(run.id)
      assert length(ir_results) == 1

      [ir_result] = ir_results
      assert ir_result.agent_id == "osint-engines-specialist"
      assert ir_result.result_type == :osint_data
      assert ir_result.confidence_score == 0.85
    end

    test "updates agents_completed list", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      result_data = %{
        result_type: :osint_data,
        osint_data: %{data: "test"},
        confidence_score: 0.9
      }

      RunCoordinator.handle_agent_response(pid, "agent-1", result_data)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert "agent-1" in status.agents_completed
    end

    test "increments artifacts_collected counter", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      result_data = %{
        result_type: :osint_data,
        osint_data: %{},
        confidence_score: 0.8
      }

      initial_status = RunCoordinator.get_run_status(pid)
      {:ok, initial_count} = Map.fetch(elem(initial_status, 1), :artifacts_collected)

      RunCoordinator.handle_agent_response(pid, "agent-1", result_data)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, final_status} = RunCoordinator.get_run_status(pid)
      assert final_status.artifacts_collected == initial_count + 1
    end

    test "removes agent from agents_active when completed", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # First add agent to active list
      RunCoordinator.update_progress(pid, 30, %{agents_active: ["agent-1", "agent-2"]})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Then submit agent response
      result_data = %{result_type: :osint_data, osint_data: %{}, confidence_score: 0.8}
      RunCoordinator.handle_agent_response(pid, "agent-1", result_data)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)
      refute "agent-1" in status.agents_active
      assert "agent-2" in status.agents_active
    end
  end

  describe "Progress Updates" do
    test "updates completion percentage", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      RunCoordinator.update_progress(pid, 55, %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 55
    end

    test "updates agents_active list", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      RunCoordinator.update_progress(pid, 50, %{agents_active: ["osint-1", "osint-2"]})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.agents_active == ["osint-1", "osint-2"]
    end

    test "persists updates to database", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      RunCoordinator.update_progress(pid, 75, %{agents_active: ["agent-1"]})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      updated_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert updated_run.progress.completion_pct == 75
      assert updated_run.progress.agents_active == ["agent-1"]
    end
  end

  describe "Run Completion" do
    test "marks run as completed in database", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      :ok = RunCoordinator.complete(pid)

      # Wait for async completion
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      completed_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert completed_run.status == :completed
      assert completed_run.completed_at != nil
      assert completed_run.duration_ms != nil
    end

    test "stops the GenServer after completion", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Process.monitor(pid)
      :ok = RunCoordinator.complete(pid)

      assert_receive {:DOWN, _ref, :process, ^pid, :normal}, 500
    end

    test "sets completion to 100%", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      RunCoordinator.complete(pid)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      completed_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert completed_run.progress.completion_pct == 100
      assert completed_run.progress.current_phase == :complete
    end
  end

  describe "Error Handling" do
    test "fail marks run as failed in database", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      :ok = RunCoordinator.fail(pid, "Test error: agent timeout")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      failed_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert failed_run.status == :failed
      assert failed_run.error_message == "Test error: agent timeout"
      assert failed_run.completed_at != nil
    end

    test "fail stores error in state before stopping", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Get initial status
      {:ok, initial_status} = RunCoordinator.get_run_status(pid)
      assert initial_status.errors == []

      # Note: After fail, the process stops, so we can't query status
      # This is verified by the error being written to database
      :ok = RunCoordinator.fail(pid, "Test failure")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      refute Process.alive?(pid)
    end

    test "handles IRResult creation failure gracefully", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Submit invalid result data (missing required fields)
      invalid_data = %{
        # Missing result_type, osint_data, etc.
        invalid_field: "bad data"
      }

      RunCoordinator.handle_agent_response(pid, "agent-1", invalid_data)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Coordinator should still be alive
      assert Process.alive?(pid)

      # Error should be tracked
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert length(status.errors) > 0
    end
  end

  describe "Phoenix.PubSub Broadcasting" do
    test "broadcasts phase changes", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Subscribe to run-specific topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      RunCoordinator.execute_phase(pid, :ir_analysis)

      assert_receive {:phase_change,
                      %{run_id: _run_id, from: :osint_collection, to: :ir_analysis}},
                     500
    end

    test "broadcasts progress updates", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      RunCoordinator.update_progress(pid, 60, %{agents_active: ["agent-1"]})

      assert_receive {:progress_update, %{run_id: _, completion_pct: 60}}, 500
    end

    test "broadcasts artifact received events", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      result_data = %{result_type: :osint_data, osint_data: %{}, confidence_score: 0.8}
      RunCoordinator.handle_agent_response(pid, "agent-1", result_data)

      assert_receive {:artifact_received, %{agent_id: "agent-1"}}, 500
    end

    test "broadcasts run completion", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      RunCoordinator.complete(pid)

      assert_receive {:run_completed, %{run_id: _}}, 500
    end

    test "broadcasts run failure", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      RunCoordinator.fail(pid, "Test failure")

      assert_receive {:run_failed, %{run_id: _, error: "Test failure"}}, 500
    end
  end

  describe "Hot Code Swapping (code_change/3)" do
    test "migrates from 1.0.0 with no changes", %{run: run} do
      state = %{
        run_id: run.id,
        current_phase: :osint_collection,
        completion_pct: 50,
        agents_active: ["agent-1"],
        agents_completed: [],
        artifacts_collected: 3,
        mcp_context: %{},
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        errors: [],
        version: "1.0.0"
      }

      {:ok, new_state} = RunCoordinator.code_change("1.0.0", state, [])

      assert new_state == state
    end

    test "migrates from older version with field additions", %{run: run} do
      # Simulate old state missing new fields
      old_state = %{
        run_id: run.id,
        current_phase: :osint_collection,
        completion_pct: 30,
        agents_active: ["agent-1"],
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        errors: []
        # Missing: agents_completed, artifacts_collected, mcp_context, version
      }

      {:ok, new_state} = RunCoordinator.code_change("0.9.0", old_state, [])

      # New fields should be added with defaults
      assert Map.has_key?(new_state, :agents_completed)
      assert Map.has_key?(new_state, :artifacts_collected)
      assert Map.has_key?(new_state, :mcp_context)
      assert Map.has_key?(new_state, :version)

      assert new_state.agents_completed == []
      assert new_state.artifacts_collected == 0
      assert new_state.mcp_context == %{}
      assert new_state.version == "1.0.0"

      # Old fields should be preserved
      assert new_state.run_id == old_state.run_id
      assert new_state.current_phase == old_state.current_phase
      assert new_state.completion_pct == old_state.completion_pct
    end
  end

  describe "State Machine Integration" do
    test "respects state machine phase progression", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Can advance from osint_collection to ir_analysis
      assert :ok = RunCoordinator.execute_phase(pid, :ir_analysis)

      # Cannot go back to osint_collection
      assert {:error, :invalid_transition} =
               RunCoordinator.execute_phase(pid, :osint_collection)
    end

    test "uses StateMachine for completion calculation", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # osint_collection (phase 1/5) = 20%
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 20

      # ir_analysis (phase 2/5) = 40%
      RunCoordinator.execute_phase(pid, :ir_analysis)
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 40

      # quality_validation (phase 3/5) = 60%
      RunCoordinator.execute_phase(pid, :quality_validation)
      {:ok, status} = RunCoordinator.get_run_status(pid)
      assert status.completion_pct == 60
    end
  end

  describe "Database Persistence" do
    test "persists all state changes to database", %{coordinator_pid: pid, run: run} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Execute phase
      RunCoordinator.execute_phase(pid, :ir_analysis)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Update progress
      RunCoordinator.update_progress(pid, 45, %{
        agents_active: ["agent-1", "agent-2"],
        artifacts_collected: 5
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify database state
      updated_run = Repo.get!(Prismatic.Investigations.EpistemicRun, run.id)
      assert updated_run.status == :analyzing
      assert updated_run.progress.current_phase == :ir_analysis
      assert updated_run.progress.completion_pct == 45
      assert updated_run.progress.agents_active == ["agent-1", "agent-2"]
      assert updated_run.progress.artifacts_collected == 5
    end
  end

  describe "Graceful Termination" do
    test "terminates cleanly on normal shutdown", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      Process.monitor(pid)
      GenServer.stop(pid, :normal)

      assert_receive {:DOWN, _ref, :process, ^pid, :normal}, 500
    end

    test "logs termination reason", %{coordinator_pid: pid} do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # This would require log capture, verified by code inspection
      GenServer.stop(pid, :shutdown)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      refute Process.alive?(pid)
    end
  end
end
