defmodule Prismatic.Agents.AgentBehaviourRegressionTest do
  @moduledoc """
  Regression tests for Prismatic.Agents.Agent behaviour implementations.

  Tests ensure that the Agent module properly implements all required
  behaviour callbacks after fixing missing implementations.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Agents.Agent

  describe "Agent behaviour implementation" do
    test "implements Prismatic.Agents.Behaviour" do
      # Verify that Agent implements the behaviour
      behaviours =
        Agent.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Prismatic.Agents.Behaviour in behaviours
    end

    test "get_capabilities/0 returns empty list" do
      assert Agent.get_capabilities() == []
    end

    test "health_check/1 returns healthy status" do
      result = Agent.health_check(%{agent_id: "test"})

      assert {:ok, %{status: :healthy, message: "Default health check"}} = result
    end

    test "get_status/1 returns default status" do
      state = %{agent_id: "test-agent"}
      result = Agent.get_status(state)

      assert %{
               agent_id: "test-agent",
               status: :default,
               uptime_seconds: 0,
               task_count: 0,
               error_count: 0
             } = result
    end

    test "get_status/1 handles missing agent_id" do
      state = %{}
      result = Agent.get_status(state)

      assert %{
               agent_id: "unknown",
               status: :default,
               uptime_seconds: 0,
               task_count: 0,
               error_count: 0
             } = result
    end
  end

  describe "module structure regression" do
    test "module compiles without errors" do
      assert Code.ensure_loaded?(Agent)
    end

    test "required callbacks are defined" do
      functions = Agent.__info__(:functions)

      # Verify all required behaviour callbacks exist
      assert {:start_link, 1} in functions
      assert {:handle_task, 2} in functions
      assert {:get_capabilities, 0} in functions
      assert {:health_check, 1} in functions
      assert {:get_status, 1} in functions
    end
  end
end
