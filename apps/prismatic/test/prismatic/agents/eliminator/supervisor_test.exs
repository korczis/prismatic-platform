defmodule Prismatic.Agents.Eliminator.SupervisorTest do
  @moduledoc """
  Functional tests for Eliminator.Supervisor.
  Tests real supervisor behavior without database dependencies.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Agents.Eliminator
  alias Prismatic.Agents.Eliminator.Supervisor, as: EliminatorSupervisor

  # Helper function to wait for a condition
  defp wait_until(fun, timeout_ms) do
    wait_until(fun, timeout_ms, 50)
  end

  defp wait_until(fun, timeout_ms, check_interval_ms) do
    if timeout_ms <= 0 do
      false
    else
      if fun.() do
        true
      else
        # Use async message passing instead of blocking (CHARLIE SQUADRON - Process.sleep elimination)
        Process.send_after(self(), :retry_wait_until, check_interval_ms)

        receive do
          :retry_wait_until ->
            wait_until(fun, timeout_ms - check_interval_ms, check_interval_ms)
        after
          timeout_ms -> false
        end
      end
    end
  end

  setup do
    # Start supervisor with default name for tests
    {:ok, supervisor} = EliminatorSupervisor.start_link()

    on_exit(fn ->
      # Stop all agents before stopping supervisor
      agents = EliminatorSupervisor.list_agents()

      Enum.each(agents, fn {agent_id, _pid, _metadata} ->
        EliminatorSupervisor.stop_agent(agent_id)
      end)

      # Give agents time to stop
      # Stop supervisor
      if Process.alive?(supervisor) do
        DynamicSupervisor.stop(supervisor)
      end
    end)

    {:ok, supervisor: supervisor}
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
      agent_id = "test_agent_#{System.unique_integer([:positive])}"

      assert {:ok, pid} = EliminatorSupervisor.start_agent(agent_id)
      assert Process.alive?(pid)
      assert {:ok, :idle} = Eliminator.get_status(pid)
    end

    test "stops agent successfully" do
      agent_id = "test_agent_#{System.unique_integer([:positive])}"
      {:ok, pid} = EliminatorSupervisor.start_agent(agent_id)

      assert :ok = EliminatorSupervisor.stop_agent(agent_id)

      # Wait for process to fully terminate
      # Supervisor uses 30 second shutdown timeout, give it time
      assert wait_until(fn -> not Process.alive?(pid) end, 31_000),
             "Process #{inspect(pid)} should have terminated after stop_agent"
    end

    test "handles agent already started" do
      agent_id = "test_agent_#{System.unique_integer([:positive])}"
      {:ok, pid1} = EliminatorSupervisor.start_agent(agent_id)
      {:ok, pid2} = EliminatorSupervisor.start_agent(agent_id)

      assert pid1 == pid2
    end
  end

  describe "Agent Listing and Status" do
    test "lists running agents" do
      agent_id1 = "test_agent_#{System.unique_integer([:positive])}"
      agent_id2 = "test_agent_#{System.unique_integer([:positive])}"

      {:ok, _pid1} = EliminatorSupervisor.start_agent(agent_id1)
      {:ok, _pid2} = EliminatorSupervisor.start_agent(agent_id2)

      agents = EliminatorSupervisor.list_agents()
      agent_ids = Enum.map(agents, fn {id, _pid, _metadata} -> id end)

      assert agent_id1 in agent_ids
      assert agent_id2 in agent_ids
    end

    test "gets supervisor status" do
      agent_id = "test_agent_#{System.unique_integer([:positive])}"
      {:ok, _pid} = EliminatorSupervisor.start_agent(agent_id)

      status = EliminatorSupervisor.get_status()

      assert is_integer(status.running)
      assert status.running >= 1
      assert is_list(status.agents)
    end
  end

  describe "Error Handling" do
    test "handles stop of non-existent agent" do
      assert {:error, :not_found} = EliminatorSupervisor.stop_agent("non_existent_agent")
    end
  end
end
