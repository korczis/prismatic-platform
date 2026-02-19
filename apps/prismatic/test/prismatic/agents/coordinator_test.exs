defmodule Prismatic.Agents.CoordinatorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Agents.Coordinator

  describe "execute/2" do
    test "returns error for non-binary agent_id" do
      assert {:error, {:invalid_agent_id, _}} = Coordinator.execute(123, %{})
    end

    test "returns error for non-map context" do
      assert {:error, {:invalid_context, _}} = Coordinator.execute("test-agent", "not a map")
    end

    test "executes agent and returns ok result" do
      context = %{
        stage: %{id: "test-stage"},
        context: %{test_key: "test_value"}
      }

      assert {:ok, result} = Coordinator.execute("test-agent", context)
      assert result.agent_id == "test-agent"
      assert result.status == :completed
      assert is_binary(result.executed_at)
      assert result.execution_mode in [:orchestrator, :task_router, :direct]
    end

    test "includes execution timestamp in result" do
      assert {:ok, result} = Coordinator.execute("my-agent", %{stage: %{id: "s1"}, context: %{}})
      assert is_binary(result.executed_at)
    end
  end

  describe "execute/3 with options" do
    test "accepts timeout option" do
      context = %{stage: %{id: "s1"}, context: %{}}
      assert {:ok, _result} = Coordinator.execute("test-agent", context, timeout: 5_000)
    end

    test "accepts arbitrary options" do
      context = %{stage: %{id: "s1"}, context: %{}}
      assert {:ok, _} = Coordinator.execute("agent", context, timeout: 60_000)
    end
  end

  describe "list_agents/0" do
    test "returns a non-empty list of string agent IDs" do
      agents = Coordinator.list_agents()
      assert is_list(agents)
      assert length(agents) > 0
      assert Enum.all?(agents, &is_binary/1)
    end
  end

  describe "agent_available?/1" do
    test "returns boolean for known agents" do
      # Known pipeline agents should always be available
      assert Coordinator.agent_available?("issue-classifier") == true
    end

    test "returns false for non-string input" do
      assert Coordinator.agent_available?(123) == false
      assert Coordinator.agent_available?(nil) == false
    end
  end
end
