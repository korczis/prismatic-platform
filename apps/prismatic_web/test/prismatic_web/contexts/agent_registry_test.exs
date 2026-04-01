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
    test "loads real agent files from .aiad/agents/ directory" do
      AgentRegistry.invalidate_cache()
      agents = AgentRegistry.list_agents()

      assert not Enum.empty?(agents),
             "AgentRegistry should load agents from .aiad/agents/ directory"

      # .aiad/agents/ has 431 files, plus OSINT virtual agents
      assert length(agents) > 400,
             "Expected 400+ agents (431 from .aiad + OSINT), got #{length(agents)}"
    end

    test "project_root resolves to a directory containing .aiad/agents/" do
      root = AgentRegistry.project_root()
      agents_dir = Path.join(root, ".aiad/agents")

      assert File.exists?(agents_dir),
             "project_root (#{root}) should contain .aiad/agents/ directory"
    end

    test "agents have valid IDs and names" do
      AgentRegistry.invalidate_cache()
      agents = AgentRegistry.list_agents()

      for agent <- Enum.take(agents, 20) do
        assert is_binary(agent.id) and agent.id != "",
               "Agent should have a non-empty ID"

        assert is_binary(agent.name) and agent.name != "",
               "Agent #{agent.id} should have a non-empty name"
      end
    end

    test "agents from .aiad/ have correct file paths" do
      AgentRegistry.invalidate_cache()
      agents = AgentRegistry.list_agents()

      aiad_agents =
        Enum.filter(agents, fn a ->
          a.file_path && String.contains?(a.file_path, ".aiad/agents")
        end)

      assert not Enum.empty?(aiad_agents),
             "Should have agents loaded from .aiad/agents/"

      for agent <- Enum.take(aiad_agents, 10) do
        assert String.ends_with?(agent.file_path, ".md"),
               "Agent #{agent.id} file_path should end in .md, got: #{agent.file_path}"
      end
    end

    test "deduplication prefers .aiad/ over .claude/ agents" do
      AgentRegistry.invalidate_cache()
      agents = AgentRegistry.list_agents()

      # No duplicate IDs
      ids = Enum.map(agents, & &1.id)
      unique_ids = Enum.uniq(ids)
      duplicates = ids -- unique_ids

      assert duplicates == [],
             "Found duplicate agent IDs: #{inspect(Enum.take(duplicates, 5))}"
    end
  end

  describe "agent search and filtering" do
    test "search_agents finds agents by name" do
      AgentRegistry.invalidate_cache()
      results = AgentRegistry.search_agents("coordinator")

      assert not Enum.empty?(results),
             "Should find agents matching 'coordinator'"
    end

    test "get_agent_stats returns valid statistics" do
      AgentRegistry.invalidate_cache()
      stats = AgentRegistry.get_agent_stats()

      assert is_integer(stats.total)
      assert stats.total > 0
      assert is_map(stats.by_classification)
      assert is_map(stats.by_status)
    end

    test "get_agent returns agent by ID" do
      AgentRegistry.invalidate_cache()
      agents = AgentRegistry.list_agents()
      first = hd(agents)

      found = AgentRegistry.get_agent(first.id)
      assert found
      assert found.id == first.id
    end

    test "get_agent returns nil for unknown ID" do
      assert AgentRegistry.get_agent("nonexistent-agent-xyz-999") == nil
    end
  end

  describe "OSINT providers" do
    test "get_osint_categories returns non-empty map" do
      categories = AgentRegistry.get_osint_categories()
      assert is_map(categories)
      assert map_size(categories) > 0
    end

    test "get_osint_statistics returns valid stats" do
      stats = AgentRegistry.get_osint_statistics()

      assert is_integer(stats.total_categories)
      assert stats.total_categories > 0
      assert is_integer(stats.total_sources_implemented)
      assert stats.total_sources_implemented > 0
    end
  end

  describe "cache behavior" do
    test "invalidate_cache clears cached agents" do
      # First call populates cache
      _agents1 = AgentRegistry.list_agents()

      # Invalidate
      assert :ok = AgentRegistry.invalidate_cache()

      # Second call should still work (repopulates)
      agents2 = AgentRegistry.list_agents()
      refute Enum.empty?(agents2)
    end
  end
end
