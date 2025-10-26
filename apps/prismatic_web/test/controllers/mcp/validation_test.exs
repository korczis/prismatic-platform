defmodule PrismaticWeb.MCP.ValidationTest do
  use ExUnit.Case, async: true

  import PrismaticWeb.MCP.Validation

  describe "parse_priority/1" do
    test "parses valid priority strings" do
      assert {:ok, :low} = parse_priority("low")
      assert {:ok, :normal} = parse_priority("normal")
      assert {:ok, :high} = parse_priority("high")
      assert {:ok, :critical} = parse_priority("critical")
    end

    test "returns :normal for invalid priority" do
      assert {:ok, :normal} = parse_priority("invalid")
      assert {:ok, :normal} = parse_priority("URGENT")
      assert {:ok, :normal} = parse_priority("")
    end

    test "returns :normal for nil" do
      assert {:ok, :normal} = parse_priority(nil)
    end

    test "returns :normal for non-string types" do
      assert {:ok, :normal} = parse_priority(123)
      assert {:ok, :normal} = parse_priority(%{})
      assert {:ok, :normal} = parse_priority([])
    end
  end

  describe "parse_order_by/1" do
    test "parses valid order_by fields" do
      assert {:ok, :created_at} = parse_order_by("created_at")
      assert {:ok, :updated_at} = parse_order_by("updated_at")
      assert {:ok, :priority} = parse_order_by("priority")
      assert {:ok, :namespace} = parse_order_by("namespace")
      assert {:ok, :timestamp} = parse_order_by("timestamp")
    end

    test "returns :created_at for invalid field" do
      assert {:ok, :created_at} = parse_order_by("invalid_field")
      assert {:ok, :created_at} = parse_order_by("")
    end

    test "returns :created_at for nil" do
      assert {:ok, :created_at} = parse_order_by(nil)
    end

    test "returns :created_at for non-string types" do
      assert {:ok, :created_at} = parse_order_by(123)
      assert {:ok, :created_at} = parse_order_by(%{})
    end
  end

  describe "parse_scope/1" do
    test "parses valid scope values" do
      assert {:ok, :all} = parse_scope("all")
      assert {:ok, :system} = parse_scope("system")
      assert {:ok, :agents} = parse_scope("agents")
      assert {:ok, :storage} = parse_scope("storage")
      assert {:ok, :blackboard} = parse_scope("blackboard")
    end

    test "returns error for invalid scope" do
      assert {:error, :invalid_scope} = parse_scope("invalid")
      assert {:error, :invalid_scope} = parse_scope("")
    end

    test "returns :all for nil" do
      assert {:ok, :all} = parse_scope(nil)
    end

    test "returns error for non-string types" do
      assert {:error, :invalid_scope} = parse_scope(123)
      assert {:error, :invalid_scope} = parse_scope(%{})
    end
  end

  describe "parse_detail/1" do
    test "parses valid detail levels" do
      assert {:ok, :minimal} = parse_detail("minimal")
      assert {:ok, :normal} = parse_detail("normal")
      assert {:ok, :detailed} = parse_detail("detailed")
    end

    test "returns :normal for invalid detail" do
      assert {:ok, :normal} = parse_detail("invalid")
      assert {:ok, :normal} = parse_detail("verbose")
    end

    test "returns :normal for nil" do
      assert {:ok, :normal} = parse_detail(nil)
    end

    test "returns :normal for non-string types" do
      assert {:ok, :normal} = parse_detail(123)
    end
  end

  describe "parse_message_type/1" do
    test "parses valid message types" do
      assert {:ok, :system} = parse_message_type("system")
      assert {:ok, :agent} = parse_message_type("agent")
      assert {:ok, :user} = parse_message_type("user")
      assert {:ok, :error} = parse_message_type("error")
      assert {:ok, :info} = parse_message_type("info")
      assert {:ok, :warning} = parse_message_type("warning")
      assert {:ok, :success} = parse_message_type("success")
    end

    test "returns :system for invalid type" do
      assert {:ok, :system} = parse_message_type("invalid")
    end

    test "returns :system for nil" do
      assert {:ok, :system} = parse_message_type(nil)
    end
  end

  describe "validate_priority/1" do
    test "validates and converts valid priorities" do
      assert {:ok, :low} = validate_priority("low")
      assert {:ok, :normal} = validate_priority("normal")
      assert {:ok, :high} = validate_priority("high")
      assert {:ok, :critical} = validate_priority("critical")
    end

    test "returns error for invalid priority" do
      assert {:error, :invalid_priority} = validate_priority("invalid")
      assert {:error, :invalid_priority} = validate_priority("URGENT")
    end

    test "returns :normal for nil" do
      assert {:ok, :normal} = validate_priority(nil)
    end

    test "returns error for non-string types" do
      assert {:error, :invalid_priority} = validate_priority(123)
    end
  end

  describe "validate_topic/1" do
    test "validates topics with mcp: prefix" do
      assert {:ok, "mcp:broadcast"} = validate_topic("mcp:broadcast")
      assert {:ok, "mcp:system"} = validate_topic("mcp:system")
      assert {:ok, "mcp:custom:topic"} = validate_topic("mcp:custom:topic")
    end

    test "returns error for topics without mcp: prefix" do
      assert {:error, "Topic must start with 'mcp:'"} = validate_topic("invalid")
      assert {:error, "Topic must start with 'mcp:'"} = validate_topic("system")
    end

    test "returns error for non-string types" do
      assert {:error, "Topic must be a string"} = validate_topic(nil)
      assert {:error, "Topic must be a string"} = validate_topic(123)
    end
  end

  describe "validate_instance_id/1" do
    test "validates instance IDs with correct prefix" do
      assert {:ok, "mcp_instance_abc123"} = validate_instance_id("mcp_instance_abc123")
      assert {:ok, "mcp_instance_xyz789"} = validate_instance_id("mcp_instance_xyz789")
    end

    test "returns error for invalid format" do
      assert {:error, "Invalid instance_id format"} = validate_instance_id("invalid")
      assert {:error, "Invalid instance_id format"} = validate_instance_id("instance_123")
    end

    test "returns error for non-string types" do
      assert {:error, "instance_id must be a string"} = validate_instance_id(nil)
      assert {:error, "instance_id must be a string"} = validate_instance_id(123)
    end
  end

  describe "validate_handshake_params/1" do
    test "validates complete handshake params" do
      params = %{
        "name" => "test-instance",
        "host" => "localhost:4000",
        "capabilities" => ["code_generation", "testing"]
      }

      assert {:ok, result} = validate_handshake_params(params)
      assert result.name == "test-instance"
      assert result.host == "localhost:4000"
      assert result.capabilities == ["code_generation", "testing"]
    end

    test "trims whitespace from name and host" do
      params = %{
        "name" => "  test-instance  ",
        "host" => "  localhost:4000  "
      }

      assert {:ok, result} = validate_handshake_params(params)
      assert result.name == "test-instance"
      assert result.host == "localhost:4000"
    end

    test "uses empty list for missing capabilities" do
      params = %{
        "name" => "test",
        "host" => "localhost"
      }

      assert {:ok, result} = validate_handshake_params(params)
      assert result.capabilities == []
    end

    test "returns error for missing name" do
      params = %{"host" => "localhost"}
      assert {:error, :missing_name} = validate_handshake_params(params)
    end

    test "returns error for empty name" do
      params = %{"name" => "", "host" => "localhost"}
      assert {:error, :missing_name} = validate_handshake_params(params)
    end

    test "returns error for whitespace-only name" do
      params = %{"name" => "   ", "host" => "localhost"}
      assert {:error, :missing_name} = validate_handshake_params(params)
    end

    test "returns error for missing host" do
      params = %{"name" => "test"}
      assert {:error, :missing_host} = validate_handshake_params(params)
    end

    test "returns error for empty host" do
      params = %{"name" => "test", "host" => ""}
      assert {:error, :missing_host} = validate_handshake_params(params)
    end
  end

  describe "build_blackboard_opts/1" do
    test "builds options from valid params" do
      params = %{
        "priority" => "high",
        "ttl" => 300,
        "tags" => ["important", "urgent"],
        "metadata" => %{"source" => "test"}
      }

      opts = build_blackboard_opts(params)

      assert Keyword.get(opts, :priority) == :high
      assert Keyword.get(opts, :ttl) == 300
      assert Keyword.get(opts, :tags) == ["important", "urgent"]
      assert Keyword.get(opts, :metadata) == %{"source" => "test"}
    end

    test "omits nil values" do
      params = %{"priority" => nil, "ttl" => 300}

      opts = build_blackboard_opts(params)

      assert Keyword.get(opts, :ttl) == 300
      refute Keyword.has_key?(opts, :priority)
    end

    test "handles empty params" do
      opts = build_blackboard_opts(%{})

      assert opts == []
    end
  end

  describe "build_query_opts/1" do
    test "builds query options from valid params" do
      params = %{
        "priority" => "high",
        "tags" => ["test"],
        "since" => "2025-10-24T00:00:00Z",
        "limit" => 50,
        "order_by" => "updated_at"
      }

      opts = build_query_opts(params)

      assert Keyword.get(opts, :priority) == :high
      assert Keyword.get(opts, :tags) == ["test"]
      assert Keyword.get(opts, :since) == "2025-10-24T00:00:00Z"
      assert Keyword.get(opts, :limit) == 50
      assert Keyword.get(opts, :order_by) == :updated_at
    end

    test "uses safe fallbacks for invalid values" do
      params = %{
        "priority" => "invalid",
        "order_by" => "invalid_field"
      }

      opts = build_query_opts(params)

      assert Keyword.get(opts, :priority) == :normal
      assert Keyword.get(opts, :order_by) == :created_at
    end
  end

  describe "build_agent_invoke_opts/1" do
    test "builds agent invocation options" do
      params = %{
        "priority" => "critical",
        "timeout" => 5000,
        "async" => true,
        "metadata" => %{"source" => "test"}
      }

      opts = build_agent_invoke_opts(params)

      assert Keyword.get(opts, :priority) == :critical
      assert Keyword.get(opts, :timeout) == 5000
      assert Keyword.get(opts, :async) == true
      assert Keyword.get(opts, :metadata) == %{"source" => "test"}
    end
  end

  describe "build_pubsub_event/1" do
    test "builds PubSub event map" do
      params = %{
        "event_type" => "test_event",
        "data" => %{"key" => "value"},
        "correlation_id" => "corr_123",
        "reply_to" => "mcp:replies",
        "instance_id" => "inst_123"
      }

      assert {:ok, event} = build_pubsub_event(params)

      assert event.event_type == "test_event"
      assert event.data == %{"key" => "value"}
      assert event.correlation_id == "corr_123"
      assert event.reply_to == "mcp:replies"
      assert event.source == "inst_123"
      assert %DateTime{} = event.timestamp
    end

    test "uses 'unknown' as default source" do
      params = %{
        "event_type" => "test",
        "data" => %{}
      }

      assert {:ok, event} = build_pubsub_event(params)
      assert event.source == "unknown"
    end
  end

  describe "valid_* functions" do
    test "valid_priorities/0 returns all valid priorities" do
      priorities = valid_priorities()

      assert :low in priorities
      assert :normal in priorities
      assert :high in priorities
      assert :critical in priorities
      assert length(priorities) == 4
    end

    test "valid_order_by/0 returns all valid fields" do
      fields = valid_order_by()

      assert :created_at in fields
      assert :updated_at in fields
      assert :priority in fields
      assert :namespace in fields
      assert :timestamp in fields
      assert length(fields) == 5
    end

    test "valid_scopes/0 returns all valid scopes" do
      scopes = valid_scopes()

      assert :all in scopes
      assert :system in scopes
      assert :agents in scopes
      assert :storage in scopes
      assert :blackboard in scopes
      assert length(scopes) == 5
    end

    test "valid_details/0 returns all valid detail levels" do
      details = valid_details()

      assert :minimal in details
      assert :normal in details
      assert :detailed in details
      assert length(details) == 3
    end

    test "valid_message_types/0 returns all valid message types" do
      types = valid_message_types()

      assert :system in types
      assert :agent in types
      assert :user in types
      assert :error in types
      assert :info in types
      assert :warning in types
      assert :success in types
      assert length(types) == 7
    end
  end

  describe "memory safety" do
    test "does not create dynamic atoms from user input" do
      # Test that invalid strings don't create new atoms
      before_atom_count = :erlang.system_info(:atom_count)

      # Try to parse many invalid values
      for i <- 1..100 do
        parse_priority("invalid_priority_#{i}")
        parse_order_by("invalid_field_#{i}")
        parse_message_type("invalid_type_#{i}")
      end

      after_atom_count = :erlang.system_info(:atom_count)

      # Atom count should not increase significantly (allow small increase for test atoms)
      assert after_atom_count - before_atom_count < 10
    end
  end
end
