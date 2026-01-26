defmodule Prismatic.StackMode.PropertyTest do
  @moduledoc """
  Property-based tests for Stack-Based Conversation Mode.

  Uses StreamData to verify invariants across random inputs:
  - Frame immutability: once created, content doesn't change
  - Stack ordering: frames maintain monotonic IDs
  - Checkpoint consistency: checkpoints always point to valid frames
  - Pop/Fork isolation: removed frames become inaccessible
  - State determinism: same operations produce same results

  ## Test Coverage Target: 100% invariant coverage
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.StackMode.{Frame, FrameStack}

  # ============================================================================
  # Generators
  # ============================================================================

  defp non_empty_string do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp frame_id do
    StreamData.non_negative_integer()
  end

  defp assumption_list do
    StreamData.list_of(non_empty_string(), max_length: 5)
  end

  defp decision_list do
    StreamData.list_of(non_empty_string(), max_length: 5)
  end

  defp checkpoint_name do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 20)
  end

  defp valid_frame_params do
    gen all(
          frame_id <- frame_id(),
          user <- non_empty_string(),
          assistant <- non_empty_string(),
          assumptions <- assumption_list(),
          decisions <- decision_list()
        ) do
      {frame_id, user, assistant, assumptions: assumptions, decisions: decisions}
    end
  end

  # ============================================================================
  # Frame Invariants
  # ============================================================================

  describe "Frame invariants" do
    property "frame creation is deterministic" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame1} = Frame.new(id, user, assistant, opts)
        {:ok, frame2} = Frame.new(id, user, assistant, opts)

        assert frame1.frame_id == frame2.frame_id
        assert frame1.user_summary == frame2.user_summary
        assert frame1.assistant_summary == frame2.assistant_summary
        assert frame1.assumptions == frame2.assumptions
        assert frame1.decisions == frame2.decisions
      end
    end

    property "frame immutability is always true" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        assert Frame.immutable?(frame) == true
      end
    end

    property "frame validation passes for valid frames" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        assert :ok = Frame.validate(frame)
      end
    end

    property "frame_id is always preserved" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        assert frame.frame_id == id
      end
    end

    property "summaries are always preserved" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        assert frame.user_summary == user
        assert frame.assistant_summary == assistant
      end
    end

    property "checkpoint tags can be added without data loss" do
      check all(
              {id, user, assistant, opts} <- valid_frame_params(),
              tag <- checkpoint_name()
            ) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        {:ok, tagged} = Frame.add_checkpoint_tag(frame, tag)

        # Original data is preserved
        assert tagged.frame_id == frame.frame_id
        assert tagged.user_summary == frame.user_summary
        assert tagged.assistant_summary == frame.assistant_summary
        assert tagged.assumptions == frame.assumptions

        # Tag is added
        assert Frame.has_checkpoint_tag?(tagged, tag)
      end
    end

    property "summary_line contains frame_id" do
      check all({id, user, assistant, opts} <- valid_frame_params()) do
        {:ok, frame} = Frame.new(id, user, assistant, opts)
        line = Frame.summary_line(frame)
        assert String.contains?(line, "Frame #{id}")
      end
    end
  end

  # ============================================================================
  # FrameStack Invariants
  # ============================================================================

  describe "FrameStack invariants" do
    setup do
      session_id = "property-test-#{System.unique_integer([:positive])}"
      {:ok, pid} = FrameStack.start_link(session_id: session_id)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{pid: pid}
    end

    property "pushed frames have monotonically increasing IDs", %{pid: _pid} do
      check all(
              summaries <-
                StreamData.list_of(
                  StreamData.tuple({non_empty_string(), non_empty_string()}),
                  min_length: 2,
                  max_length: 10
                )
            ) do
        # Clean state for each check
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "mono-#{System.unique_integer([:positive])}")

        frame_ids =
          for {user, assistant} <- summaries do
            {:ok, frame} = FrameStack.push_frame(fresh_pid, user, assistant)
            frame.frame_id
          end

        # Verify monotonic increase
        assert frame_ids == Enum.sort(frame_ids)
        assert frame_ids == Enum.uniq(frame_ids)

        # First ID is 0
        assert hd(frame_ids) == 0

        # IDs are consecutive
        expected = Enum.to_list(0..(length(frame_ids) - 1))
        assert frame_ids == expected

        GenServer.stop(fresh_pid)
      end
    end

    property "stack size equals number of frames", %{pid: _pid} do
      check all(count <- StreamData.integer(1..20)) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "size-#{System.unique_integer([:positive])}")

        for i <- 1..count do
          FrameStack.push_frame(fresh_pid, "Q#{i}", "R#{i}")
        end

        {:ok, size} = FrameStack.stack_size(fresh_pid)
        {:ok, frames} = FrameStack.list_frames(fresh_pid)

        assert size == count
        assert length(frames) == count

        GenServer.stop(fresh_pid)
      end
    end

    property "get_frame returns pushed frame unchanged", %{pid: _pid} do
      check all(
              user <- non_empty_string(),
              assistant <- non_empty_string()
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "get-#{System.unique_integer([:positive])}")

        {:ok, pushed} = FrameStack.push_frame(fresh_pid, user, assistant)
        {:ok, retrieved} = FrameStack.get_frame(fresh_pid, pushed.frame_id)

        assert pushed.frame_id == retrieved.frame_id
        assert pushed.user_summary == retrieved.user_summary
        assert pushed.assistant_summary == retrieved.assistant_summary

        GenServer.stop(fresh_pid)
      end
    end

    property "pop removes exactly N frames", %{pid: _pid} do
      check all(
              total <- StreamData.integer(5..20),
              pop_count <- StreamData.integer(1..4)
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "pop-#{System.unique_integer([:positive])}")

        for i <- 1..total do
          FrameStack.push_frame(fresh_pid, "Q#{i}", "R#{i}")
        end

        {:ok, _} = FrameStack.pop_frames(fresh_pid, pop_count)
        {:ok, size} = FrameStack.stack_size(fresh_pid)

        expected = max(0, total - pop_count)
        assert size == expected

        GenServer.stop(fresh_pid)
      end
    end

    property "checkpoint always points to existing frame", %{pid: _pid} do
      check all(
              frame_count <- StreamData.integer(1..10),
              cp_name <- checkpoint_name()
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "cp-#{System.unique_integer([:positive])}")

        for i <- 1..frame_count do
          FrameStack.push_frame(fresh_pid, "Q#{i}", "R#{i}")
        end

        {:ok, cp_frame_id} = FrameStack.checkpoint(fresh_pid, cp_name)
        {:ok, frame} = FrameStack.get_frame(fresh_pid, cp_frame_id)

        assert frame != nil
        assert frame.frame_id == cp_frame_id

        GenServer.stop(fresh_pid)
      end
    end

    property "goto restores to checkpoint frame exactly", %{pid: _pid} do
      check all(
              before_cp <- StreamData.integer(1..5),
              after_cp <- StreamData.integer(1..5),
              cp_name <- checkpoint_name()
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "goto-#{System.unique_integer([:positive])}")

        # Push frames before checkpoint
        for i <- 1..before_cp do
          FrameStack.push_frame(fresh_pid, "Before#{i}", "R#{i}")
        end

        # Create checkpoint
        {:ok, cp_frame_id} = FrameStack.checkpoint(fresh_pid, cp_name)

        # Push frames after checkpoint
        for i <- 1..after_cp do
          FrameStack.push_frame(fresh_pid, "After#{i}", "R#{i}")
        end

        # Goto checkpoint
        {:ok, restored_id} = FrameStack.goto_checkpoint(fresh_pid, cp_name)
        {:ok, size} = FrameStack.stack_size(fresh_pid)

        assert restored_id == cp_frame_id
        assert size == before_cp

        GenServer.stop(fresh_pid)
      end
    end

    property "fork preserves frames up to and including fork point", %{pid: _pid} do
      check all(
              total <- StreamData.integer(3..10),
              fork_at <- StreamData.integer(0..2)
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "fork-#{System.unique_integer([:positive])}")

        for i <- 0..(total - 1) do
          FrameStack.push_frame(fresh_pid, "Q#{i}", "R#{i}")
        end

        {:ok, _} = FrameStack.fork_from(fresh_pid, fork_at)
        {:ok, size} = FrameStack.stack_size(fresh_pid)
        {:ok, frames} = FrameStack.list_frames(fresh_pid)

        assert size == fork_at + 1
        assert length(frames) == fork_at + 1

        # All remaining frames have IDs <= fork_at
        for frame <- frames do
          assert frame.frame_id <= fork_at
        end

        GenServer.stop(fresh_pid)
      end
    end

    property "STATE ISOLATION: popped frames are inaccessible", %{pid: _pid} do
      check all(
              total <- StreamData.integer(5..15),
              pop_count <- StreamData.integer(1..4)
            ) do
        {:ok, fresh_pid} =
          FrameStack.start_link(session_id: "iso-#{System.unique_integer([:positive])}")

        for i <- 0..(total - 1) do
          FrameStack.push_frame(fresh_pid, "Q#{i}", "R#{i}")
        end

        {:ok, _} = FrameStack.pop_frames(fresh_pid, pop_count)

        # Popped frame IDs should return :frame_not_found
        for id <- (total - pop_count)..(total - 1) do
          assert {:error, :frame_not_found} = FrameStack.get_frame(fresh_pid, id)
        end

        GenServer.stop(fresh_pid)
      end
    end
  end

  # ============================================================================
  # Invariant: Checkpoint Consistency
  # ============================================================================

  describe "Checkpoint consistency invariants" do
    property "checkpoints are cleaned up after pop" do
      check all(cp_name <- checkpoint_name()) do
        {:ok, pid} =
          FrameStack.start_link(session_id: "cp-clean-#{System.unique_integer([:positive])}")

        # Create frames and checkpoint at the last one
        FrameStack.push_frame(pid, "Q0", "R0")
        FrameStack.push_frame(pid, "Q1", "R1")
        FrameStack.push_frame(pid, "Q2", "R2")
        FrameStack.checkpoint(pid, cp_name)

        # Pop all frames
        FrameStack.pop_frames(pid, 3)

        # Checkpoint should be gone
        {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
        refute Map.has_key?(checkpoints, cp_name)

        GenServer.stop(pid)
      end
    end

    property "checkpoints survive if their frame survives" do
      check all(cp_name <- checkpoint_name()) do
        {:ok, pid} =
          FrameStack.start_link(session_id: "cp-survive-#{System.unique_integer([:positive])}")

        # Create checkpoint at frame 0
        FrameStack.push_frame(pid, "Q0", "R0")
        FrameStack.checkpoint(pid, cp_name)

        # Add more frames
        FrameStack.push_frame(pid, "Q1", "R1")
        FrameStack.push_frame(pid, "Q2", "R2")

        # Pop only the later frames
        FrameStack.pop_frames(pid, 2)

        # Checkpoint should survive
        {:ok, checkpoints} = FrameStack.list_checkpoints(pid)
        assert Map.has_key?(checkpoints, cp_name)
        assert checkpoints[cp_name] == 0

        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # Invariant: Operation Idempotency and Edge Cases
  # ============================================================================

  describe "Operation edge case invariants" do
    property "multiple pops beyond stack size result in empty stack" do
      check all(
              frame_count <- StreamData.integer(1..10),
              excess <- StreamData.integer(1..100)
            ) do
        {:ok, pid} =
          FrameStack.start_link(session_id: "excess-#{System.unique_integer([:positive])}")

        for i <- 1..frame_count do
          FrameStack.push_frame(pid, "Q#{i}", "R#{i}")
        end

        # Pop more than exists
        {:ok, result} = FrameStack.pop_frames(pid, frame_count + excess)

        assert result == -1
        {:ok, size} = FrameStack.stack_size(pid)
        assert size == 0

        GenServer.stop(pid)
      end
    end

    property "fork to last frame is effectively a no-op" do
      check all(frame_count <- StreamData.integer(1..10)) do
        {:ok, pid} =
          FrameStack.start_link(session_id: "noop-#{System.unique_integer([:positive])}")

        for i <- 0..(frame_count - 1) do
          FrameStack.push_frame(pid, "Q#{i}", "R#{i}")
        end

        last_id = frame_count - 1
        {:ok, ^last_id} = FrameStack.fork_from(pid, last_id)

        {:ok, size} = FrameStack.stack_size(pid)
        assert size == frame_count

        GenServer.stop(pid)
      end
    end
  end
end
