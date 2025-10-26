defmodule PrismaticWeb.MCPPubSubControllerTest do
  use PrismaticWeb.ConnCase
  use ExUnit.Case, async: false

  setup do
    # Enable MCP for tests
    Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

    # Ensure ETS tables exist for testing
    if :ets.whereis(:mcp_instances) == :undefined do
      :ets.new(:mcp_instances, [:set, :public, :named_table])
    end

    if :ets.whereis(:mcp_subscriptions) == :undefined do
      :ets.new(:mcp_subscriptions, [:set, :public, :named_table])
    end

    # Clean up ETS tables before each test
    :ets.delete_all_objects(:mcp_instances)
    :ets.delete_all_objects(:mcp_subscriptions)

    :ok
  end

  describe "handshake/2" do
    test "registers instance successfully with all parameters", %{conn: conn} do
      params = %{
        "name" => "Claude Code Instance",
        "host" => "localhost",
        "capabilities" => ["blackboard", "agents", "chat"]
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 200)
      assert String.starts_with?(response["instance_id"], "mcp_instance_")
      assert is_map(response["capabilities"])
      assert is_list(response["pubsub_topics"])
      assert response["heartbeat_interval_ms"] == 10_000

      # Verify instance was stored in ETS
      [{instance_id, instance_data}] = :ets.tab2list(:mcp_instances)
      assert String.starts_with?(instance_id, "mcp_instance_")
      assert instance_data.name == "Claude Code Instance"
      assert instance_data.host == "localhost"
      assert instance_data.capabilities == ["blackboard", "agents", "chat"]
    end

    test "uses default empty capabilities when not provided", %{conn: conn} do
      params = %{
        "name" => "Simple Instance",
        "host" => "example.com"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 200)
      assert String.starts_with?(response["instance_id"], "mcp_instance_")

      # Verify default capabilities
      [{_instance_id, instance_data}] = :ets.tab2list(:mcp_instances)
      assert instance_data.capabilities == []
    end

    test "returns system capabilities in response", %{conn: conn} do
      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 200)
      capabilities = response["capabilities"]

      assert is_list(capabilities["tools"])
      assert "blackboard.put" in capabilities["tools"]
      assert "pubsub.pub" in capabilities["tools"]
      assert "agent.invoke" in capabilities["tools"]
    end

    test "returns available PubSub topics", %{conn: conn} do
      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 200)
      topics = response["pubsub_topics"]

      assert "mcp:broadcast" in topics
      assert "mcp:system" in topics
      assert "mcp:blackboard" in topics
      assert "mcp:agents" in topics
      assert "mcp:coordination" in topics
    end

    test "returns error when name is missing", %{conn: conn} do
      params = %{
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "validation_error"
      assert response["error"]["message"] =~ "missing_name"
    end

    test "returns error when name is empty", %{conn: conn} do
      params = %{
        "name" => "   ",
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "validation_error"
    end

    test "returns error when host is missing", %{conn: conn} do
      params = %{
        "name" => "Test Instance"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "validation_error"
      assert response["error"]["message"] =~ "missing_host"
    end

    test "trims whitespace from name and host", %{conn: conn} do
      params = %{
        "name" => "  Trimmed Instance  ",
        "host" => "  localhost  "
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      assert json_response(conn, 200)

      [{_instance_id, instance_data}] = :ets.tab2list(:mcp_instances)
      assert instance_data.name == "Trimmed Instance"
      assert instance_data.host == "localhost"
    end

    test "generates unique instance IDs for multiple handshakes", %{conn: conn} do
      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      conn1 = post(build_conn(), ~p"/api/mcp/handshake", params)
      conn2 = post(build_conn(), ~p"/api/mcp/handshake", params)
      conn3 = post(build_conn(), ~p"/api/mcp/handshake", params)

      id1 = json_response(conn1, 200)["instance_id"]
      id2 = json_response(conn2, 200)["instance_id"]
      id3 = json_response(conn3, 200)["instance_id"]

      assert id1 != id2
      assert id2 != id3
      assert id1 != id3
    end
  end

  describe "pub/2" do
    test "publishes event successfully to valid topic", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents",
        "event_type" => "agent_started",
        "data" => %{"agent_id" => "osint_001", "status" => "ready"},
        "instance_id" => "mcp_instance_abc123",
        "correlation_id" => "task_456"
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["topic"] == "mcp:agents"
      assert is_binary(response["timestamp"])
    end

    test "publishes event without optional parameters", %{conn: conn} do
      params = %{
        "topic" => "mcp:system",
        "event_type" => "system_event",
        "data" => %{"status" => "ok"}
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["topic"] == "mcp:system"
    end

    test "handles all standard MCP topics", %{conn: conn} do
      topics = [
        "mcp:broadcast",
        "mcp:system",
        "mcp:blackboard",
        "mcp:agents",
        "mcp:exec",
        "mcp:coordination",
        "mcp:artifacts",
        "mcp:discovery"
      ]

      for topic <- topics do
        params = %{
          "topic" => topic,
          "event_type" => "test_event",
          "data" => %{}
        }

        conn = post(build_conn(), ~p"/api/mcp/pub", params)
        response = json_response(conn, 200)
        assert response["success"] == true
        assert response["topic"] == topic
      end
    end

    test "returns error for topic without mcp: prefix", %{conn: conn} do
      params = %{
        "topic" => "invalid:topic",
        "event_type" => "test",
        "data" => %{}
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "publish_error"
      assert response["error"]["message"] =~ "must start with 'mcp:'"
    end

    test "returns error for nil topic", %{conn: conn} do
      params = %{
        "event_type" => "test",
        "data" => %{}
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "publish_error"
    end

    test "includes correlation_id in event", %{conn: conn} do
      # We can't easily verify PubSub broadcast in tests without subscribing,
      # but we can verify the endpoint succeeds with correlation_id
      params = %{
        "topic" => "mcp:coordination",
        "event_type" => "task_assigned",
        "data" => %{"task_id" => "task_123"},
        "correlation_id" => "correlation_xyz"
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      assert json_response(conn, 200)["success"] == true
    end

    test "includes reply_to in event", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents",
        "event_type" => "request",
        "data" => %{"action" => "status"},
        "reply_to" => "mcp:agents:responses"
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      assert json_response(conn, 200)["success"] == true
    end

    test "timestamp is in ISO8601 format", %{conn: conn} do
      params = %{
        "topic" => "mcp:system",
        "event_type" => "test",
        "data" => %{}
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end
  end

  describe "sub/2" do
    setup do
      # Create a test instance for subscription tests
      instance_id = "mcp_instance_test123"

      :ets.insert(:mcp_instances, {
        instance_id,
        %{
          name: "Test Instance",
          host: "localhost",
          registered_at: DateTime.utc_now()
        }
      })

      %{instance_id: instance_id}
    end

    test "subscribes to topic successfully", %{conn: conn, instance_id: instance_id} do
      params = %{
        "topic" => "mcp:coordination",
        "instance_id" => instance_id
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["topic"] == "mcp:coordination"
      assert response["instance_id"] == instance_id
      assert is_binary(response["timestamp"])

      # Verify subscription was stored in ETS
      assert :ets.lookup(:mcp_subscriptions, {instance_id, "mcp:coordination"}) != []
    end

    test "allows multiple subscriptions for same instance", %{conn: conn, instance_id: instance_id} do
      topics = ["mcp:agents", "mcp:coordination", "mcp:system"]

      for topic <- topics do
        params = %{
          "topic" => topic,
          "instance_id" => instance_id
        }

        conn = post(build_conn(), ~p"/api/mcp/sub", params)
        assert json_response(conn, 200)["success"] == true
      end

      # Verify all subscriptions stored
      assert :ets.lookup(:mcp_subscriptions, {instance_id, "mcp:agents"}) != []
      assert :ets.lookup(:mcp_subscriptions, {instance_id, "mcp:coordination"}) != []
      assert :ets.lookup(:mcp_subscriptions, {instance_id, "mcp:system"}) != []
    end

    test "returns error for topic without mcp: prefix", %{conn: conn, instance_id: instance_id} do
      params = %{
        "topic" => "invalid:topic",
        "instance_id" => instance_id
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "subscribe_error"
    end

    test "returns error for invalid instance_id format", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents",
        "instance_id" => "invalid_format"
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "subscribe_error"
      assert response["error"]["message"] =~ "Invalid instance_id format"
    end

    test "returns error when instance_id is nil", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents"
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "subscribe_error"
    end
  end

  describe "unsub/2" do
    setup do
      # Create a test instance with existing subscription
      instance_id = "mcp_instance_test123"
      topic = "mcp:coordination"

      :ets.insert(:mcp_instances, {
        instance_id,
        %{name: "Test Instance", host: "localhost"}
      })

      :ets.insert(:mcp_subscriptions, {
        {instance_id, topic},
        %{subscribed_at: DateTime.utc_now()}
      })

      %{instance_id: instance_id, topic: topic}
    end

    test "unsubscribes from topic successfully", %{conn: conn, instance_id: instance_id, topic: topic} do
      params = %{
        "topic" => topic,
        "instance_id" => instance_id
      }

      conn = post(conn, ~p"/api/mcp/unsub", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["topic"] == topic
      assert response["instance_id"] == instance_id

      # Verify subscription was removed from ETS
      assert :ets.lookup(:mcp_subscriptions, {instance_id, topic}) == []
    end

    test "handles unsubscribe from non-existent subscription", %{conn: conn, instance_id: instance_id} do
      params = %{
        "topic" => "mcp:agents",
        "instance_id" => instance_id
      }

      conn = post(conn, ~p"/api/mcp/unsub", params)

      # Should still succeed even if subscription didn't exist
      response = json_response(conn, 200)
      assert response["success"] == true
    end

    test "returns error for topic without mcp: prefix", %{conn: conn, instance_id: instance_id} do
      params = %{
        "topic" => "invalid:topic",
        "instance_id" => instance_id
      }

      conn = post(conn, ~p"/api/mcp/unsub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "unsubscribe_error"
    end

    test "returns error for invalid instance_id format", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents",
        "instance_id" => "invalid_format"
      }

      conn = post(conn, ~p"/api/mcp/unsub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "unsubscribe_error"
    end

    test "allows unsubscribing from multiple topics", %{conn: conn, instance_id: instance_id} do
      # Add multiple subscriptions
      topics = ["mcp:agents", "mcp:system", "mcp:blackboard"]

      for topic <- topics do
        :ets.insert(:mcp_subscriptions, {
          {instance_id, topic},
          %{subscribed_at: DateTime.utc_now()}
        })
      end

      # Unsubscribe from all
      for topic <- topics do
        params = %{
          "topic" => topic,
          "instance_id" => instance_id
        }

        conn = post(build_conn(), ~p"/api/mcp/unsub", params)
        assert json_response(conn, 200)["success"] == true
      end

      # Verify all removed
      for topic <- topics do
        assert :ets.lookup(:mcp_subscriptions, {instance_id, topic}) == []
      end
    end
  end

  describe "resources/2" do
    test "returns all resource categories", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      response = json_response(conn, 200)
      assert is_list(response["blackboard_frames"])
      assert is_list(response["societies"])
      assert is_list(response["rooms"])
      assert is_list(response["pubsub_topics"])
    end

    test "includes expected blackboard frames", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      response = json_response(conn, 200)
      frames = response["blackboard_frames"]

      # Should include common frames (depends on Blackboard.list_frames implementation)
      assert is_list(frames)
    end

    test "includes expected societies", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      response = json_response(conn, 200)
      societies = response["societies"]

      assert "osint" in societies
      assert "legal" in societies
      assert "analytics" in societies
      assert "development" in societies
    end

    test "includes expected rooms", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      response = json_response(conn, 200)
      rooms = response["rooms"]

      assert "agents" in rooms
      assert "coordination" in rooms
      assert "chat" in rooms
      assert "tasks" in rooms
    end

    test "includes all PubSub topics", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      response = json_response(conn, 200)
      topics = response["pubsub_topics"]

      assert "mcp:broadcast" in topics
      assert "mcp:system" in topics
      assert "mcp:blackboard" in topics
      assert "mcp:agents" in topics
      assert "mcp:coordination" in topics
    end

    test "handles request without parameters", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/resources")

      assert json_response(conn, 200)
    end
  end

  describe "authentication and authorization" do
    test "blocks requests when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      assert json_response(conn, 404)["error"]["type"] == "not_found"
    end

    test "allows requests when authentication is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)
      assert json_response(conn, 200)
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for handshake", %{conn: conn} do
      :telemetry.attach_many(
        "handshake-test",
        [
          [:prismatic, :mcp, :handshake, :start],
          [:prismatic, :mcp, :handshake, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      params = %{
        "name" => "Test Instance",
        "host" => "localhost"
      }

      post(conn, ~p"/api/mcp/handshake", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :handshake, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :handshake, :stop]}

      :telemetry.detach("handshake-test")
    end

    test "emits telemetry events for pub", %{conn: conn} do
      :telemetry.attach_many(
        "pub-test",
        [
          [:prismatic, :mcp, :pub, :start],
          [:prismatic, :mcp, :pub, :stop]
        ],
        fn event, _measurements, metadata, _config ->
          send(self(), {:telemetry, event, metadata})
        end,
        nil
      )

      params = %{
        "topic" => "mcp:agents",
        "event_type" => "test",
        "data" => %{}
      }

      post(conn, ~p"/api/mcp/pub", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :pub, :start], metadata}
      assert metadata.topic == "mcp:agents"

      assert_receive {:telemetry, [:prismatic, :mcp, :pub, :stop], _metadata}

      :telemetry.detach("pub-test")
    end
  end

  describe "edge cases and error handling" do
    test "handshake handles non-string name", %{conn: conn} do
      params = %{
        "name" => 12_345,
        "host" => "localhost"
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "validation_error"
    end

    test "handshake handles non-string host", %{conn: conn} do
      params = %{
        "name" => "Test",
        "host" => 12_345
      }

      conn = post(conn, ~p"/api/mcp/handshake", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "validation_error"
    end

    test "pub handles non-string topic", %{conn: conn} do
      params = %{
        "topic" => 12_345,
        "event_type" => "test",
        "data" => %{}
      }

      conn = post(conn, ~p"/api/mcp/pub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "publish_error"
    end

    test "sub handles non-string topic", %{conn: conn} do
      params = %{
        "topic" => 12_345,
        "instance_id" => "mcp_instance_test"
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "subscribe_error"
    end

    test "sub handles non-string instance_id", %{conn: conn} do
      params = %{
        "topic" => "mcp:agents",
        "instance_id" => 12_345
      }

      conn = post(conn, ~p"/api/mcp/sub", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "subscribe_error"
    end
  end
end
