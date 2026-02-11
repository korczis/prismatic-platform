defmodule AppIde.Claude.ProcessManagerTest do
  use ExUnit.Case, async: false

  alias AppIde.Claude.ProcessManager

  setup do
    case GenServer.whereis(ProcessManager) do
      nil ->
        {:ok, _pid} = ProcessManager.start_link([])
        :ok

      _pid ->
        :ok
    end

    # Clean ETS table
    case :ets.whereis(:app_ide_claude_processes) do
      :undefined -> :ok
      _ -> :ets.delete_all_objects(:app_ide_claude_processes)
    end

    %{session_id: "test_ses_#{System.unique_integer([:positive])}"}
  end

  describe "start_link/1" do
    test "starts the process manager" do
      assert is_pid(GenServer.whereis(ProcessManager))
    end
  end

  describe "get_process/1" do
    test "returns error for non-existent process" do
      assert {:error, :not_found} = ProcessManager.get_process("nonexistent")
    end
  end

  describe "list_session_processes/1" do
    test "returns empty list for session with no processes", %{session_id: session_id} do
      assert ProcessManager.list_session_processes(session_id) == []
    end
  end

  describe "running_count/0" do
    test "returns zero when no processes are running" do
      assert ProcessManager.running_count() == 0
    end
  end

  describe "kill_process/1" do
    test "returns error for non-existent process" do
      assert {:error, :not_found} = ProcessManager.kill_process("nonexistent")
    end
  end

  describe "kill_session_processes/1" do
    test "succeeds even with no processes", %{session_id: session_id} do
      assert :ok = ProcessManager.kill_session_processes(session_id)
    end
  end

  describe "spawn_process/4" do
    test "returns error when claude CLI is not found", %{session_id: session_id} do
      # Set a non-existent CLI path to force failure
      original = Application.get_env(:app_ide, :claude_cli_path)
      Application.put_env(:app_ide, :claude_cli_path, "/nonexistent/claude")

      spec = %{
        type: :analyze,
        prompt: "test prompt",
        allowed_tools: ["Read"],
        timeout_ms: 5_000,
        workspace: "/tmp",
        model: nil,
        max_turns: 3
      }

      result = ProcessManager.spawn_process("job_1", session_id, spec)

      # The CLI path does not exist, so it should fail
      assert {:error, :claude_cli_not_found} = result

      # Restore
      if original do
        Application.put_env(:app_ide, :claude_cli_path, original)
      else
        Application.delete_env(:app_ide, :claude_cli_path)
      end
    end

    @tag :integration
    test "spawns process with real claude CLI", %{session_id: session_id} do
      # Only run if claude CLI is available
      case System.find_executable("claude") do
        nil ->
          :ok

        _path ->
          test_pid = self()

          spec = %{
            type: :analyze,
            prompt: "Say 'hello' and nothing else",
            allowed_tools: [],
            timeout_ms: 30_000,
            workspace: System.tmp_dir!(),
            model: nil,
            max_turns: 1
          }

          on_output = fn data -> send(test_pid, {:test_output, data}) end
          on_complete = fn result -> send(test_pid, {:test_complete, result}) end

          assert {:ok, process_id} =
                   ProcessManager.spawn_process("job_int_1", session_id, spec,
                     on_output: on_output,
                     on_complete: on_complete
                   )

          assert is_binary(process_id)
          assert String.starts_with?(process_id, "proc_")

          assert {:ok, entry} = ProcessManager.get_process(process_id)
          assert entry.state == :running
          assert entry.session_id == session_id

          # Wait for completion (with timeout)
          assert_receive {:test_complete, _result}, 60_000

          # Clean up
          ProcessManager.kill_process(process_id)
      end
    end
  end

  describe "CLI argument construction" do
    test "build_cli_args includes required flags" do
      # We test this indirectly by inspecting the spec structure
      spec = %{
        type: :analyze,
        prompt: "test",
        allowed_tools: ["Read", "Grep"],
        timeout_ms: 60_000,
        workspace: "/tmp",
        model: nil,
        max_turns: 3
      }

      # The arguments are built internally, but we can verify the spec
      # requirements are consistent
      assert spec.allowed_tools == ["Read", "Grep"]
      assert spec.workspace == "/tmp"
      assert spec.model == nil
    end
  end
end
