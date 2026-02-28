defmodule Prismatic.Search.EventsTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.Events

  setup do
    # Subscribe to all events for testing
    Events.subscribe_all()

    on_exit(fn ->
      Events.unsubscribe_all()
    end)

    :ok
  end

  describe "MCP Blackboard events" do
    test "publishes blackboard update events" do
      message = %{
        frame: "agents",
        key: "agent-test",
        value: %{status: "executing", task: "data analysis"},
        priority: :high,
        tags: ["execution", "critical"],
        metadata: %{agent_id: "agent-001", user_id: "user-123"},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(message)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_created
      assert event.index == "mcp_blackboard"
      assert event.document_id =~ "agents:agent-test:"
      assert event.payload == message
      assert Map.has_key?(event.metadata, :timestamp)
      assert Map.has_key?(event.metadata, :correlation_id)
    end

    test "publishes blackboard delete events" do
      Events.publish_mcp_blackboard_delete("agents", "agent-test")

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_deleted
      assert event.index == "mcp_blackboard"
      assert event.document_id == "agents:agent-test"
      assert event.payload.frame == "agents"
      assert event.payload.key == "agent-test"
    end

    test "generates unique document IDs with timestamps" do
      message = %{
        frame: "tasks",
        key: "task-123",
        value: %{status: "pending"},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(message)

      assert_receive {:search_event, event1}, 1000

      # Wait a moment and publish again
      :timer.sleep(1000)

      message2 = Map.put(message, :timestamp, DateTime.truncate(DateTime.utc_now(), :second))
      Events.publish_mcp_blackboard_update(message2)

      assert_receive {:search_event, event2}, 1000

      # IDs should be different due to different timestamps
      refute event1.document_id == event2.document_id
    end
  end

  describe "MCP Tools events" do
    test "publishes tool update events" do
      tool = %{
        name: "database_optimizer",
        description: "Optimizes database queries",
        category: "performance",
        examples: ["Optimize slow query", "Add missing indexes"],
        capabilities: ["query_analysis", "index_recommendation"]
      }

      Events.publish_mcp_tool_update(tool)

      assert_receive {:search_event, event}, 1000

      assert event.event_type in [:document_created, :document_updated]
      assert event.index == "mcp_tools"
      assert event.document_id == "tool:database_optimizer"
      assert event.payload == tool
    end

    test "publishes tool delete events" do
      Events.publish_mcp_tool_delete("deprecated_tool")

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_deleted
      assert event.index == "mcp_tools"
      assert event.document_id == "tool:deprecated_tool"
      assert event.payload.name == "deprecated_tool"
    end

    test "determines event type based on presence of ID" do
      # New tool (no ID)
      new_tool = %{
        name: "new_tool",
        description: "A new tool"
      }

      Events.publish_mcp_tool_update(new_tool)
      assert_receive {:search_event, new_event}, 1000
      assert new_event.event_type == :document_created

      # Existing tool (with ID)
      existing_tool = %{
        id: "tool-123",
        name: "existing_tool",
        description: "An existing tool"
      }

      Events.publish_mcp_tool_update(existing_tool)
      assert_receive {:search_event, update_event}, 1000
      assert update_event.event_type == :document_updated
    end
  end

  describe "MCP Executions events" do
    test "publishes execution completion events" do
      execution = %{
        id: "exec-123",
        tool_name: "database_optimizer",
        request: %{query: "SELECT ..."},
        response: %{optimized_query: "SELECT ... WITH INDEX"},
        status: "success",
        duration_ms: 250,
        user_id: "user-456",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_execution_complete(execution)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_created
      assert event.index == "mcp_executions"
      assert event.document_id == "exec:exec-123"
      assert event.payload == execution
    end

    test "includes metadata in execution events" do
      execution = %{
        id: "exec-789",
        tool_name: "test_tool",
        status: "success",
        duration_ms: 100,
        user_id: "user-test",
        org_id: "org-test",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_execution_complete(execution)

      assert_receive {:search_event, event}, 1000

      assert event.metadata.user_id == "user-test"
      assert event.metadata.org_id == "org-test"
    end
  end

  describe "Societies events" do
    test "publishes society completion events" do
      society = %{
        id: "society-123",
        name: "Legal Compliance Review",
        description: "Multi-agent legal compliance analysis",
        status: "completed",
        tasks: [%{id: "task-1", status: "completed"}],
        artifacts: [%{id: "artifact-1", title: "Compliance Report"}],
        decisions: [%{id: "decision-1", rationale: "Approved"}],
        created_by: "user-123",
        org_id: "org-456"
      }

      Events.publish_society_completion(society)

      assert_receive {:search_event, event}, 1000

      assert event.event_type in [:document_created, :document_updated]
      assert event.index == "societies"
      assert event.document_id == "society:society-123"
      assert event.payload == society
    end

    test "publishes society update events" do
      society = %{
        id: "society-456",
        name: "Test Society",
        status: "in_progress"
      }

      Events.publish_society_update(society)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_updated
      assert event.index == "societies"
      assert event.document_id == "society:society-456"
    end

    test "publishes society delete events" do
      Events.publish_society_delete("society-789")

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_deleted
      assert event.index == "societies"
      assert event.document_id == "society:society-789"
      assert event.payload.id == "society-789"
    end
  end

  describe "LLM Memory events" do
    test "publishes LLM turn events" do
      turn = %{
        id: "turn-123",
        conversation_id: "conv-456",
        user_id: "user-789",
        org_id: "org-123",
        role: "assistant",
        content: "Here's my analysis of your data...",
        provider: "openai",
        model: "gpt-4",
        temperature: 0.7,
        tokens: 250,
        metadata: %{session_id: "session-001"}
      }

      Events.publish_llm_turn(turn)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_created
      assert event.index == "llm_memory"
      assert event.document_id == "llm_memory:turn-123"
      assert event.payload == turn
    end

    test "publishes memory promotion events" do
      memory = %{
        id: "memory-456",
        conversation_id: "conv-789",
        memory_tier: :long_term,
        content: "Important insight about user preferences"
      }

      Events.publish_llm_memory_promotion(memory)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_updated
      assert event.index == "llm_memory"
      assert event.metadata.promotion == true
    end

    test "publishes memory delete events" do
      Events.publish_llm_memory_delete("memory-789")

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :document_deleted
      assert event.index == "llm_memory"
      assert event.document_id == "llm_memory:memory-789"
      assert event.metadata.reason == "user_request"
    end
  end

  describe "batch operations" do
    test "publishes batch index events" do
      documents =
        for i <- 1..5 do
          %{
            id: "doc-#{i}",
            content: "Test content #{i}",
            metadata: %{}
          }
        end

      Events.publish_batch_index("societies", documents)

      assert_receive {:search_event, event}, 1000

      assert event.event_type == :batch_index
      assert event.index == "societies"
      assert event.document_count == 5
      assert event.payload == documents
      assert event.metadata.batch_size == 5
    end
  end

  describe "topic mapping" do
    test "returns correct topic for each index" do
      assert Events.get_topic_for_index("mcp_blackboard") == "search:mcp:blackboard"
      assert Events.get_topic_for_index("mcp_tools") == "search:mcp:tools"
      assert Events.get_topic_for_index("mcp_executions") == "search:mcp:executions"
      assert Events.get_topic_for_index("societies") == "search:societies"
      assert Events.get_topic_for_index("llm_memory") == "search:llm:memory"
    end
  end

  describe "subscription management" do
    test "can subscribe to specific indexes" do
      # Unsubscribe from all first
      Events.unsubscribe_all()

      # Subscribe to specific index
      Events.subscribe("mcp_blackboard")

      # Publish to subscribed index
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "test",
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, _event}, 1000

      # Publish to non-subscribed index
      Events.publish_mcp_tool_update(%{
        name: "test_tool",
        description: "test"
      })

      refute_receive {:search_event, _}, 500

      # Re-subscribe to all for cleanup
      Events.subscribe_all()
    end

    test "subscribe_all subscribes to all topics" do
      Events.subscribe_all()

      # Publish to each index
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "test",
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, event1}, 1000
      assert event1.index == "mcp_blackboard"

      Events.publish_mcp_tool_update(%{name: "test", description: "test"})
      assert_receive {:search_event, event2}, 1000
      assert event2.index == "mcp_tools"

      Events.publish_society_completion(%{
        id: "test",
        name: "test",
        status: "completed",
        created_by: "test"
      })

      assert_receive {:search_event, event3}, 1000
      assert event3.index == "societies"
    end
  end

  describe "metadata enrichment" do
    test "adds timestamp to all events" do
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "test",
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, event}, 1000

      assert %DateTime{} = event.metadata.timestamp
    end

    test "generates correlation ID for tracking" do
      Events.publish_mcp_execution_complete(%{
        id: "exec-test",
        tool_name: "test",
        status: "success",
        duration_ms: 100,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, event}, 1000

      assert is_binary(event.metadata.correlation_id)
      assert String.starts_with?(event.metadata.correlation_id, "corr-")
    end

    test "extracts user and org context from payload" do
      Events.publish_mcp_execution_complete(%{
        id: "exec-test",
        tool_name: "test",
        status: "success",
        duration_ms: 100,
        user_id: "user-test",
        org_id: "org-test",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, event}, 1000

      assert event.metadata.user_id == "user-test"
      assert event.metadata.org_id == "org-test"
    end
  end

  describe "event structure" do
    test "all events have required fields" do
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "test",
        value: %{},
        priority: :normal,
        tags: [],
        metadata: %{},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      assert_receive {:search_event, event}, 1000

      # Required fields
      assert Map.has_key?(event, :event_type)
      assert Map.has_key?(event, :index)
      assert Map.has_key?(event, :document_id)
      assert Map.has_key?(event, :payload)
      assert Map.has_key?(event, :metadata)

      # Event type should be atom
      assert is_atom(event.event_type)

      assert event.event_type in [
               :document_created,
               :document_updated,
               :document_deleted,
               :batch_index
             ]

      # Index should be string
      assert is_binary(event.index)

      # Document ID should be string
      assert is_binary(event.document_id)

      # Payload should be map
      assert is_map(event.payload)

      # Metadata should be map
      assert is_map(event.metadata)
    end
  end
end
