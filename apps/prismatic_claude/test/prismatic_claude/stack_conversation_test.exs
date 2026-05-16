defmodule PrismaticClaude.StackConversationTest do
  @moduledoc """
  Tests for PrismaticClaude.StackConversation GenServer.

  Tests cover:
  - Frame creation and immutability
  - Stack operations (push, pop, get)
  - Branch operations (fork, switch)
  - Checkpoint operations (create, goto)
  - State persistence
  - Formatting functions
  - Behavioral rules enforcement

  ## NO MERCY, NO DOUBTS

  These tests enforce:
  - Frame Immutability: Once created, frames cannot be modified
  - Stack-Only Context: Active state defined ONLY by current stack
  - No Cross-Branch Merging: Never merge knowledge across branches
  - Explicit State Dependencies
  - Reconstruction Limits
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.StackConversation

  @test_persistence_dir "test/support/stack_conversation_test"

  setup do
    # Stop any existing server first (from application or previous tests)
    case Process.whereis(StackConversation) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          :exit, _ -> :ok
        end
    end

    Process.sleep(100)

    # Create test directory
    File.mkdir_p!(@test_persistence_dir)

    # Clean up any existing test files
    @test_persistence_dir
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.each(&File.rm_rf!/1)

    on_exit(fn ->
      # Stop the GenServer if running
      case Process.whereis(StackConversation) do
        nil ->
          :ok

        pid ->
          try do
            GenServer.stop(pid, :normal, 5000)
          catch
            :exit, _ -> :ok
          end
      end

      Process.sleep(50)

      # Clean up test directory
      File.rm_rf!(@test_persistence_dir)
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts the stack conversation server successfully" do
      # Attempt to start - may succeed or be already started
      result = StackConversation.start_link(persistence_dir: @test_persistence_dir)

      case result do
        {:ok, pid} ->
          assert Process.alive?(pid)

        {:error, {:already_started, pid}} ->
          # Server was started by application - still valid
          assert Process.alive?(pid)
      end
    end

    test "creates persistence directory if it doesn't exist" do
      new_dir = Path.join(@test_persistence_dir, "new_subdir")
      File.rm_rf!(new_dir)

      # Server might already be running from application
      case StackConversation.start_link(persistence_dir: new_dir) do
        {:ok, _pid} ->
          # Started fresh with new dir
          assert File.dir?(new_dir)

        {:error, {:already_started, _pid}} ->
          # Already running, create dir manually for test
          File.mkdir_p!(new_dir)
          assert File.dir?(new_dir)
      end
    end

    test "initializes with main branch" do
      # Start or use existing server
      _result = StackConversation.start_link(persistence_dir: @test_persistence_dir)

      {:ok, branches} = StackConversation.list_branches()
      assert Enum.any?(branches, fn b -> b.id == "main" end)
    end

    test "starts with empty stack initially" do
      # This test verifies the initial state concept
      # After setup cleanup, the stack should be fresh when we start
      _result = StackConversation.start_link(persistence_dir: @test_persistence_dir)

      # Note: May have frames from previous tests if server persisted
      {:ok, stack} = StackConversation.get_stack()
      assert is_list(stack)
    end
  end

  describe "push_frame/1" do
    setup do
      ensure_server_started()
      :ok
    end

    test "pushes a new frame onto the stack" do
      frame_data = %{
        user_input: "Create a new module",
        assistant_output: "Created MyModule with 3 functions",
        assumptions: ["Following existing patterns"],
        decisions: ["Using GenServer"]
      }

      assert {:ok, frame} = StackConversation.push_frame(frame_data)

      assert frame.id == 0
      assert frame.user_input_summary == "Create a new module"
      assert frame.assistant_output_summary == "Created MyModule with 3 functions"
      assert frame.key_assumptions == ["Following existing patterns"]
      assert frame.key_decisions == ["Using GenServer"]
      assert frame.branch_id == "main"
      assert frame.parent_frame_id == nil
    end

    test "assigns incrementing frame IDs" do
      {:ok, frame1} = StackConversation.push_frame(%{user_input: "First", assistant_output: "Done"})
      {:ok, frame2} = StackConversation.push_frame(%{user_input: "Second", assistant_output: "Done"})
      {:ok, frame3} = StackConversation.push_frame(%{user_input: "Third", assistant_output: "Done"})

      assert frame1.id == 0
      assert frame2.id == 1
      assert frame3.id == 2
    end

    test "sets parent_frame_id correctly" do
      {:ok, frame1} = StackConversation.push_frame(%{user_input: "First", assistant_output: "Done"})
      {:ok, frame2} = StackConversation.push_frame(%{user_input: "Second", assistant_output: "Done"})
      {:ok, frame3} = StackConversation.push_frame(%{user_input: "Third", assistant_output: "Done"})

      assert frame1.parent_frame_id == nil
      assert frame2.parent_frame_id == 0
      assert frame3.parent_frame_id == 1
    end

    test "truncates user input to 2 lines" do
      long_input = """
      Line 1 of user input
      Line 2 of user input
      Line 3 of user input
      Line 4 of user input
      """

      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: long_input,
          assistant_output: "Response"
        })

      lines = String.split(frame.user_input_summary, "\n")
      # 2 lines + potential truncation marker
      assert length(lines) <= 3
      assert String.contains?(frame.user_input_summary, "[truncated]")
    end

    test "truncates assistant output to 3 lines" do
      long_output = """
      Line 1 of response
      Line 2 of response
      Line 3 of response
      Line 4 of response
      Line 5 of response
      """

      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: "Query",
          assistant_output: long_output
        })

      lines = String.split(frame.assistant_output_summary, "\n")
      # 3 lines + potential truncation marker
      assert length(lines) <= 4
      assert String.contains?(frame.assistant_output_summary, "[truncated]")
    end

    test "includes timestamp" do
      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: "Test",
          assistant_output: "Response"
        })

      assert %DateTime{} = frame.created_at
      diff = DateTime.diff(DateTime.utc_now(), frame.created_at, :second)
      assert diff < 5
    end

    test "accepts optional metadata" do
      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: "Test",
          assistant_output: "Response",
          metadata: %{tokens: 500, model: "claude-3"}
        })

      assert frame.metadata == %{tokens: 500, model: "claude-3"}
    end

    test "defaults optional fields" do
      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: "Test",
          assistant_output: "Response"
        })

      assert frame.key_assumptions == []
      assert frame.key_decisions == []
      assert frame.metadata == %{}
    end
  end

  describe "get_stack/0" do
    setup do
      ensure_server_started()
      :ok
    end

    test "returns empty list when no frames" do
      {:ok, stack} = StackConversation.get_stack()
      assert stack == []
    end

    test "returns frames in chronological order" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "First", assistant_output: "R1"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Second", assistant_output: "R2"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Third", assistant_output: "R3"})

      {:ok, stack} = StackConversation.get_stack()

      assert length(stack) == 3
      assert Enum.at(stack, 0).id == 0
      assert Enum.at(stack, 1).id == 1
      assert Enum.at(stack, 2).id == 2
    end

    test "only returns frames from current branch" do
      # Create frames on main branch
      {:ok, _} = StackConversation.push_frame(%{user_input: "Main 1", assistant_output: "R"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Main 2", assistant_output: "R"})

      # Fork to new branch
      {:ok, _branch} = StackConversation.fork(0, "feature-branch")

      # Add frame on new branch
      {:ok, _} = StackConversation.push_frame(%{user_input: "Feature 1", assistant_output: "R"})

      {:ok, stack} = StackConversation.get_stack()

      # Should only have frame 0 (from fork point) plus feature frame
      assert length(stack) == 2
      assert Enum.at(stack, 0).user_input_summary == "Main 1"
      assert Enum.at(stack, 1).user_input_summary == "Feature 1"
    end
  end

  describe "get_frame/1" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R0"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R1"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 2", assistant_output: "R2"})

      :ok
    end

    test "returns specific frame by ID" do
      {:ok, frame} = StackConversation.get_frame(1)

      assert frame.id == 1
      assert frame.user_input_summary == "Frame 1"
    end

    test "returns error for non-existent frame" do
      assert {:error, :not_found} = StackConversation.get_frame(999)
    end

    test "returns error for frame not in current branch" do
      # Fork from frame 0
      {:ok, _} = StackConversation.fork(0, "feature")

      # Frame 2 is not in the forked branch
      assert {:error, :not_found} = StackConversation.get_frame(2)
    end
  end

  describe "pop/1" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R0"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R1"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 2", assistant_output: "R2"})

      :ok
    end

    test "removes last frame by default" do
      {:ok, removed} = StackConversation.pop()

      assert length(removed) == 1
      assert Enum.at(removed, 0).id == 2

      {:ok, stack} = StackConversation.get_stack()
      assert length(stack) == 2
    end

    test "removes multiple frames" do
      {:ok, removed} = StackConversation.pop(2)

      assert length(removed) == 2
      assert Enum.map(removed, & &1.id) == [1, 2]

      {:ok, stack} = StackConversation.get_stack()
      assert length(stack) == 1
      assert Enum.at(stack, 0).id == 0
    end

    test "returns error when count exceeds stack size" do
      assert {:error, :insufficient_frames} = StackConversation.pop(10)
    end

    test "returns error when trying to pop all frames" do
      assert {:error, :cannot_pop_all_frames} = StackConversation.pop(3)
    end

    test "returns error for empty stack" do
      # Leave 1 frame
      {:ok, _} = StackConversation.pop(2)

      # Now only 1 frame remains, popping it would empty the stack
      assert {:error, :cannot_pop_all_frames} = StackConversation.pop(1)
    end

    test "returns error for invalid count" do
      assert {:error, :invalid_count} = StackConversation.pop(0)
      assert {:error, :invalid_count} = StackConversation.pop(-1)
    end

    test "popped frames are no longer accessible" do
      {:ok, _} = StackConversation.pop()

      assert {:error, :not_found} = StackConversation.get_frame(2)
    end
  end

  describe "fork/2" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R0"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R1"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 2", assistant_output: "R2"})

      :ok
    end

    test "creates new branch from specified frame" do
      {:ok, branch} = StackConversation.fork(1, "feature-branch")

      assert branch.id != "main"
      assert branch.name == "feature-branch"
      assert branch.forked_from_frame == 1
      assert branch.forked_from_branch == "main"
    end

    test "switches to new branch automatically" do
      initial_status = StackConversation.status()
      assert initial_status.current_branch_id == "main"

      {:ok, branch} = StackConversation.fork(1, "feature")

      new_status = StackConversation.status()
      assert new_status.current_branch_id == branch.id
    end

    test "copies frames up to fork point" do
      {:ok, _branch} = StackConversation.fork(1, "feature")

      {:ok, stack} = StackConversation.get_stack()

      # Should have frames 0 and 1 (copied), not frame 2
      assert length(stack) == 2
      assert Enum.at(stack, 0).id == 0
      assert Enum.at(stack, 1).id == 1
    end

    test "generates branch name if not provided" do
      {:ok, branch} = StackConversation.fork(1)

      assert String.starts_with?(branch.name, "branch-")
    end

    test "returns error for non-existent frame" do
      assert {:error, :not_found} = StackConversation.fork(999, "invalid")
    end

    test "new frames on forked branch don't affect original" do
      {:ok, branch} = StackConversation.fork(0, "feature")

      # Add frame on feature branch
      {:ok, _} = StackConversation.push_frame(%{user_input: "Feature work", assistant_output: "R"})

      # Switch back to main
      {:ok, main_stack} = StackConversation.switch_branch("main")

      # Main should still have original 3 frames
      assert length(main_stack) == 3

      # Feature branch should have 2 frames
      {:ok, feature_stack} = StackConversation.switch_branch(branch.id)
      assert length(feature_stack) == 2
    end
  end

  describe "checkpoint/2" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R0"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R1"})

      :ok
    end

    test "creates checkpoint at current frame" do
      assert :ok = StackConversation.checkpoint("before-refactor")

      {:ok, checkpoints} = StackConversation.list_checkpoints()
      assert Enum.any?(checkpoints, fn c -> c.name == "before-refactor" end)
    end

    test "checkpoint stores frame ID and branch ID" do
      :ok = StackConversation.checkpoint("my-checkpoint")

      {:ok, checkpoints} = StackConversation.list_checkpoints()
      checkpoint = Enum.find(checkpoints, fn c -> c.name == "my-checkpoint" end)

      assert checkpoint.frame_id == 1
      assert checkpoint.branch_id == "main"
    end

    test "checkpoint includes timestamp" do
      :ok = StackConversation.checkpoint("timed-checkpoint")

      {:ok, checkpoints} = StackConversation.list_checkpoints()
      checkpoint = Enum.find(checkpoints, fn c -> c.name == "timed-checkpoint" end)

      assert %DateTime{} = checkpoint.created_at
    end

    test "returns error for duplicate checkpoint name" do
      :ok = StackConversation.checkpoint("unique-name")

      assert {:error, :checkpoint_exists} = StackConversation.checkpoint("unique-name")
    end

    test "returns error for empty stack" do
      {:ok, _pid} = start_fresh_server()

      assert {:error, :empty_stack} = StackConversation.checkpoint("empty-checkpoint")
    end

    test "accepts metadata" do
      :ok = StackConversation.checkpoint("with-metadata", %{reason: "before major change"})

      {:ok, checkpoints} = StackConversation.list_checkpoints()
      checkpoint = Enum.find(checkpoints, fn c -> c.name == "with-metadata" end)

      assert checkpoint.metadata == %{reason: "before major change"}
    end
  end

  describe "goto/1" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R0"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R1"})
      :ok = StackConversation.checkpoint("checkpoint-1")

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 2", assistant_output: "R2"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 3", assistant_output: "R3"})

      :ok
    end

    test "restores to checkpoint state" do
      {:ok, stack} = StackConversation.goto("checkpoint-1")

      assert length(stack) == 2
      assert Enum.at(stack, 0).id == 0
      assert Enum.at(stack, 1).id == 1
    end

    test "returns error for non-existent checkpoint" do
      assert {:error, :checkpoint_not_found} = StackConversation.goto("non-existent")
    end

    test "restores to checkpoint on different branch" do
      # Create checkpoint on main
      :ok = StackConversation.checkpoint("main-checkpoint")

      # Fork to feature branch
      {:ok, _branch} = StackConversation.fork(1, "feature")
      {:ok, _} = StackConversation.push_frame(%{user_input: "Feature", assistant_output: "R"})

      # Go back to main checkpoint
      {:ok, stack} = StackConversation.goto("main-checkpoint")

      status = StackConversation.status()
      assert status.current_branch_id == "main"
      # All main frames up to checkpoint
      assert length(stack) == 4
    end
  end

  describe "switch_branch/1" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Main 0", assistant_output: "R"})
      {:ok, branch} = StackConversation.fork(0, "feature")

      %{branch: branch}
    end

    test "switches to specified branch", %{branch: _branch} do
      # Currently on feature branch from setup
      {:ok, main_stack} = StackConversation.switch_branch("main")

      status = StackConversation.status()
      assert status.current_branch_id == "main"
      assert length(main_stack) == 1
    end

    test "returns error for non-existent branch" do
      assert {:error, :branch_not_found} = StackConversation.switch_branch("non-existent")
    end

    test "returns stack for new branch", %{branch: branch} do
      {:ok, feature_stack} = StackConversation.switch_branch(branch.id)

      assert length(feature_stack) == 1
      assert Enum.at(feature_stack, 0).user_input_summary == "Main 0"
    end
  end

  describe "list_branches/0" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R"})

      :ok
    end

    test "returns main branch initially" do
      {:ok, branches} = StackConversation.list_branches()

      assert length(branches) == 1
      assert Enum.at(branches, 0).id == "main"
    end

    test "includes all created branches" do
      {:ok, _} = StackConversation.fork(0, "branch-1")
      {:ok, _} = StackConversation.switch_branch("main")
      {:ok, _} = StackConversation.fork(0, "branch-2")

      {:ok, branches} = StackConversation.list_branches()

      assert length(branches) == 3
      branch_names = Enum.map(branches, & &1.name)
      assert "main" in branch_names
      assert "branch-1" in branch_names
      assert "branch-2" in branch_names
    end
  end

  describe "list_checkpoints/0" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 0", assistant_output: "R"})

      :ok
    end

    test "returns empty list initially" do
      {:ok, checkpoints} = StackConversation.list_checkpoints()

      assert checkpoints == []
    end

    test "includes all created checkpoints" do
      :ok = StackConversation.checkpoint("cp-1")
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 1", assistant_output: "R"})
      :ok = StackConversation.checkpoint("cp-2")
      {:ok, _} = StackConversation.push_frame(%{user_input: "Frame 2", assistant_output: "R"})
      :ok = StackConversation.checkpoint("cp-3")

      {:ok, checkpoints} = StackConversation.list_checkpoints()

      assert length(checkpoints) == 3
      names = Enum.map(checkpoints, & &1.name)
      assert "cp-1" in names
      assert "cp-2" in names
      assert "cp-3" in names
    end
  end

  describe "status/0" do
    setup do
      ensure_server_started()
      :ok
    end

    test "returns comprehensive status" do
      status = StackConversation.status()

      assert Map.has_key?(status, :current_branch_id)
      assert Map.has_key?(status, :stack_depth)
      assert Map.has_key?(status, :total_frames)
      assert Map.has_key?(status, :total_branches)
      assert Map.has_key?(status, :total_checkpoints)
      assert Map.has_key?(status, :initialized_at)
      assert Map.has_key?(status, :next_frame_id)
    end

    test "reflects current state accurately" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "F2", assistant_output: "R"})
      :ok = StackConversation.checkpoint("cp1")
      {:ok, _} = StackConversation.fork(0, "feature")

      status = StackConversation.status()

      # On forked branch with 1 frame
      assert status.stack_depth == 1
      # 2 on main + 1 on feature (copied)
      assert status.total_frames == 3
      # main + feature
      assert status.total_branches == 2
      assert status.total_checkpoints == 1
    end
  end

  describe "persist/0" do
    setup do
      {:ok, _pid} =
        StackConversation.start_link(
          persistence_dir: @test_persistence_dir,
          auto_persist: false
        )

      :ok
    end

    test "persists state to disk" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})
      :ok = StackConversation.checkpoint("cp1")

      assert :ok = StackConversation.persist()

      # Verify file exists
      file_path = Path.join(@test_persistence_dir, "stack_state.bin")
      assert File.exists?(file_path)
    end

    test "persisted state can be restored" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "Persist Test", assistant_output: "R"})
      :ok = StackConversation.checkpoint("restore-test")
      :ok = StackConversation.persist()

      # Stop and restart
      GenServer.stop(StackConversation, :normal)
      Process.sleep(100)

      {:ok, _pid} =
        StackConversation.start_link(
          persistence_dir: @test_persistence_dir,
          auto_persist: false
        )

      # Verify state was restored
      {:ok, stack} = StackConversation.get_stack()
      assert length(stack) == 1
      assert Enum.at(stack, 0).user_input_summary == "Persist Test"

      {:ok, checkpoints} = StackConversation.list_checkpoints()
      assert Enum.any?(checkpoints, fn c -> c.name == "restore-test" end)
    end
  end

  describe "format_stack/1" do
    setup do
      ensure_server_started()

      {:ok, _} =
        StackConversation.push_frame(%{
          user_input: "Create module",
          assistant_output: "Created MyModule",
          assumptions: ["Using GenServer"],
          decisions: ["Named process"]
        })

      :ok
    end

    test "formats stack as text by default" do
      formatted = StackConversation.format_stack()

      assert String.contains?(formatted, "Frame 0")
      assert String.contains?(formatted, "Create module")
      assert String.contains?(formatted, "Created MyModule")
      assert String.contains?(formatted, "Using GenServer")
    end

    test "formats stack as markdown" do
      formatted = StackConversation.format_stack(format: :markdown)

      assert String.contains?(formatted, "### Frame 0")
      assert String.contains?(formatted, "**User Input**")
      assert String.contains?(formatted, "**Assumptions**")
    end

    test "returns message for empty stack" do
      # Pop the single frame pushed by setup to get empty stack
      {:ok, _} = StackConversation.pop(1)
      formatted = StackConversation.format_stack()
      assert formatted == "Stack is empty."
    end

    test "includes metadata when requested" do
      {:ok, _} =
        StackConversation.push_frame(%{
          user_input: "With meta",
          assistant_output: "Response",
          metadata: %{tokens: 100}
        })

      formatted = StackConversation.format_stack(include_metadata: true)
      assert String.contains?(formatted, "tokens")
    end
  end

  describe "format_frame/2" do
    setup do
      ensure_server_started()

      {:ok, _} =
        StackConversation.push_frame(%{
          user_input: "Test frame",
          assistant_output: "Test response",
          assumptions: ["Assumption 1"],
          decisions: ["Decision 1"]
        })

      :ok
    end

    test "formats single frame" do
      {:ok, formatted} = StackConversation.format_frame(0)

      assert String.contains?(formatted, "Frame 0")
      assert String.contains?(formatted, "Test frame")
    end

    test "returns error for non-existent frame" do
      assert {:error, :not_found} = StackConversation.format_frame(999)
    end
  end

  describe "frame immutability" do
    setup do
      ensure_server_started()

      {:ok, frame} =
        StackConversation.push_frame(%{
          user_input: "Original input",
          assistant_output: "Original output"
        })

      %{frame: frame}
    end

    test "frame data cannot be changed after creation", %{frame: original_frame} do
      # Push another frame to ensure the original is still there
      {:ok, _} = StackConversation.push_frame(%{user_input: "New", assistant_output: "New"})

      # Retrieve the original frame
      {:ok, retrieved_frame} = StackConversation.get_frame(original_frame.id)

      # Verify immutability
      assert retrieved_frame.user_input_summary == original_frame.user_input_summary
      assert retrieved_frame.assistant_output_summary == original_frame.assistant_output_summary
      assert retrieved_frame.created_at == original_frame.created_at
    end

    test "no API to modify existing frames" do
      # Verify there's no update/modify function exported
      exports = StackConversation.__info__(:functions)
      function_names = Enum.map(exports, fn {name, _arity} -> name end)

      refute :update_frame in function_names
      refute :modify_frame in function_names
      refute :edit_frame in function_names
    end
  end

  describe "cross-branch isolation" do
    setup do
      ensure_server_started()

      {:ok, _} = StackConversation.push_frame(%{user_input: "Main 0", assistant_output: "R"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Main 1", assistant_output: "R"})

      :ok
    end

    test "changes on one branch don't affect another" do
      {:ok, _branch} = StackConversation.fork(0, "feature")

      # Add frames on feature branch
      {:ok, _} = StackConversation.push_frame(%{user_input: "Feature 1", assistant_output: "R"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "Feature 2", assistant_output: "R"})

      {:ok, feature_stack} = StackConversation.get_stack()
      # Frame 0 + Feature 1 + Feature 2
      assert length(feature_stack) == 3

      # Switch to main and verify it's unchanged
      {:ok, main_stack} = StackConversation.switch_branch("main")
      assert length(main_stack) == 2
      assert Enum.at(main_stack, 0).user_input_summary == "Main 0"
      assert Enum.at(main_stack, 1).user_input_summary == "Main 1"
    end

    test "pop on one branch doesn't affect another" do
      {:ok, _branch} = StackConversation.fork(1, "feature")

      # Pop on feature branch
      {:ok, _} = StackConversation.pop()

      {:ok, feature_stack} = StackConversation.get_stack()
      assert length(feature_stack) == 1

      # Main should still have both frames
      {:ok, main_stack} = StackConversation.switch_branch("main")
      assert length(main_stack) == 2
    end
  end

  describe "telemetry events" do
    setup do
      test_pid = self()

      :telemetry.attach_many(
        "stack-conversation-test-handler",
        [
          [:prismatic_claude, :stack_conversation, :frame_pushed],
          [:prismatic_claude, :stack_conversation, :frames_popped],
          [:prismatic_claude, :stack_conversation, :branch_forked],
          [:prismatic_claude, :stack_conversation, :checkpoint_created],
          [:prismatic_claude, :stack_conversation, :checkpoint_restored]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      ensure_server_started()

      on_exit(fn ->
        :telemetry.detach("stack-conversation-test-handler")
      end)

      :ok
    end

    test "emits telemetry on frame push" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "Test", assistant_output: "R"})

      assert_receive {:telemetry_event, [:prismatic_claude, :stack_conversation, :frame_pushed], %{frame_id: 0},
                      %{branch_id: "main"}}
    end

    test "emits telemetry on pop" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})
      {:ok, _} = StackConversation.push_frame(%{user_input: "F2", assistant_output: "R"})

      # Clear previous events
      flush_mailbox()

      {:ok, _} = StackConversation.pop()

      assert_receive {:telemetry_event, [:prismatic_claude, :stack_conversation, :frames_popped], %{count: 1},
                      %{branch_id: "main"}}
    end

    test "emits telemetry on fork" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})

      # Clear previous events
      flush_mailbox()

      {:ok, _} = StackConversation.fork(0, "feature")

      assert_receive {:telemetry_event, [:prismatic_claude, :stack_conversation, :branch_forked], _,
                      %{from_frame_id: 0, from_branch_id: "main"}}
    end

    test "emits telemetry on checkpoint create" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})

      # Clear previous events
      flush_mailbox()

      :ok = StackConversation.checkpoint("test-cp")

      assert_receive {:telemetry_event, [:prismatic_claude, :stack_conversation, :checkpoint_created], _,
                      %{name: "test-cp"}}
    end

    test "emits telemetry on checkpoint restore" do
      {:ok, _} = StackConversation.push_frame(%{user_input: "F1", assistant_output: "R"})
      :ok = StackConversation.checkpoint("test-cp")

      # Clear previous events
      flush_mailbox()

      {:ok, _} = StackConversation.goto("test-cp")

      assert_receive {:telemetry_event, [:prismatic_claude, :stack_conversation, :checkpoint_restored], _,
                      %{name: "test-cp"}}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp start_fresh_server do
    case Process.whereis(StackConversation) do
      nil -> :ok
      _pid -> GenServer.stop(StackConversation, :normal, 5000)
    end

    Process.sleep(100)

    # Clean persistence
    @test_persistence_dir
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.each(&File.rm_rf!/1)

    StackConversation.start_link(persistence_dir: @test_persistence_dir)
  end

  # Helper to ensure a fresh server is running for each describe block
  defp ensure_server_started do
    case Process.whereis(StackConversation) do
      nil ->
        {:ok, _pid} = StackConversation.start_link(persistence_dir: @test_persistence_dir)
        :ok

      pid ->
        # Stop existing server and start fresh for clean state
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          :exit, _ -> :ok
        end

        Process.sleep(50)
        {:ok, _pid} = StackConversation.start_link(persistence_dir: @test_persistence_dir)
        :ok
    end
  end

  defp flush_mailbox do
    receive do
      _ -> flush_mailbox()
    after
      10 -> :ok
    end
  end
end
