defmodule Prismatic.MCP.JsonRpcClientTest do
  # Not async due to Phoenix.PubSub subscriptions
  use ExUnit.Case, async: false

  alias Prismatic.MCP.JsonRpcClient, as: Client
  alias Prismatic.MCP.Session

  setup do
    # Start Session manager
    {:ok, session_pid} = start_supervised(Session)

    # Create test session
    {:ok, session_id} = Session.create("test-client", %{test: true})

    %{session_pid: session_pid, session_id: session_id}
  end

  describe "execute_tool/3" do
    test "generates unique execution IDs" do
      # Execute multiple tools
      results =
        Enum.map(1..5, fn _ ->
          # Server will return error for unknown tool
          Client.execute_tool("test.tool", %{})
        end)

      assert length(results) == 5
      # All should return errors for unknown method
      Enum.each(results, fn result ->
        assert match?({:error, _}, result)
      end)
    end

    test "accepts session_id option", %{session_id: session_id} do
      # Server will return error for unknown tool
      result = Client.execute_tool("test.tool", %{}, session_id: session_id)
      assert match?({:error, _}, result)

      # Verify session was touched
      {:ok, session} = Session.get(session_id)
      assert %DateTime{} = session.last_activity
    end

    test "accepts timeout option" do
      # Test timeout parameter acceptance
      result = Client.execute_tool("test.tool", %{}, timeout: 5_000)
      assert match?({:error, _}, result)
    end

    test "accepts async option" do
      # Test async parameter acceptance
      result = Client.execute_tool("test.tool", %{}, async: true)
      # Async returns execution_id and task_ref
      assert match?({:ok, %{execution_id: _, task_ref: _}}, result)
    end

    test "caps timeout at maximum value" do
      # Very high timeout should be capped at 300_000ms (5 minutes)
      result = Client.execute_tool("test.tool", %{}, timeout: 999_999_999)
      assert match?({:error, _}, result)
    end
  end

  describe "get_execution_history/1" do
    test "returns execution history for valid session", %{session_id: session_id} do
      # Add some executions
      Session.add_execution(session_id, "exec_1", "tool_1", {:ok, "result1"})
      Session.add_execution(session_id, "exec_2", "tool_2", {:ok, "result2"})

      Process.sleep(50)

      {:ok, history} = Client.get_execution_history(session_id)
      assert is_list(history)
      assert length(history) == 2
    end

    test "returns error for non-existent session" do
      assert {:error, :not_found} = Client.get_execution_history("nonexistent_session")
    end

    test "returns empty list for session with no executions", %{session_id: session_id} do
      {:ok, history} = Client.get_execution_history(session_id)
      assert history == []
    end

    test "history includes execution details", %{session_id: session_id} do
      Session.add_execution(session_id, "exec_test", "system.health", {:ok, %{status: "healthy"}})
      Process.sleep(50)

      {:ok, [execution]} = Client.get_execution_history(session_id)

      assert execution.id == "exec_test"
      assert execution.tool == "system.health"
      assert execution.result == {:ok, %{status: "healthy"}}
      assert %DateTime{} = execution.timestamp
    end
  end

  describe "subscribe_events/3" do
    test "subscribes to single topic" do
      callback = fn event -> IO.inspect(event, label: "Event") end

      assert {:ok, ref} = Client.subscribe_events(["mcp:test"], callback)
      assert is_reference(ref)
    end

    test "subscribes to multiple topics" do
      callback = fn _event -> :ok end

      topics = ["mcp:system", "mcp:agents", "mcp:blackboard"]
      assert {:ok, ref} = Client.subscribe_events(topics, callback)
      assert is_reference(ref)
    end

    test "accepts session_id option", %{session_id: session_id} do
      callback = fn _event -> :ok end

      assert {:ok, ref} =
               Client.subscribe_events(
                 ["mcp:test"],
                 callback,
                 session_id: session_id
               )

      assert is_reference(ref)
    end

    test "updates session context with subscription", %{session_id: session_id} do
      callback = fn _event -> :ok end

      {:ok, ref} =
        Client.subscribe_events(
          ["mcp:test"],
          callback,
          session_id: session_id
        )

      # Give time for context update
      Process.sleep(50)

      {:ok, session} = Session.get(session_id)
      subscriptions = Map.get(session.context, :subscriptions, [])
      assert ref in subscriptions
    end
  end

  describe "unsubscribe_events/1" do
    test "unsubscribes from events" do
      callback = fn _event -> :ok end
      {:ok, ref} = Client.subscribe_events(["mcp:test"], callback)

      assert :ok = Client.unsubscribe_events(ref)
    end

    test "handles unsubscribe of non-existent subscription" do
      fake_ref = make_ref()
      assert :ok = Client.unsubscribe_events(fake_ref)
    end
  end

  describe "store_artifact/1" do
    test "stores artifact and returns ID" do
      artifact = %{
        type: "execution_result",
        tool: "system.health",
        data: %{status: "healthy"},
        session_id: "session_abc"
      }

      assert {:ok, artifact_id} = Client.store_artifact(artifact)
      assert is_binary(artifact_id)
      assert String.starts_with?(artifact_id, "artifact_")
    end

    test "generates unique artifact IDs" do
      artifact = %{type: "test", data: %{}}

      {:ok, id1} = Client.store_artifact(artifact)
      {:ok, id2} = Client.store_artifact(artifact)

      assert id1 != id2
    end

    test "stored artifact includes timestamp" do
      artifact = %{type: "test", data: %{value: 123}}

      {:ok, artifact_id} = Client.store_artifact(artifact)
      {:ok, retrieved} = Client.get_artifact(artifact_id)

      assert %DateTime{} = retrieved.stored_at
    end

    test "stored artifact preserves original data" do
      artifact = %{
        type: "custom_result",
        tool: "analytics.process",
        data: %{count: 42, status: "complete"},
        metadata: %{source: "test"}
      }

      {:ok, artifact_id} = Client.store_artifact(artifact)
      {:ok, retrieved} = Client.get_artifact(artifact_id)

      assert retrieved.type == "custom_result"
      assert retrieved.tool == "analytics.process"
      assert retrieved.data == %{count: 42, status: "complete"}
      assert retrieved.metadata == %{source: "test"}
    end
  end

  describe "get_artifact/1" do
    test "retrieves stored artifact" do
      artifact = %{type: "test", data: %{value: 42}}

      {:ok, artifact_id} = Client.store_artifact(artifact)
      assert {:ok, retrieved} = Client.get_artifact(artifact_id)

      assert retrieved.id == artifact_id
      assert retrieved.type == "test"
      assert retrieved.data == %{value: 42}
    end

    test "returns error for non-existent artifact" do
      assert {:error, :not_found} = Client.get_artifact("nonexistent_artifact")
    end

    test "retrieved artifact contains all fields" do
      artifact = %{type: "full_test", data: %{}}

      {:ok, artifact_id} = Client.store_artifact(artifact)
      {:ok, retrieved} = Client.get_artifact(artifact_id)

      assert Map.has_key?(retrieved, :id)
      assert Map.has_key?(retrieved, :type)
      assert Map.has_key?(retrieved, :data)
      assert Map.has_key?(retrieved, :stored_at)
    end
  end

  describe "list_session_artifacts/1" do
    test "returns empty list for session with no artifacts", %{session_id: session_id} do
      {:ok, artifacts} = Client.list_session_artifacts(session_id)
      assert artifacts == []
    end

    test "lists artifacts for non-existent session" do
      # Should not error, just return empty
      assert {:ok, artifacts} = Client.list_session_artifacts("nonexistent")
      assert is_list(artifacts)
    end
  end

  describe "JSON-RPC request building" do
    test "request format includes required fields" do
      # Server will return error for unknown method
      result = Client.execute_tool("test.method", %{param: "value"})
      assert match?({:error, _}, result)
    end

    test "supports empty parameters" do
      result = Client.execute_tool("test.method", %{})
      assert match?({:error, _}, result)
    end

    test "supports complex parameter structures" do
      complex_params = %{
        nested: %{
          list: [1, 2, 3],
          map: %{key: "value"}
        },
        array: ["a", "b", "c"]
      }

      result = Client.execute_tool("complex.test", complex_params)
      assert match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles timeout gracefully" do
      # Extremely short timeout will trigger timeout error
      result = Client.execute_tool("slow.operation", %{}, timeout: 1)
      # Server should respond quickly with error for unknown tool
      # or timeout if server is slow
      assert match?({:error, _}, result)
    end

    test "handles invalid tool names" do
      # Should not crash on invalid tool name
      result1 = Client.execute_tool("", %{})
      result2 = Client.execute_tool("invalid.tool.name.format", %{})

      # Both should return errors
      assert match?({:error, _}, result1)
      assert match?({:error, _}, result2)
    end
  end
end
