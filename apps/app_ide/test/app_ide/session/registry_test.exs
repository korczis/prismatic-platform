defmodule AppIde.Session.RegistryTest do
  use ExUnit.Case, async: false

  alias AppIde.Session.Registry

  setup do
    # Start the registry if not already started
    case GenServer.whereis(Registry) do
      nil ->
        {:ok, _pid} = Registry.start_link([])
        :ok

      _pid ->
        :ok
    end

    # Clean ETS table
    :ets.delete_all_objects(:app_ide_sessions)

    # Set up a test workspace allowlist
    Application.put_env(:app_ide, :workspace_allowlist, ["/tmp/test_workspace"])

    on_exit(fn ->
      Application.delete_env(:app_ide, :workspace_allowlist)
    end)

    :ok
  end

  describe "create_session/2" do
    test "creates a session for an allowed workspace" do
      assert {:ok, session_id} = Registry.create_session("/tmp/test_workspace")
      assert is_binary(session_id)
      assert String.starts_with?(session_id, "ses_")
    end

    test "rejects sessions for disallowed workspaces" do
      assert {:error, :workspace_not_allowed} =
               Registry.create_session("/etc/forbidden")
    end

    test "enforces max session limit" do
      Application.put_env(:app_ide, :max_sessions, 2)

      assert {:ok, _} = Registry.create_session("/tmp/test_workspace")
      assert {:ok, _} = Registry.create_session("/tmp/test_workspace")
      assert {:error, :max_sessions_reached} = Registry.create_session("/tmp/test_workspace")

      Application.put_env(:app_ide, :max_sessions, 10)
    end
  end

  describe "get_session/1" do
    test "retrieves an existing session" do
      {:ok, session_id} = Registry.create_session("/tmp/test_workspace")

      assert {:ok, session} = Registry.get_session(session_id)
      assert session.id == session_id
      assert session.workspace == "/tmp/test_workspace"
    end

    test "returns error for non-existent session" do
      assert {:error, :not_found} = Registry.get_session("nonexistent")
    end
  end

  describe "touch/1" do
    test "updates last_activity_at timestamp" do
      {:ok, session_id} = Registry.create_session("/tmp/test_workspace")
      {:ok, original} = Registry.get_session(session_id)

      # Small delay to ensure timestamp differs
      Process.sleep(10)
      assert :ok = Registry.touch(session_id)

      {:ok, updated} = Registry.get_session(session_id)
      assert DateTime.compare(updated.last_activity_at, original.last_activity_at) == :gt
    end
  end

  describe "destroy_session/1" do
    test "removes a session" do
      {:ok, session_id} = Registry.create_session("/tmp/test_workspace")
      assert :ok = Registry.destroy_session(session_id)
      assert {:error, :not_found} = Registry.get_session(session_id)
    end
  end

  describe "list_sessions/0" do
    test "lists all active sessions" do
      {:ok, _} = Registry.create_session("/tmp/test_workspace")
      {:ok, _} = Registry.create_session("/tmp/test_workspace")

      sessions = Registry.list_sessions()
      assert length(sessions) == 2
    end
  end

  describe "active_count/0" do
    test "returns the count of active sessions" do
      assert Registry.active_count() == 0

      {:ok, _} = Registry.create_session("/tmp/test_workspace")
      assert Registry.active_count() == 1

      {:ok, _} = Registry.create_session("/tmp/test_workspace")
      assert Registry.active_count() == 2
    end
  end
end
