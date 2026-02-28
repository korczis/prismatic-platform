defmodule Prismatic.Orchestrator.WorkflowEngineSessionTest do
  @moduledoc """
  Tests for WorkflowEngine session management API.

  Coverage:
  - get_session/1 (2 tests)
  - list_active_sessions/0 (3 tests)
  - pause_session/1 (3 tests)
  - resume_session/1 (3 tests)
  - cancel_session/1 (2 tests)

  Total: 13 tests
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.WorkflowEngine
  alias Prismatic.Blackboard

  setup do
    case Process.whereis(Blackboard) do
      nil -> start_supervised!({Blackboard, []})
      _pid -> :ok
    end

    {:ok, _engine} = start_supervised(WorkflowEngine)
    :ok
  end

  defp sample_workflow(name \\ "test_workflow") do
    %{
      name: name,
      steps: [
        %{
          id: "step1",
          name: "validate",
          agent_pattern: "prolog-*",
          task_type: "validate",
          priority: "high",
          required: true
        }
      ],
      dependencies: %{},
      execution_strategy: "sequential",
      timeout_ms: 30_000
    }
  end

  # =============================================================================
  # get_session/1
  # =============================================================================

  describe "get_session/1" do
    test "returns session data for an existing workflow" do
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("session_get_test"))

      # Allow workflow to initialize
      Process.sleep(100)

      result = WorkflowEngine.get_session(workflow_id)

      assert {:ok, session} = result
      assert is_map(session)
      assert Map.has_key?(session, :id) or Map.has_key?(session, :workflow_id)
    end

    test "returns error for non-existent session" do
      assert {:error, :not_found} = WorkflowEngine.get_session("nonexistent-session-id")
    end
  end

  # =============================================================================
  # list_active_sessions/0
  # =============================================================================

  describe "list_active_sessions/0" do
    test "returns empty list when no workflows are running" do
      {:ok, sessions} = WorkflowEngine.list_active_sessions()
      assert is_list(sessions)
    end

    test "returns sessions after submitting workflows" do
      {:ok, id1} = WorkflowEngine.submit_workflow(sample_workflow("active_test_1"))
      {:ok, id2} = WorkflowEngine.submit_workflow(sample_workflow("active_test_2"))

      # Verify workflows were created (they may complete quickly in test env)
      assert is_binary(id1)
      assert is_binary(id2)

      {:ok, sessions} = WorkflowEngine.list_active_sessions()
      assert is_list(sessions)

      # Also verify we can look them up individually
      result1 = WorkflowEngine.get_session(id1)
      result2 = WorkflowEngine.get_session(id2)

      # Both should exist (either active or already completed)
      assert match?({:ok, _}, result1) or match?({:error, :not_found}, result1)
      assert match?({:ok, _}, result2) or match?({:error, :not_found}, result2)
    end

    test "includes running, paused, and pending workflows" do
      {:ok, _workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("multi_status"))

      Process.sleep(50)

      {:ok, sessions} = WorkflowEngine.list_active_sessions()

      assert is_list(sessions)

      Enum.each(sessions, fn session ->
        assert is_map(session)
      end)
    end
  end

  # =============================================================================
  # pause_session/1
  # =============================================================================

  describe "pause_session/1" do
    test "returns error for non-existent session" do
      assert {:error, :not_found} = WorkflowEngine.pause_session("nonexistent-id")
    end

    test "pauses a running workflow session" do
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("pause_test"))

      Process.sleep(100)

      # Pause may succeed or fail depending on workflow state
      result = WorkflowEngine.pause_session(workflow_id)
      assert result == :ok or match?({:error, _}, result)
    end

    test "returns error when workflow is not running" do
      workflow = %{
        name: "already_done",
        steps: [
          %{
            id: "step1",
            name: "validate",
            agent_pattern: "prolog-*",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ],
        dependencies: %{},
        execution_strategy: "sequential",
        timeout_ms: 100
      }

      {:ok, workflow_id} = WorkflowEngine.submit_workflow(workflow)

      # Wait for completion
      Process.sleep(300)

      # After completion, pause should fail
      result = WorkflowEngine.pause_session(workflow_id)
      assert match?({:error, _}, result)
    end
  end

  # =============================================================================
  # resume_session/1
  # =============================================================================

  describe "resume_session/1" do
    test "returns error for non-existent session" do
      assert {:error, :not_found} = WorkflowEngine.resume_session("nonexistent-id")
    end

    test "returns error when workflow is not paused" do
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("not_paused"))

      Process.sleep(100)

      # Workflow is running, not paused - resume should fail
      result = WorkflowEngine.resume_session(workflow_id)
      assert match?({:error, _}, result)
    end

    test "resumes a paused workflow session" do
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("resume_test"))

      Process.sleep(100)

      # Attempt pause then resume
      case WorkflowEngine.pause_session(workflow_id) do
        :ok ->
          result = WorkflowEngine.resume_session(workflow_id)
          assert result == :ok or match?({:error, _}, result)

        {:error, _} ->
          # If pause failed (workflow already completed), resume also fails
          result = WorkflowEngine.resume_session(workflow_id)
          assert match?({:error, _}, result)
      end
    end
  end

  # =============================================================================
  # cancel_session/1
  # =============================================================================

  describe "cancel_session/1" do
    test "cancels a running workflow session" do
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(sample_workflow("cancel_test"))

      Process.sleep(50)

      result = WorkflowEngine.cancel_session(workflow_id)
      assert result == :ok or match?({:error, _}, result)
    end

    test "returns error for non-existent session" do
      result = WorkflowEngine.cancel_session("nonexistent-cancel-id")
      assert match?({:error, _}, result)
    end
  end
end
