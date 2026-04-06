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
end
