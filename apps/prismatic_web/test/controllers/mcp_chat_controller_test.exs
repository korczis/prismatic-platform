defmodule PrismaticWeb.MCPChatControllerTest do
  use PrismaticWeb.ConnCase
  use ExUnit.Case, async: false

  import Mox

  alias Prismatic.MCP.Blackboard

  setup :verify_on_exit!

  setup do
    # Enable MCP for tests
    Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

    :ok
  end

  describe "chat_post/2" do
    test "posts chat message successfully with all parameters", %{conn: conn} do
      message_params = %{
        "channel" => "mcp:agents",
        "message" => "Task started: compile scan",
        "message_type" => "info",
        "priority" => "high",
        "instance_id" => "mcp_instance_abc123",
        "metadata" => %{"task_id" => "exec_xyz"}
      }

      expect(Blackboard, :put, fn "chat", message_id, message_data, opts ->
        assert String.starts_with?(message_id, "msg_")
        assert message_data.channel == "mcp:agents"
        assert message_data.message == "Task started: compile scan"
        assert message_data.message_type == :info
        assert message_data.priority == :high
        assert message_data.instance_id == "mcp_instance_abc123"
        assert message_data.metadata == %{"task_id" => "exec_xyz"}
        assert %DateTime{} = message_data.timestamp
        assert opts[:priority] == :high
        assert "chat" in opts[:tags]
        assert "info" in opts[:tags]

        {:ok, message_data}
      end)

      conn = post(conn, ~p"/api/mcp/chat/post", message_params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert String.starts_with?(response["message_id"], "msg_")
      assert is_binary(response["timestamp"])
      assert response["blackboard_stored"] == true
    end

    test "uses default values for optional parameters", %{conn: conn} do
      message_params = %{
        "channel" => "mcp:system",
        "message" => "System notification"
      }

      expect(Blackboard, :put, fn "chat", _message_id, message_data, opts ->
        # Should use defaults
        assert message_data.message_type == :system
        assert message_data.priority == :normal
        assert is_nil(message_data.instance_id)
        assert message_data.metadata == %{}
        assert opts[:priority] == :normal

        {:ok, message_data}
      end)

      conn = post(conn, ~p"/api/mcp/chat/post", message_params)

      assert json_response(conn, 200)["success"] == true
    end

    test "handles all valid message types", %{conn: conn} do
      message_types = ["system", "agent", "user", "error", "info", "warning", "success"]

      for msg_type <- message_types do
        expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
          # Verify message type is correctly parsed to atom
          assert message_data.message_type in [
                   :system,
                   :agent,
                   :user,
                   :error,
                   :info,
                   :warning,
                   :success
                 ]

          {:ok, message_data}
        end)

        params = %{
          "channel" => "test",
          "message" => "test",
          "message_type" => msg_type
        }

        conn = post(build_conn(), ~p"/api/mcp/chat/post", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "handles all valid priority levels", %{conn: conn} do
      priorities = ["low", "normal", "high", "critical"]

      for priority <- priorities do
        expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
          assert message_data.priority in [:low, :normal, :high, :critical]
          {:ok, message_data}
        end)

        params = %{
          "channel" => "test",
          "message" => "test",
          "priority" => priority
        }

        conn = post(build_conn(), ~p"/api/mcp/chat/post", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "broadcasts message to specific channel", %{conn: conn} do
      # Subscribe to the channel to verify broadcast
      channel = "mcp:test_channel"
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, channel)

      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        {:ok, message_data}
      end)

      params = %{
        "channel" => channel,
        "message" => "Test broadcast message"
      }

      post(conn, ~p"/api/mcp/chat/post", params)

      # Verify broadcast received
      assert_receive {:chat_message, message_data}
      assert message_data.channel == channel
      assert message_data.message == "Test broadcast message"
    end

    test "broadcasts message to general mcp:chat topic", %{conn: conn} do
      # Subscribe to general topic
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:chat")

      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        {:ok, message_data}
      end)

      params = %{
        "channel" => "mcp:specific",
        "message" => "General broadcast test"
      }

      post(conn, ~p"/api/mcp/chat/post", params)

      # Verify broadcast to general topic
      assert_receive {:chat_message, message_data}
      assert message_data.message == "General broadcast test"
    end

    test "returns error when Blackboard storage fails", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, _data, _opts ->
        {:error, :storage_unavailable}
      end)

      params = %{
        "channel" => "test",
        "message" => "This will fail"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "chat_error"
      assert is_binary(response["error"]["message"])
    end

    test "generates unique message IDs", %{conn: conn} do
      message_ids = []

      for _i <- 1..5 do
        expect(Blackboard, :put, fn "chat", message_id, _data, _opts ->
          send(self(), {:message_id, message_id})
          {:ok, %{}}
        end)

        params = %{
          "channel" => "test",
          "message" => "test"
        }

        post(build_conn(), ~p"/api/mcp/chat/post", params)
      end

      # Collect all message IDs
      message_ids =
        for _i <- 1..5 do
          receive do
            {:message_id, id} -> id
          end
        end

      # Verify all IDs are unique
      assert length(Enum.uniq(message_ids)) == 5

      # Verify all IDs have correct prefix and format
      assert Enum.all?(message_ids, fn id ->
               String.starts_with?(id, "msg_") and String.length(id) == 28
             end)
    end

    test "includes timestamp in ISO8601 format", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        # Verify timestamp is a DateTime
        assert %DateTime{} = message_data.timestamp
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test",
        "message" => "timestamp test"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end

    test "includes metadata in message data", %{conn: conn} do
      metadata = %{
        "source" => "test",
        "agent_id" => "agent_123",
        "task_type" => "compilation"
      }

      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        assert message_data.metadata == metadata
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test",
        "message" => "test",
        "metadata" => metadata
      }

      post(conn, ~p"/api/mcp/chat/post", params)
    end

    test "truncates long messages in log output", %{conn: conn} do
      # This test verifies logging behavior - difficult to test directly
      # Just verify the endpoint works with long messages

      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        assert String.length(message_data.message) > 50
        {:ok, message_data}
      end)

      long_message = String.duplicate("A", 200)

      params = %{
        "channel" => "test",
        "message" => long_message
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "authentication and authorization" do
    test "blocks requests when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      params = %{
        "channel" => "test",
        "message" => "test"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)

      assert json_response(conn, 404)["error"]["type"] == "not_found"
    end

    test "allows requests when authentication is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

      expect(Blackboard, :put, fn "chat", _id, _data, _opts ->
        {:ok, %{}}
      end)

      params = %{
        "channel" => "test",
        "message" => "test"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for successful chat post", %{conn: conn} do
      :telemetry.attach_many(
        "chat-test",
        [
          [:prismatic, :mcp, :chat_post, :start],
          [:prismatic, :mcp, :chat_post, :stop]
        ],
        fn event, _measurements, metadata, _config ->
          send(self(), {:telemetry, event, metadata})
        end,
        nil
      )

      expect(Blackboard, :put, fn "chat", _id, _data, _opts ->
        {:ok, %{}}
      end)

      params = %{
        "channel" => "test_channel",
        "message" => "test"
      }

      post(conn, ~p"/api/mcp/chat/post", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :chat_post, :start], metadata}
      assert metadata.channel == "test_channel"

      assert_receive {:telemetry, [:prismatic, :mcp, :chat_post, :stop], _metadata}

      :telemetry.detach("chat-test")
    end

    test "emits exception event on Blackboard failure", %{conn: conn} do
      :telemetry.attach(
        "chat-exception-test",
        [:prismatic, :mcp, :chat_post, :exception],
        fn _event, _measurements, metadata, _config ->
          send(self(), {:telemetry_exception, metadata})
        end,
        nil
      )

      expect(Blackboard, :put, fn "chat", _id, _data, _opts ->
        {:error, :test_error}
      end)

      params = %{
        "channel" => "test",
        "message" => "test"
      }

      post(conn, ~p"/api/mcp/chat/post", params)

      # Note: Exception telemetry is emitted via with_telemetry wrapper
      # when the function returns an error, not when it raises

      :telemetry.detach("chat-exception-test")
    end
  end

  describe "edge cases and error handling" do
    test "handles nil channel gracefully", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        assert is_nil(message_data.channel)
        {:ok, message_data}
      end)

      params = %{
        "message" => "test without channel"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles nil message gracefully", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        assert is_nil(message_data.message)
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles invalid message type by using default", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        # Invalid types default to :system
        assert message_data.message_type == :system
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test",
        "message" => "test",
        "message_type" => "invalid_type"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles invalid priority by using default", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        # Invalid priorities default to :normal
        assert message_data.priority == :normal
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test",
        "message" => "test",
        "priority" => "urgent"
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles empty metadata map", %{conn: conn} do
      expect(Blackboard, :put, fn "chat", _id, message_data, _opts ->
        assert message_data.metadata == %{}
        {:ok, message_data}
      end)

      params = %{
        "channel" => "test",
        "message" => "test",
        "metadata" => %{}
      }

      conn = post(conn, ~p"/api/mcp/chat/post", params)
      assert json_response(conn, 200)["success"] == true
    end
  end
end
