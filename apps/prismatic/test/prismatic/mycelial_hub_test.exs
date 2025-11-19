defmodule Prismatic.MycelialHubTest do
  use ExUnit.Case, async: false

  alias Prismatic.MycelialHub
  alias Prismatic.MycelialHub.{Events, CycleDetector, Propagator}

  setup do
    # Start MycelialHub and dependencies
    {:ok, _pid} = start_supervised(CycleDetector)
    {:ok, _pid} = start_supervised(Propagator)
    {:ok, hub_pid} = start_supervised(MycelialHub)

    on_exit(fn ->
      # Cleanup
      CycleDetector.clear_all()
    end)

    %{hub_pid: hub_pid}
  end

  describe "MycelialHub lifecycle" do
    test "starts successfully and is running", %{hub_pid: hub_pid} do
      assert Process.alive?(hub_pid)
      assert MycelialHub.running?()
    end

    test "reports healthy status on startup" do
      assert {:ok, health} = MycelialHub.health()
      assert health.overall in [:healthy, :degraded]
      assert health.components.cycle_detector == :running
      assert health.components.propagator == :running
      assert health.uptime_seconds >= 0
    end

    test "provides comprehensive statistics" do
      assert {:ok, stats} = MycelialHub.stats()
      assert is_integer(stats.events_processed)
      assert is_map(stats.propagation_stats)
      assert is_map(stats.cycle_stats)
      assert is_map(stats.performance)
    end
  end

  describe "event creation" do
    test "creates MCP tool created event" do
      {:ok, event} =
        MycelialHub.create_event(:mcp_tool_created, :mcp, :aiad, %{
          tool_name: "blackboard.create",
          capabilities: [:storage, :coordination]
        })

      assert event.type == :mcp_tool_created
      assert event.source == :mcp
      assert event.target == :aiad
      assert event.payload.tool_name == "blackboard.create"
      assert event.payload.capabilities == [:storage, :coordination]
      assert is_binary(event.id)
      assert %DateTime{} = event.created_at
    end

    test "creates AIAD agent created event" do
      {:ok, event} =
        MycelialHub.create_event(:aiad_agent_created, :aiad, :claude, %{
          agent_id: "blackboard-create-agent",
          name: "Blackboard Creator",
          capabilities: [:storage]
        })

      assert event.type == :aiad_agent_created
      assert event.source == :aiad
      assert event.target == :claude
      assert event.payload.agent_id == "blackboard-create-agent"
    end

    test "creates Claude command executed event" do
      {:ok, event} =
        MycelialHub.create_event(:claude_command_executed, :claude, :mcp, %{
          command: "/blackboard-create",
          result: %{frame_id: "frame-123"},
          artifacts: []
        })

      assert event.type == :claude_command_executed
      assert event.source == :claude
      assert event.target == :mcp
      assert event.payload.command == "/blackboard-create"
    end

    test "includes cycle detection metadata" do
      {:ok, event} =
        MycelialHub.create_event(:mcp_tool_created, :mcp, :aiad, %{tool_name: "test"})

      assert is_list(event.metadata.propagation_path)
      assert %MapSet{} = event.metadata.visited_nodes
      assert event.metadata.max_hops == 10
      assert event.metadata.current_hop == 1
      assert %DateTime{} = event.metadata.timestamp
    end
  end

  describe "MCP → AIAD propagation" do
    test "propagates MCP tool to AIAD successfully" do
      {:ok, result} =
        MycelialHub.propagate_mcp_tool(%{
          name: "blackboard.create",
          description: "Create a new blackboard frame",
          capabilities: [:storage, :coordination]
        })

      assert result.propagation_type == :mcp_to_aiad
      assert result.agent_id =~ "blackboard-create-agent"
      assert result.tool_name == "blackboard.create"
      assert result.capabilities == [:storage, :coordination]
      assert is_binary(result.agent_spec_path)
    end

    test "generates correct AIAD agent ID from tool name" do
      {:ok, result} =
        MycelialHub.propagate_mcp_tool(%{
          name: "blackboard.update",
          capabilities: [:storage]
        })

      assert result.agent_id == "blackboard-update-agent"
    end

    test "handles tool names with underscores" do
      {:ok, result} =
        MycelialHub.propagate_mcp_tool(%{
          name: "context_analyzer.process",
          capabilities: [:analysis]
        })

      assert result.agent_id =~ "context-analyzer-process-agent"
    end
  end

  describe "AIAD → Claude propagation" do
    test "propagates AIAD agent to Claude successfully" do
      {:ok, result} =
        MycelialHub.propagate_aiad_agent(%{
          agent_id: "blackboard-create-agent",
          name: "Blackboard Creator",
          capabilities: [:storage, :coordination]
        })

      assert result.propagation_type == :aiad_to_claude
      assert result.command_name =~ "/blackboard-create"
      assert result.agent_id == "blackboard-create-agent"
      assert result.capabilities == [:storage, :coordination]
      assert is_binary(result.command_path)
    end

    test "generates Claude command from agent ID" do
      {:ok, result} =
        MycelialHub.propagate_aiad_agent(%{
          agent_id: "osint-analyzer-agent",
          name: "OSINT Analyzer",
          capabilities: [:osint, :analysis]
        })

      assert result.command_name == "/osint-analyzer"
    end
  end

  describe "Claude → MCP propagation" do
    test "propagates Claude result to MCP successfully" do
      {:ok, result} =
        MycelialHub.propagate_claude_result(%{
          command: "/blackboard-create",
          result: %{frame_id: "frame-123"},
          artifacts: [
            %{type: "blackboard_frame", id: "frame-123"}
          ]
        })

      assert result.propagation_type == :claude_to_mcp
      assert result.command == "/blackboard-create"
      assert result.artifacts_count == 1
      assert is_binary(result.blackboard_key)
      assert result.blackboard_key =~ "claude_artifacts:"
    end
  end

  describe "full bidirectional propagation" do
    test "propagates event through complete chain" do
      # Create MCP tool event
      {:ok, event} =
        MycelialHub.create_event(:mcp_tool_created, :mcp, :aiad, %{
          tool_name: "test.analyze",
          description: "Test analyzer",
          capabilities: [:test, :analysis]
        })

      # Propagate through hub
      {:ok, result} = MycelialHub.propagate(event)

      assert result.propagation_type == :mcp_to_aiad
      assert result.agent_id =~ "test-analyze-agent"
      assert result.capabilities == [:test, :analysis]

      # Verify statistics updated
      {:ok, stats} = MycelialHub.stats()
      assert stats.events_processed >= 1
      assert stats.propagation_stats.mcp_to_aiad >= 1
    end

    test "tracks propagation path in event metadata" do
      {:ok, event} =
        MycelialHub.create_event(:mcp_tool_created, :mcp, :aiad, %{
          tool_name: "path.test"
        })

      # Initial path
      assert event.metadata.propagation_path == ["mcp"]
      assert event.metadata.current_hop == 1

      # After propagation, path should include target
      {:ok, _result} = MycelialHub.propagate(event)

      # Event is processed and recorded
      {:ok, stats} = MycelialHub.stats()
      assert stats.events_processed >= 1
    end
  end

  describe "cycle detection integration" do
    test "prevents cycles in propagation path" do
      # Create event with existing path that would create cycle
      {:ok, event} =
        MycelialHub.create_event(
          :mcp_tool_created,
          :mcp,
          :aiad,
          %{tool_name: "cycle.test"},
          propagation_path: ["mcp", "aiad", "claude"]
        )

      # Manually add mcp back to visited nodes to simulate cycle
      event_with_cycle = %{
        event
        | metadata: Map.put(event.metadata, :visited_nodes, MapSet.new(["mcp", "aiad", "claude"]))
      }

      # Check cycle detection
      assert CycleDetector.check_event(event_with_cycle) == {:error, :cycle_detected}
    end

    test "allows non-cyclic propagation" do
      {:ok, event} =
        MycelialHub.create_event(:mcp_tool_created, :mcp, :aiad, %{
          tool_name: "valid.test"
        })

      # No cycle - should be safe
      assert CycleDetector.check_event(event) == {:ok, :safe}
    end

    test "enforces max hop limit" do
      # Create event with max hops already reached
      {:ok, event} =
        MycelialHub.create_event(
          :mcp_tool_created,
          :mcp,
          :aiad,
          %{tool_name: "hops.test"},
          max_hops: 3
        )

      # Add hops to exceed limit
      event_with_hops = %{
        event
        | metadata: %{
            event.metadata
            | current_hop: 3,
              propagation_path: ["mcp", "aiad", "claude"]
          }
      }

      # Should fail max hops check
      assert CycleDetector.check_event(event_with_hops) == {:error, :max_hops_exceeded}
    end
  end

  describe "performance and statistics" do
    test "tracks event processing count" do
      {:ok, initial_stats} = MycelialHub.stats()
      initial_count = initial_stats.events_processed

      # Process event
      {:ok, _result} =
        MycelialHub.propagate_mcp_tool(%{
          name: "perf.test1",
          capabilities: [:test]
        })

      {:ok, updated_stats} = MycelialHub.stats()
      assert updated_stats.events_processed == initial_count + 1
    end

    test "tracks propagation type statistics" do
      {:ok, initial_stats} = MycelialHub.stats()
      initial_mcp_to_aiad = initial_stats.propagation_stats.mcp_to_aiad || 0

      # MCP → AIAD propagation
      {:ok, _result} =
        MycelialHub.propagate_mcp_tool(%{
          name: "stats.test",
          capabilities: [:test]
        })

      {:ok, updated_stats} = MycelialHub.stats()
      assert updated_stats.propagation_stats.mcp_to_aiad == initial_mcp_to_aiad + 1
    end

    test "calculates throughput" do
      # Wait a moment for uptime
      :timer.sleep(100)

      {:ok, stats} = MycelialHub.stats()
      assert stats.performance.throughput_per_sec >= 0.0
      assert stats.performance.uptime_seconds > 0
    end

    test "tracks average latency" do
      # Process several events
      for i <- 1..3 do
        {:ok, _result} =
          MycelialHub.propagate_mcp_tool(%{
            name: "latency.test#{i}",
            capabilities: [:test]
          })
      end

      {:ok, stats} = MycelialHub.stats()
      assert is_float(stats.performance.avg_latency_ms)
      assert stats.performance.avg_latency_ms >= 0.0
    end
  end

  describe "health monitoring" do
    test "reports component health" do
      {:ok, health} = MycelialHub.health()

      assert health.overall in [:healthy, :degraded, :critical]
      assert health.components.cycle_detector in [:running, :stopped]
      assert health.components.propagator in [:running, :stopped]
    end

    test "reports uptime" do
      # Wait a moment
      :timer.sleep(100)

      {:ok, health} = MycelialHub.health()
      assert health.uptime_seconds > 0
    end

    test "includes event processing stats in health" do
      {:ok, health} = MycelialHub.health()

      assert is_integer(health.stats.events_processed)
      assert is_integer(health.stats.errors)
    end
  end

  describe "error handling" do
    test "handles invalid event type gracefully" do
      # This will still create event but propagation might fail
      {:ok, event} =
        MycelialHub.create_event(
          :invalid_type,
          :mcp,
          :aiad,
          %{tool_name: "error.test"}
        )

      result = MycelialHub.propagate(event)

      # Should return error for unsupported propagation
      assert match?({:error, _}, result)
    end

    test "tracks errors in statistics" do
      {:ok, initial_stats} = MycelialHub.stats()
      initial_errors = initial_stats.errors

      # Try to propagate invalid event
      {:ok, event} =
        MycelialHub.create_event(
          :invalid_type,
          :mcp,
          :aiad,
          %{tool_name: "error.test"}
        )

      {:error, _reason} = MycelialHub.propagate(event)

      {:ok, updated_stats} = MycelialHub.stats()
      assert updated_stats.errors == initial_errors + 1
    end
  end
end
