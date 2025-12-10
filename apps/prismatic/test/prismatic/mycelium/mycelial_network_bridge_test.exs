defmodule Prismatic.Mycelium.MycelialNetworkBridgeTest do
  @moduledoc """
  Integration tests for MYCELIALIZE Phase 2: Mycelial Network Bridge

  Tests the 4 bidirectional connections between AIAD, Blackboard, and MCP:
  1. AIAD -> Blackboard Agent Synchronization
  2. AIAD -> MCP Command-Tool Mapping
  3. Blackboard <-> MCP Bidirectional State Sync
  4. AIAD Bootstrap -> Full Integration
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.MycelialNetworkBridge
  alias Prismatic.Mycelium.FrameSchemas

  alias Prismatic.Mycelium.FrameSchemas.{
    AgentFrame,
    CommandFrame,
    MCPServerFrame,
    PipelineFrame,
    SignalFrame
  }

  # Start bridge for all tests
  setup do
    case GenServer.whereis(MycelialNetworkBridge) do
      nil ->
        {:ok, pid} = MycelialNetworkBridge.start_link()

        on_exit(fn ->
          if Process.alive?(pid) do
            GenServer.stop(pid, :normal, 5000)
          end
        end)

        {:ok, pid: pid}

      pid ->
        {:ok, pid: pid}
    end
  end

  describe "Connection 1: AIAD -> Blackboard Agent Synchronization" do
    test "syncs agents to Blackboard frames" do
      {:ok, count} = MycelialNetworkBridge.sync_agents_to_blackboard()

      # Should sync at least the test agents
      assert count >= 9
    end

    test "creates valid AgentFrames" do
      {:ok, _count} = MycelialNetworkBridge.sync_agents_to_blackboard()
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert status.frame_counts.agents > 0
    end

    test "agent frames have required fields" do
      frame =
        AgentFrame.new("test-agent",
          category: :development,
          capabilities: [:testing, :validation]
        )

      assert frame.id == "test-agent"
      assert frame.category == :development
      assert frame.capabilities == [:testing, :validation]
      assert frame.status == :available
      assert frame.schema_version == "1.0.0"
      assert frame.ttl != nil
    end

    test "validates agent frame schema" do
      valid_frame = AgentFrame.new("valid-agent")
      assert :ok = FrameSchemas.validate_frame(valid_frame)

      invalid_frame = %AgentFrame{id: nil, schema_version: nil}
      {:error, errors} = FrameSchemas.validate_frame(invalid_frame)
      assert length(errors) > 0
    end

    test "generates correct frame key" do
      key = AgentFrame.frame_key("archer-supreme")
      assert key == "blackboard:agents:archer-supreme"
    end
  end

  describe "Connection 2: AIAD -> MCP Command-Tool Mapping" do
    test "maps commands to MCP tools" do
      {:ok, mapping} = MycelialNetworkBridge.map_commands_to_mcp_tools()

      # Should map at least the test commands
      assert map_size(mapping) >= 9
    end

    test "command mappings have routing strategy" do
      {:ok, mapping} = MycelialNetworkBridge.map_commands_to_mcp_tools()

      Enum.each(mapping, fn {_id, cmd} ->
        assert cmd.mcp_tool != nil
        assert cmd.routing_strategy != nil
      end)
    end

    test "creates valid CommandFrames" do
      frame =
        CommandFrame.new("orchestrate",
          mcp_tool: "prismatic-mcp:orchestrate",
          routing_strategy: :unified_orchestrator
        )

      assert frame.id == "orchestrate"
      assert frame.mcp_tool == "prismatic-mcp:orchestrate"
      assert frame.routing_strategy == :unified_orchestrator
      assert frame.schema_version == "1.0.0"
    end

    test "validates command frame schema" do
      valid_frame = CommandFrame.new("test-command")
      assert :ok = FrameSchemas.validate_frame(valid_frame)

      invalid_frame = %CommandFrame{id: nil, mcp_tool: nil}
      {:error, errors} = FrameSchemas.validate_frame(invalid_frame)
      assert length(errors) > 0
    end

    test "generates correct frame key" do
      key = CommandFrame.frame_key("evolve")
      assert key == "blackboard:commands:evolve"
    end
  end

  describe "Connection 3: Blackboard <-> MCP Bidirectional State Sync" do
    test "syncs MCP servers to Blackboard" do
      {:ok, count} = MycelialNetworkBridge.sync_mcp_to_blackboard()

      # Should sync at least the primary MCP servers
      assert count >= 12
    end

    test "creates MCPServerFrames with health status" do
      {:ok, _count} = MycelialNetworkBridge.sync_mcp_to_blackboard()
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert status.frame_counts.mcp_servers > 0
    end

    test "creates valid MCPServerFrames" do
      frame =
        MCPServerFrame.new("prismatic-mcp",
          priority: 1,
          tools: ["blackboard", "agents", "coordination"]
        )

      assert frame.id == "prismatic-mcp"
      assert frame.priority == 1
      assert frame.status == :healthy
      assert "blackboard" in frame.tools
      assert frame.schema_version == "1.0.0"
    end

    test "validates MCP server frame schema" do
      valid_frame = MCPServerFrame.new("valid-server", priority: 1)
      assert :ok = FrameSchemas.validate_frame(valid_frame)

      invalid_frame = %MCPServerFrame{id: nil, priority: 0}
      {:error, errors} = FrameSchemas.validate_frame(invalid_frame)
      assert length(errors) > 0
    end

    test "generates correct frame key" do
      key = MCPServerFrame.frame_key("context7")
      assert key == "blackboard:mcp:context7"
    end
  end

  describe "Connection 4: AIAD Bootstrap Integration" do
    test "completes bootstrap sequence" do
      result = MycelialNetworkBridge.bootstrap_integration()
      assert result == :ok
    end

    test "establishes all connections" do
      {:ok, results} = MycelialNetworkBridge.establish_connections()

      assert Map.has_key?(results, :aiad_blackboard)
      assert Map.has_key?(results, :aiad_mcp)
      assert Map.has_key?(results, :blackboard_mcp)
      assert Map.has_key?(results, :bootstrap)
    end

    test "updates connection status" do
      {:ok, _results} = MycelialNetworkBridge.establish_connections()
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      # At least some connections should be connected
      connected_count =
        status.connections
        |> Enum.count(fn {_key, conn} -> Map.get(conn, :status) == :connected end)

      assert connected_count >= 1
    end
  end

  describe "Network Status and Health" do
    test "returns network status" do
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert Map.has_key?(status, :bridge_id)
      assert Map.has_key?(status, :connections)
      assert Map.has_key?(status, :frame_counts)
      assert Map.has_key?(status, :metrics)
      assert Map.has_key?(status, :health)
    end

    test "tracks uptime" do
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert status.started_at != nil
      assert status.uptime_seconds >= 0
    end

    test "tracks metrics" do
      {:ok, _count} = MycelialNetworkBridge.sync_agents_to_blackboard()
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert status.metrics.frames_created >= 0
    end

    test "provides health assessment" do
      {:ok, status} = MycelialNetworkBridge.get_network_status()

      assert status.health.overall in [:healthy, :degraded, :unhealthy, :initializing]
    end
  end

  describe "Signal Emission" do
    test "emits signals through bridge" do
      :ok = MycelialNetworkBridge.emit_signal(:test_signal, :moderate, %{test: true})

      # Signal should be emitted without error
      {:ok, status} = MycelialNetworkBridge.get_network_status()
      assert status.metrics.signals_emitted >= 0
    end
  end

  describe "Frame Schema Utilities" do
    test "get TTL for frame types" do
      assert FrameSchemas.get_ttl(:agent) == 86_400
      assert FrameSchemas.get_ttl(:command) == 3_600
      assert FrameSchemas.get_ttl(:mcp) == 300
      assert FrameSchemas.get_ttl(:pipeline) == 43_200
      assert FrameSchemas.get_ttl(:signal) == 60
    end

    test "returns schema version" do
      assert FrameSchemas.schema_version() == "1.0.0"
    end

    test "converts frame to map" do
      frame = AgentFrame.new("test-agent")
      map = FrameSchemas.to_map(frame)

      assert is_map(map)
      assert map.id == "test-agent"
    end

    test "generates unique frame IDs" do
      id1 = FrameSchemas.generate_frame_id(:agent)
      id2 = FrameSchemas.generate_frame_id(:agent)

      assert id1 != id2
      assert String.starts_with?(id1, "agent_")
    end
  end

  describe "Pipeline Frame" do
    test "creates valid PipelineFrame" do
      frame =
        PipelineFrame.new("test-pipeline",
          total_steps: 5,
          agents_involved: ["agent1", "agent2"]
        )

      assert frame.id == "test-pipeline"
      assert frame.total_steps == 5
      assert frame.current_step == 0
      assert frame.status == :pending
      assert "agent1" in frame.agents_involved
    end

    test "validates pipeline frame constraints" do
      valid_frame = PipelineFrame.new("valid-pipeline", total_steps: 5, current_step: 3)
      assert :ok = FrameSchemas.validate_frame(valid_frame)

      # Current step exceeds total steps - should fail
      invalid_frame = %PipelineFrame{
        id: "invalid",
        current_step: 10,
        total_steps: 5
      }

      {:error, errors} = FrameSchemas.validate_frame(invalid_frame)
      assert length(errors) > 0
    end

    test "generates correct frame key" do
      key = PipelineFrame.frame_key("quality-enforcement")
      assert key == "blackboard:pipelines:quality-enforcement"
    end
  end

  describe "Signal Frame" do
    test "creates valid SignalFrame" do
      frame =
        SignalFrame.new(:agent_indexed,
          strength: :strong,
          source: "aiad",
          payload: %{agent_id: "test"}
        )

      assert frame.signal_type == :agent_indexed
      assert frame.strength == :strong
      assert frame.source == "aiad"
      # Strong signals decay slowly
      assert frame.decay_rate == 0.1
    end

    test "signal decay rate varies by strength" do
      weak = SignalFrame.new(:test, strength: :weak)
      moderate = SignalFrame.new(:test, strength: :moderate)
      strong = SignalFrame.new(:test, strength: :strong)

      assert weak.decay_rate > moderate.decay_rate
      assert moderate.decay_rate > strong.decay_rate
    end

    test "validates signal frame schema" do
      valid_frame = SignalFrame.new(:test_signal)
      assert :ok = FrameSchemas.validate_frame(valid_frame)

      invalid_frame = %SignalFrame{id: nil, signal_type: nil}
      {:error, errors} = FrameSchemas.validate_frame(invalid_frame)
      assert length(errors) > 0
    end

    test "generates correct frame key" do
      frame = SignalFrame.new(:test)
      key = SignalFrame.frame_key(frame.id)
      assert String.starts_with?(key, "blackboard:mycelial:signals:")
    end
  end

  describe "Error Handling" do
    test "handles gracefully when dependencies unavailable" do
      # These should not crash even if Blackboard is not available
      {:ok, _count} = MycelialNetworkBridge.sync_agents_to_blackboard()
      {:ok, _mapping} = MycelialNetworkBridge.map_commands_to_mcp_tools()
      {:ok, _count} = MycelialNetworkBridge.sync_mcp_to_blackboard()
    end

    test "returns status even with partial failures" do
      {:ok, status} = MycelialNetworkBridge.get_network_status()
      assert Map.has_key?(status, :connections)
    end
  end

  describe "Performance" do
    @tag timeout: 10_000
    test "agent sync completes within 5 seconds" do
      {time, {:ok, _}} =
        :timer.tc(fn ->
          MycelialNetworkBridge.sync_agents_to_blackboard()
        end)

      # 5 seconds in microseconds
      assert time < 5_000_000
    end

    @tag timeout: 5_000
    test "command mapping completes within 2 seconds" do
      {time, {:ok, _}} =
        :timer.tc(fn ->
          MycelialNetworkBridge.map_commands_to_mcp_tools()
        end)

      # 2 seconds in microseconds
      assert time < 2_000_000
    end

    @tag timeout: 60_000
    test "full network establishment completes within 30 seconds" do
      {time, {:ok, _}} =
        :timer.tc(fn ->
          MycelialNetworkBridge.establish_connections()
        end)

      # 30 seconds in microseconds
      assert time < 30_000_000
    end
  end
end
