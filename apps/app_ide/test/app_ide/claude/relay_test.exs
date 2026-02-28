defmodule AppIde.Claude.RelayTest do
  use ExUnit.Case, async: false

  alias AppIde.Claude.Relay

  setup do
    # Ensure dependent processes are running
    for mod <- [AppIde.Claude.ProcessManager, AppIde.Claude.Relay] do
      case GenServer.whereis(mod) do
        nil -> {:ok, _pid} = mod.start_link([])
        _pid -> :ok
      end
    end

    # Clean ETS tables
    for table <- [:app_ide_claude_relay_jobs, :app_ide_claude_processes] do
      case :ets.whereis(table) do
        :undefined -> :ok
        _ -> :ets.delete_all_objects(table)
      end
    end

    # Subscribe to PubSub for test assertions
    session_id = "test_relay_ses_#{System.unique_integer([:positive])}"
    Phoenix.PubSub.subscribe(AppIde.PubSub, "claude:session:#{session_id}")

    # Configure workspace allowlist
    Application.put_env(:app_ide, :workspace_allowlist, [System.tmp_dir!()])

    on_exit(fn ->
      Application.delete_env(:app_ide, :workspace_allowlist)
    end)

    %{session_id: session_id}
  end

  describe "submit_job/2" do
    test "validates workspace allowlist", %{session_id: session_id} do
      params = %{type: :analyze, workspace: "/not/allowed/path"}

      assert {:error, :workspace_not_allowed} = Relay.submit_job(session_id, params)
    end

    test "validates required type parameter", %{session_id: session_id} do
      params = %{workspace: System.tmp_dir!()}

      assert {:error, :missing_type} = Relay.submit_job(session_id, params)
    end

    test "validates job type", %{session_id: session_id} do
      params = %{type: :invalid_type, workspace: System.tmp_dir!()}

      assert {:error, {:invalid_job_type, :invalid_type}} =
               Relay.submit_job(session_id, params)
    end

    test "validates workspace is provided", %{session_id: session_id} do
      params = %{type: :analyze}

      assert {:error, :workspace_required} = Relay.submit_job(session_id, params)
    end

    test "enforces concurrency limits", %{session_id: session_id} do
      Application.put_env(:app_ide, :max_concurrent_relay_jobs, 0)

      params = %{type: :analyze, workspace: System.tmp_dir!()}

      assert {:error, :max_concurrent_relay_jobs} =
               Relay.submit_job(session_id, params)

      Application.delete_env(:app_ide, :max_concurrent_relay_jobs)
    end
  end

  describe "cancel_job/1" do
    test "returns error for non-existent job" do
      assert {:error, :not_found} = Relay.cancel_job("nonexistent")
    end
  end

  describe "get_job/1" do
    test "returns error for non-existent job" do
      assert {:error, :not_found} = Relay.get_job("nonexistent")
    end
  end

  describe "list_jobs/1" do
    test "returns empty list for session with no jobs", %{session_id: session_id} do
      assert Relay.list_jobs(session_id) == []
    end
  end

  describe "get_artifacts/1" do
    test "returns error for non-existent job" do
      assert {:error, :not_found} = Relay.get_artifacts("nonexistent")
    end
  end

  describe "process output handling" do
    test "relay processes output and updates parser state" do
      # Simulate the internal message flow by inserting a relay job entry
      # and sending it process output
      job_id = "claude_test_output_#{System.unique_integer([:positive])}"
      session_id = "test_output_ses"

      spec = %{
        type: :analyze,
        prompt: "test",
        allowed_tools: [],
        timeout_ms: 60_000,
        workspace: "/tmp",
        model: nil,
        max_turns: 3
      }

      entry = %{
        job_id: job_id,
        session_id: session_id,
        process_id: "proc_test",
        spec: spec,
        parser: AppIde.Claude.StreamParser.new(),
        status: :running,
        started_at: DateTime.utc_now(),
        completed_at: nil,
        artifacts: [],
        error: nil
      }

      :ets.insert(:app_ide_claude_relay_jobs, {job_id, entry})

      # Subscribe
      Phoenix.PubSub.subscribe(
        AppIde.PubSub,
        "claude:session:#{session_id}"
      )

      # Simulate output arriving
      json =
        ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "test output"}]}}\n)

      send(
        GenServer.whereis(Relay),
        {:process_output, job_id, {:stdout, json}}
      )

      # Give it time to process
      Process.sleep(50)

      # Verify parser state was updated
      {:ok, updated} = Relay.get_job(job_id)
      assert updated.parser.full_text == "test output"
    end
  end

  describe "process completion handling" do
    test "relay extracts artifacts on completion" do
      job_id = "claude_test_complete_#{System.unique_integer([:positive])}"
      session_id = "test_complete_ses"

      parser = %{
        AppIde.Claude.StreamParser.new()
        | full_text: """
          ```diff
          -old
          +new
          ```
          """,
          buffer: ""
      }

      spec = %{
        type: :analyze,
        prompt: "test",
        allowed_tools: [],
        timeout_ms: 60_000,
        workspace: "/tmp",
        model: nil,
        max_turns: 3
      }

      entry = %{
        job_id: job_id,
        session_id: session_id,
        process_id: "proc_test",
        spec: spec,
        parser: parser,
        status: :running,
        started_at: DateTime.utc_now(),
        completed_at: nil,
        artifacts: [],
        error: nil
      }

      :ets.insert(:app_ide_claude_relay_jobs, {job_id, entry})

      # Subscribe
      Phoenix.PubSub.subscribe(
        AppIde.PubSub,
        "claude:session:#{session_id}"
      )

      # Simulate completion
      send(
        GenServer.whereis(Relay),
        {:process_complete, job_id, {:ok, 0}}
      )

      # Give it time to process
      Process.sleep(50)

      # Verify completion state
      {:ok, completed} = Relay.get_job(job_id)
      assert completed.status == :completed
      assert completed.completed_at != nil
      assert completed.artifacts != []

      diff_artifacts =
        Enum.filter(completed.artifacts, &(&1.type == :diff))

      assert diff_artifacts != []
    end

    test "relay handles failed processes" do
      job_id = "claude_test_fail_#{System.unique_integer([:positive])}"
      session_id = "test_fail_ses"

      spec = %{
        type: :analyze,
        prompt: "test",
        allowed_tools: [],
        timeout_ms: 60_000,
        workspace: "/tmp",
        model: nil,
        max_turns: 3
      }

      entry = %{
        job_id: job_id,
        session_id: session_id,
        process_id: "proc_test",
        spec: spec,
        parser: AppIde.Claude.StreamParser.new(),
        status: :running,
        started_at: DateTime.utc_now(),
        completed_at: nil,
        artifacts: [],
        error: nil
      }

      :ets.insert(:app_ide_claude_relay_jobs, {job_id, entry})

      # Simulate failure
      send(
        GenServer.whereis(Relay),
        {:process_complete, job_id, {:error, :timeout}}
      )

      Process.sleep(50)

      {:ok, failed} = Relay.get_job(job_id)
      assert failed.status == :failed
      assert failed.error == :timeout
    end
  end
end
