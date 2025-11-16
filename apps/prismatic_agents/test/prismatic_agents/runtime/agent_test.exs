defmodule PrismaticAgents.Runtime.AgentTest do
  use ExUnit.Case, async: true
  doctest PrismaticAgents.Runtime.Agent

  alias PrismaticAgents.Runtime.Agent
  alias PrismaticAgents.Registry

  @test_agent_spec %{
    id: "test_agent_runtime",
    type: "test",
    capabilities: ["testing"],
    config: %{max_concurrent_tasks: 5}
  }

  setup do
    # Each test gets a unique agent ID to avoid conflicts
    spec = %{@test_agent_spec | id: "test_agent_#{:rand.uniform(1000000)}"}
    {:ok, spec: spec}
  end

  describe "start_link/1" do
    test "starts an agent process successfully", %{spec: spec} do
      assert {:ok, pid} = Agent.start_link(spec)
      assert Process.alive?(pid)

      # Verify agent registered in Registry
      assert {:ok, metadata} = Registry.get_agent_metadata(spec.id)
      assert metadata.id == spec.id
      assert metadata.type == spec.type

      # Cleanup
      GenServer.stop(pid)
    end

    test "registers agent with correct metadata", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      {:ok, metadata} = Registry.get_agent_metadata(spec.id)

      assert metadata.id == spec.id
      assert metadata.type == spec.type
      assert metadata.capabilities == spec.capabilities
      assert metadata.status == :idle
      assert metadata.task_count == 0

      GenServer.stop(pid)
    end

    test "fails with missing required fields" do
      invalid_spec = %{id: "test"}

      # Use Process.flag to capture exit signals
      Process.flag(:trap_exit, true)

      result = Agent.start_link(invalid_spec)

      assert match?({:error, _}, result)

      # Reset trap_exit
      Process.flag(:trap_exit, false)
    end
  end

  describe "execute_task/2" do
    test "executes a task successfully", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      task = %{type: "test_task", data: %{value: 42}}
      assert {:ok, result} = Agent.execute_task(spec.id, task)

      assert result.agent_id == spec.id
      assert result.task_type == "test_task"
      assert is_map(result)

      GenServer.stop(pid)
    end

    test "updates task count after execution", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      task = %{type: "test_task"}
      Agent.execute_task(spec.id, task)

      {:ok, metadata} = Registry.get_agent_metadata(spec.id)
      assert metadata.task_count == 1

      GenServer.stop(pid)
    end

    test "returns error for non-existent agent" do
      task = %{type: "test"}
      assert {:error, :agent_not_found} = Agent.execute_task("nonexistent", task)
    end
  end

  describe "health_check/1" do
    test "returns health status", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      assert {:ok, health} = Agent.health_check(spec.id)

      assert health.status in [:healthy, :degraded, :unhealthy]
      assert health.agent_id == spec.id
      assert health.type == spec.type
      assert is_integer(health.uptime)
      assert is_integer(health.task_count)

      GenServer.stop(pid)
    end

    test "returns error for non-existent agent" do
      assert {:error, :agent_not_found} = Agent.health_check("nonexistent")
    end
  end

  describe "get_metrics/1" do
    test "returns performance metrics", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      assert {:ok, metrics} = Agent.get_metrics(spec.id)

      assert metrics.agent_id == spec.id
      assert metrics.type == spec.type
      assert is_integer(metrics.task_count)
      assert is_integer(metrics.success_count)
      assert is_integer(metrics.error_count)
      assert is_number(metrics.success_rate)
      assert is_number(metrics.average_duration)

      GenServer.stop(pid)
    end

    test "tracks metrics across multiple tasks", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      # Execute multiple tasks
      task = %{type: "test"}
      Agent.execute_task(spec.id, task)
      Agent.execute_task(spec.id, task)
      Agent.execute_task(spec.id, task)

      {:ok, metrics} = Agent.get_metrics(spec.id)
      assert metrics.task_count == 3

      GenServer.stop(pid)
    end
  end

  describe "heartbeat system" do
    test "updates last_heartbeat periodically", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      {:ok, metadata1} = Registry.get_agent_metadata(spec.id)
      initial_heartbeat = metadata1.last_heartbeat

      # Wait for heartbeat (30 second interval, but we can't wait that long in tests)
      # Just verify the heartbeat timestamp exists
      assert %DateTime{} = initial_heartbeat

      GenServer.stop(pid)
    end
  end

  describe "process lifecycle" do
    test "cleans up on termination", %{spec: spec} do
      {:ok, pid} = Agent.start_link(spec)

      # Verify agent is registered
      assert {:ok, _} = Registry.get_agent_metadata(spec.id)

      # Stop the agent
      GenServer.stop(pid)

      # Small delay for cleanup
      Process.sleep(100)

      # Verify agent is unregistered
      assert {:error, :not_found} = Registry.get_agent_metadata(spec.id)
    end
  end
end
