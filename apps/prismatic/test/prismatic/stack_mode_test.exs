defmodule Prismatic.StackModeTest do
  @moduledoc """
  Integration tests for the high-level Prismatic.StackMode API.

  Tests the unified API that wraps FrameStack operations and
  provides session management through the Supervisor.

  ## Test Coverage Target: 100%
  """

  use ExUnit.Case, async: true

  alias Prismatic.StackMode
  alias Prismatic.StackMode.Frame

  # ============================================================================
  # Setup - Ensure Registry and Supervisor are running
  # ============================================================================

  setup do
    # Generate unique session for each test
    session_id = "integration-test-#{System.unique_integer([:positive])}"

    on_exit(fn ->
      # Cleanup - try to stop the session if it exists
      StackMode.stop_session(session_id)
    end)

    %{session_id: session_id}
  end

  # ============================================================================
  # Session Management
  # ============================================================================

  describe "session management" do
    test "start_session creates new session", %{session_id: session_id} do
      assert {:ok, pid} = StackMode.start_session(session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "start_session returns existing session pid", %{session_id: session_id} do
      {:ok, pid1} = StackMode.start_session(session_id)
      {:ok, pid2} = StackMode.start_session(session_id)
      assert pid1 == pid2
    end

    test "stop_session terminates session", %{session_id: session_id} do
      {:ok, pid} = StackMode.start_session(session_id)
      assert Process.alive?(pid)

      assert :ok = StackMode.stop_session(session_id)
      refute Process.alive?(pid)
    end

    test "stop_session returns error for non-existent session", %{session_id: session_id} do
      assert {:error, :not_found} = StackMode.stop_session(session_id)
    end

    test "ensure_session creates if not exists", %{session_id: session_id} do
      refute StackMode.session_exists?(session_id)

      {:ok, pid} = StackMode.ensure_session(session_id)
      assert is_pid(pid)
      assert StackMode.session_exists?(session_id)
    end

    test "ensure_session returns existing if exists", %{session_id: session_id} do
      {:ok, pid1} = StackMode.start_session(session_id)
      {:ok, pid2} = StackMode.ensure_session(session_id)
      assert pid1 == pid2
    end

    test "session_exists? returns false for new session", %{session_id: session_id} do
      refute StackMode.session_exists?(session_id)
    end

    test "session_exists? returns true after start", %{session_id: session_id} do
      StackMode.start_session(session_id)
      assert StackMode.session_exists?(session_id)
    end

    test "list_sessions returns active sessions" do
      session1 = "list-test-1-#{System.unique_integer([:positive])}"
      session2 = "list-test-2-#{System.unique_integer([:positive])}"

      StackMode.start_session(session1)
      StackMode.start_session(session2)

      sessions = StackMode.list_sessions()

      assert session1 in sessions
      assert session2 in sessions

      StackMode.stop_session(session1)
      StackMode.stop_session(session2)
    end
  end

  # ============================================================================
  # push/4 - Creating Frames
  # ============================================================================

  describe "push/4" do
    test "creates frame in session", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:ok, frame} = StackMode.push(session_id, "User asked", "Assistant replied")

      assert %Frame{} = frame
      assert frame.frame_id == 0
      assert frame.user_summary == "User asked"
      assert frame.assistant_summary == "Assistant replied"
    end

    test "auto-creates session if not exists", %{session_id: session_id} do
      # Don't start session first
      refute StackMode.session_exists?(session_id)

      {:ok, frame} = StackMode.push(session_id, "Query", "Response")

      assert frame.frame_id == 0
      assert StackMode.session_exists?(session_id)
    end

    test "accepts optional metadata", %{session_id: session_id} do
      StackMode.start_session(session_id)

      opts = [
        assumptions: ["Assumption 1"],
        decisions: ["Decision 1"],
        bifurcation_markers: ["BIFURCATION: test"]
      ]

      {:ok, frame} = StackMode.push(session_id, "Q", "R", opts)

      assert frame.assumptions == ["Assumption 1"]
      assert frame.decisions == ["Decision 1"]
      assert frame.bifurcation_markers == ["BIFURCATION: test"]
    end

    test "returns error for invalid parameters", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:error, :invalid_user_summary} = StackMode.push(session_id, "", "R")
      assert {:error, :invalid_assistant_summary} = StackMode.push(session_id, "Q", "")
    end
  end

  # ============================================================================
  # stack/2 - /stack Command
  # ============================================================================

  describe "stack/2 (/stack command)" do
    test "returns formatted empty stack", %{session_id: session_id} do
      StackMode.start_session(session_id)

      {:ok, output} = StackMode.stack(session_id)

      assert output == "Active Stack (empty)"
    end

    test "returns formatted stack with frames", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "First query", "First response")
      StackMode.push(session_id, "Second query", "Second response")

      {:ok, output} = StackMode.stack(session_id)

      assert String.contains?(output, "Active Stack (2 frames)")
      assert String.contains?(output, "Frame 0: First query")
      assert String.contains?(output, "Frame 1: Second query")
    end

    test "returns error for non-existent session", %{session_id: session_id} do
      assert {:error, :session_not_found} = StackMode.stack(session_id)
    end
  end

  # ============================================================================
  # frame/2 - /frame N Command
  # ============================================================================

  describe "frame/2 (/frame N command)" do
    test "returns full frame details", %{session_id: session_id} do
      StackMode.start_session(session_id)

      StackMode.push(session_id, "User query", "Detailed response",
        assumptions: ["A1", "A2"],
        decisions: ["D1"]
      )

      {:ok, output} = StackMode.frame(session_id, 0)

      assert String.contains?(output, "Frame ID: 0")
      assert String.contains?(output, "User query")
      assert String.contains?(output, "Detailed response")
      assert String.contains?(output, "A1")
      assert String.contains?(output, "D1")
    end

    test "returns error for non-existent frame", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:error, :frame_not_found} = StackMode.frame(session_id, 0)
      assert {:error, :frame_not_found} = StackMode.frame(session_id, 999)
    end

    test "returns error for non-existent session", %{session_id: session_id} do
      assert {:error, :session_not_found} = StackMode.frame(session_id, 0)
    end
  end

  # ============================================================================
  # pop/2 - /pop N Command
  # ============================================================================

  describe "pop/2 (/pop N command)" do
    test "pops frames and returns confirmation", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.push(session_id, "Q1", "R1")
      StackMode.push(session_id, "Q2", "R2")

      assert {:ok, 1, message} = StackMode.pop(session_id, 1)

      assert message =~ "Popped 1 frame"
      assert message =~ "Frame 1"
    end

    test "returns message for empty stack after pop", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")

      assert {:ok, -1, message} = StackMode.pop(session_id, 1)

      assert message =~ "empty"
    end

    test "returns error for invalid count", %{session_id: session_id} do
      assert {:error, :invalid_count} = StackMode.pop(session_id, 0)
      assert {:error, :invalid_count} = StackMode.pop(session_id, -1)
    end

    test "returns error for non-existent session", %{session_id: session_id} do
      assert {:error, :session_not_found} = StackMode.pop(session_id, 1)
    end
  end

  # ============================================================================
  # fork/2 - /fork N Command
  # ============================================================================

  describe "fork/2 (/fork N command)" do
    test "forks from specified frame", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.push(session_id, "Q1", "R1")
      StackMode.push(session_id, "Q2", "R2")

      assert {:ok, 1, message} = StackMode.fork(session_id, 1)

      assert message =~ "Forked from Frame 1"
      assert {:ok, 2} = StackMode.size(session_id)
    end

    test "returns error for non-existent frame", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:error, :frame_not_found} = StackMode.fork(session_id, 0)
    end

    test "returns error for invalid frame_id", %{session_id: session_id} do
      assert {:error, :invalid_frame_id} = StackMode.fork(session_id, -1)
    end
  end

  # ============================================================================
  # checkpoint/2 - /checkpoint Command
  # ============================================================================

  describe "checkpoint/2 (/checkpoint command)" do
    test "creates checkpoint at current frame", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.push(session_id, "Q1", "R1")

      assert {:ok, 1, message} = StackMode.checkpoint(session_id, "milestone")

      assert message =~ "Checkpoint 'milestone' saved at Frame 1"
    end

    test "overwrites existing checkpoint", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.checkpoint(session_id, "reused")
      StackMode.push(session_id, "Q1", "R1")

      assert {:ok, 1, message} = StackMode.checkpoint(session_id, "reused")

      assert message =~ "overwritten"
    end

    test "returns error for empty stack", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:error, :empty_stack} = StackMode.checkpoint(session_id, "test")
    end

    test "returns error for invalid name", %{session_id: session_id} do
      assert {:error, :invalid_name} = StackMode.checkpoint(session_id, "")
    end
  end

  # ============================================================================
  # goto/2 - /goto Command
  # ============================================================================

  describe "goto/2 (/goto command)" do
    test "restores to checkpoint", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.push(session_id, "Q1", "R1")
      StackMode.checkpoint(session_id, "safe")
      StackMode.push(session_id, "Q2", "R2")
      StackMode.push(session_id, "Q3", "R3")

      assert {:ok, 1, message} = StackMode.goto(session_id, "safe")

      assert message =~ "Restored to checkpoint 'safe'"
      assert {:ok, 2} = StackMode.size(session_id)
    end

    test "returns error for non-existent checkpoint", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")

      assert {:error, :checkpoint_not_found} = StackMode.goto(session_id, "nonexistent")
    end

    test "returns error for invalid name", %{session_id: session_id} do
      assert {:error, :invalid_name} = StackMode.goto(session_id, "")
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  describe "utility functions" do
    test "size/1 returns stack size", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:ok, 0} = StackMode.size(session_id)

      StackMode.push(session_id, "Q", "R")
      assert {:ok, 1} = StackMode.size(session_id)
    end

    test "checkpoints/1 returns all checkpoints", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Q0", "R0")
      StackMode.checkpoint(session_id, "cp1")
      StackMode.push(session_id, "Q1", "R1")
      StackMode.checkpoint(session_id, "cp2")

      assert {:ok, checkpoints} = StackMode.checkpoints(session_id)

      assert checkpoints == %{"cp1" => 0, "cp2" => 1}
    end

    test "top/1 returns top frame", %{session_id: session_id} do
      StackMode.start_session(session_id)

      assert {:ok, nil} = StackMode.top(session_id)

      StackMode.push(session_id, "Query", "Response")
      {:ok, frame} = StackMode.top(session_id)

      assert frame.frame_id == 0
      assert frame.user_summary == "Query"
    end
  end

  # ============================================================================
  # Integration: Complete Workflow
  # ============================================================================

  describe "complete workflow integration" do
    test "full conversation with checkpoints and restoration", %{session_id: session_id} do
      # Start session
      {:ok, _} = StackMode.start_session(session_id)

      # Build conversation
      {:ok, _} =
        StackMode.push(session_id, "Initial question about architecture", "Explained MVC pattern")

      {:ok, _} = StackMode.push(session_id, "Follow-up about models", "Detailed model structure")

      # Create checkpoint before risky exploration
      {:ok, 1, _} = StackMode.checkpoint(session_id, "before-experiment")

      # Explore risky path
      {:ok, _} =
        StackMode.push(session_id, "What about microservices?", "Explained microservices",
          bifurcation_markers: ["BIFURCATION: architecture-choice"]
        )

      {:ok, _} =
        StackMode.push(session_id, "Let's go with microservices", "Started microservices design")

      {:ok, _} = StackMode.push(session_id, "This is getting complex", "Added more complexity")

      # Check we have 5 frames
      assert {:ok, 5} = StackMode.size(session_id)

      # Realize microservices was wrong path - restore
      {:ok, 1, _} = StackMode.goto(session_id, "before-experiment")

      # Verify restoration
      assert {:ok, 2} = StackMode.size(session_id)
      assert {:error, :frame_not_found} = StackMode.frame(session_id, 2)

      # Continue with better path
      {:ok, frame} =
        StackMode.push(session_id, "Let's stick with monolith", "Good choice for this scale",
          decisions: ["Use modular monolith architecture"]
        )

      # New frame gets next ID (state.next_frame_id continues from before)
      assert frame.frame_id >= 2

      # Final state check
      {:ok, output} = StackMode.stack(session_id)
      assert String.contains?(output, "3 frames")
    end

    test "multiple branches via fork", %{session_id: session_id} do
      {:ok, _} = StackMode.start_session(session_id)

      # Build foundation
      {:ok, _} = StackMode.push(session_id, "Project requirements", "Understood requirements")
      {:ok, _} = StackMode.push(session_id, "Tech stack decision point", "Listed options")

      # Explore Path A
      {:ok, _} = StackMode.push(session_id, "Try React", "React implementation started")
      {:ok, _} = StackMode.push(session_id, "React complexity issues", "Found problems")

      # Fork back to decision point
      {:ok, 1, _} = StackMode.fork(session_id, 1)

      # Explore Path B
      {:ok, _} = StackMode.push(session_id, "Try Vue instead", "Vue implementation started")
      {:ok, _} = StackMode.push(session_id, "Vue works well", "Success with Vue")

      # Final state: foundation + Vue path
      assert {:ok, 4} = StackMode.size(session_id)

      {:ok, output} = StackMode.stack(session_id)
      assert String.contains?(output, "Vue")
      refute String.contains?(output, "React")
    end
  end
end
