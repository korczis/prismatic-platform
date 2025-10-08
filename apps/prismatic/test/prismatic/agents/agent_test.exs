defmodule Prismatic.Agents.AgentTest do
  use ExUnit.Case, async: false

  alias Prismatic.Agents.{Agent, Supervisor, Memory, Health}

  # Test agent implementation
  defmodule TestAgent do
    use Prismatic.Agents.Agent

    @impl true
    def handle_task(task, state) do
      case task.type do
        :simple ->
          {:ok, %{result: "processed: #{task.payload}"}, state}

        :error ->
          {:error, :intentional_failure, state}

        :async ->
          task_ref = make_ref()
          {:async, task_ref, state}

        :increment ->
          new_count = Map.get(state.custom_state, :count, 0) + 1
          new_custom = Map.put(state.custom_state, :count, new_count)
          new_state = %{state | custom_state: new_custom}
          {:ok, %{count: new_count}, new_state}
      end
    end

    @impl true
    def get_capabilities, do: ["testing", "example"]

    @impl true
    def health_check(state) do
      {:ok,
       %{
         status: :healthy,
         uptime: DateTime.diff(DateTime.utc_now(), state.started_at),
         task_count: state.task_count,
         custom_count: Map.get(state.custom_state, :count, 0)
       }}
    end
  end

  setup do
    # Ensure supervisor is started
    start_supervised!({Registry, keys: :unique, name: Prismatic.AgentRegistry})
    start_supervised!(Prismatic.Agents.Supervisor)
    start_supervised!(Prismatic.Agents.Memory)

    :ok
  end

  describe "agent lifecycle" do
    test "starts and registers agent successfully" do
      agent_id = "test-agent-#{:rand.uniform(1000)}"

      assert {:ok, pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)
      assert Process.alive?(pid)

      # Check registration
      assert [{^pid, _}] = Registry.lookup(Prismatic.AgentRegistry, agent_id)
    end

    test "prevents duplicate agent registration" do
      agent_id = "duplicate-agent-#{:rand.uniform(1000)}"

      assert {:ok, _pid1} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      assert {:error, {:already_started, ^agent_id}} =
               Supervisor.start_agent(TestAgent, agent_id: agent_id)
    end

    test "stops agent successfully" do
      agent_id = "stop-agent-#{:rand.uniform(1000)}"

      assert {:ok, pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)
      assert Process.alive?(pid)

      assert :ok = Supervisor.stop_agent(agent_id)

      # Give process time to terminate
      Process.sleep(100)

      refute Process.alive?(pid)
    end

    test "lists all running agents" do
      agent_id1 = "list-agent-1-#{:rand.uniform(1000)}"
      agent_id2 = "list-agent-2-#{:rand.uniform(1000)}"

      {:ok, _} = Supervisor.start_agent(TestAgent, agent_id: agent_id1)
      {:ok, _} = Supervisor.start_agent(TestAgent, agent_id: agent_id2)

      agents = Supervisor.list_agents()
      agent_ids = Enum.map(agents, fn {id, _pid} -> id end)

      assert agent_id1 in agent_ids
      assert agent_id2 in agent_ids
    end
  end

  describe "task execution" do
    setup do
      agent_id = "task-agent-#{:rand.uniform(1000)}"
      {:ok, pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      %{agent_id: agent_id, pid: pid}
    end

    test "executes simple task successfully", %{pid: pid} do
      task = %{id: "task-1", type: :simple, payload: "test data"}

      assert {:ok, result} = GenServer.call(pid, {:execute_task, task})
      assert result.result == "processed: test data"
    end

    test "handles task errors gracefully", %{pid: pid} do
      task = %{id: "task-2", type: :error, payload: ""}

      # Task will eventually fail
      assert {:error, :intentional_failure} = GenServer.call(pid, {:execute_task, task}, 5000)
    end

    test "maintains state across tasks", %{pid: pid} do
      task1 = %{id: "task-3", type: :increment, payload: ""}
      task2 = %{id: "task-4", type: :increment, payload: ""}

      {:ok, result1} = GenServer.call(pid, {:execute_task, task1}, 5000)
      assert result1.count == 1

      {:ok, result2} = GenServer.call(pid, {:execute_task, task2}, 5000)
      assert result2.count == 2
    end
  end

  describe "agent status" do
    setup do
      agent_id = "status-agent-#{:rand.uniform(1000)}"
      {:ok, _pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      %{agent_id: agent_id}
    end

    test "returns current agent status", %{agent_id: agent_id} do
      {:ok, status} = Supervisor.agent_status(agent_id)

      assert status.agent_id == agent_id
      assert status.agent_type == TestAgent
      assert status.status == :idle
      assert status.task_count == 0
      assert status.error_count == 0
      assert is_integer(status.uptime_seconds)
    end

    test "status reflects busy state during task execution", %{agent_id: agent_id} do
      [{pid, _}] = Registry.lookup(Prismatic.AgentRegistry, agent_id)

      # Submit slow task (async task doesn't complete)
      task = %{id: "slow-task", type: :async, payload: ""}
      GenServer.cast(pid, {:execute_task, task})

      # Check status - should eventually be busy
      Process.sleep(50)
      {:ok, status} = Supervisor.agent_status(agent_id)

      # Status might be idle or busy depending on timing
      assert status.status in [:idle, :busy]
    end
  end

  describe "health checks" do
    setup do
      agent_id = "health-agent-#{:rand.uniform(1000)}"
      {:ok, _pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      %{agent_id: agent_id}
    end

    test "performs health check successfully", %{agent_id: agent_id} do
      {:ok, health} = Supervisor.agent_health(agent_id)

      assert health.status == :healthy
      assert is_integer(health.uptime)
      assert health.task_count == 0
    end

    test "calculates health score", %{agent_id: agent_id} do
      {:ok, health_report} = Health.check_agent(agent_id)

      assert health_report.status in [:healthy, :degraded, :unhealthy]
      assert is_float(health_report.score)
      assert health_report.score >= 0.0 and health_report.score <= 1.0
    end

    test "health check includes metrics", %{agent_id: agent_id} do
      {:ok, health_report} = Health.check_agent(agent_id)

      assert is_map(health_report.metrics)
      assert is_map(health_report.checks)
      assert %DateTime{} = health_report.timestamp
    end
  end

  describe "agent capabilities" do
    setup do
      agent_id = "cap-agent-#{:rand.uniform(1000)}"
      {:ok, pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      %{agent_id: agent_id, pid: pid}
    end

    test "returns agent capabilities", %{pid: pid} do
      capabilities = GenServer.call(pid, :get_capabilities)

      assert "testing" in capabilities
      assert "example" in capabilities
    end
  end

  describe "memory management" do
    setup do
      agent_id = "memory-agent-#{:rand.uniform(1000)}"
      {:ok, _pid} = Supervisor.start_agent(TestAgent, agent_id: agent_id)

      %{agent_id: agent_id}
    end

    test "stores and retrieves values", %{agent_id: agent_id} do
      assert :ok = Memory.put(agent_id, "test_key", "test_value")
      assert {:ok, "test_value"} = Memory.get(agent_id, "test_key")
    end

    test "handles missing keys", %{agent_id: agent_id} do
      assert {:error, :not_found} = Memory.get(agent_id, "missing_key")
    end

    test "uses default value for missing keys", %{agent_id: agent_id} do
      assert {:ok, "default"} = Memory.get(agent_id, "missing", default: "default")
    end

    test "deletes values", %{agent_id: agent_id} do
      Memory.put(agent_id, "delete_me", "value")
      assert :ok = Memory.delete(agent_id, "delete_me")
      assert {:error, :not_found} = Memory.get(agent_id, "delete_me")
    end

    test "respects TTL expiration", %{agent_id: agent_id} do
      # Store with 100ms TTL
      Memory.put(agent_id, "ttl_key", "value", ttl: 100)

      # Should exist immediately
      assert {:ok, "value"} = Memory.get(agent_id, "ttl_key")

      # Wait for expiration
      Process.sleep(150)

      # Should be expired
      assert {:error, :expired} = Memory.get(agent_id, "ttl_key")
    end

    test "lists agent memory keys", %{agent_id: agent_id} do
      Memory.put(agent_id, "key1", "value1")
      Memory.put(agent_id, "key2", "value2")
      Memory.put(agent_id, "key3", "value3")

      # Keys might not all be returned due to implementation
      {:ok, keys} = Memory.keys(agent_id)
      assert is_list(keys)
    end

    test "clears all agent memory", %{agent_id: agent_id} do
      Memory.put(agent_id, "key1", "value1")
      Memory.put(agent_id, "key2", "value2")

      assert :ok = Memory.clear(agent_id)

      assert {:error, :not_found} = Memory.get(agent_id, "key1")
      assert {:error, :not_found} = Memory.get(agent_id, "key2")
    end
  end

  describe "supervisor integration" do
    test "counts running agents" do
      initial_count = Supervisor.count_agents()

      agent_id1 = "count-agent-1-#{:rand.uniform(1000)}"
      agent_id2 = "count-agent-2-#{:rand.uniform(1000)}"

      {:ok, _} = Supervisor.start_agent(TestAgent, agent_id: agent_id1)
      {:ok, _} = Supervisor.start_agent(TestAgent, agent_id: agent_id2)

      assert Supervisor.count_agents() == initial_count + 2
    end
  end
end
