defmodule Prismatic.Agents.Examples.EchoAgentTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Agents.Examples.EchoAgent
  alias Prismatic.Agents.Supervisor

  describe "EchoAgent initialization" do
    test "starts with valid agent_id" do
      agent_id = "echo-test-#{System.unique_integer([:positive])}"

      assert {:ok, pid} =
               Supervisor.start_agent(
                 EchoAgent,
                 agent_id: agent_id
               )

      assert Process.alive?(pid)
      Supervisor.stop_agent(agent_id)
    end

    test "initial state is correct" do
      agent_id = "echo-test-#{System.unique_integer([:positive])}"
      {:ok, _pid} = Supervisor.start_agent(EchoAgent, agent_id: agent_id)

      {:ok, status} = Supervisor.agent_status(agent_id)

      assert status.agent_id == agent_id
      assert status.echo_count == 0
      assert status.task_count == 0
      assert status.started_at

      Supervisor.stop_agent(agent_id)
    end
  end

  describe "task execution" do
    setup do
      agent_id = "echo-test-#{System.unique_integer([:positive])}"
      {:ok, pid} = Supervisor.start_agent(EchoAgent, agent_id: agent_id)

      on_exit(fn -> Supervisor.stop_agent(agent_id) end)

      %{agent_id: agent_id, pid: pid}
    end

    test "echoes task payload", %{pid: pid} do
      task = %{
        id: "task-123",
        type: :echo,
        payload: %{message: "Hello, World!"}
      }

      assert {:ok, result} = GenServer.call(pid, {:execute_task, task})
      assert result.echoed == task.payload
      assert result.timestamp
    end

    test "increments echo count", %{agent_id: agent_id, pid: pid} do
      task = %{id: "task-1", type: :echo, payload: %{data: "test"}}

      GenServer.call(pid, {:execute_task, task})
      {:ok, status} = Supervisor.agent_status(agent_id)
      assert status.echo_count == 1

      GenServer.call(pid, {:execute_task, task})
      {:ok, status} = Supervisor.agent_status(agent_id)
      assert status.echo_count == 2
    end
  end

  describe "health checks" do
    setup do
      agent_id = "echo-test-#{System.unique_integer([:positive])}"
      {:ok, pid} = Supervisor.start_agent(EchoAgent, agent_id: agent_id)

      on_exit(fn -> Supervisor.stop_agent(agent_id) end)

      %{agent_id: agent_id, pid: pid}
    end

    test "reports healthy status", %{agent_id: agent_id} do
      assert {:ok, health} = Supervisor.agent_health(agent_id)
      assert health.status == :healthy
      assert health.uptime_seconds >= 0
      assert health.echo_count == 0
    end

    test "tracks uptime correctly", %{agent_id: agent_id} do
      {:ok, health1} = Supervisor.agent_health(agent_id)
      Process.sleep(100)
      {:ok, health2} = Supervisor.agent_health(agent_id)

      assert health2.uptime_seconds >= health1.uptime_seconds
    end
  end

  describe "capabilities" do
    test "returns correct capabilities" do
      capabilities = EchoAgent.get_capabilities()
      assert "echo" in capabilities
      assert "testing" in capabilities
      assert "demonstration" in capabilities
    end
  end
end
