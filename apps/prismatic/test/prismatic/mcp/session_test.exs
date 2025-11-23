defmodule Prismatic.MCP.SessionTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Session

  setup do
    {:ok, pid} = start_supervised(Session)
    %{session_pid: pid}
  end

  describe "create/2" do
    test "creates a new session with valid parameters" do
      metadata = %{
        host: "localhost:4000",
        capabilities: ["code_generation", "testing"],
        version: "1.0.0"
      }

      assert {:ok, session_id} = Session.create("claude-code-1", metadata)
      assert is_binary(session_id)
      assert String.starts_with?(session_id, "session_")
    end

    test "creates session with empty metadata" do
      assert {:ok, session_id} = Session.create("test-client")
      assert is_binary(session_id)
    end

    test "generated session IDs are unique" do
      {:ok, id1} = Session.create("client-1")
      {:ok, id2} = Session.create("client-2")

      assert id1 != id2
    end

    test "stores client metadata correctly" do
      metadata = %{host: "example.com", version: "2.0"}
      {:ok, session_id} = Session.create("test-client", metadata)

      {:ok, session} = Session.get(session_id)
      assert session.metadata == metadata
    end
  end

  describe "get/1" do
    test "retrieves existing session", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client", %{test: true})

      {:ok, session} = Session.get(session_id)

      assert session.id == session_id
      assert session.client_name == "test-client"
      assert session.metadata == %{test: true}
      assert session.state == :active
      assert %DateTime{} = session.created_at
      assert %DateTime{} = session.last_activity
    end

    test "returns error for non-existent session", %{session_pid: _pid} do
      assert {:error, :not_found} = Session.get("nonexistent_session_id")
    end

    test "session contains all required fields", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test", %{})
      {:ok, session} = Session.get(session_id)

      assert Map.has_key?(session, :id)
      assert Map.has_key?(session, :client_name)
      assert Map.has_key?(session, :metadata)
      assert Map.has_key?(session, :created_at)
      assert Map.has_key?(session, :last_activity)
      assert Map.has_key?(session, :state)
      assert Map.has_key?(session, :context)
      assert Map.has_key?(session, :executions)
      assert Map.has_key?(session, :execution_count)
    end
  end

  describe "list_active/0" do
    test "returns empty list when no sessions exist", %{session_pid: _pid} do
      assert [] = Session.list_active()
    end

    test "lists all active sessions", %{session_pid: _pid} do
      {:ok, _id1} = Session.create("client-1")
      {:ok, _id2} = Session.create("client-2")
      {:ok, _id3} = Session.create("client-3")

      sessions = Session.list_active()
      assert length(sessions) == 3
      assert Enum.all?(sessions, &(&1.state == :active))
    end

    test "excludes terminated sessions", %{session_pid: _pid} do
      {:ok, id1} = Session.create("client-1")
      {:ok, id2} = Session.create("client-2")

      Session.terminate(id1)

      sessions = Session.list_active()
      assert length(sessions) == 1
      assert hd(sessions).id == id2
    end
  end

  describe "update_context/2" do
    test "updates session context with new data", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      assert :ok =
               Session.update_context(session_id, %{
                 last_tool: "system.health",
                 frame: "agents"
               })

      {:ok, session} = Session.get(session_id)
      assert session.context.last_tool == "system.health"
      assert session.context.frame == "agents"
    end

    test "merges context updates with existing data", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      Session.update_context(session_id, %{key1: "value1"})
      Session.update_context(session_id, %{key2: "value2"})

      {:ok, session} = Session.get(session_id)
      assert session.context.key1 == "value1"
      assert session.context.key2 == "value2"
    end

    test "overwrites existing keys on update", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      Session.update_context(session_id, %{status: "initializing"})
      Session.update_context(session_id, %{status: "ready"})

      {:ok, session} = Session.get(session_id)
      assert session.context.status == "ready"
    end

    test "returns error for non-existent session", %{session_pid: _pid} do
      assert {:error, :not_found} = Session.update_context("fake_id", %{})
    end

    test "updates last_activity timestamp", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      {:ok, before} = Session.get(session_id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      Session.update_context(session_id, %{test: true})

      {:ok, after_update} = Session.get(session_id)
      assert DateTime.compare(after_update.last_activity, before.last_activity) == :gt
    end
  end

  describe "add_execution/4" do
    test "adds execution to session history", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      Session.add_execution(session_id, "exec_123", "system.health", {:ok, %{status: "healthy"}})
      # Give time for cast to process
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, session} = Session.get(session_id)
      assert length(session.executions) == 1
      assert session.execution_count == 1

      [execution] = session.executions
      assert execution.id == "exec_123"
      assert execution.tool == "system.health"
      assert execution.result == {:ok, %{status: "healthy"}}
      assert %DateTime{} = execution.timestamp
    end

    test "maintains execution history order (newest first)", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      Session.add_execution(session_id, "exec_1", "tool_1", {:ok, 1})
      Session.add_execution(session_id, "exec_2", "tool_2", {:ok, 2})
      Session.add_execution(session_id, "exec_3", "tool_3", {:ok, 3})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, session} = Session.get(session_id)
      assert length(session.executions) == 3

      [first, second, third] = session.executions
      assert first.id == "exec_3"
      assert second.id == "exec_2"
      assert third.id == "exec_1"
    end

    test "limits execution history to maximum size", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      # Add 105 executions (max is 100)
      Enum.each(1..105, fn n ->
        Session.add_execution(session_id, "exec_#{n}", "tool", {:ok, n})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, session} = Session.get(session_id)
      assert length(session.executions) == 100
      assert session.execution_count == 105

      # Verify oldest executions are dropped
      exec_ids = Enum.map(session.executions, & &1.id)
      refute "exec_1" in exec_ids
      refute "exec_5" in exec_ids
      assert "exec_100" in exec_ids
      assert "exec_105" in exec_ids
    end

    test "handles execution with error result", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      Session.add_execution(session_id, "exec_err", "failing_tool", {:error, :timeout})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, session} = Session.get(session_id)
      [execution] = session.executions
      assert execution.result == {:error, :timeout}
    end
  end

  describe "touch/1" do
    test "updates last_activity timestamp", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      {:ok, before} = Session.get(session_id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      Session.touch(session_id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      {:ok, after_touch} = Session.get(session_id)
      assert DateTime.compare(after_touch.last_activity, before.last_activity) == :gt
    end

    test "does not fail for non-existent session", %{session_pid: _pid} do
      # Should not crash
      assert :ok = Session.touch("nonexistent_id")
    end
  end

  describe "terminate/1" do
    test "terminates active session", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      assert :ok = Session.terminate(session_id)

      {:ok, session} = Session.get(session_id)
      assert session.state == :terminated
      assert %DateTime{} = session.terminated_at
    end

    test "removes session from active list", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")

      assert length(Session.list_active()) == 1

      Session.terminate(session_id)

      assert Enum.empty?(Session.list_active())
    end

    test "returns error for non-existent session", %{session_pid: _pid} do
      assert {:error, :not_found} = Session.terminate("fake_id")
    end

    test "session remains retrievable after termination", %{session_pid: _pid} do
      {:ok, session_id} = Session.create("test-client")
      Session.terminate(session_id)

      assert {:ok, session} = Session.get(session_id)
      assert session.state == :terminated
    end
  end

  describe "get_stats/0" do
    test "returns stats for empty state", %{session_pid: _pid} do
      stats = Session.get_stats()

      assert stats.total_sessions == 0
      assert stats.active_sessions == 0
      assert stats.idle_sessions == 0
      assert stats.expired_sessions == 0
      assert stats.terminated_sessions == 0
    end

    test "counts active sessions correctly", %{session_pid: _pid} do
      Session.create("client-1")
      Session.create("client-2")
      Session.create("client-3")

      stats = Session.get_stats()
      assert stats.total_sessions == 3
      assert stats.active_sessions == 3
    end

    test "counts terminated sessions correctly", %{session_pid: _pid} do
      {:ok, id1} = Session.create("client-1")
      Session.create("client-2")

      Session.terminate(id1)

      stats = Session.get_stats()
      assert stats.total_sessions == 2
      assert stats.active_sessions == 1
      assert stats.terminated_sessions == 1
    end

    test "provides accurate session counts", %{session_pid: _pid} do
      {:ok, id1} = Session.create("client-1")
      Session.create("client-2")
      Session.create("client-3")

      Session.terminate(id1)

      stats = Session.get_stats()
      assert stats.total_sessions == 3
      assert stats.active_sessions + stats.terminated_sessions == 3
    end
  end

  describe "session lifecycle" do
    test "full lifecycle: create -> update -> execute -> terminate", %{session_pid: _pid} do
      # Create
      {:ok, session_id} = Session.create("lifecycle-test", %{test: true})
      {:ok, session} = Session.get(session_id)
      assert session.state == :active

      # Update context
      Session.update_context(session_id, %{phase: "execution"})
      {:ok, session} = Session.get(session_id)
      assert session.context.phase == "execution"

      # Add executions
      Session.add_execution(session_id, "exec_1", "tool_1", {:ok, "result"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, session} = Session.get(session_id)
      assert session.execution_count == 1

      # Terminate
      Session.terminate(session_id)
      {:ok, session} = Session.get(session_id)
      assert session.state == :terminated
    end
  end
end
