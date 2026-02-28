defmodule Prismatic.StackMode.CoverageCompletionTest do
  @moduledoc """
  Additional tests to ensure 100% coverage of StackMode modules.

  This test file targets specific uncovered lines identified by coverage analysis:
  - stack_mode.ex: format_stack/2 edge cases
  - frame_stack.ex: error handling paths
  - supervisor.ex: error paths and edge cases

  ## Enforcement: NO MERCY, NO DOUBTS
  ## Coverage Target: 100%
  """

  use ExUnit.Case, async: true

  alias Prismatic.StackMode
  alias Prismatic.StackMode.{Frame, FrameStack, Supervisor}

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    session_id = "coverage-test-#{System.unique_integer([:positive])}"

    on_exit(fn ->
      try do
        StackMode.stop_session(session_id)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end
    end)

    %{session_id: session_id}
  end

  # ============================================================================
  # StackMode API - Full Format Option
  # ============================================================================

  describe "StackMode.stack/2 with :full format" do
    test "returns full details for multiple frames", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "First query", "First response", assumptions: ["A1"])
      StackMode.push(session_id, "Second query", "Second response", decisions: ["D1"])

      {:ok, output} = StackMode.stack(session_id, format: :full)

      assert String.contains?(output, "Frame ID: 0")
      assert String.contains?(output, "Frame ID: 1")
      assert String.contains?(output, "First query")
      assert String.contains?(output, "Second query")
      assert String.contains?(output, "A1")
      assert String.contains?(output, "D1")
      assert String.contains?(output, "---")
    end

    test "returns full details for single frame", %{session_id: session_id} do
      StackMode.start_session(session_id)
      StackMode.push(session_id, "Only query", "Only response")

      {:ok, output} = StackMode.stack(session_id, format: :full)

      assert String.contains?(output, "Frame ID: 0")
      assert String.contains?(output, "Only query")
    end
  end

  # ============================================================================
  # FrameStack - Checkpoint Edge Cases
  # ============================================================================

  describe "FrameStack checkpoint edge cases" do
    test "checkpoint tag already exists on frame" do
      session_id = "cp-edge-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      FrameStack.push_frame(pid, "Q", "R")

      # First checkpoint
      {:ok, 0} = FrameStack.checkpoint(pid, "tag1")

      # Same tag again - should return :overwritten
      {:ok, 0, :overwritten} = FrameStack.checkpoint(pid, "tag1")

      GenServer.stop(pid)
    end

    test "checkpoint survives after partial pop" do
      session_id = "cp-survive-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "early")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      # Pop 2 frames, checkpoint at frame 0 should survive
      FrameStack.pop_frames(pid, 2)

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["early"] == 0

      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # Supervisor - Error Paths
  # ============================================================================

  describe "Supervisor error handling" do
    test "stop_frame_stack with non-existent session" do
      session_id = "nonexistent-#{System.unique_integer([:positive])}"
      assert {:error, :not_found} = Supervisor.stop_frame_stack(session_id)
    end

    test "handles already_started race condition" do
      session_id = "race-#{System.unique_integer([:positive])}"

      # Start first
      {:ok, pid1} = Supervisor.start_frame_stack(session_id)

      # Second start returns same pid (already_started handling)
      {:ok, pid2} = Supervisor.start_frame_stack(session_id)

      assert pid1 == pid2

      Supervisor.stop_frame_stack(session_id)
    end
  end

  # ============================================================================
  # Frame - Additional Edge Cases
  # ============================================================================

  describe "Frame additional coverage" do
    test "validate/1 with nil user_summary" do
      frame = %Frame{
        frame_id: 0,
        user_summary: nil,
        assistant_summary: "R",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_user_summary} = Frame.validate(frame)
    end

    test "validate/1 with nil assistant_summary" do
      frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: nil,
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_assistant_summary} = Frame.validate(frame)
    end

    test "validate/1 with non-list assumptions" do
      frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: "R",
        assumptions: "not a list",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_assumptions} = Frame.validate(frame)
    end

    test "validate/1 with non-list decisions" do
      frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: "R",
        decisions: "not a list",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_decisions} = Frame.validate(frame)
    end

    test "validate/1 with non-list bifurcation_markers" do
      frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: "R",
        bifurcation_markers: "not a list",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_bifurcation_markers} = Frame.validate(frame)
    end

    test "validate/1 with non-list checkpoint_tags" do
      frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: "R",
        checkpoint_tags: "not a list",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_checkpoint_tags} = Frame.validate(frame)
    end

    test "full_details/1 with all fields populated" do
      {:ok, frame} =
        Frame.new(0, "User query here", "Assistant response here",
          assumptions: ["Assumption 1", "Assumption 2"],
          decisions: ["Decision 1"],
          bifurcation_markers: ["BIFURCATION: choice"]
        )

      {:ok, tagged} = Frame.add_checkpoint_tag(frame, "checkpoint-1")

      details = Frame.full_details(tagged)

      assert String.contains?(details, "Frame ID: 0")
      assert String.contains?(details, "User query here")
      assert String.contains?(details, "Assistant response here")
      assert String.contains?(details, "Assumption 1")
      assert String.contains?(details, "Assumption 2")
      assert String.contains?(details, "Decision 1")
      assert String.contains?(details, "BIFURCATION: choice")
      assert String.contains?(details, "checkpoint-1")
    end
  end

  # ============================================================================
  # StackMode API - Error Paths
  # ============================================================================

  describe "StackMode API error paths" do
    test "fork with session_not_found" do
      session_id = "fork-error-#{System.unique_integer([:positive])}"
      # Don't start session
      assert {:error, :session_not_found} = StackMode.fork(session_id, 0)
    end

    test "checkpoint with session_not_found" do
      session_id = "cp-error-#{System.unique_integer([:positive])}"
      assert {:error, :session_not_found} = StackMode.checkpoint(session_id, "test")
    end

    test "goto with session_not_found" do
      session_id = "goto-error-#{System.unique_integer([:positive])}"
      assert {:error, :session_not_found} = StackMode.goto(session_id, "test")
    end

    test "size with session_not_found" do
      session_id = "size-error-#{System.unique_integer([:positive])}"
      assert {:error, :session_not_found} = StackMode.size(session_id)
    end

    test "checkpoints with session_not_found" do
      session_id = "cps-error-#{System.unique_integer([:positive])}"
      assert {:error, :session_not_found} = StackMode.checkpoints(session_id)
    end

    test "top with session_not_found" do
      session_id = "top-error-#{System.unique_integer([:positive])}"
      assert {:error, :session_not_found} = StackMode.top(session_id)
    end
  end

  # ============================================================================
  # FrameStack - Termination
  # ============================================================================

  describe "FrameStack termination" do
    test "terminate callback is invoked on stop" do
      session_id = "terminate-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      # Add some state
      FrameStack.push_frame(pid, "Q", "R")

      # Stop should invoke terminate/2
      GenServer.stop(pid, :normal)

      refute Process.alive?(pid)
    end

    test "terminate callback handles shutdown" do
      session_id = "shutdown-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      # Trap exits to prevent test process from being killed
      Process.flag(:trap_exit, true)

      # Stop with shutdown reason
      GenServer.stop(pid, :shutdown)

      # Wait for exit signal
      assert_receive {:EXIT, ^pid, :shutdown}, 1000

      refute Process.alive?(pid)
    end
  end

  # ============================================================================
  # Property Test Generators - Coverage
  # ============================================================================

  describe "comprehensive state transitions" do
    test "complex workflow: push -> checkpoint -> pop -> goto -> fork" do
      session_id = "complex-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      # Push initial frames
      {:ok, f0} = FrameStack.push_frame(pid, "Q0", "R0")
      {:ok, _f1} = FrameStack.push_frame(pid, "Q1", "R1")

      # Checkpoint at frame 1
      {:ok, 1} = FrameStack.checkpoint(pid, "cp1")

      # Push more frames
      {:ok, _f2} = FrameStack.push_frame(pid, "Q2", "R2")
      {:ok, _f3} = FrameStack.push_frame(pid, "Q3", "R3")

      # Pop 1 frame
      {:ok, 2} = FrameStack.pop_frames(pid, 1)
      assert {:ok, 3} = FrameStack.stack_size(pid)

      # Goto checkpoint
      {:ok, 1} = FrameStack.goto_checkpoint(pid, "cp1")
      assert {:ok, 2} = FrameStack.stack_size(pid)

      # Push new frames after goto
      {:ok, _f4} = FrameStack.push_frame(pid, "Q4-new", "R4-new")

      # Fork from frame 0
      {:ok, 0} = FrameStack.fork_from(pid, 0)
      assert {:ok, 1} = FrameStack.stack_size(pid)

      # Verify final state
      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 1
      assert hd(frames).frame_id == f0.frame_id

      GenServer.stop(pid)
    end
  end
end
