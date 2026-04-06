defmodule Prismatic.MCP.AgentInvokerTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for Prismatic.MCP.AgentInvoker.
  """

  alias Prismatic.MCP.AgentInvoker

  describe "list_agents/0" do
    test "returns ok tuple with a list of agent maps" do
      {:ok, agents} = AgentInvoker.list_agents()

      assert is_list(agents)
      assert length(agents) > 0

      first = hd(agents)
      assert Map.has_key?(first, :type)
      assert Map.has_key?(first, :category)
      assert Map.has_key?(first, :description)
    end

    test "all agents have string type fields" do
      {:ok, agents} = AgentInvoker.list_agents()

      Enum.each(agents, fn agent ->
        assert is_binary(agent.type), "Expected type to be a string, got: #{inspect(agent.type)}"
      end)
    end
  end

  describe "get_agent/1" do
    test "returns agent for known type" do
      {:ok, agent} = AgentInvoker.get_agent("supreme_coordinator")

      assert agent.type == "supreme_coordinator"
      assert agent.category == "supreme_command"
    end

    test "returns error for unknown agent type" do
      assert {:error, :not_found} = AgentInvoker.get_agent("nonexistent_agent_xyz")
    end
  end

  describe "invoke/3" do
    test "returns error for invalid agent type" do
      assert {:error, :invalid_agent_type} = AgentInvoker.invoke(123, "task", [])
    end

    test "returns error for unknown agent" do
      assert {:error, :agent_not_found} =
               AgentInvoker.invoke("nonexistent_agent_xyz", "some task", [])
    end
  end
end
