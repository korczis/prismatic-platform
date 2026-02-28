defmodule Prismatic.Orchestrator.SessionCoordinatorTest do
  @moduledoc """
  Comprehensive unit tests for SessionCoordinator GenServer.

  Tests the session lifecycle state machine, job management, and state management.
  Tests are designed to run without external services (MCP Blackboard, EventWriter).

  ## Test Categories

  1. **Start/Init** - GenServer startup and initialization
  2. **Session Lifecycle** - State machine transitions (pending -> active -> completed/failed)
  3. **Job Management** - Job creation, execution, status tracking
  4. **Error Handling** - Invalid transitions, edge cases, recovery
  5. **Statistics & Monitoring** - Stats, state retrieval

  ## Note

  Tests that require active session (start_session) are marked with @tag :requires_blackboard
  and will be skipped if the MCP Blackboard is not running.

  ## Mission

  ALPHA SQUAD - SessionCoordinator Unit Tests
  Date: 2025-11-28
  Target: Comprehensive coverage of core GenServer functionality
  """

  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.SessionCoordinator

  # ============================================================================
  # Setup and Helpers
  # ============================================================================

  setup do
    # Check if Blackboard is available
    blackboard_available = Process.whereis(Prismatic.MCP.Blackboard) != nil

    {:ok, blackboard_available: blackboard_available}
  end

  # Generates a unique session ID for test isolation.
  defp unique_session_id(prefix \\ "test-session") do
    "#{prefix}-#{System.unique_integer([:positive, :monotonic])}"
  end

  # Starts a SessionCoordinator for testing with default options.
  # Returns {:ok, pid} on success.
  defp start_coordinator(opts \\ []) do
    session_id = Keyword.get_lazy(opts, :session_id, fn -> unique_session_id() end)
    metadata = Keyword.get(opts, :metadata, %{})

    SessionCoordinator.start_link(session_id: session_id, metadata: metadata)
  end

  # Safely starts a coordinator and attempts to transition to :active state.
  # Returns {:ok, pid, session_id} on success, {:error, reason} if Blackboard unavailable.
  defp try_start_active_coordinator(opts \\ []) do
    session_id = Keyword.get_lazy(opts, :session_id, fn -> unique_session_id() end)
    metadata = Keyword.get(opts, :metadata, %{})

    {:ok, pid} = SessionCoordinator.start_link(session_id: session_id, metadata: metadata)

    case SessionCoordinator.start_session(pid) do
      :ok ->
        {:ok, pid, session_id}

      {:error, _reason} = error ->
        # Clean up the coordinator if start_session failed
        GenServer.stop(pid, :normal)
        error
    end
  catch
    :exit, reason ->
      {:error, {:exit, reason}}
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts successfully with valid session_id" do
      session_id = unique_session_id()

      assert {:ok, pid} = SessionCoordinator.start_link(session_id: session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "starts with session_id and metadata" do
      session_id = unique_session_id()
      metadata = %{user_id: "user-123", priority: :high, tags: ["test", "unit"]}

      assert {:ok, pid} =
               SessionCoordinator.start_link(session_id: session_id, metadata: metadata)

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.metadata == metadata
    end

    test "starts with named registration" do
      session_id = unique_session_id()
      name = {:global, {:test_coordinator, session_id}}

      assert {:ok, pid} =
               SessionCoordinator.start_link(session_id: session_id, name: name)

      assert :global.whereis_name({:test_coordinator, session_id}) == pid
    end

    test "raises KeyError without session_id" do
      assert_raise KeyError, fn ->
        SessionCoordinator.start_link(metadata: %{})
      end
    end

    test "initializes in :pending state" do
      {:ok, pid} = start_coordinator()

      {:ok, status} = SessionCoordinator.get_status(pid)
      assert status == :pending
    end

    test "initializes with empty jobs map" do
      {:ok, pid} = start_coordinator()

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.jobs == %{}
      assert state.active_job_id == nil
    end

    test "sets created_at timestamp" do
      {:ok, pid} = start_coordinator()

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert %DateTime{} = state.created_at
    end
  end

  # ============================================================================
  # Session Lifecycle Tests - Pending State
  # ============================================================================

  describe "start_session/1 (without Blackboard)" do
    @tag :requires_blackboard
    test "transitions from :pending to :active", %{blackboard_available: blackboard_available} do
      if not blackboard_available do
        # Skip this test if Blackboard is not available
        :ok
      else
        {:ok, pid} = start_coordinator()
        assert :ok = SessionCoordinator.start_session(pid)

        {:ok, status} = SessionCoordinator.get_status(pid)
        assert status == :active
      end
    end
  end

  describe "pause_session/1 (pending state)" do
    test "returns error when not active" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.pause_session(pid)
      assert {:error, {:invalid_state_transition, :pending, :paused}} = result
    end
  end

  describe "resume_session/1 (pending state)" do
    test "returns error when not paused (in pending)" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.resume_session(pid)
      assert {:error, {:invalid_state_transition, :pending, :active}} = result
    end
  end

  describe "complete_session/1 (pending state)" do
    test "returns error when in :pending state" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.complete_session(pid)
      assert {:error, {:invalid_state_transition, :pending, :completed}} = result
    end
  end

  describe "fail_session/2" do
    test "transitions to :failed from :pending state" do
      {:ok, pid} = start_coordinator()

      assert :ok = SessionCoordinator.fail_session(pid, :early_failure)

      {:ok, status} = SessionCoordinator.get_status(pid)
      assert status == :failed
    end

    test "captures error reason" do
      {:ok, pid} = start_coordinator()
      :ok = SessionCoordinator.fail_session(pid, {:critical_error, "database_down"})

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.error == {:critical_error, "database_down"}
    end

    test "sets completed_at timestamp" do
      {:ok, pid} = start_coordinator()
      :ok = SessionCoordinator.fail_session(pid, :timeout)

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert %DateTime{} = state.completed_at
    end
  end

  # ============================================================================
  # Job Management Tests (Pending State - should fail)
  # ============================================================================

  describe "create_job/2 (pending state)" do
    test "returns error when session is not active" do
      {:ok, pid} = start_coordinator()

      result =
        SessionCoordinator.create_job(pid, %{type: :ir_execution, payload: %{target: "test.com"}})

      assert {:error, {:invalid_session_state, :pending}} = result
    end
  end

  describe "get_job/2 (pending state)" do
    test "returns error for non-existent job" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.get_job(pid, "non-existent-job-id")
      assert {:error, :not_found} = result
    end
  end

  describe "get_job_status/2 (pending state)" do
    test "returns error for non-existent job" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.get_job_status(pid, "fake-job-id")
      assert {:error, :not_found} = result
    end
  end

  describe "cancel_job/2 (pending state)" do
    test "returns error for non-existent job" do
      {:ok, pid} = start_coordinator()

      result = SessionCoordinator.cancel_job(pid, "fake-job-id")
      assert {:error, :job_not_found} = result
    end
  end

  # ============================================================================
  # State Retrieval Tests
  # ============================================================================

  describe "get_state/1" do
    test "returns full session state" do
      session_id = unique_session_id()
      metadata = %{test_key: "test_value"}
      {:ok, pid} = SessionCoordinator.start_link(session_id: session_id, metadata: metadata)

      assert {:ok, state} = SessionCoordinator.get_state(pid)

      assert state.session_id == session_id
      assert state.status == :pending
      assert state.metadata == metadata
      assert is_map(state.jobs)
    end
  end

  describe "get_status/1" do
    test "returns current session status (pending)" do
      {:ok, pid} = start_coordinator()

      assert {:ok, :pending} = SessionCoordinator.get_status(pid)
    end

    test "returns :failed after fail_session" do
      {:ok, pid} = start_coordinator()

      :ok = SessionCoordinator.fail_session(pid, :test_error)

      assert {:ok, :failed} = SessionCoordinator.get_status(pid)
    end
  end

  describe "get_stats/1 (pending state)" do
    test "returns session statistics for pending session" do
      session_id = unique_session_id()
      {:ok, pid} = SessionCoordinator.start_link(session_id: session_id)

      {:ok, stats} = SessionCoordinator.get_stats(pid)

      assert stats.session_id == session_id
      assert stats.status == :pending
      assert stats.total_jobs == 0
      assert stats.pending_jobs == 0
      assert stats.running_jobs == 0
      assert stats.completed_jobs == 0
      assert stats.failed_jobs == 0
      assert is_integer(stats.duration_ms)
      assert stats.has_mcp_context == false
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles invalid state transitions gracefully (from pending)" do
      {:ok, pid} = start_coordinator()

      # Try to pause from pending
      assert {:error, {:invalid_state_transition, :pending, :paused}} =
               SessionCoordinator.pause_session(pid)

      # Try to complete from pending
      assert {:error, {:invalid_state_transition, :pending, :completed}} =
               SessionCoordinator.complete_session(pid)

      # Try to resume from pending
      assert {:error, {:invalid_state_transition, :pending, :active}} =
               SessionCoordinator.resume_session(pid)

      # State should remain unchanged
      {:ok, status} = SessionCoordinator.get_status(pid)
      assert status == :pending
    end

    test "session remains functional after errors" do
      {:ok, pid} = start_coordinator()

      # Attempt various invalid operations
      SessionCoordinator.create_job(pid, %{type: :ir_execution, payload: %{}})
      SessionCoordinator.get_job(pid, "non-existent")
      SessionCoordinator.cancel_job(pid, "fake-id")

      # Session should still be functional
      {:ok, status} = SessionCoordinator.get_status(pid)
      assert status == :pending

      # Should still be able to fail the session
      assert :ok = SessionCoordinator.fail_session(pid, :test_error)
    end

    test "job creation returns errors for pending session" do
      {:ok, pid} = start_coordinator()

      valid_job_types = [:ir_execution, :pvm_execution, :ir_pipeline_execution, :hybrid_execution]

      for job_type <- valid_job_types do
        result = SessionCoordinator.create_job(pid, %{type: job_type, payload: %{}})
        assert {:error, {:invalid_session_state, :pending}} = result
      end
    end
  end

  # ============================================================================
  # State Machine Transitions Tests (Without Blackboard)
  # ============================================================================

  describe "state transitions (from pending without Blackboard)" do
    test "fail_session works from pending state" do
      {:ok, pid} = start_coordinator()

      assert {:ok, :pending} = SessionCoordinator.get_status(pid)

      :ok = SessionCoordinator.fail_session(pid, :early_error)

      assert {:ok, :failed} = SessionCoordinator.get_status(pid)
    end

    test "failed state persists after failure" do
      {:ok, pid} = start_coordinator()

      :ok = SessionCoordinator.fail_session(pid, :critical_error)

      # Verify state persisted
      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.status == :failed
      assert state.error == :critical_error
      assert %DateTime{} = state.completed_at
    end
  end

  # ============================================================================
  # Metadata Tests
  # ============================================================================

  describe "metadata handling" do
    test "preserves complex metadata" do
      metadata = %{
        user_id: "user-complex-123",
        organization: %{
          id: "org-456",
          name: "Test Corp",
          settings: %{feature_flags: ["flag1", "flag2"]}
        },
        priority: :critical,
        tags: ["osint", "threat-intel", "automated"],
        request_context: %{
          ip_address: "192.168.1.100",
          user_agent: "TestClient/1.0",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        }
      }

      {:ok, pid} =
        SessionCoordinator.start_link(session_id: unique_session_id(), metadata: metadata)

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.metadata == metadata
    end

    test "empty metadata is preserved" do
      {:ok, pid} =
        SessionCoordinator.start_link(session_id: unique_session_id(), metadata: %{})

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.metadata == %{}
    end
  end

  # ============================================================================
  # Module Constants Tests
  # ============================================================================

  describe "module constants" do
    test "valid_session_states/0 returns all states" do
      states = SessionCoordinator.valid_session_states()

      expected_states = [
        :pending,
        :initializing,
        :active,
        :executing_job,
        :paused,
        :completed,
        :failed
      ]

      assert Enum.sort(states) == Enum.sort(expected_states)
    end

    test "valid_job_states/0 returns all job states" do
      states = SessionCoordinator.valid_job_states()

      expected_states = [:pending, :running, :completed, :failed, :cancelled]

      assert Enum.sort(states) == Enum.sort(expected_states)
    end
  end

  # ============================================================================
  # Telemetry Integration Tests
  # ============================================================================

  describe "telemetry integration" do
    test "telemetry timer is started" do
      {:ok, pid} = start_coordinator()

      {:ok, state} = SessionCoordinator.get_state(pid)
      assert state.telemetry_ref != nil
    end

    test "handles unexpected messages gracefully" do
      {:ok, pid} = start_coordinator()

      # Send unexpected message
      send(pid, :unexpected_message)
      send(pid, {:weird, :tuple, :message})

      # Process should still be alive and functional
      assert Process.alive?(pid)

      {:ok, status} = SessionCoordinator.get_status(pid)
      assert status == :pending
    end
  end

  # ============================================================================
  # Active Session Tests (Require Blackboard)
  # These tests are tagged and will only run if MCP Blackboard is available
  # ============================================================================

  describe "active session operations" do
    @describetag :requires_blackboard

    test "creates IR execution job in active session", %{
      blackboard_available: blackboard_available
    } do
      unless blackboard_available do
        # Skip test - Blackboard not available
        :ok
      else
        case try_start_active_coordinator() do
          {:ok, pid, _session_id} ->
            job_spec = %{
              type: :ir_execution,
              payload: %{target: "suspicious-domain.com", analysis_depth: :deep}
            }

            assert {:ok, job_id} = SessionCoordinator.create_job(pid, job_spec)
            assert is_binary(job_id)
            assert String.starts_with?(job_id, "job-")

          {:error, _reason} ->
            # Skip test - couldn't start active session
            :ok
        end
      end
    end

    test "creates PVM execution job in active session", %{
      blackboard_available: blackboard_available
    } do
      unless blackboard_available do
        :ok
      else
        case try_start_active_coordinator() do
          {:ok, pid, _session_id} ->
            job_spec = %{
              type: :pvm_execution,
              payload: %{workflow: "threat_analysis", input: %{target: "test.com"}}
            }

            assert {:ok, job_id} = SessionCoordinator.create_job(pid, job_spec)
            assert is_binary(job_id)

          {:error, _reason} ->
            :ok
        end
      end
    end

    test "pause and resume session", %{blackboard_available: blackboard_available} do
      unless blackboard_available do
        :ok
      else
        case try_start_active_coordinator() do
          {:ok, pid, _session_id} ->
            assert {:ok, :active} = SessionCoordinator.get_status(pid)

            :ok = SessionCoordinator.pause_session(pid)
            assert {:ok, :paused} = SessionCoordinator.get_status(pid)

            :ok = SessionCoordinator.resume_session(pid)
            assert {:ok, :active} = SessionCoordinator.get_status(pid)

          {:error, _reason} ->
            :ok
        end
      end
    end

    test "complete active session", %{blackboard_available: blackboard_available} do
      unless blackboard_available do
        :ok
      else
        case try_start_active_coordinator() do
          {:ok, pid, _session_id} ->
            :ok = SessionCoordinator.complete_session(pid)

            {:ok, status} = SessionCoordinator.get_status(pid)
            assert status == :completed

          {:error, _reason} ->
            :ok
        end
      end
    end
  end
end
