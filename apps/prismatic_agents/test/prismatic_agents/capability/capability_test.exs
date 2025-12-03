defmodule PrismaticAgents.Capability.SupervisorTest do
  @moduledoc """
  Tests for the Capability Supervisor - manages Registry and Router.

  Tests supervisor startup, child process management, and fault tolerance.
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.Capability.Registry
  alias PrismaticAgents.Capability.Router
  alias PrismaticAgents.Capability.Supervisor, as: CapabilitySupervisor

  @moduletag :capability_supervisor

  describe "supervision tree" do
    test "registry is running" do
      pid = Process.whereis(Registry)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "router is running" do
      pid = Process.whereis(Router)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "supervisor is running" do
      pid = Process.whereis(CapabilitySupervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end
  end

  describe "child process health" do
    test "registry responds to calls" do
      # Simple health check - should not crash
      result = Registry.list_all()
      assert is_list(result)
    end

    test "router responds to calls" do
      # Simple health check - should not crash
      result = Router.stats()
      assert is_map(result)
    end
  end

  describe "integration" do
    test "registry and router work together" do
      agent_id = "supervisor_test_agent_#{System.unique_integer([:positive])}"

      # Register via Registry
      :ok = Registry.register(agent_id, ["supervisor_test"])

      # Route via Router
      {:ok, routed_agent} = Router.route(%{requirements: ["supervisor_test"]})

      assert routed_agent == agent_id

      # Cleanup
      Registry.unregister(agent_id)
    end

    test "full workflow: register, route, record execution" do
      agent_id = "full_workflow_#{System.unique_integer([:positive])}"

      # Step 1: Register agent
      :ok = Registry.register(agent_id, ["workflow_cap"], %{description: "Test agent"})

      # Step 2: Route to agent
      {:ok, routed} = Router.route(%{requirements: ["workflow_cap"]})
      assert routed == agent_id

      # Step 3: Record execution
      :ok = Registry.record_execution(agent_id, :success, 150)
      Process.sleep(50)

      # Step 4: Verify stats updated
      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.execution_count == 1
      assert agent.stats.success_count == 1

      # Cleanup
      Registry.unregister(agent_id)
    end
  end

  describe "concurrent operations" do
    test "handles concurrent registrations and routes" do
      base = System.unique_integer([:positive])

      # Register agents concurrently
      reg_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            Registry.register("concurrent_#{base}_#{i}", ["concurrent_cap_#{base}"])
          end)
        end

      Task.await_many(reg_tasks, 5000)

      # Route concurrently
      route_tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Router.route(%{requirements: ["concurrent_cap_#{base}"]})
          end)
        end

      results = Task.await_many(route_tasks, 5000)

      # All routes should succeed
      for result <- results do
        assert {:ok, _} = result
      end

      # Cleanup
      for i <- 1..5 do
        Registry.unregister("concurrent_#{base}_#{i}")
      end
    end
  end
end
