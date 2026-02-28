defmodule PrismaticAgentsTest do
  use ExUnit.Case, async: true

  # Basic agent system tests
  describe "agent registry" do
    test "lists registered agents" do
      {:ok, agents} = PrismaticAgents.list_agents()
      assert is_list(agents)
    end
  end
end
