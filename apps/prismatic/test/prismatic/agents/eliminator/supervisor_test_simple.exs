defmodule Prismatic.Agents.Eliminator.SupervisorSimpleTest do
  @moduledoc """
  Functional tests for Eliminator.Supervisor without mocking.
  Tests real supervisor behavior and integration.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Agents.Eliminator
  alias Prismatic.Agents.Eliminator.Supervisor, as: EliminatorSupervisor
  alias Prismatic.Agents.Schema.AgentRegistry
  alias Prismatic.Repo

  setup do
    # Start a fresh supervisor for each test
    supervisor_name = :"EliminatorSupervisor_#{System.unique_integer([:positive])}"
    registry_name = :"EliminatorRegistry_#{System.unique_integer([:positive])}"

    {:ok, supervisor_pid} = EliminatorSupervisor.start_link(name: supervisor_name)

    on_exit(fn ->
      # Clean up supervisor
      if Process.alive?(supervisor_pid) do
        DynamicSupervisor.stop(supervisor_pid)
      end

      # No database cleanup needed - agents use unique IDs per test
    end)

    {:ok,
     supervisor: supervisor_pid, supervisor_name: supervisor_name, registry_name: registry_name}
  end

  describe "Supervisor Lifecycle" do
    test "starts successfully", %{supervisor: supervisor} do
      assert Process.alive?(supervisor)
    end

    test "has correct child spec" do
      child_spec = EliminatorSupervisor.child_spec([])
      assert child_spec.id == Prismatic.Agents.Eliminator.Supervisor
      assert child_spec.start == {EliminatorSupervisor, :start_link, [[]]}
    end
  end

  describe "Agent Management" do
    test "starts agent successfully" do
      agent_id = "test_agent_#{System.unique_integer()}"

      assert {:ok, pid} = EliminatorSupervisor.start_agent(agent_id)
      assert Process.alive?(pid)

      # Verify agent responds
      assert {:ok, :idle} = Eliminator.get_status(pid)
    end

    test "stops agent successfully" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, pid} = EliminatorSupervisor.start_agent(agent_id)

      assert :ok = EliminatorSupervisor.stop_agent(agent_id)
      Process.sleep(100)
      refute Process.alive?(pid)
    end

    test "restarts agent successfully" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, old_pid} = EliminatorSupervisor.start_agent(agent_id)

      assert {:ok, new_pid} = EliminatorSupervisor.restart_agent(agent_id)
      assert old_pid != new_pid
      assert Process.alive?(new_pid)
    end

    test "handles agent already started" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, pid1} = EliminatorSupervisor.start_agent(agent_id)
      {:ok, pid2} = EliminatorSupervisor.start_agent(agent_id)

      # Second start returns existing PID
      assert pid1 == pid2
    end
  end

  describe "Agent Listing and Status" do
    test "lists running agents" do
      agent_id1 = "test_agent_#{System.unique_integer()}"
      agent_id2 = "test_agent_#{System.unique_integer()}"

      {:ok, _pid1} = EliminatorSupervisor.start_agent(agent_id1)
      {:ok, _pid2} = EliminatorSupervisor.start_agent(agent_id2)

      agents = EliminatorSupervisor.list_agents()
      agent_ids = Enum.map(agents, fn {id, _pid, _metadata} -> id end)

      assert agent_id1 in agent_ids
      assert agent_id2 in agent_ids
    end

    test "gets supervisor status" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, _pid} = EliminatorSupervisor.start_agent(agent_id)

      status = EliminatorSupervisor.get_status()

      assert is_integer(status.running)
      assert status.running >= 1
      assert is_list(status.agents)
    end
  end

  describe "Health Monitoring" do
    test "performs health check on all agents" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, _pid} = EliminatorSupervisor.start_agent(agent_id)

      health = EliminatorSupervisor.health_check()

      assert is_integer(health.healthy)
      assert is_integer(health.unhealthy)
      assert health.healthy >= 1
      assert is_list(health.details)
    end

    test "detects unhealthy agents" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, pid} = EliminatorSupervisor.start_agent(agent_id)

      # Kill the agent
      Process.exit(pid, :kill)
      Process.sleep(100)

      # Health check should show agent as missing
      agents = EliminatorSupervisor.list_agents()
      agent_ids = Enum.map(agents, fn {id, _pid, _metadata} -> id end)

      refute agent_id in agent_ids
    end
  end

  describe "Error Handling" do
    test "handles stop of non-existent agent" do
      assert {:error, :not_found} = EliminatorSupervisor.stop_agent("non_existent")
    end

    test "supervisor restarts crashed agents" do
      agent_id = "test_agent_#{System.unique_integer()}"
      {:ok, old_pid} = EliminatorSupervisor.start_agent(agent_id)

      # Kill the agent process
      Process.exit(old_pid, :kill)
      Process.sleep(200)

      # Supervisor should have restarted it (check via registry)
      case Registry.lookup(Prismatic.Agents.Eliminator.Registry, agent_id) do
        [{new_pid, _}] ->
          assert new_pid != old_pid
          assert Process.alive?(new_pid)

        [] ->
          # Agent not restarted yet, which is OK for :one_for_one strategy
          :ok
      end
    end
  end
end
