defmodule Prismatic.Investigations.AgentTaskQueueTest do
  @moduledoc """
  Unit tests for AgentTaskQueue - per-agent FIFO + priority queue.

  Tests all public API functions with 100% coverage:
  - Queue lifecycle (start_link, init)
  - Enqueue/dequeue operations
  - Priority ordering (high → normal → low)
  - FIFO ordering within priority
  - Load balancing (max_concurrent)
  - Task completion/failure tracking
  - Status and metrics
  """

  use ExUnit.Case
  import ExUnit.CaptureLog

  alias Prismatic.Investigations.{AgentTaskQueue, QueueRegistry}

  setup do
    # Ensure QueueRegistry is running (will reuse if exists)
    unless Process.whereis(QueueRegistry) do
      {:ok, _pid} = QueueRegistry.start_link([])
    end

    on_exit(fn ->
      # Clean up any queues created during test
      {:ok, queues} = QueueRegistry.list_queues()

      Enum.each(queues, fn queue_name ->
        QueueRegistry.stop_queue(queue_name)
      end)
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts queue with required agent_type" do
      {:ok, pid} =
        AgentTaskQueue.start_link(
          agent_type: "test-agent",
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, "test-agent-1"}}
        )

      assert Process.alive?(pid)
    end

    test "initializes with default max_concurrent of 3" do
      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: "test-agent-default",
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, "test-agent-default"}}
        )

      {:ok, status} = AgentTaskQueue.get_status("test-agent-default")
      assert status.max_concurrent == 3
    end

    test "accepts custom max_concurrent" do
      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: "test-agent-custom",
          max_concurrent: 7,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, "test-agent-custom"}}
        )

      {:ok, status} = AgentTaskQueue.get_status("test-agent-custom")
      assert status.max_concurrent == 7
    end

    test "raises if agent_type is missing" do
      assert_raise KeyError, fn ->
        AgentTaskQueue.start_link([])
      end
    end
  end

  describe "enqueue/4" do
    setup do
      agent_type = "test-enqueue-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "enqueues task with default normal priority", %{agent_type: agent_type} do
      task = %{prompt: "Analyze email", params: %{}}

      assert :ok = AgentTaskQueue.enqueue(agent_type, task, "task-1")

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.queued == 1
      assert status.priority_breakdown.normal == 1
      assert status.metrics.total == 1
    end

    test "enqueues task with high priority", %{agent_type: agent_type} do
      task = %{prompt: "Urgent analysis"}

      assert :ok = AgentTaskQueue.enqueue(agent_type, task, "task-high", priority: :high)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.priority_breakdown.high == 1
    end

    test "enqueues task with low priority", %{agent_type: agent_type} do
      task = %{prompt: "Background task"}

      assert :ok = AgentTaskQueue.enqueue(agent_type, task, "task-low", priority: :low)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.priority_breakdown.low == 1
    end

    test "raises on invalid priority", %{agent_type: agent_type} do
      task = %{prompt: "Test"}

      assert_raise ArgumentError, ~r/priority must be/, fn ->
        AgentTaskQueue.enqueue(agent_type, task, "task-1", priority: :invalid)
      end
    end

    test "returns error for non-existent queue" do
      task = %{prompt: "Test"}
      assert {:error, :queue_not_found} = AgentTaskQueue.enqueue("non-existent", task, "task-1")
    end

    test "increments total metric on enqueue", %{agent_type: agent_type} do
      for i <- 1..5 do
        AgentTaskQueue.enqueue(agent_type, %{data: i}, "task-#{i}")
      end

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.metrics.total == 5
    end
  end

  describe "dequeue/1" do
    setup do
      agent_type = "test-dequeue-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          max_concurrent: 3,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "dequeues task in FIFO order within same priority", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{data: 1}, "task-1")
      AgentTaskQueue.enqueue(agent_type, %{data: 2}, "task-2")
      AgentTaskQueue.enqueue(agent_type, %{data: 3}, "task-3")

      {:ok, task1} = AgentTaskQueue.dequeue(agent_type)
      assert task1.task_id == "task-1"
      assert task1.task.data == 1

      {:ok, task2} = AgentTaskQueue.dequeue(agent_type)
      assert task2.task_id == "task-2"

      {:ok, task3} = AgentTaskQueue.dequeue(agent_type)
      assert task3.task_id == "task-3"
    end

    test "dequeues high priority before normal priority", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{data: "normal"}, "task-normal", priority: :normal)
      AgentTaskQueue.enqueue(agent_type, %{data: "high"}, "task-high", priority: :high)

      {:ok, task} = AgentTaskQueue.dequeue(agent_type)
      assert task.task_id == "task-high"
      assert task.priority == :high
    end

    test "dequeues normal priority before low priority", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{data: "low"}, "task-low", priority: :low)
      AgentTaskQueue.enqueue(agent_type, %{data: "normal"}, "task-normal", priority: :normal)

      {:ok, task} = AgentTaskQueue.dequeue(agent_type)
      assert task.task_id == "task-normal"
    end

    test "respects priority ordering: high → normal → low", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-low", priority: :low)
      AgentTaskQueue.enqueue(agent_type, %{}, "task-normal", priority: :normal)
      AgentTaskQueue.enqueue(agent_type, %{}, "task-high", priority: :high)

      {:ok, task1} = AgentTaskQueue.dequeue(agent_type)
      assert task1.task_id == "task-high"

      {:ok, task2} = AgentTaskQueue.dequeue(agent_type)
      assert task2.task_id == "task-normal"

      {:ok, task3} = AgentTaskQueue.dequeue(agent_type)
      assert task3.task_id == "task-low"
    end

    test "returns empty when queue is empty", %{agent_type: agent_type} do
      assert {:empty} = AgentTaskQueue.dequeue(agent_type)
    end

    test "respects max_concurrent limit", %{agent_type: agent_type} do
      # max_concurrent is 3, enqueue 5 tasks
      for i <- 1..5 do
        AgentTaskQueue.enqueue(agent_type, %{}, "task-#{i}")
      end

      # Should successfully dequeue 3 tasks
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      # 4th dequeue should return empty (max_concurrent reached)
      assert {:empty} = AgentTaskQueue.dequeue(agent_type)
    end

    test "increments running metric on dequeue", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      AgentTaskQueue.enqueue(agent_type, %{}, "task-2")

      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.metrics.running == 2
      assert status.running == 2
    end

    test "decrements queued count on dequeue", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      AgentTaskQueue.enqueue(agent_type, %{}, "task-2")

      {:ok, status_before} = AgentTaskQueue.get_status(agent_type)
      assert status_before.queued == 2

      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      {:ok, status_after} = AgentTaskQueue.get_status(agent_type)
      assert status_after.queued == 1
    end

    test "returns error for non-existent queue" do
      assert {:error, :queue_not_found} = AgentTaskQueue.dequeue("non-existent")
    end
  end

  describe "mark_completed/2" do
    setup do
      agent_type = "test-completed-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "removes task from running set", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      {:ok, status_before} = AgentTaskQueue.get_status(agent_type)
      assert status_before.running == 1

      :ok = AgentTaskQueue.mark_completed(agent_type, "task-1")

      {:ok, status_after} = AgentTaskQueue.get_status(agent_type)
      assert status_after.running == 0
    end

    test "increments completed metric", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      :ok = AgentTaskQueue.mark_completed(agent_type, "task-1")

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.metrics.completed == 1
    end

    test "decrements running metric", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      {:ok, status_before} = AgentTaskQueue.get_status(agent_type)
      assert status_before.metrics.running == 1

      :ok = AgentTaskQueue.mark_completed(agent_type, "task-1")

      {:ok, status_after} = AgentTaskQueue.get_status(agent_type)
      assert status_after.metrics.running == 0
    end

    test "allows dequeuing after task completion (frees slot)", %{agent_type: agent_type} do
      # Fill to max_concurrent (3)
      for i <- 1..3 do
        AgentTaskQueue.enqueue(agent_type, %{}, "task-#{i}")
        {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      end

      # Add one more task
      AgentTaskQueue.enqueue(agent_type, %{}, "task-4")

      # Should be blocked by max_concurrent
      assert {:empty} = AgentTaskQueue.dequeue(agent_type)

      # Complete one task
      :ok = AgentTaskQueue.mark_completed(agent_type, "task-1")

      # Now should be able to dequeue
      {:ok, task} = AgentTaskQueue.dequeue(agent_type)
      assert task.task_id == "task-4"
    end
  end

  describe "mark_failed/2" do
    setup do
      agent_type = "test-failed-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "removes task from running set", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      :ok = AgentTaskQueue.mark_failed(agent_type, "task-1")

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.running == 0
    end

    test "increments failed metric", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      :ok = AgentTaskQueue.mark_failed(agent_type, "task-1")

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.metrics.failed == 1
    end

    test "decrements running metric", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      :ok = AgentTaskQueue.mark_failed(agent_type, "task-1")

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.metrics.running == 0
    end

    test "allows dequeuing after task failure (frees slot)", %{agent_type: agent_type} do
      # Fill to max_concurrent
      for i <- 1..3 do
        AgentTaskQueue.enqueue(agent_type, %{}, "task-#{i}")
        {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      end

      AgentTaskQueue.enqueue(agent_type, %{}, "task-4")
      assert {:empty} = AgentTaskQueue.dequeue(agent_type)

      # Fail one task
      :ok = AgentTaskQueue.mark_failed(agent_type, "task-1")

      # Should free up slot
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
    end
  end

  describe "get_status/1" do
    setup do
      agent_type = "test-status-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          max_concurrent: 5,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "returns complete status structure", %{agent_type: agent_type} do
      {:ok, status} = AgentTaskQueue.get_status(agent_type)

      assert %{
               agent_type: ^agent_type,
               queued: 0,
               running: 0,
               max_concurrent: 5,
               metrics: %{total: 0, completed: 0, failed: 0, running: 0},
               priority_breakdown: %{high: 0, normal: 0, low: 0}
             } = status
    end

    test "reflects queued tasks", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1", priority: :high)
      AgentTaskQueue.enqueue(agent_type, %{}, "task-2", priority: :normal)
      AgentTaskQueue.enqueue(agent_type, %{}, "task-3", priority: :low)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)

      assert status.queued == 3
      assert status.priority_breakdown == %{high: 1, normal: 1, low: 1}
    end

    test "reflects running tasks", %{agent_type: agent_type} do
      AgentTaskQueue.enqueue(agent_type, %{}, "task-1")
      AgentTaskQueue.enqueue(agent_type, %{}, "task-2")

      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)

      assert status.running == 2
      assert status.queued == 0
    end

    test "returns error for non-existent queue" do
      assert {:error, :queue_not_found} = AgentTaskQueue.get_status("non-existent")
    end
  end

  describe "set_max_concurrent/2" do
    setup do
      agent_type = "test-maxcon-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          max_concurrent: 3,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "updates max_concurrent value", %{agent_type: agent_type} do
      :ok = AgentTaskQueue.set_max_concurrent(agent_type, 10)

      {:ok, status} = AgentTaskQueue.get_status(agent_type)
      assert status.max_concurrent == 10
    end

    test "allows more concurrent tasks after increase", %{agent_type: agent_type} do
      # Enqueue 5 tasks
      for i <- 1..5 do
        AgentTaskQueue.enqueue(agent_type, %{}, "task-#{i}")
      end

      # Dequeue 3 (max_concurrent)
      for _ <- 1..3 do
        {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      end

      # Should be blocked
      assert {:empty} = AgentTaskQueue.dequeue(agent_type)

      # Increase limit
      :ok = AgentTaskQueue.set_max_concurrent(agent_type, 5)

      # Should now be able to dequeue
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
      {:ok, _} = AgentTaskQueue.dequeue(agent_type)
    end

    test "returns error for non-existent queue" do
      assert {:error, :queue_not_found} = AgentTaskQueue.set_max_concurrent("non-existent", 5)
    end
  end

  describe "performance" do
    setup do
      agent_type = "test-perf-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, _pid} =
        AgentTaskQueue.start_link(
          agent_type: agent_type,
          max_concurrent: 100,
          name: {:via, Registry, {Prismatic.Investigations.QueueRegistry, agent_type}}
        )

      {:ok, agent_type: agent_type}
    end

    test "enqueue 1000 tasks in < 100ms", %{agent_type: agent_type} do
      {elapsed_us, _} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            AgentTaskQueue.enqueue(agent_type, %{data: i}, "task-#{i}")
          end
        end)

      elapsed_ms = elapsed_us / 1000
      assert elapsed_ms < 100, "Enqueue 1000 tasks took #{elapsed_ms}ms (target: <100ms)"
    end

    test "dequeue 100 tasks in < 10ms", %{agent_type: agent_type} do
      for i <- 1..100 do
        AgentTaskQueue.enqueue(agent_type, %{}, "task-#{i}")
      end

      {elapsed_us, _} =
        :timer.tc(fn ->
          for _ <- 1..100 do
            {:ok, _} = AgentTaskQueue.dequeue(agent_type)
          end
        end)

      elapsed_ms = elapsed_us / 1000
      assert elapsed_ms < 10, "Dequeue 100 tasks took #{elapsed_ms}ms (target: <10ms)"
    end
  end
end
