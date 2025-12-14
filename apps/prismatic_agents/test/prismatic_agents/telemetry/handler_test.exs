defmodule PrismaticAgents.Telemetry.HandlerTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.Telemetry.Handler
  alias PrismaticAgents.Telemetry.MetricsCollector

  setup do
    # Ensure clean state - MetricsCollector is started by Application supervisor
    MetricsCollector.reset()

    # Ensure handler is detached for clean tests
    if Handler.attached?() do
      Handler.detach()
    end

    on_exit(fn ->
      if Handler.attached?() do
        Handler.detach()
      end
    end)

    :ok
  end

  describe "attach/0" do
    test "attaches telemetry handlers" do
      refute Handler.attached?()

      assert :ok = Handler.attach()
      assert Handler.attached?()
    end

    test "can be called multiple times safely" do
      :ok = Handler.attach()
      assert Handler.attached?()

      # Second attach should succeed (idempotent)
      :ok = Handler.attach()
      assert Handler.attached?()
    end
  end

  describe "detach/0" do
    test "detaches telemetry handlers" do
      :ok = Handler.attach()
      assert Handler.attached?()

      :ok = Handler.detach()
      refute Handler.attached?()
    end

    test "can be called when not attached" do
      refute Handler.attached?()
      :ok = Handler.detach()
      refute Handler.attached?()
    end
  end

  describe "attached?/0" do
    test "returns false when not attached" do
      refute Handler.attached?()
    end

    test "returns true when attached" do
      :ok = Handler.attach()
      assert Handler.attached?()
    end
  end

  describe "handle_event/4" do
    setup do
      :ok = Handler.attach()
      :ok
    end

    test "handles agent started events" do
      :telemetry.execute(
        [:prismatic_agents, :agent, :started],
        %{count: 1},
        %{agent_id: "test_agent", type: "test"}
      )

      # Give time for event processing
      Process.sleep(20)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.agent_starts >= 1
    end

    test "handles agent stopped events" do
      :telemetry.execute(
        [:prismatic_agents, :agent, :stopped],
        %{count: 1},
        %{agent_id: "test_agent", reason: :normal}
      )

      Process.sleep(20)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.agent_stops >= 1
    end

    test "handles task executed events" do
      :telemetry.execute(
        [:prismatic_agents, :task, :executed],
        %{duration: 150},
        %{agent_id: "task_agent", task_type: "test_task"}
      )

      Process.sleep(20)

      {:ok, agent_metrics} = MetricsCollector.get_agent_metrics("task_agent")
      assert agent_metrics.execution_count >= 1
      assert agent_metrics.success_count >= 1
    end

    test "handles task failed events" do
      :telemetry.execute(
        [:prismatic_agents, :task, :failed],
        %{duration: 50},
        %{agent_id: "failing_task_agent", task_type: "failing_task"}
      )

      Process.sleep(20)

      {:ok, agent_metrics} = MetricsCollector.get_agent_metrics("failing_task_agent")
      assert agent_metrics.failure_count >= 1
    end

    test "handles heartbeat events" do
      :telemetry.execute(
        [:prismatic_agents, :heartbeat],
        %{count: 1},
        %{agent_id: "heartbeat_agent", status: :idle}
      )

      Process.sleep(20)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.heartbeats >= 1
    end

    test "handles health check events" do
      :telemetry.execute(
        [:prismatic_agents, :health_check],
        %{total_agents: 10, unhealthy_count: 1, stale_count: 0},
        %{}
      )

      Process.sleep(20)

      {:ok, metrics} = MetricsCollector.get_system_metrics()
      assert metrics.health_checks >= 1
    end
  end

  describe "event flow integration" do
    setup do
      :ok = Handler.attach()
      :ok
    end

    test "full agent lifecycle flow" do
      agent_id = "lifecycle_agent"

      # Agent starts
      :telemetry.execute(
        [:prismatic_agents, :agent, :started],
        %{count: 1},
        %{agent_id: agent_id, type: "test"}
      )

      # Agent executes tasks
      for _ <- 1..5 do
        :telemetry.execute(
          [:prismatic_agents, :task, :executed],
          %{duration: :rand.uniform(200)},
          %{agent_id: agent_id, task_type: "work"}
        )
      end

      # One task fails
      :telemetry.execute(
        [:prismatic_agents, :task, :failed],
        %{duration: 50},
        %{agent_id: agent_id, task_type: "work"}
      )

      # Agent stops
      :telemetry.execute(
        [:prismatic_agents, :agent, :stopped],
        %{count: 1},
        %{agent_id: agent_id, reason: :normal}
      )

      Process.sleep(50)

      # Verify metrics
      {:ok, agent_metrics} = MetricsCollector.get_agent_metrics(agent_id)
      assert agent_metrics.execution_count == 6
      assert agent_metrics.success_count == 5
      assert agent_metrics.failure_count == 1

      {:ok, system_metrics} = MetricsCollector.get_system_metrics()
      assert system_metrics.agent_starts >= 1
      assert system_metrics.agent_stops >= 1
    end
  end
end
