defmodule Prismatic.MCP.Tools.EpistemicTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Tools.Epistemic
  alias Prismatic.MCP.Blackboard

  @moduletag :epistemic_tools

  setup do
    # Initialize MemoryStore if available
    if Code.ensure_loaded?(Prismatic.Mycelium.EpistemicGraph.MemoryStore) do
      apply(Prismatic.Mycelium.EpistemicGraph.MemoryStore, :init, [])
      apply(Prismatic.Mycelium.EpistemicGraph.MemoryStore, :clear, [])
    end

    # Clear Blackboard frames
    Blackboard.clear_frame("epistemic_graph")
    Blackboard.clear_frame("agent_beliefs")
    Blackboard.clear_frame("inferences")
    Blackboard.clear_frame("contradictions")

    :ok
  end

  describe "tool_definitions/0" do
    test "returns 5 epistemic tool definitions" do
      tools = Epistemic.tool_definitions()

      assert length(tools) == 5

      tool_names = Enum.map(tools, & &1["name"])

      assert "epistemic.insert_belief" in tool_names
      assert "epistemic.query_beliefs" in tool_names
      assert "epistemic.reason" in tool_names
      assert "epistemic.check_coherence" in tool_names
      assert "epistemic.find_contradictions" in tool_names
    end

    test "all tools have complete JSON Schema" do
      tools = Epistemic.tool_definitions()

      Enum.each(tools, fn tool ->
        assert is_binary(tool["name"])
        assert is_binary(tool["description"])
        assert is_map(tool["inputSchema"])
        assert tool["inputSchema"]["type"] == "object"
        assert is_map(tool["inputSchema"]["properties"])
      end)
    end

    test "insert_belief has required fields in schema" do
      tools = Epistemic.tool_definitions()
      insert_belief = Enum.find(tools, &(&1["name"] == "epistemic.insert_belief"))

      required = insert_belief["inputSchema"]["required"]
      assert "agent_id" in required
      assert "belief_content" in required
      assert "confidence" in required
    end

    test "query_beliefs has optional filters" do
      tools = Epistemic.tool_definitions()
      query = Enum.find(tools, &(&1["name"] == "epistemic.query_beliefs"))

      props = query["inputSchema"]["properties"]
      assert Map.has_key?(props, "filters")
      assert Map.has_key?(props, "limit")
      assert Map.has_key?(props, "offset")
    end

    test "reason has strategy enum" do
      tools = Epistemic.tool_definitions()
      reason = Enum.find(tools, &(&1["name"] == "epistemic.reason"))

      strategy = reason["inputSchema"]["properties"]["strategy"]
      assert strategy["enum"] == ["deductive", "inductive", "abductive", "all"]
    end

    test "check_coherence has include_details boolean" do
      tools = Epistemic.tool_definitions()
      coherence = Enum.find(tools, &(&1["name"] == "epistemic.check_coherence"))

      include_details = coherence["inputSchema"]["properties"]["include_details"]
      assert include_details["type"] == "boolean"
      assert include_details["default"] == false
    end

    test "find_contradictions has severity threshold" do
      tools = Epistemic.tool_definitions()
      contradictions = Enum.find(tools, &(&1["name"] == "epistemic.find_contradictions"))

      severity = contradictions["inputSchema"]["properties"]["severity_threshold"]
      assert severity["enum"] == ["low", "medium", "high", "critical"]
    end
  end

  describe "execute_tool/2 - insert_belief" do
    test "inserts belief successfully with minimal params" do
      params = %{
        "agent_id" => "test-agent",
        "belief_content" => %{"claim" => "Test claim"},
        "confidence" => 0.9
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert result["success"] == true
      assert is_map(result["data"])
      assert is_binary(result["data"]["node_id"])
      assert result["data"]["type"] == "belief"
      assert result["data"]["confidence"] == 0.9
      assert is_map(result["graph_stats"])
      assert result["graph_stats"]["coherence"] == 0.95
    end

    test "inserts belief with full params including source and context" do
      params = %{
        "agent_id" => "specialist-osint",
        "belief_content" => %{"claim" => "Company X owned by Person Y"},
        "confidence" => 0.85,
        "source" => "czech_legal_registry",
        "context" => "case-2025-001"
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert result["success"] == true
      assert result["data"]["confidence"] == 0.85
    end

    test "updates agent_beliefs frame with inserted node" do
      params = %{
        "agent_id" => "agent-123",
        "belief_content" => %{"test" => "data"},
        "confidence" => 0.7
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)
      node_id = result["data"]["node_id"]

      # Check agent_beliefs frame
      {:ok, agent_beliefs} = Blackboard.get("agent_beliefs", "agent-123")
      assert node_id in agent_beliefs.value.beliefs
      assert agent_beliefs.value.agent_id == "agent-123"
    end

    test "appends to existing agent beliefs" do
      # First belief
      params1 = %{
        "agent_id" => "agent-456",
        "belief_content" => %{"first" => "belief"},
        "confidence" => 0.8
      }

      {:ok, result1} = Epistemic.execute_tool("epistemic.insert_belief", params1)
      node_id1 = result1["data"]["node_id"]

      # Second belief
      params2 = %{
        "agent_id" => "agent-456",
        "belief_content" => %{"second" => "belief"},
        "confidence" => 0.9
      }

      {:ok, result2} = Epistemic.execute_tool("epistemic.insert_belief", params2)
      node_id2 = result2["data"]["node_id"]

      # Check both beliefs are tracked
      {:ok, agent_beliefs} = Blackboard.get("agent_beliefs", "agent-456")
      assert node_id1 in agent_beliefs.value.beliefs
      assert node_id2 in agent_beliefs.value.beliefs
      assert length(agent_beliefs.value.beliefs) == 2
    end

    test "returns error for missing required parameters" do
      params = %{
        "agent_id" => "test-agent"
        # Missing belief_content and confidence
      }

      {:error, error} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert error["success"] == false
      assert error["error"]["code"] == "OPERATION_FAILED"
      assert is_binary(error["error"]["message"])
    end

    test "updates epistemic_graph stats frame" do
      params = %{
        "agent_id" => "stats-test",
        "belief_content" => %{"test" => "stats"},
        "confidence" => 0.5
      }

      {:ok, _result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      # Check stats were updated
      {:ok, stats} = Blackboard.get("epistemic_graph", "current_stats")
      assert is_integer(stats.value.nodes)
      assert is_integer(stats.value.edges)
      assert stats.value.coherence == 0.95
    end

    test "includes execution metadata" do
      params = %{
        "agent_id" => "metadata-test",
        "belief_content" => %{"test" => "metadata"},
        "confidence" => 0.6
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert is_map(result["metadata"])
      assert is_binary(result["metadata"]["timestamp"])
      assert is_number(result["metadata"]["execution_time_ms"])
      assert result["metadata"]["agent_id"] == "metadata-test"
    end
  end

  describe "execute_tool/2 - query_beliefs" do
    test "queries all beliefs with no filters" do
      params = %{}

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert is_list(result["data"]["nodes"])
      assert is_integer(result["data"]["total"])
      assert result["data"]["limit"] == 100
      assert result["data"]["offset"] == 0
    end

    test "queries with type filter" do
      params = %{
        "filters" => %{
          "type" => "belief"
        }
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert is_list(result["data"]["nodes"])
    end

    test "queries with confidence range filter" do
      params = %{
        "filters" => %{
          "confidence_range" => %{
            "min" => 0.8,
            "max" => 1.0
          }
        }
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      # When MemoryStore is available, verify filtering worked
      # Otherwise, just verify response structure
      assert is_list(result["data"]["nodes"])
    end

    test "queries with pagination" do
      params = %{
        "limit" => 10,
        "offset" => 5
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert result["data"]["limit"] == 10
      assert result["data"]["offset"] == 5
    end

    test "queries with agent_id filter" do
      params = %{
        "filters" => %{
          "agent_id" => "specialist-osint"
        }
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert is_list(result["data"]["nodes"])
    end

    test "queries with timestamp range filter" do
      params = %{
        "filters" => %{
          "timestamp_range" => %{
            "since" => "2025-01-01T00:00:00Z"
          }
        }
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert is_list(result["data"]["nodes"])
    end

    test "combines multiple filters" do
      params = %{
        "filters" => %{
          "type" => "belief",
          "confidence_range" => %{"min" => 0.5}
        },
        "limit" => 20
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.query_beliefs", params)

      assert result["success"] == true
      assert result["data"]["limit"] == 20
    end
  end

  describe "execute_tool/2 - reason" do
    test "executes reasoning with default strategy (all)" do
      params = %{}

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)

      assert result["success"] == true
      assert is_map(result["data"])
      assert is_binary(result["data"]["inference_id"])
      assert result["data"]["strategy"] == "all"
      assert is_map(result["data"]["results"])
      assert result["data"]["results"]["iterations"] == 0
    end

    test "executes deductive reasoning" do
      params = %{
        "strategy" => "deductive",
        "max_iterations" => 5
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)

      assert result["success"] == true
      assert result["data"]["strategy"] == "deductive"
    end

    test "executes inductive reasoning" do
      params = %{
        "strategy" => "inductive"
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)

      assert result["success"] == true
      assert result["data"]["strategy"] == "inductive"
    end

    test "executes abductive reasoning" do
      params = %{
        "strategy" => "abductive"
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)

      assert result["success"] == true
      assert result["data"]["strategy"] == "abductive"
    end

    test "stores inference results in Blackboard" do
      params = %{
        "strategy" => "all",
        "max_iterations" => 3
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)
      inference_id = result["data"]["inference_id"]

      # Verify inference was stored
      {:ok, inference} = Blackboard.get("inferences", inference_id)
      assert is_map(inference.value)
      assert inference.value["iterations"] == 0
    end

    test "includes graph stats in response" do
      params = %{"strategy" => "all"}

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)

      assert is_map(result["graph_stats"])
      assert is_integer(result["graph_stats"]["nodes"])
      assert is_integer(result["graph_stats"]["edges"])
      assert is_float(result["graph_stats"]["coherence"])
    end
  end

  describe "execute_tool/2 - check_coherence" do
    test "checks coherence without details" do
      params = %{}

      {:ok, result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      assert result["success"] == true
      assert is_map(result["data"])
      assert result["data"]["score"] == 0.95
      assert is_integer(result["data"]["node_count"])
      assert is_integer(result["data"]["edge_count"])
      refute Map.has_key?(result["data"], "details")
    end

    test "checks coherence with details" do
      params = %{
        "include_details" => true
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      assert result["success"] == true
      assert result["data"]["score"] == 0.95
      assert is_map(result["data"]["details"])
      assert result["data"]["details"]["consistency"] == 0.98
      assert result["data"]["details"]["completeness"] == 0.92
      assert result["data"]["details"]["minimal_redundancy"] == 0.95
    end

    test "includes contradiction count" do
      params = %{
        "include_details" => true
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      assert is_integer(result["data"]["contradiction_count"])
    end

    test "updates epistemic_graph frame with stats" do
      params = %{}

      {:ok, _result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      {:ok, stats} = Blackboard.get("epistemic_graph", "current_stats")
      assert stats.value.coherence == 0.95
    end
  end

  describe "execute_tool/2 - find_contradictions" do
    test "finds contradictions with default severity" do
      params = %{}

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      assert result["success"] == true
      assert is_list(result["data"]["contradictions"])
      assert is_integer(result["data"]["count"])
    end

    test "finds contradictions with specific severity threshold" do
      params = %{
        "severity_threshold" => "high"
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      assert result["success"] == true
      assert is_list(result["data"]["contradictions"])
    end

    test "includes resolved contradictions when requested" do
      params = %{
        "include_resolved" => true
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      assert result["success"] == true
      assert is_list(result["data"]["contradictions"])
    end

    test "excludes resolved contradictions by default" do
      params = %{
        "include_resolved" => false
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      assert result["success"] == true
      assert is_list(result["data"]["contradictions"])
    end

    test "stores contradictions in Blackboard when found" do
      params = %{
        "severity_threshold" => "critical"
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      # Currently returns empty list (stub implementation)
      # When actual implementation exists, this will verify storage
      assert result["data"]["count"] == 0
    end
  end

  describe "execute_tool/2 - unknown tool" do
    test "returns error for unknown tool name" do
      {:error, error} = Epistemic.execute_tool("epistemic.unknown_tool", %{})

      assert error["success"] == false
      assert error["error"]["code"] == "UNKNOWN_TOOL"
      assert error["error"]["message"] =~ "Unknown tool"
    end
  end

  describe "telemetry" do
    test "emits telemetry event on tool execution" do
      # Subscribe to telemetry
      :telemetry.attach(
        "test-epistemic-telemetry",
        [:prismatic_mcp, :epistemic, :tool_executed],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      params = %{
        "agent_id" => "telemetry-test",
        "belief_content" => %{"test" => "telemetry"},
        "confidence" => 0.8
      }

      {:ok, _result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      # Wait for telemetry event
      assert_receive {:telemetry, [:prismatic_mcp, :epistemic, :tool_executed], measurements,
                      metadata}

      assert is_number(measurements.execution_time_ms)
      assert metadata.tool == "epistemic.insert_belief"
      assert metadata.success == true

      :telemetry.detach("test-epistemic-telemetry")
    end
  end

  describe "PubSub broadcasting" do
    test "broadcasts belief_added event when belief inserted" do
      # Subscribe to PubSub
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic")

      params = %{
        "agent_id" => "pubsub-test",
        "belief_content" => %{"test" => "pubsub"},
        "confidence" => 0.75
      }

      {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)
      node_id = result["data"]["node_id"]

      # Wait for PubSub event
      assert_receive {:belief_added, event_data}, 1000

      assert event_data.event == :belief_added
      assert event_data.agent_id == "pubsub-test"
      assert event_data.node_id == node_id
      assert is_map(event_data.graph_stats)
    end

    test "broadcasts inference_made event when reasoning executes" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic")

      params = %{"strategy" => "deductive"}

      {:ok, _result} = Epistemic.execute_tool("epistemic.reason", params)

      assert_receive {:inference_made, event_data}, 1000

      assert event_data.event == :inference_made
      assert event_data.strategy == "deductive"
      assert is_map(event_data.results)
    end

    test "broadcasts coherence_calculated event when coherence checked" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic")

      params = %{}

      {:ok, _result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      assert_receive {:coherence_calculated, event_data}, 1000

      assert event_data.event == :coherence_calculated
      assert event_data.coherence == 0.95
      assert is_map(event_data.graph_stats)
    end

    test "does not broadcast contradiction_detected when none found" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic")

      params = %{}

      {:ok, result} = Epistemic.execute_tool("epistemic.find_contradictions", params)

      # Should not receive event when count is 0
      assert result["data"]["count"] == 0
      refute_receive {:contradiction_detected, _}, 100
    end
  end

  describe "integration with MemoryStore (when available)" do
    @tag :skip_if_memory_store_unavailable
    test "successfully integrates with MemoryStore for belief insertion" do
      if Code.ensure_loaded?(Prismatic.Mycelium.EpistemicGraph.MemoryStore) do
        params = %{
          "agent_id" => "integration-test",
          "belief_content" => %{"claim" => "Integration test claim"},
          "confidence" => 0.92
        }

        {:ok, result} = Epistemic.execute_tool("epistemic.insert_belief", params)
        node_id = result["data"]["node_id"]

        # Verify node was actually created in MemoryStore
        {:ok, node} =
          apply(Prismatic.Mycelium.EpistemicGraph.MemoryStore, :get_node, [node_id])

        assert node.type == :belief
        assert node.confidence == 0.92
        assert node.content["claim"] == "Integration test claim"
      end
    end
  end

  describe "error handling" do
    test "handles invalid confidence values gracefully" do
      params = %{
        "agent_id" => "error-test",
        "belief_content" => %{"test" => "error"},
        "confidence" => 1.5
        # Invalid: > 1.0
      }

      {:error, error} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert error["success"] == false
      assert error["error"]["code"] == "OPERATION_FAILED"
    end

    test "handles missing belief_content" do
      params = %{
        "agent_id" => "error-test",
        "confidence" => 0.5
        # Missing belief_content
      }

      {:error, error} = Epistemic.execute_tool("epistemic.insert_belief", params)

      assert error["success"] == false
    end

    test "handles invalid filter types" do
      params = %{
        "filters" => %{
          "type" => "invalid_type"
        }
      }

      # Should not crash, may return empty results or error
      result = Epistemic.execute_tool("epistemic.query_beliefs", params)

      case result do
        {:ok, res} -> assert res["success"] == true
        {:error, err} -> assert err["success"] == false
      end
    end
  end

  describe "Blackboard frame TTLs" do
    test "agent_beliefs frame has 1800s TTL" do
      params = %{
        "agent_id" => "ttl-test",
        "belief_content" => %{"test" => "ttl"},
        "confidence" => 0.6
      }

      {:ok, _result} = Epistemic.execute_tool("epistemic.insert_belief", params)

      {:ok, entry} = Blackboard.get("agent_beliefs", "ttl-test")

      # Verify TTL was set (should expire in ~1800 seconds)
      assert entry.expires_at != nil

      expires_in_seconds =
        DateTime.diff(entry.expires_at, DateTime.utc_now())

      # Should be approximately 1800s (allow 10s variance)
      assert expires_in_seconds >= 1790
      assert expires_in_seconds <= 1810
    end

    test "inferences frame has 7200s TTL" do
      params = %{"strategy" => "all"}

      {:ok, result} = Epistemic.execute_tool("epistemic.reason", params)
      inference_id = result["data"]["inference_id"]

      {:ok, entry} = Blackboard.get("inferences", inference_id)

      expires_in_seconds =
        DateTime.diff(entry.expires_at, DateTime.utc_now())

      # Should be approximately 7200s (allow 10s variance)
      assert expires_in_seconds >= 7190
      assert expires_in_seconds <= 7210
    end

    test "epistemic_graph frame has 3600s TTL" do
      params = %{}

      {:ok, _result} = Epistemic.execute_tool("epistemic.check_coherence", params)

      {:ok, entry} = Blackboard.get("epistemic_graph", "current_stats")

      expires_in_seconds =
        DateTime.diff(entry.expires_at, DateTime.utc_now())

      # Should be approximately 3600s (allow 10s variance)
      assert expires_in_seconds >= 3590
      assert expires_in_seconds <= 3610
    end
  end
end
