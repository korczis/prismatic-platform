defmodule PrismaticWeb.Contexts.AgentRegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.AgentRegistry

  describe "hierarchy extraction functions" do
    test "extract_reports_to/1 extracts reports_to field correctly" do
      # Test with frontmatter format
      content = """
      ---
      name: test-agent
      reports_to: supreme-coordinator
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_reports_to(content) == "supreme-coordinator"
    end

    test "extract_reports_to/1 returns nil when field not present" do
      content = """
      ---
      name: test-agent
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_reports_to(content) == nil
    end

    test "extract_manages/1 extracts manages list correctly" do
      # Test with array format
      content = """
      ---
      name: test-agent
      manages: [agent-1, agent-2, agent-3]
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_manages(content) == ["agent-1", "agent-2", "agent-3"]
    end

    test "extract_manages/1 returns empty list when field not present" do
      content = """
      ---
      name: test-agent
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_manages(content) == []
    end

    test "extract_peers/1 extracts peers list correctly" do
      content = """
      ---
      name: test-agent
      peers: [peer-1, peer-2]
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_peers(content) == ["peer-1", "peer-2"]
    end

    test "extract_coordinates_with/1 handles single string value" do
      content = """
      ---
      name: test-agent
      coordinates_with: single-coordinator
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_coordinates_with(content) == "single-coordinator"
    end

    test "extract_coordinates_with/1 handles comma-separated string" do
      content = """
      ---
      name: test-agent
      coordinates_with: coord-1, coord-2, coord-3
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_coordinates_with(content) == ["coord-1", "coord-2", "coord-3"]
    end

    test "extract_coordinates_with/1 handles array format" do
      content = """
      ---
      name: test-agent
      coordinates_with: [coord-1, coord-2]
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_coordinates_with(content) == ["coord-1", "coord-2"]
    end

    test "extract_coordinates_with/1 handles empty array" do
      content = """
      ---
      name: test-agent
      coordinates_with: []
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_coordinates_with(content) == []
    end

    test "extract_coordinates_with/1 returns nil when field not present" do
      content = """
      ---
      name: test-agent
      ---
      # Test Agent
      """

      assert AgentRegistry.extract_coordinates_with(content) == nil
    end

    test "extract_coordinates_with/1 handles array with empty strings" do
      content = """
      ---
      name: test-agent
      coordinates_with: [coord-1, , coord-2]
      ---
      # Test Agent
      """

      result = AgentRegistry.extract_coordinates_with(content)
      assert result == ["coord-1", "coord-2"]
      refute "" in result
    end
  end

  describe "full agent metadata parsing with hierarchy" do
    test "parses agent with complete hierarchy information" do
      content = """
      ---
      name: Test Hierarchical Agent
      classification: COORDINATOR
      status: ACTIVE
      tier: 2
      reports_to: supreme-commander
      manages: [agent-alpha, agent-beta, agent-gamma]
      peers: [agent-delta, agent-epsilon]
      coordinates_with: agent-zeta, agent-eta
      ---
      # Test Hierarchical Agent

      This agent has complete hierarchy information.
      """

      agent = AgentRegistry.parse_agent_metadata(content, "/test/path/hierarchical.md", "STANDARD")

      assert agent.name == "Test Hierarchical Agent"
      assert agent.classification == "COORDINATOR"
      assert agent.reports_to == "supreme-commander"
      assert agent.manages == ["agent-alpha", "agent-beta", "agent-gamma"]
      assert agent.peers == ["agent-delta", "agent-epsilon"]
      assert agent.coordinates_with == ["agent-zeta", "agent-eta"]
    end

    test "parses agent with partial hierarchy information" do
      content = """
      ---
      name: Test Partial Agent
      reports_to: team-lead
      manages: []
      ---
      # Test Partial Agent
      """

      agent = AgentRegistry.parse_agent_metadata(content, "/test/path/partial.md", "STANDARD")

      assert agent.reports_to == "team-lead"
      assert agent.manages == []
      assert agent.peers == []
      assert agent.coordinates_with == nil
    end

    test "parses agent with no hierarchy information" do
      content = """
      # Test Independent Agent

      This agent has no hierarchy information.
      """

      agent = AgentRegistry.parse_agent_metadata(content, "/test/path/independent.md", "STANDARD")

      assert agent.reports_to == nil
      assert agent.manages == []
      assert agent.peers == []
      assert agent.coordinates_with == nil
    end
  end

  describe "frontmatter field extraction edge cases" do
    test "handles reports_to with special characters" do
      content = """
      ---
      reports_to: supreme-coordinator-v2.0
      ---
      """

      assert AgentRegistry.extract_reports_to(content) == "supreme-coordinator-v2.0"
    end

    test "handles manages with quoted strings" do
      content = """
      ---
      manages: ["agent-one", "agent-two"]
      ---
      """

      assert AgentRegistry.extract_manages(content) == ["agent-one", "agent-two"]
    end

    test "handles coordinates_with with mixed formats" do
      # Test various edge cases
      test_cases = [
        {
          "coordinates_with: all-tactical-units",
          "all-tactical-units"
        },
        {
          "coordinates_with: [all-units]",
          ["all-units"]
        },
        {
          "coordinates_with: unit1,unit2",
          ["unit1", "unit2"]
        },
        {
          "coordinates_with: [ unit1 , unit2 ]",
          ["unit1", "unit2"]
        }
      ]

      for {input, expected} <- test_cases do
        content = """
        ---
        #{input}
        ---
        """

        assert AgentRegistry.extract_coordinates_with(content) == expected
      end
    end
  end

  describe "integration with file system" do
    @tag :skip
    test "loads real agent files with hierarchy data" do
      # This test would verify actual file loading
      # Skip in unit tests, but useful for integration testing
    end
  end
end
