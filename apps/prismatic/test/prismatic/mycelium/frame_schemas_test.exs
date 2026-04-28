defmodule Prismatic.Mycelium.FrameSchemasTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.FrameSchemas

  describe "module loading" do
    test "top-level module is loaded" do
      assert Code.ensure_loaded?(FrameSchemas)
    end

    test "all five frame submodules are loaded" do
      assert Code.ensure_loaded?(FrameSchemas.AgentFrame)
      assert Code.ensure_loaded?(FrameSchemas.CommandFrame)
      assert Code.ensure_loaded?(FrameSchemas.MCPServerFrame)
      assert Code.ensure_loaded?(FrameSchemas.PipelineFrame)
      assert Code.ensure_loaded?(FrameSchemas.SignalFrame)
    end
  end

  describe "get_ttl/1" do
    test "returns documented TTL per frame type" do
      assert FrameSchemas.get_ttl(:agent) == 86_400
      assert FrameSchemas.get_ttl(:command) == 3_600
      assert FrameSchemas.get_ttl(:mcp) == 300
      assert FrameSchemas.get_ttl(:pipeline) == 43_200
      assert FrameSchemas.get_ttl(:signal) == 60
    end
  end

  describe "schema_version/0" do
    test "returns a non-empty version string" do
      version = FrameSchemas.schema_version()
      assert is_binary(version)
      assert version != ""
    end
  end

  describe "frame_key/1 across submodules" do
    test "AgentFrame key has correct prefix" do
      assert FrameSchemas.AgentFrame.frame_key("a-1") == "blackboard:agents:a-1"
    end

    test "CommandFrame key has correct prefix" do
      assert FrameSchemas.CommandFrame.frame_key("c-1") == "blackboard:commands:c-1"
    end

    test "MCPServerFrame key has correct prefix" do
      assert FrameSchemas.MCPServerFrame.frame_key("m-1") == "blackboard:mcp:m-1"
    end

    test "PipelineFrame key has correct prefix" do
      assert FrameSchemas.PipelineFrame.frame_key("p-1") == "blackboard:pipelines:p-1"
    end

    test "SignalFrame key has correct prefix" do
      assert FrameSchemas.SignalFrame.frame_key("s-1") == "blackboard:mycelial:signals:s-1"
    end
  end

  describe "generate_frame_id/1" do
    test "produces a unique-ish id with the type prefix" do
      id_a = FrameSchemas.generate_frame_id(:agent)
      id_b = FrameSchemas.generate_frame_id(:agent)
      assert is_binary(id_a)
      assert is_binary(id_b)
      assert id_a != id_b
    end
  end
end
