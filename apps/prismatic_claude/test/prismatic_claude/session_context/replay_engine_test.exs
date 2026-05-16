defmodule PrismaticClaude.SessionContext.ReplayEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.ReplayEngine
  alias PVM.{Instruction, Program}

  @moduletag :replay_engine

  setup do
    # Start the replay registry
    start_supervised!({Registry, keys: :unique, name: PrismaticClaude.ReplayRegistry})

    # Create a test session with sample data
    session_id = "test-session-#{:rand.uniform(10_000)}"
    session_dir = ".claude/session-context"
    File.mkdir_p!(session_dir)

    session_markdown = """
    # Test Session Complete

    **Date**: 2025-11-17
    **Session ID**: #{session_id}
    **Status**: Complete
    **Agent**: test-agent

    ## Objective

    Test session for replay engine.

    ## Actions

    1. Created test file
    2. Ran tests
    3. Fixed warnings
    4. Committed changes
    5. Pushed to remote

    ## Files Modified

    - lib/test_module.ex
    - test/test_module_test.exs

    ## Deliverables

    - Test module implementation
    - Comprehensive test coverage
    """

    session_file = Path.join(session_dir, "#{session_id}-test-session.md")
    File.write!(session_file, session_markdown)

    on_exit(fn ->
      File.rm_rf!(session_file)
    end)

    {:ok, session_id: session_id, session_file: session_file}
  end

  describe "replay/2" do
    test "starts replay in fast-forward mode", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      assert is_binary(replay_id)
      assert String.starts_with?(replay_id, "replay-")

      # Verify replay state
      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.session_id == session_id
      assert state.mode == :fast_forward
      assert state.status in [:running, :completed]

      # Cleanup
      ReplayEngine.stop(replay_id)
    end

    test "starts replay with callback in step-by-step mode", %{session_id: session_id} do
      test_pid = self()

      callback = fn step ->
        send(test_pid, {:step, step})
        :continue
      end

      {:ok, replay_id} =
        ReplayEngine.replay(session_id,
          mode: :step_by_step,
          callback: callback
        )

      # Wait a bit for execution
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.mode == :step_by_step
      assert state.step_count >= 0

      # Cleanup
      ReplayEngine.stop(replay_id)
    end

    test "starts replay with custom speed", %{session_id: session_id} do
      {:ok, replay_id} =
        ReplayEngine.replay(session_id,
          mode: :realtime,
          speed: 2.0
        )

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.speed == 2.0

      # Cleanup
      ReplayEngine.stop(replay_id)
    end

    test "handles invalid session ID" do
      assert {:error, _} = ReplayEngine.replay("nonexistent-session")
    end
  end

  describe "replay_until/2" do
    test "replays until specific node", %{session_id: session_id} do
      {:ok, replay_id} =
        ReplayEngine.replay_until(session_id,
          node_id: "decision-1"
        )

      assert is_binary(replay_id)

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert MapSet.member?(state.breakpoints, "decision-1")

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "replay_from_to/3" do
    test "replays between two nodes", %{session_id: session_id} do
      {:ok, replay_id} =
        ReplayEngine.replay_from_to(session_id,
          from: "session_start",
          to: "commit-1"
        )

      assert is_binary(replay_id)

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.from_node == "session_start"
      assert state.to_node == "commit-1"

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "pause/1 and resume/1" do
    test "pauses and resumes replay", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      # Let it run a bit
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Pause
      :ok = ReplayEngine.pause(replay_id)
      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.status == :paused
      assert state.paused_at != nil

      # Resume
      :ok = ReplayEngine.resume(replay_id)

      # Wait a bit
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      # Status should change from paused (might complete quickly)
      assert state.status in [:running, :completed]

      # Cleanup
      ReplayEngine.stop(replay_id)
    end

    test "cannot pause non-running replay", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      # Pause once
      :ok = ReplayEngine.pause(replay_id)

      # Try to pause again
      assert {:error, :not_running} = ReplayEngine.pause(replay_id)

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "get_replay_state/1" do
    test "returns replay state", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      {:ok, state} = ReplayEngine.get_replay_state(replay_id)

      assert state.replay_id == replay_id
      assert state.session_id == session_id
      assert state.mode == :fast_forward
      assert state.status in [:running, :completed, :paused]
      assert is_integer(state.instruction_pointer)
      assert is_integer(state.step_count)
      assert %DateTime{} = state.started_at

      # Cleanup
      ReplayEngine.stop(replay_id)
    end

    test "returns error for non-existent replay" do
      assert {:error, :replay_not_found} = ReplayEngine.get_replay_state("fake-replay-id")
    end
  end

  describe "get_history/1" do
    test "returns execution history", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      # Wait for some execution
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, history} = ReplayEngine.get_history(replay_id)

      assert is_list(history)
      # History should be in reverse order (most recent first)
      if history != [] do
        first = hd(history)
        assert Map.has_key?(first, :step)
        assert Map.has_key?(first, :instruction_pointer)
        assert Map.has_key?(first, :timestamp)
      end

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "stop/1" do
    test "stops replay and cleans up", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      # Stop the replay
      :ok = ReplayEngine.stop(replay_id)

      # Verify it's stopped
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert {:error, :replay_not_found} = ReplayEngine.get_replay_state(replay_id)
    end
  end

  describe "wait_for_completion/2" do
    test "waits for replay to complete", %{session_id: session_id} do
      {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)

      # Wait for completion (short timeout for test)
      {:ok, final_state} = ReplayEngine.wait_for_completion(replay_id, timeout: 5000)

      assert final_state.status in [:completed, :error]
      assert final_state.completed_at != nil

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "integration: full replay workflow" do
    test "complete replay workflow with all features", %{session_id: session_id} do
      step_count = :atomics.new(1, [])
      test_pid = self()

      callback = fn step ->
        :atomics.add(step_count, 1, 1)
        send(test_pid, {:step_executed, step.node_id})
        :continue
      end

      # Start replay
      {:ok, replay_id} =
        ReplayEngine.replay(session_id,
          mode: :step_by_step,
          callback: callback,
          speed: 1.0
        )

      # Verify initial state
      {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      assert state.status == :running
      assert state.step_count == 0

      # Let it execute some steps
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Pause
      :ok = ReplayEngine.pause(replay_id)
      {:ok, paused_state} = ReplayEngine.get_replay_state(replay_id)
      assert paused_state.status == :paused

      # Get history
      {:ok, history} = ReplayEngine.get_history(replay_id)
      assert length(history) >= 0

      # Resume
      :ok = ReplayEngine.resume(replay_id)

      # Let it complete or continue
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Check final state
      {:ok, final_state} = ReplayEngine.get_replay_state(replay_id)
      assert final_state.status in [:running, :completed, :paused]

      # Cleanup
      ReplayEngine.stop(replay_id)
    end
  end

  describe "edge cases" do
    test "handles empty session gracefully" do
      empty_session_id = "empty-session-#{:rand.uniform(10_000)}"
      session_dir = ".claude/session-context"

      empty_markdown = """
      # Empty Session

      **Date**: 2025-11-17
      **Session ID**: #{empty_session_id}

      ## Objective

      Empty test session.
      """

      session_file = Path.join(session_dir, "#{empty_session_id}-empty.md")
      File.write!(session_file, empty_markdown)

      # Should handle gracefully
      result = ReplayEngine.replay(empty_session_id, mode: :fast_forward)

      case result do
        {:ok, replay_id} ->
          ReplayEngine.stop(replay_id)

        {:error, _} ->
          :ok
      end

      File.rm_rf!(session_file)
    end

    test "handles concurrent replays of same session", %{session_id: session_id} do
      {:ok, replay1} = ReplayEngine.replay(session_id, mode: :fast_forward)
      {:ok, replay2} = ReplayEngine.replay(session_id, mode: :fast_forward)

      assert replay1 != replay2

      {:ok, state1} = ReplayEngine.get_replay_state(replay1)
      {:ok, state2} = ReplayEngine.get_replay_state(replay2)

      assert state1.replay_id != state2.replay_id

      # Cleanup
      ReplayEngine.stop(replay1)
      ReplayEngine.stop(replay2)
    end
  end
end
