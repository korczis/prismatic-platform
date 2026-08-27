defmodule Prismatic.Mcp.Claude.AgentsTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Claude.Agents

  describe "list/1" do
    test "returns ok tuple with agents list" do
      assert {:ok, %{agents: agents, total: total}} = Agents.list()
      assert is_list(agents)
      assert is_integer(total)
      assert total >= 0
    end

    test "accepts filter parameters" do
      assert {:ok, %{agents: agents}} = Agents.list(%{classification: "supreme"})
      assert is_list(agents)
    end
  end

  describe "get/1" do
    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Agents.get("nonexistent_agent_id_12345")
    end
  end

  describe "discover/1" do
    test "returns ok tuple with matched agents" do
      params = %{task_description: "analyze security threats", max_agents: 3}
      assert {:ok, %{agents: agents}} = Agents.discover(params)
      assert is_list(agents)
    end
  end

  describe "module structure" do
    test "exports expected public functions" do
      assert function_exported?(Agents, :list, 0)
      assert function_exported?(Agents, :list, 1)
      assert function_exported?(Agents, :get, 1)
      assert function_exported?(Agents, :discover, 1)
    end
  end

  describe "get_stats/0" do
    test "total_agents tracks the actual .claude/agents file count dynamically" do
      # Regression test: the 184-agent -> 14-specialist consolidation must not
      # break this consumer. total_agents is computed from the .claude/agents
      # directory contents at call time (recursive .md scan, matching
      # Agents.scan_agent_files/0's own traversal), never a hardcoded number.
      expected_count =
        File.cwd!()
        |> Path.join(".claude/agents/**/*.md")
        |> Path.wildcard()
        |> length()

      stats = Agents.get_stats()

      assert %{total_agents: total_agents} = stats
      assert is_integer(total_agents)
      assert total_agents == expected_count

      assert total_agents != 184
      assert total_agents != 180
    end

    test "total_agents equals the sum of the by_classification breakdown" do
      stats = Agents.get_stats()

      assert %{total_agents: total_agents, by_classification: by_classification} = stats
      assert is_map(by_classification)
      assert total_agents == Enum.sum(Map.values(by_classification))
    end
  end
end
