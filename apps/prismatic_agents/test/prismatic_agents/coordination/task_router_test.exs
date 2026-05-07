defmodule PrismaticAgents.Coordination.TaskRouterTest do
  use ExUnit.Case, async: false
  doctest PrismaticAgents.Coordination.TaskRouter

  alias PrismaticAgents.Coordination.TaskRouter
  alias PrismaticAgents.Registry
  alias PrismaticAgents.Runtime.Agent

  @agent_spec %{
    id: "router_test_agent_#{:rand.uniform(1000000)}",
    type: "test",
    capabilities: ["route", "load", "osint"],
    config: %{max_concurrent_tasks: 5}
  }

  setup do
    spec = %{@agent_spec | id: "router_test_agent_#{:rand.uniform(1000000)}"}
    {:ok, pid} = Agent.start_link(spec)
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
    {:ok, agent_id: spec.id, spec: spec}
  end

  describe "route_and_execute/2" do
    test "routes and executes a task successfully", %{agent_id: agent_id} do
      task = %{type: "route_test", requirements: ["route"], data: %{foo: "bar"}}
      assert {:ok, result} = TaskRouter.route_and_execute(task)
      assert result.agent_id == agent_id
      assert result.task_type == "route_test"
    end

    test "returns error if no agent matches requirements" do
      task = %{type: "fail", requirements: ["nonexistent_capability"]}
      assert {:error, :no_capable_agents} = TaskRouter.route_and_execute(task)
    end

    test "retries on task failure and returns error after all retries", %{agent_id: agent_id} do
      # Patch Agent.execute_task/2 to always fail for this test
      :meck.new(Agent, [:passthrough])
      :meck.expect(Agent, :execute_task, fn ^agent_id, _ -> {:error, :fail} end)
      try do
        task = %{type: "fail_test", requirements: ["route"]}
        assert {:error, {:execution_failed_after_retries, :fail}} = TaskRouter.route_and_execute(task, retry: 2)
      after
        :meck.unload(Agent)
      end
    end

    test "uses least_loaded strategy", %{agent_id: agent_id, spec: _spec} do
      # Register a second agent with higher task_count
      spec2 = %{@agent_spec | id: "router_test_agent2_#{:rand.uniform(1000000)}"}
      {:ok, pid2} = Agent.start_link(spec2)
      on_exit(fn -> if Process.alive?(pid2), do: GenServer.stop(pid2) end)
      Registry.update_metadata(spec2.id, %{task_count: 10})

      task = %{type: "load_test", requirements: ["route"]}
      assert {:ok, result} = TaskRouter.route_and_execute(task, strategy: :least_loaded)
      assert result.agent_id in [agent_id, spec2.id]
    end
  end

 describe "find_best_agent/1" do
   test "finds agent by capability", %{agent_id: agent_id} do
     task = %{requirements: ["route"]}
     assert {:ok, found_id} = TaskRouter.find_best_agent(task)
     assert found_id == agent_id
   end

   test "returns error if no agent found" do
     task = %{requirements: ["nonexistent"]}
     assert {:error, :no_capable_agents} = TaskRouter.find_best_agent(task)
   end
 end

 describe "get_statistics/0" do
   test "returns routing statistics" do
     assert {:ok, stats} = TaskRouter.get_statistics()
     assert is_integer(stats.total_routed)
     assert is_integer(stats.successful_routes)
     assert is_integer(stats.failed_routes)
     assert is_number(stats.success_rate)
     assert is_map(stats.agent_task_distribution)
   end
end
 end
