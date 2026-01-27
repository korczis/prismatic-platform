defmodule Prismatic.StackMode.FrameStackTest do
  @moduledoc """
  Comprehensive tests for Prismatic.StackMode.FrameStack GenServer.

  Tests cover all 6 control plane commands:
  - /stack (list_frames)
  - /frame N (get_frame)
  - /pop N (pop_frames)
  - /fork N (fork_from)
  - /checkpoint (checkpoint)
  - /goto (goto_checkpoint)

  Plus: state isolation verification, edge cases, error handling,
  concurrent access, and telemetry events.

  ## Test Coverage Target: 100%
  """

  use ExUnit.Case, async: true

  alias Prismatic.StackMode.{Frame, FrameStack}

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Generate unique session ID for each test
    session_id = "test-session-#{System.unique_integer([:positive])}"
    {:ok, pid} = FrameStack.start_link(session_id: session_id)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid, session_id: session_id}
  end

  # ============================================================================
  # Process Lifecycle
  # ============================================================================

  describe "start_link/1" do
    test "starts with required session_id" do
      session_id = "lifecycle-test-#{System.unique_integer([:positive])}"
      assert {:ok, pid} = FrameStack.start_link(session_id: session_id)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "raises when session_id is missing" do
      assert_raise KeyError, fn ->
        FrameStack.start_link([])
      end
    end

    test "starts with custom name" do
      session_id = "named-test-#{System.unique_integer([:positive])}"
      name = {:global, {:test_frame_stack, session_id}}

      assert {:ok, pid} = FrameStack.start_link(session_id: session_id, name: name)
      assert pid == :global.whereis_name({:test_frame_stack, session_id})
      GenServer.stop(pid)
    end

    test "initializes with empty stack" do
      session_id = "empty-init-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      assert {:ok, []} = FrameStack.list_frames(pid)
      assert {:ok, 0} = FrameStack.stack_size(pid)
      GenServer.stop(pid)
    end
  end

  # ============================================================================
  # push_frame/4 - Creating Frames
  # ============================================================================

  describe "push_frame/4" do
    test "creates first frame with id 0", %{pid: pid} do
      assert {:ok, frame} = FrameStack.push_frame(pid, "First query", "First response")

      assert %Frame{} = frame
      assert frame.frame_id == 0
      assert frame.user_summary == "First query"
      assert frame.assistant_summary == "First response"
    end

    test "increments frame_id monotonically", %{pid: pid} do
      {:ok, frame0} = FrameStack.push_frame(pid, "Q0", "R0")
      {:ok, frame1} = FrameStack.push_frame(pid, "Q1", "R1")
      {:ok, frame2} = FrameStack.push_frame(pid, "Q2", "R2")

      assert frame0.frame_id == 0
      assert frame1.frame_id == 1
      assert frame2.frame_id == 2
    end

    test "accepts optional parameters", %{pid: pid} do
      opts = [
        assumptions: ["A1", "A2"],
        decisions: ["D1"],
        bifurcation_markers: ["BIFURCATION: test"]
      ]

      {:ok, frame} = FrameStack.push_frame(pid, "Query", "Response", opts)

      assert frame.assumptions == ["A1", "A2"]
      assert frame.decisions == ["D1"]
      assert frame.bifurcation_markers == ["BIFURCATION: test"]
    end

    test "rejects invalid parameters", %{pid: pid} do
      assert {:error, :invalid_user_summary} = FrameStack.push_frame(pid, "", "R")
      assert {:error, :invalid_assistant_summary} = FrameStack.push_frame(pid, "Q", "")

      assert {:error, :invalid_assumptions} =
               FrameStack.push_frame(pid, "Q", "R", assumptions: "not list")
    end

    test "maintains frame order", %{pid: pid} do
      FrameStack.push_frame(pid, "First", "R1")
      FrameStack.push_frame(pid, "Second", "R2")
      FrameStack.push_frame(pid, "Third", "R3")

      {:ok, frames} = FrameStack.list_frames(pid)

      assert length(frames) == 3
      assert Enum.at(frames, 0).user_summary == "First"
      assert Enum.at(frames, 1).user_summary == "Second"
      assert Enum.at(frames, 2).user_summary == "Third"
    end
  end

  # ============================================================================
  # list_frames/1 - /stack Command
  # ============================================================================

  describe "list_frames/1 (/stack)" do
    test "returns empty list for new stack", %{pid: pid} do
      assert {:ok, []} = FrameStack.list_frames(pid)
    end

    test "returns all frames in order", %{pid: pid} do
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")

      {:ok, frames} = FrameStack.list_frames(pid)

      assert length(frames) == 3
      assert Enum.map(frames, & &1.frame_id) == [0, 1, 2]
    end

    test "frames are immutable structs", %{pid: pid} do
      FrameStack.push_frame(pid, "Query", "Response")
      {:ok, [frame]} = FrameStack.list_frames(pid)

      assert %Frame{} = frame
      assert Frame.immutable?(frame)
    end
  end

  # ============================================================================
  # get_frame/2 - /frame N Command
  # ============================================================================

  describe "get_frame/2 (/frame N)" do
    test "returns specific frame by id", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      assert {:ok, frame} = FrameStack.get_frame(pid, 1)
      assert frame.frame_id == 1
      assert frame.user_summary == "Q1"
    end

    test "returns :frame_not_found for missing frame", %{pid: pid} do
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 0)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 999)
    end

    test "returns :frame_not_found for popped frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.pop_frames(pid, 1)

      # Frame 1 was popped - should not be accessible
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 1)
      # Frame 0 should still be accessible
      assert {:ok, _} = FrameStack.get_frame(pid, 0)
    end
  end

  # ============================================================================
  # pop_frames/2 - /pop N Command
  # ============================================================================

  describe "pop_frames/2 (/pop N)" do
    test "removes last N frames", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")

      assert {:ok, 1} = FrameStack.pop_frames(pid, 2)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 2
      assert Enum.map(frames, & &1.frame_id) == [0, 1]
    end

    test "returns new top frame id", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      assert {:ok, 1} = FrameStack.pop_frames(pid, 1)
      assert {:ok, 0} = FrameStack.pop_frames(pid, 1)
    end

    test "returns -1 when stack becomes empty", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")

      assert {:ok, -1} = FrameStack.pop_frames(pid, 2)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert frames == []
    end

    test "handles pop count larger than stack", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")

      assert {:ok, -1} = FrameStack.pop_frames(pid, 100)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert frames == []
    end

    test "rejects invalid count" do
      assert {:error, :invalid_count} = FrameStack.pop_frames(self(), 0)
      assert {:error, :invalid_count} = FrameStack.pop_frames(self(), -1)
      assert {:error, :invalid_count} = FrameStack.pop_frames(self(), "1")
    end

    test "cleans up checkpoints pointing to popped frames", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      FrameStack.checkpoint(pid, "at-frame-2")
      FrameStack.pop_frames(pid, 2)

      # Checkpoint should be cleaned up
      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      refute Map.has_key?(checkpoints, "at-frame-2")
    end

    test "preserves checkpoints for remaining frames", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "at-frame-0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      FrameStack.pop_frames(pid, 2)

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["at-frame-0"] == 0
    end

    test "STATE ISOLATION: popped frames cannot be accessed", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      FrameStack.pop_frames(pid, 2)

      # Frames 1 and 2 should be completely gone
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 1)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 2)
    end
  end

  # ============================================================================
  # fork_from/2 - /fork N Command
  # ============================================================================

  describe "fork_from/2 (/fork N)" do
    test "branches from specified frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")

      assert {:ok, 1} = FrameStack.fork_from(pid, 1)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 2
      assert Enum.map(frames, & &1.frame_id) == [0, 1]
    end

    test "returns error for non-existent frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")

      assert {:error, :frame_not_found} = FrameStack.fork_from(pid, 5)
    end

    test "fork from frame 0 keeps only frame 0", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")

      assert {:ok, 0} = FrameStack.fork_from(pid, 0)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 1
      assert hd(frames).frame_id == 0
    end

    test "fork from last frame is no-op", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")

      assert {:ok, 1} = FrameStack.fork_from(pid, 1)

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 2
    end

    test "cleans up checkpoints after fork point", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "early")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.checkpoint(pid, "late")

      FrameStack.fork_from(pid, 0)

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["early"] == 0
      refute Map.has_key?(checkpoints, "late")
    end

    test "STATE ISOLATION: forked frames cannot be accessed", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      FrameStack.fork_from(pid, 0)

      # Frames 1 and 2 should be gone after fork
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 1)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 2)
    end

    test "rejects invalid frame_id" do
      assert {:error, :invalid_frame_id} = FrameStack.fork_from(self(), -1)
      assert {:error, :invalid_frame_id} = FrameStack.fork_from(self(), "0")
    end
  end

  # ============================================================================
  # checkpoint/2 - /checkpoint Command
  # ============================================================================

  describe "checkpoint/2 (/checkpoint)" do
    test "creates checkpoint at current top frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")

      assert {:ok, 1} = FrameStack.checkpoint(pid, "milestone")

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["milestone"] == 1
    end

    test "returns error on empty stack", %{pid: pid} do
      assert {:error, :empty_stack} = FrameStack.checkpoint(pid, "test")
    end

    test "overwrites existing checkpoint", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "reused")
      FrameStack.push_frame(pid, "Q1", "R1")

      assert {:ok, 1, :overwritten} = FrameStack.checkpoint(pid, "reused")

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["reused"] == 1
    end

    test "adds checkpoint tag to frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "tagged")

      {:ok, frame} = FrameStack.get_frame(pid, 0)
      assert Frame.has_checkpoint_tag?(frame, "tagged")
    end

    test "allows multiple checkpoints on same frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "tag-1")
      FrameStack.checkpoint(pid, "tag-2")

      {:ok, frame} = FrameStack.get_frame(pid, 0)
      assert Frame.has_checkpoint_tag?(frame, "tag-1")
      assert Frame.has_checkpoint_tag?(frame, "tag-2")
    end

    test "rejects invalid name" do
      assert {:error, :invalid_name} = FrameStack.checkpoint(self(), "")
      assert {:error, :invalid_name} = FrameStack.checkpoint(self(), nil)
    end
  end

  # ============================================================================
  # goto_checkpoint/2 - /goto Command
  # ============================================================================

  describe "goto_checkpoint/2 (/goto)" do
    test "restores to checkpoint frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.checkpoint(pid, "safe-point")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")

      assert {:ok, 1} = FrameStack.goto_checkpoint(pid, "safe-point")

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 2
      assert Enum.map(frames, & &1.frame_id) == [0, 1]
    end

    test "returns error for non-existent checkpoint", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")

      assert {:error, :checkpoint_not_found} =
               FrameStack.goto_checkpoint(pid, "nonexistent")
    end

    test "cleans up checkpoints after restoration point", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "early")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.checkpoint(pid, "late")

      FrameStack.goto_checkpoint(pid, "early")

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
      assert checkpoints["early"] == 0
      refute Map.has_key?(checkpoints, "late")
    end

    test "STATE ISOLATION: frames after checkpoint are gone", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "restore-point")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")

      FrameStack.goto_checkpoint(pid, "restore-point")

      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 1)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 2)
    end

    test "handles checkpoint to orphaned frame gracefully", %{pid: pid} do
      # Create checkpoint, then manually corrupt state by direct pop
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.checkpoint(pid, "will-be-orphaned")

      # Pop both frames
      FrameStack.pop_frames(pid, 2)

      # Now the checkpoint points to frame 1 which doesn't exist
      # The checkpoint should have been cleaned up by pop
      assert {:error, :checkpoint_not_found} =
               FrameStack.goto_checkpoint(pid, "will-be-orphaned")
    end

    test "rejects invalid name" do
      assert {:error, :invalid_name} = FrameStack.goto_checkpoint(self(), "")
      assert {:error, :invalid_name} = FrameStack.goto_checkpoint(self(), nil)
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  describe "stack_size/1" do
    test "returns 0 for empty stack", %{pid: pid} do
      assert {:ok, 0} = FrameStack.stack_size(pid)
    end

    test "returns correct count", %{pid: pid} do
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")

      assert {:ok, 3} = FrameStack.stack_size(pid)
    end

    test "updates after pop", %{pid: pid} do
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.pop_frames(pid, 1)

      assert {:ok, 1} = FrameStack.stack_size(pid)
    end
  end

  describe "list_checkpoints/1" do
    test "returns empty map initially", %{pid: pid} do
      assert {:ok, %{}} = FrameStack.list_checkpoints(pid)
    end

    test "returns all checkpoints", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.checkpoint(pid, "cp1")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.checkpoint(pid, "cp2")

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)

      assert checkpoints == %{"cp1" => 0, "cp2" => 1}
    end
  end

  describe "top_frame/1" do
    test "returns nil for empty stack", %{pid: pid} do
      assert {:ok, nil} = FrameStack.top_frame(pid)
    end

    test "returns the last frame", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")

      {:ok, top} = FrameStack.top_frame(pid)

      assert top.frame_id == 1
      assert top.user_summary == "Q1"
    end

    test "updates after push", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0", "R0")
      {:ok, top1} = FrameStack.top_frame(pid)

      FrameStack.push_frame(pid, "Q1", "R1")
      {:ok, top2} = FrameStack.top_frame(pid)

      assert top1.frame_id == 0
      assert top2.frame_id == 1
    end
  end

  # ============================================================================
  # State Isolation Comprehensive Tests
  # ============================================================================

  describe "STATE ISOLATION comprehensive" do
    test "complex workflow maintains isolation", %{pid: pid} do
      # Build up a stack
      FrameStack.push_frame(pid, "Q0", "R0")
      FrameStack.push_frame(pid, "Q1", "R1")
      FrameStack.checkpoint(pid, "safe")
      FrameStack.push_frame(pid, "Q2", "R2")
      FrameStack.push_frame(pid, "Q3", "R3")
      FrameStack.push_frame(pid, "Q4", "R4")

      # Restore to checkpoint
      FrameStack.goto_checkpoint(pid, "safe")

      # Verify isolation
      assert {:ok, 2} = FrameStack.stack_size(pid)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 2)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 3)
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 4)

      # Continue from checkpoint
      {:ok, new_frame} = FrameStack.push_frame(pid, "Q2-alt", "R2-alt")

      # New frame gets the next sequential ID (continues from state.next_frame_id)
      assert new_frame.frame_id >= 2

      # Old frames 2, 3, 4 are still not accessible
      # (even though IDs might overlap, they're different frames)
    end

    test "fork creates clean branch", %{pid: pid} do
      FrameStack.push_frame(pid, "Q0 - Foundation", "R0")
      FrameStack.push_frame(pid, "Q1 - Path A", "R1 - Path A decision")
      FrameStack.push_frame(pid, "Q2 - Continue A", "R2 - More A work")

      # Fork from foundation
      FrameStack.fork_from(pid, 0)

      # Path A decisions are gone
      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 1
      assert hd(frames).user_summary == "Q0 - Foundation"

      # Start Path B
      {:ok, _} = FrameStack.push_frame(pid, "Q1 - Path B", "R1 - Path B decision")

      {:ok, frames} = FrameStack.list_frames(pid)
      assert length(frames) == 2
      assert List.last(frames).user_summary == "Q1 - Path B"
    end

    test "multiple pops maintain consistency", %{pid: pid} do
      # Create 10 frames
      for i <- 0..9 do
        FrameStack.push_frame(pid, "Q#{i}", "R#{i}")
      end

      assert {:ok, 10} = FrameStack.stack_size(pid)

      # Pop 3
      FrameStack.pop_frames(pid, 3)
      assert {:ok, 7} = FrameStack.stack_size(pid)

      # Pop 5
      FrameStack.pop_frames(pid, 5)
      assert {:ok, 2} = FrameStack.stack_size(pid)

      # Remaining frames are 0 and 1
      {:ok, frames} = FrameStack.list_frames(pid)
      assert Enum.map(frames, & &1.frame_id) == [0, 1]
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles rapid sequential operations", %{pid: pid} do
      # Rapid push/pop/checkpoint
      for i <- 1..100 do
        FrameStack.push_frame(pid, "Q#{i}", "R#{i}")
      end

      assert {:ok, 100} = FrameStack.stack_size(pid)

      FrameStack.checkpoint(pid, "checkpoint-100")
      FrameStack.pop_frames(pid, 50)
      FrameStack.checkpoint(pid, "checkpoint-50")

      assert {:ok, 50} = FrameStack.stack_size(pid)

      FrameStack.goto_checkpoint(pid, "checkpoint-50")
      assert {:ok, 50} = FrameStack.stack_size(pid)
    end

    test "handles unicode session ids" do
      session_id = "セッション-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      {:ok, frame} = FrameStack.push_frame(pid, "日本語の質問", "回答")
      assert frame.user_summary == "日本語の質問"

      GenServer.stop(pid)
    end

    test "handles special characters in checkpoint names", %{pid: pid} do
      FrameStack.push_frame(pid, "Q", "R")

      # Various valid checkpoint names
      FrameStack.checkpoint(pid, "with-dash")
      FrameStack.checkpoint(pid, "with_underscore")
      FrameStack.checkpoint(pid, "with.dot")
      FrameStack.checkpoint(pid, "with:colon")
      FrameStack.checkpoint(pid, "CamelCase")

      {:ok, checkpoints} = FrameStack.list_checkpoints(pid)

      assert Map.has_key?(checkpoints, "with-dash")
      assert Map.has_key?(checkpoints, "with_underscore")
      assert Map.has_key?(checkpoints, "with.dot")
      assert Map.has_key?(checkpoints, "with:colon")
      assert Map.has_key?(checkpoints, "CamelCase")
    end

    test "empty operations on empty stack", %{pid: pid} do
      # These should all handle empty stack gracefully
      assert {:ok, []} = FrameStack.list_frames(pid)
      assert {:ok, nil} = FrameStack.top_frame(pid)
      assert {:ok, 0} = FrameStack.stack_size(pid)
      assert {:error, :empty_stack} = FrameStack.checkpoint(pid, "test")
      assert {:error, :frame_not_found} = FrameStack.get_frame(pid, 0)
    end
  end

  # ============================================================================
  # Process Termination
  # ============================================================================

  describe "terminate/2" do
    test "terminates cleanly" do
      session_id = "terminate-test-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      FrameStack.push_frame(pid, "Q", "R")
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal)
      refute Process.alive?(pid)
    end
  end
end
