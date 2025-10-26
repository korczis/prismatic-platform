defmodule PrismaticWeb.MCPBlackboardControllerTest do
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

  describe "blackboard_put/2" do
    test "stores message successfully with all parameters", %{conn: conn} do
      frame = "coordination"
      key = "task_assignment_123"
      value = %{"agent_id" => "osint_001", "task" => "analyze target", "status" => "assigned"}

      expect(Blackboard, :put, fn ^frame, ^key, ^value, opts ->
        assert Keyword.get(opts, :priority) == :high
        assert Keyword.get(opts, :ttl) == 3600
        assert Keyword.get(opts, :tags) == ["coordination", "assignment"]
        assert Keyword.get(opts, :metadata) == %{"source" => "ui"}

        {:ok, %{key: key, value: value, priority: :high, created_at: DateTime.utc_now()}}
      end)

      params = %{
        "frame" => frame,
        "key" => key,
        "value" => value,
        "priority" => "high",
        "ttl" => 3600,
        "tags" => ["coordination", "assignment"],
        "metadata" => %{"source" => "ui"}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["message"]["key"] == key
      assert is_binary(response["timestamp"])
    end

    test "uses default values for optional parameters", %{conn: conn} do
      frame = "tasks"
      key = "task_001"
      value = %{"description" => "Test task"}

      expect(Blackboard, :put, fn ^frame, ^key, ^value, opts ->
        # Should use defaults (priority: normal, no ttl, no tags, no metadata)
        # Empty list means no optional parameters were added
        assert opts == [] or Keyword.get(opts, :priority, :normal) == :normal

        {:ok, %{key: key, value: value}}
      end)

      params = %{
        "frame" => frame,
        "key" => key,
        "value" => value
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)

      assert json_response(conn, 200)["success"] == true
    end

    test "handles all valid priority levels", %{conn: conn} do
      priorities = ["low", "normal", "high", "critical"]

      for priority <- priorities do
        expect(Blackboard, :put, fn _frame, _key, _value, opts ->
          assert Keyword.get(opts, :priority) in [:low, :normal, :high, :critical]
          {:ok, %{key: "test"}}
        end)

        params = %{
          "frame" => "test",
          "key" => "test_#{priority}",
          "value" => %{},
          "priority" => priority
        }

        conn = post(build_conn(), ~p"/api/mcp/blackboard/put", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "returns error when storage fails", %{conn: conn} do
      expect(Blackboard, :put, fn _frame, _key, _value, _opts ->
        {:error, :storage_unavailable}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "blackboard_error"
      assert is_binary(response["error"]["message"])
    end

    test "includes TTL in options when provided", %{conn: conn} do
      ttl = 7200

      expect(Blackboard, :put, fn _frame, _key, _value, opts ->
        assert Keyword.get(opts, :ttl) == ttl
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{},
        "ttl" => ttl
      }

      post(conn, ~p"/api/mcp/blackboard/put", params)
    end

    test "includes tags in options when provided", %{conn: conn} do
      tags = ["coordination", "urgent", "agent-assigned"]

      expect(Blackboard, :put, fn _frame, _key, _value, opts ->
        assert Keyword.get(opts, :tags) == tags
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{},
        "tags" => tags
      }

      post(conn, ~p"/api/mcp/blackboard/put", params)
    end

    test "includes metadata in options when provided", %{conn: conn} do
      metadata = %{"source" => "agent", "version" => "1.0", "timestamp" => "2025-10-25T12:00:00Z"}

      expect(Blackboard, :put, fn _frame, _key, _value, opts ->
        assert Keyword.get(opts, :metadata) == metadata
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{},
        "metadata" => metadata
      }

      post(conn, ~p"/api/mcp/blackboard/put", params)
    end

    test "handles complex nested value structures", %{conn: conn} do
      complex_value = %{
        "agent" => %{
          "id" => "osint_001",
          "type" => "osint_intelligence_operative",
          "capabilities" => ["multi_source_correlation", "threat_intelligence"]
        },
        "task" => %{
          "id" => "task_123",
          "description" => "Comprehensive target analysis",
          "priority" => "critical",
          "deadline" => "2025-10-26T00:00:00Z"
        },
        "results" => [
          %{"source" => "dns", "findings" => ["A record: 192.168.1.1"]},
          %{"source" => "whois", "findings" => ["Registrar: Example Inc"]}
        ]
      }

      expect(Blackboard, :put, fn _frame, _key, value, _opts ->
        assert value == complex_value
        {:ok, %{key: "complex_task", value: value}}
      end)

      params = %{
        "frame" => "tasks",
        "key" => "complex_task",
        "value" => complex_value
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "timestamp is in ISO8601 format", %{conn: conn} do
      expect(Blackboard, :put, fn _frame, _key, _value, _opts ->
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end
  end

  describe "blackboard_get/2" do
    test "retrieves message successfully", %{conn: conn} do
      frame = "coordination"
      key = "task_assignment_123"

      message = %{
        key: key,
        value: %{"agent_id" => "osint_001", "status" => "completed"},
        priority: :high,
        tags: ["coordination", "completed"],
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      expect(Blackboard, :get, fn ^frame, ^key ->
        {:ok, message}
      end)

      conn = get(conn, ~p"/api/mcp/blackboard/get?frame=#{frame}&key=#{key}")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["message"]["key"] == key
      assert response["message"]["priority"] == "high"
    end

    test "returns 404 when message not found", %{conn: conn} do
      frame = "test"
      key = "nonexistent"

      expect(Blackboard, :get, fn ^frame, ^key ->
        {:error, :not_found}
      end)

      conn = get(conn, ~p"/api/mcp/blackboard/get?frame=#{frame}&key=#{key}")

      response = json_response(conn, 404)
      assert response["error"]["type"] == "not_found"
      assert response["error"]["message"] =~ "not found"
    end

    test "handles special characters in frame and key", %{conn: conn} do
      frame = "agents:coordination"
      key = "task-123_v2"

      expect(Blackboard, :get, fn ^frame, ^key ->
        {:ok, %{key: key, value: %{}}}
      end)

      conn = get(conn, ~p"/api/mcp/blackboard/get?frame=#{frame}&key=#{key}")

      assert json_response(conn, 200)["success"] == true
    end

    test "returns complete message with all metadata", %{conn: conn} do
      message = %{
        key: "complete_message",
        value: %{"data" => "test"},
        priority: :critical,
        tags: ["tag1", "tag2", "tag3"],
        metadata: %{"source" => "agent", "version" => "2.0"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now(),
        ttl: 3600
      }

      expect(Blackboard, :get, fn "test", "complete_message" ->
        {:ok, message}
      end)

      conn = get(conn, ~p"/api/mcp/blackboard/get?frame=test&key=complete_message")

      response = json_response(conn, 200)
      returned_message = response["message"]

      assert returned_message["key"] == "complete_message"
      assert returned_message["priority"] == "critical"
      assert returned_message["tags"] == ["tag1", "tag2", "tag3"]
      assert returned_message["metadata"]["source"] == "agent"
      assert returned_message["ttl"] == 3600
    end
  end

  describe "blackboard_query/2" do
    test "queries messages successfully with all parameters", %{conn: conn} do
      frame = "coordination"

      messages = [
        %{
          key: "task_001",
          value: %{"description" => "Task 1"},
          priority: :high,
          tags: ["coordination", "urgent"],
          created_at: DateTime.utc_now()
        },
        %{
          key: "task_002",
          value: %{"description" => "Task 2"},
          priority: :high,
          tags: ["coordination"],
          created_at: DateTime.utc_now()
        }
      ]

      expect(Blackboard, :query, fn ^frame, opts ->
        assert Keyword.get(opts, :priority) == :high
        assert Keyword.get(opts, :tags) == ["coordination"]
        assert Keyword.get(opts, :limit) == 50
        assert Keyword.get(opts, :order_by) == :created_at

        {:ok, messages}
      end)

      params = %{
        "frame" => frame,
        "priority" => "high",
        "tags" => ["coordination"],
        "limit" => 50,
        "order_by" => "created_at"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["count"] == 2
      assert length(response["messages"]) == 2
    end

    test "returns empty list when no messages match", %{conn: conn} do
      expect(Blackboard, :query, fn "test", _opts ->
        {:ok, []}
      end)

      params = %{
        "frame" => "test",
        "priority" => "high"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["messages"] == []
      assert response["count"] == 0
    end

    test "handles all valid priority levels in query", %{conn: conn} do
      priorities = ["low", "normal", "high", "critical"]

      for priority <- priorities do
        expect(Blackboard, :query, fn _frame, opts ->
          assert Keyword.get(opts, :priority) in [:low, :normal, :high, :critical]
          {:ok, []}
        end)

        params = %{
          "frame" => "test",
          "priority" => priority
        }

        conn = post(build_conn(), ~p"/api/mcp/blackboard/query", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "handles all valid order_by fields", %{conn: conn} do
      order_by_fields = ["created_at", "updated_at", "priority", "namespace"]

      for field <- order_by_fields do
        expect(Blackboard, :query, fn _frame, opts ->
          assert Keyword.get(opts, :order_by) in [:created_at, :updated_at, :priority, :namespace]
          {:ok, []}
        end)

        params = %{
          "frame" => "test",
          "order_by" => field
        }

        conn = post(build_conn(), ~p"/api/mcp/blackboard/query", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "returns error when query fails", %{conn: conn} do
      expect(Blackboard, :query, fn _frame, _opts ->
        {:error, :invalid_filter}
      end)

      params = %{
        "frame" => "test"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "query_error"
      assert is_binary(response["error"]["message"])
    end

    test "handles large result sets efficiently", %{conn: conn} do
      # Simulate 500 messages
      messages =
        for i <- 1..500 do
          %{
            key: "task_#{i}",
            value: %{"index" => i},
            priority: :normal,
            created_at: DateTime.utc_now()
          }
        end

      expect(Blackboard, :query, fn "test", _opts ->
        {:ok, messages}
      end)

      params = %{
        "frame" => "test",
        "limit" => 1000
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)

      response = json_response(conn, 200)
      assert response["count"] == 500
      assert length(response["messages"]) == 500
    end

    test "includes since parameter in query options", %{conn: conn} do
      since_timestamp = "2025-10-25T00:00:00Z"

      expect(Blackboard, :query, fn _frame, opts ->
        assert Keyword.get(opts, :since) == since_timestamp
        {:ok, []}
      end)

      params = %{
        "frame" => "test",
        "since" => since_timestamp
      }

      post(conn, ~p"/api/mcp/blackboard/query", params)
    end

    test "includes multiple tags in query options", %{conn: conn} do
      tags = ["coordination", "urgent", "high-value"]

      expect(Blackboard, :query, fn _frame, opts ->
        assert Keyword.get(opts, :tags) == tags
        {:ok, []}
      end)

      params = %{
        "frame" => "test",
        "tags" => tags
      }

      post(conn, ~p"/api/mcp/blackboard/query", params)
    end

    test "uses default values when no filters provided", %{conn: conn} do
      expect(Blackboard, :query, fn "test", opts ->
        # Should have minimal options when no filters provided
        # order_by might default to :created_at
        assert is_list(opts)
        {:ok, []}
      end)

      params = %{
        "frame" => "test"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "combines multiple filter parameters", %{conn: conn} do
      expect(Blackboard, :query, fn "test", opts ->
        assert Keyword.get(opts, :priority) == :high
        assert Keyword.get(opts, :tags) == ["urgent"]
        assert Keyword.get(opts, :limit) == 10
        assert Keyword.get(opts, :order_by) == :updated_at
        assert is_binary(Keyword.get(opts, :since))

        {:ok, []}
      end)

      params = %{
        "frame" => "test",
        "priority" => "high",
        "tags" => ["urgent"],
        "limit" => 10,
        "order_by" => "updated_at",
        "since" => "2025-10-24T00:00:00Z"
      }

      post(conn, ~p"/api/mcp/blackboard/query", params)
    end
  end

  describe "authentication and authorization" do
    test "blocks requests when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)

      assert json_response(conn, 404)["error"]["type"] == "not_found"
    end

    test "allows requests when authentication is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

      expect(Blackboard, :put, fn _frame, _key, _value, _opts ->
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for blackboard_put", %{conn: conn} do
      :telemetry.attach_many(
        "blackboard-put-test",
        [
          [:prismatic, :mcp, :blackboard_put, :start],
          [:prismatic, :mcp, :blackboard_put, :stop]
        ],
        fn event, _measurements, metadata, _config ->
          send(self(), {:telemetry, event, metadata})
        end,
        nil
      )

      expect(Blackboard, :put, fn _frame, _key, _value, _opts ->
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test_frame",
        "key" => "test",
        "value" => %{}
      }

      post(conn, ~p"/api/mcp/blackboard/put", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :blackboard_put, :start], metadata}
      assert metadata.frame == "test_frame"

      assert_receive {:telemetry, [:prismatic, :mcp, :blackboard_put, :stop], _metadata}

      :telemetry.detach("blackboard-put-test")
    end

    test "emits telemetry events for blackboard_query", %{conn: conn} do
      :telemetry.attach_many(
        "blackboard-query-test",
        [
          [:prismatic, :mcp, :blackboard_query, :start],
          [:prismatic, :mcp, :blackboard_query, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      expect(Blackboard, :query, fn _frame, _opts ->
        {:ok, []}
      end)

      params = %{
        "frame" => "test"
      }

      post(conn, ~p"/api/mcp/blackboard/query", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :blackboard_query, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :blackboard_query, :stop]}

      :telemetry.detach("blackboard-query-test")
    end
  end

  describe "edge cases and error handling" do
    test "handles nil frame gracefully", %{conn: conn} do
      expect(Blackboard, :put, fn nil, _key, _value, _opts ->
        {:error, :invalid_frame}
      end)

      params = %{
        "key" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 400)["error"]["type"] == "blackboard_error"
    end

    test "handles nil key gracefully", %{conn: conn} do
      expect(Blackboard, :put, fn _frame, nil, _value, _opts ->
        {:error, :invalid_key}
      end)

      params = %{
        "frame" => "test",
        "value" => %{}
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 400)["error"]["type"] == "blackboard_error"
    end

    test "handles nil value gracefully", %{conn: conn} do
      expect(Blackboard, :put, fn _frame, _key, nil, _opts ->
        {:ok, %{key: "test", value: nil}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles invalid priority by using default", %{conn: conn} do
      expect(Blackboard, :put, fn _frame, _key, _value, opts ->
        # Invalid priorities should default to :normal
        priority = Keyword.get(opts, :priority, :normal)
        assert priority == :normal or is_nil(priority)
        {:ok, %{key: "test"}}
      end)

      params = %{
        "frame" => "test",
        "key" => "test",
        "value" => %{},
        "priority" => "invalid_priority"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/put", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles invalid order_by by using default", %{conn: conn} do
      expect(Blackboard, :query, fn _frame, opts ->
        # Invalid order_by should default to :created_at
        order_by = Keyword.get(opts, :order_by, :created_at)
        assert order_by == :created_at
        {:ok, []}
      end)

      params = %{
        "frame" => "test",
        "order_by" => "invalid_field"
      }

      conn = post(conn, ~p"/api/mcp/blackboard/query", params)
      assert json_response(conn, 200)["success"] == true
    end
  end
end
